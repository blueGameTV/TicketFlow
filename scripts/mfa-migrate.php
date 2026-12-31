<?php
declare(strict_types=1);
$config = require dirname(__DIR__) . '/config/config.php';
$db = $config['database'];
require_once dirname(__DIR__) . '/src/Database/Database.php';
if (\App\Database\Database::engine($db) !== 'mariadb') {
    fwrite(STDERR, "[ERREUR] Migration historique MariaDB uniquement ; utilisez le schéma PostgreSQL dédié.\n");
    exit(1);
}
$pdo = (new \App\Database\Database($db))->pdo();
$pdo->exec('CREATE TABLE IF NOT EXISTS user_totp (
 user_id INT UNSIGNED NOT NULL PRIMARY KEY,
 secret_box TEXT NOT NULL,
 enabled_at DATETIME NULL,
 last_used_step BIGINT UNSIGNED NULL,
 failed_count TINYINT UNSIGNED NOT NULL DEFAULT 0,
 locked_until DATETIME NULL,
 CONSTRAINT fk_user_totp_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');
$pdo->exec('CREATE TABLE IF NOT EXISTS user_totp_recovery (
 user_id INT UNSIGNED NOT NULL,
 code_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 PRIMARY KEY (user_id, code_hash),
 CONSTRAINT fk_user_totp_recovery_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');
// Per-account MFA policy is additive and idempotent on existing databases.
$check = $pdo->query("SHOW COLUMNS FROM users LIKE 'mfa_required'");
if (!$check->fetch(PDO::FETCH_ASSOC)) {
    $pdo->exec('ALTER TABLE users ADD COLUMN mfa_required TINYINT(1) NOT NULL DEFAULT 0');
}
echo "[OK] Tables MFA et politique MFA par utilisateur présentes.\n";
