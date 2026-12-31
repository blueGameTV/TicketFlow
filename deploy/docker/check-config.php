<?php
declare(strict_types=1);
try {
    $root = '/var/www/ticketflow';
    $config = require $root . '/config/config.php';
    require_once $root . '/src/Database/Database.php';
    \App\Database\Database::dsn($config['database']);
    $key = @file_get_contents($root . '/config/mfa.key');
    if ($key === false || strlen((string)base64_decode(trim($key), true)) !== SODIUM_CRYPTO_SECRETBOX_KEYBYTES) {
        throw new RuntimeException('Clé MFA manquante ou invalide.');
    }
    foreach (['logs','uploads','cache','sessions'] as $dir) {
        if (!is_writable($root . '/storage/' . $dir)) throw new RuntimeException('Volume de stockage non inscriptible.');
    }
    echo "[OK] Configuration Docker et stockage prêts.\n";
} catch (Throwable $e) {
    fwrite(STDERR, "[ERREUR] Configuration Docker, secrets ou permissions invalides.\n");
    exit(1);
}
