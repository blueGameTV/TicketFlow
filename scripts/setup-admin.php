<?php

declare(strict_types=1);

/**
 * TicketFlow DEV3 — initialisation locale du premier administrateur.
 * NE PAS exposer ce script par HTTP. Exécution : sudo php scripts/setup-admin.php
 * Ce script ne peut PAS servir à ajouter un administrateur à une base existante.
 */

if (PHP_SAPI !== 'cli') {
    http_response_code(404);
    exit(1);
}
if (function_exists('posix_geteuid') && posix_geteuid() !== 0) {
    fwrite(STDERR, "[ERREUR] Exécutez avec sudo/root.\n");
    exit(1);
}

$root = dirname(__DIR__);
require_once $root . '/src/Database/Database.php';
$configFile = $root . '/config/config.php';
$lockFile = $root . '/storage/installed.lock';

try {
    if (!is_file($configFile) || is_link($configFile)) {
        throw new RuntimeException('Configuration locale absente ou non valide.');
    }
    $config = require $configFile;
    $db = $config['database'] ?? [];
    foreach (['host', 'port', 'name', 'user', 'password'] as $key) {
        if (!isset($db[$key]) || (string) $db[$key] === '') {
            throw new RuntimeException('Configuration de la base de données incomplète.');
        }
    }
    $pdo = (new \App\Database\Database($db))->pdo();
    $postgres = \App\Database\Database::engine($db) === 'postgresql';
    $count = (int) $pdo->query('SELECT COUNT(*) FROM users')->fetchColumn();
    if ($count !== 0 || is_file($lockFile)) {
        throw new RuntimeException('Installation existante détectée : aucun compte ne sera créé ou modifié.');
    }
    $role = $pdo->query("SELECT id FROM roles WHERE name = 'Administrateur' LIMIT 1")->fetchColumn();
    if (!$role) {
        throw new RuntimeException('Rôle Administrateur absent : vérifiez le schéma SQL.');
    }

    $tty = @fopen('/dev/tty', 'r+');
    if (!$tty) {
        throw new RuntimeException('Terminal interactif requis (/dev/tty).');
    }
    $ask = static function (string $label) use ($tty): string {
        fwrite($tty, $label);
        $value = fgets($tty);
        if ($value === false) {
            throw new RuntimeException('Saisie interrompue.');
        }
        return trim($value);
    };
    $secret = static function (string $label) use ($tty): string {
        $saved = trim((string) shell_exec('stty -g < /dev/tty 2>/dev/null'));
        if ($saved === '') {
            throw new RuntimeException('Impossible de sécuriser la saisie du mot de passe.');
        }
        fwrite($tty, $label);
        try {
            $result = shell_exec('stty -echo < /dev/tty 2>/dev/null');
            unset($result);
            $line = fgets($tty);
        } finally {
            // La valeur de stty -g est produite par stty, pas par l'utilisateur.
            shell_exec('stty ' . escapeshellarg($saved) . ' < /dev/tty 2>/dev/null');
            fwrite($tty, "\n");
        }
        if ($line === false) {
            throw new RuntimeException('Saisie du mot de passe interrompue.');
        }
        return rtrim($line, "\r\n");
    };

    echo "\n  COMPTE ADMINISTRATEUR — TICKETFLOW\n";
    echo "  ───────────────────────────────────────────\n";
    echo "  Le mot de passe n’apparaîtra pas à l’écran.\n\n";
    $first = $ask('Prénom : ');
    $last = $ask('Nom : ');
    $username = strtolower($ask('Identifiant : '));
    $email = strtolower($ask('E-mail : '));
    $password = $secret('Mot de passe (masqué) : ');
    $confirm = $secret('Confirmation (masquée) : ');
    fclose($tty);

    if ($first === '' || $last === '' || mb_strlen($first) > 80 || mb_strlen($last) > 80) {
        throw new RuntimeException('Prénom/nom obligatoires (80 caractères maximum).');
    }
    if (!preg_match('/^[a-z0-9._-]{3,50}$/', $username)) {
        throw new RuntimeException('Identifiant invalide (3 à 50 caractères : a-z, 0-9, . _ -).');
    }
    if (strlen($email) > 190 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        throw new RuntimeException('Adresse e-mail invalide.');
    }
    if ($password !== $confirm || strlen($password) < 12 ||
        !preg_match('/[A-Z]/', $password) || !preg_match('/[a-z]/', $password) ||
        !preg_match('/[0-9]/', $password) || !preg_match('/[^A-Za-z0-9]/', $password)) {
        throw new RuntimeException('Mot de passe : au moins 12 caractères, majuscule, minuscule, chiffre, symbole et confirmation identique.');
    }

    // La transaction empêche les créations en double en cas d'exécution concurrente.
    $pdo->beginTransaction();
    try {
        if ($postgres) {
            // Transaction-level advisory lock is automatically released on commit/rollback.
            $pdo->query("SELECT pg_advisory_xact_lock(141, 1)");
        } elseif ((int)$pdo->query("SELECT GET_LOCK('ticketflow_initial_admin', 10)")->fetchColumn() !== 1) {
            throw new RuntimeException('Initialisation déjà en cours.');
        }
        if ((int) $pdo->query('SELECT COUNT(*) FROM users')->fetchColumn() !== 0 || is_file($lockFile)) {
            throw new RuntimeException('Un utilisateur existe désormais : initialisation refusée.');
        }
        $stmt = $pdo->prepare('INSERT INTO users (firstname, lastname, username, email, password_hash, role_id, active, password_changed_at) VALUES (:first, :last, :username, :email, :hash, :role, 1, NOW())');
        $stmt->execute([
            'first' => $first, 'last' => $last, 'username' => $username,
            'email' => $email, 'hash' => password_hash($password, PASSWORD_DEFAULT), 'role' => (int) $role,
        ]);
        $pdo->commit();
    } catch (Throwable $e) {
        if ($pdo->inTransaction()) {
            $pdo->rollBack();
        }
        throw $e;
    } finally {
        if (!$postgres) {
            $pdo->query("SELECT RELEASE_LOCK('ticketflow_initial_admin')");
        }
    }
    if (!is_dir(dirname($lockFile))) {
        mkdir(dirname($lockFile), 0770, true);
    }
    // Compte créé ; ne pas laisser une possible reconfiguration Web.
    if (file_put_contents($lockFile, date(DATE_ATOM) . "\n", LOCK_EX) === false) {
        fwrite(STDERR, "[ALERTE] Compte créé, mais impossible de créer installed.lock. Vérifiez storage/.\n");
    } else {
        chmod($lockFile, 0660);
    }
    @unlink($root . '/storage/install-token');
    echo "\n  [OK] Compte Administrateur créé avec succès.\n";
} catch (Throwable $e) {
    fwrite(STDERR, '[ERREUR] ' . $e->getMessage() . "\n");
    exit(1);
}
