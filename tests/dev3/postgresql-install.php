<?php
declare(strict_types=1);
// Only run in the disposable GitHub Actions database.
if (getenv('GITHUB_ACTIONS') !== 'true') {
    throw new RuntimeException('CI only.');
}
$root = dirname(__DIR__, 2);
require_once $root . '/src/Database/Database.php';
$config = require $root . '/config/config.example.php';
$config['database'] = [
    'engine' => 'postgresql', 'host' => 'postgres', 'port' => 5432,
    'name' => 'ticketflow_dev3', 'user' => 'ticketflow_dev3', 'password' => 'dev3-test-only',
];
$pdo = (new \App\Database\Database($config['database']))->pdo();
function check(bool $condition, string $message): void {
    if (!$condition) throw new RuntimeException($message);
    echo "[OK] $message\n";
}
check((int)$pdo->query("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='public'")->fetchColumn() === 33, '33 application tables');
check((int)$pdo->query('SELECT COUNT(*) FROM users')->fetchColumn() === 0, 'Empty initial user database');
check((int)$pdo->query("SELECT COUNT(*) FROM roles")->fetchColumn() === 4, 'Default roles');
check((int)$pdo->query("SELECT COUNT(*) FROM sla_policies WHERE active=1")->fetchColumn() === 4, 'Default SLA');
$pdo->beginTransaction();
$pdo->query("SELECT pg_advisory_xact_lock(141, 1)");
$uid = $pdo->query("INSERT INTO users (firstname,lastname,username,email,password_hash,role_id,active,password_changed_at) SELECT 'Test','Admin','ciadmin','ci@example.invalid','not-a-real-password',id,1,NOW() FROM roles WHERE name='Administrateur' RETURNING id")->fetchColumn();
check((int)$uid > 0, 'Initial administrator SQL and identity');
$pdo->rollBack();
check((int)$pdo->query("SELECT COUNT(*) FROM users")->fetchColumn() === 0, 'Transaction rollback');
file_put_contents($root . '/config/config.php', '<?php return ' . var_export($config, true) . ';');
chmod($root . '/config/config.php', 0640);
