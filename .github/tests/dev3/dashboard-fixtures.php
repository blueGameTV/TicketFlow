<?php
declare(strict_types=1);
// Only on disposable CI databases.
if (getenv('GITHUB_ACTIONS') !== 'true') {
    throw new RuntimeException('CI only.');
}
$root = getenv('TF_TEST_APP_DIR') ?: dirname(__DIR__, 3);
require_once $root . '/src/Database/Database.php';
$engine = $argv[1] ?? '';
$config = require $root . '/config/config.example.php';
$config['database'] = match ($engine) {
    'postgresql' => ['engine'=>'postgresql','host'=>'postgres','port'=>5432,'name'=>'ticketflow_dev3','user'=>'ticketflow_dev3','password'=>'dev3-test-only'],
    'mariadb' => ['engine'=>'mariadb','host'=>'mariadb','port'=>3306,'name'=>'ticketflow','user'=>'ticketflow_test','password'=>'dev2-test-only','charset'=>'utf8mb4'],
    default => throw new RuntimeException('Unknown test engine'),
};
// The DEV5 native package test runs its database in the same disposable container.
if (getenv('TF_DEV5_LOCAL_DB') === '1') {
    $config['database']['host'] = '127.0.0.1';
}
$pdo = (new \App\Database\Database($config['database']))->pdo();
if ((int)$pdo->query('SELECT COUNT(*) FROM users')->fetchColumn() !== 0) {
    throw new RuntimeException('Expected an empty test database.');
}
$insert = $pdo->prepare('INSERT INTO users (firstname,lastname,username,email,password_hash,role_id,active,password_changed_at) SELECT :first, :last, :name, :email, :hash, id, 1, NOW() FROM roles WHERE name=:role');
$ids = [];
$find = $pdo->prepare('SELECT id FROM users WHERE username=:name');
foreach (['ciadmin'=>'Administrateur','ciit'=>'IT','cimanager'=>'Manager','ciemployee'=>'Collaborateur'] as $name=>$role) {
    $insert->execute(['first'=>'CI','last'=>$name,'name'=>$name,'email'=>$name.'@example.invalid','hash'=>password_hash('CI-test-Password!42', PASSWORD_DEFAULT),'role'=>$role]);
    $find->execute(['name'=>$name]);
    $ids[$name] = (int)$find->fetchColumn();
    $find->closeCursor();
}
$ticket = $pdo->prepare("INSERT INTO tickets (ticket_number,requester_id,assigned_it_id,type_id,priority_id,status_id,title,description,assigned_at)
VALUES (:number,:requester,:assigned,(SELECT MIN(id) FROM ticket_types),(SELECT MIN(id) FROM priorities),(SELECT id FROM ticket_statuses WHERE code='assigned'),:title,'CI fixture',NOW())");
$ticket->execute(['number'=>'CI-EMPLOYEE','requester'=>$ids['ciemployee'],'assigned'=>$ids['ciit'],'title'=>'CI Employee Dashboard Ticket']);
$ticket->execute(['number'=>'CI-MANAGER','requester'=>$ids['cimanager'],'assigned'=>$ids['ciit'],'title'=>'CI Manager Dashboard Ticket']);
file_put_contents($root.'/config/config.php','<?php return '.var_export($config,true).';');
chmod($root.'/config/config.php',0640);
echo "Fixtures ready for $engine\n";
