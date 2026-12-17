<?php

declare(strict_types=1);

if (PHP_SAPI !== 'cli') { http_response_code(404); exit(1); }
$root = dirname(__DIR__);
$file = $root . '/config/config.php';
if (!is_file($file) || is_link($file)) {
    fwrite(STDERR, "[ERREUR] Configuration absente.\n"); exit(2);
}
try {
    $db = (require $file)['database'];
    $pdo = new PDO(sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4', $db['host'], (int)$db['port'], $db['name']), $db['user'], $db['password'], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
    $users = (int)$pdo->query('SELECT COUNT(*) FROM users')->fetchColumn();
    $admins = (int)$pdo->query("SELECT COUNT(*) FROM users u JOIN roles r ON r.id=u.role_id WHERE r.name='Administrateur' AND u.active=1")->fetchColumn();
    echo "[INFO] Utilisateurs : {$users}; administrateurs actifs : {$admins}.\n";
    if ($users > 0 && $admins === 0) {
        fwrite(STDERR, "[ERREUR] Utilisateurs présents, aucun admin actif : intervention manuelle nécessaire.\n"); exit(3);
    }
    if ($users === 0) {
        echo "[INFO] Base vierge : initialisation CLI possible après activation DEV2.\n";
    } else {
        echo "[OK] Base existante : le CLI refusera toute création de compte.\n";
    }
} catch (Throwable $e) {
    fwrite(STDERR, "[ERREUR] Impossible de vérifier la base.\n"); exit(2);
}
