<?php
declare(strict_types=1);
if(getenv('GITHUB_ACTIONS')!=='true')exit(1);
$root=$argv[1]??'/var/www/ticketflow';
require_once $root.'/src/Database/Database.php';
$c=require $root.'/config/config.php';
$pdo=(new \App\Database\Database($c['database']))->pdo();
$row=$pdo->query('SELECT id,requester_id FROM tickets ORDER BY id LIMIT 1')->fetch(PDO::FETCH_ASSOC);
if(!$row)throw new RuntimeException('Missing CI ticket');
$dir=$root.'/storage/uploads/tickets/'.(int)$row['id'];
if(!is_dir($dir))mkdir($dir,0770,true);
$contents="DEV9 CI attachment\n";
file_put_contents($dir.'/dev9-fixture.txt',$contents);
$pdo->prepare('INSERT INTO ticket_attachments(ticket_id,uploaded_by,original_name,stored_name,mime_type,size_bytes) VALUES(?,?,?,?,?,?)')->execute([$row['id'],$row['requester_id'],'fixture.txt','dev9-fixture.txt','text/plain',strlen($contents)]);
$pdo->prepare('INSERT INTO audit_logs(user_id,action,entity_type,entity_id,details) VALUES(?,?,?,?,?)')->execute([$row['requester_id'],'dev9_ci_fixture','ticket',(string)$row['id'],'{}']);
$pdo->exec("UPDATE app_settings SET setting_value='DEV9 CI Company' WHERE setting_key='company_name'");
