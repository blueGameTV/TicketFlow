<?php
declare(strict_types=1);
// Hash stable data, not secrets or raw rows in CI logs.
$root=$argv[1]??'/var/www/ticketflow';
require_once $root.'/src/Database/Database.php';
$c=require $root.'/config/config.php';
$pdo=(new \App\Database\Database($c['database']))->pdo();
$data=[];
foreach(['users'=>'id','tickets'=>'id','ticket_attachments'=>'id','app_settings'=>'setting_key','audit_logs'=>'id'] as $table=>$order){
 $data[$table]=$pdo->query("SELECT * FROM $table ORDER BY $order")->fetchAll(PDO::FETCH_ASSOC);
}
echo hash('sha256',serialize($data)),PHP_EOL;
