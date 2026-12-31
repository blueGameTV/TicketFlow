<?php
/** TicketFlow Management Console - v1.4.1 DEV10 (local root CLI or container root). */
declare(strict_types=1);

if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
if (!function_exists('posix_geteuid') || posix_geteuid() !== 0) {
    fwrite(STDERR, "[ERREUR] TFMC nécessite sudo/root.\n"); exit(1);
}
$root = dirname(__DIR__);
require_once $root . '/src/Database/Database.php';
$cmd = $argv[1] ?? 'menu';
$sub = $argv[2] ?? '';
$arg = $argv[3] ?? '';

function tf_out(string $s): void { echo $s, PHP_EOL; }
function tf_abort(string $s, int $code=1): never { fwrite(STDERR, "[ERREUR] $s\n"); exit($code); }
function tf_confirm(string $message): bool {
    if (!stream_isatty(STDIN)) tf_abort('Action interactive refusée sans terminal.');
    fwrite(STDOUT, "$message [taper OUI pour confirmer] : ");
    return trim((string) fgets(STDIN)) === 'OUI';
}
function tf_read(string $prompt): string { fwrite(STDOUT,$prompt); return trim((string)fgets(STDIN)); }
function tf_db(string $root): PDO {
    $file = $root.'/config/config.php';
    if (!is_file($file)) tf_abort('Configuration locale introuvable.');
    $c = require $file;
    if (!is_array($c) || !isset($c['database']) || !is_array($c['database'])) tf_abort('Configuration DB incorrecte.');
    $db = $c['database'];
    foreach (['host','name','user','password'] as $k) if (!array_key_exists($k,$db)) tf_abort('Paramètre DB absent: '.$k);
    // DB name is read only from local config, never from untrusted CLI parameters.
    return (new \App\Database\Database($db, 5))->pdo();
}
function tf_audit(PDO $pdo,string $action,array $details=[]): void {
    $stmt=$pdo->prepare('INSERT INTO audit_logs(user_id,action,entity_type,details,created_at) VALUES (NULL,:action,:entity,:details,NOW())');
    $stmt->execute(['action'=>$action,'entity'=>'tfmc','details'=>json_encode($details,JSON_UNESCAPED_UNICODE|JSON_THROW_ON_ERROR)]);
}
function tf_setting(PDO $pdo,string $key,string $fallback=''): string {
    $s=$pdo->prepare('SELECT setting_value FROM app_settings WHERE setting_key=:k LIMIT 1');
    $s->execute(['k'=>$key]); $v=$s->fetchColumn(); return $v===false?$fallback:(string)$v;
}
function tf_set(PDO $pdo,array $pairs): void {
    $s=$pdo->prepare('INSERT INTO app_settings (setting_key,setting_value) VALUES (:k,:v) ' . \App\Database\SqlDialect::forPdo($pdo)->upsert(['setting_key'], ['setting_value']));
    $pdo->beginTransaction();
    try {
        foreach($pairs as $k=>$v) $s->execute(['k'=>$k,'v'=>$v]);
        tf_audit($pdo,'tfmc_configuration_changed',['keys'=>array_keys($pairs)]);
        $pdo->commit();
    } catch(Throwable $e) { $pdo->rollBack(); throw $e; }
}
function tf_infra(string $root): array {
    $docker = getenv('TF_DEPLOYMENT') === 'docker' || is_file('/.dockerenv') && is_link($root.'/config/mfa.key');
    $meta = [];
    foreach (@file($root.'/.ticketflow-source', FILE_IGNORE_NEW_LINES) ?: [] as $line) {
        if (str_contains($line,'=')) { [$key,$val]=explode('=',$line,2); $meta[$key]=$val; }
    }
    $web = $docker ? getenv('TF_WEB_SERVER') : ($meta['web'] ?? '');
    if (!in_array($web,['apache2','nginx'],true)) {
        $web = is_file('/etc/nginx/sites-enabled/ticketflow.conf') ? 'nginx' : 'apache2';
    }
    $os='Linux';
    foreach (@file('/etc/os-release', FILE_IGNORE_NEW_LINES) ?: [] as $line) {
        if (str_starts_with($line,'PRETTY_NAME=')) { $os=trim(substr($line,12),'"'); break; }
    }
    $engine='inconnu';
    try {
        if (is_file($root.'/config/config.php')) {
            $config=require $root.'/config/config.php';
            if (is_array($config) && isset($config['database']) && is_array($config['database'])) {
                $engine=\App\Database\Database::engine($config['database']);
            }
        }
    } catch (Throwable) {}
    return ['deployment'=>$docker?'Docker Compose':'Natif','docker'=>$docker,'os'=>$os,'web'=>$web,'db'=>$engine,
        'db_label'=>match($engine){'postgresql'=>'PostgreSQL','mariadb'=>'MariaDB',default=>'SQL'},
        'web_label'=>$web==='nginx'?'Nginx / PHP-FPM':'Apache2'];
}
function tf_service(string $service): string {
    if (!is_dir('/run/systemd/system') || !is_executable('/usr/bin/systemctl')) return 'non disponible (systemd)';
    $proc=proc_open(['/usr/bin/systemctl','is-active',$service],[0=>['file','/dev/null','r'],1=>['pipe','w'],2=>['file','/dev/null','w']],$pipes);
    if (!is_resource($proc)) return 'indisponible';
    $value=trim((string)stream_get_contents($pipes[1])); fclose($pipes[1]); proc_close($proc);
    return in_array($value,['active','inactive','failed','activating','deactivating','reloading'],true)?$value:'inconnu';
}
function tf_services(string $root): void {
    $i=tf_infra($root);
    if ($i['docker']) {
        tf_out('État des conteneurs et journaux : sur l’hôte, docker compose ps / docker compose logs -f');
        tf_out('Diagnostic PHP et SQL : docker compose exec -u 0:33 app tfmc doctor');
        return;
    }
    $services=[$i['web'], $i['db'], 'cron'];
    if ($i['web']==='nginx') $services[]='php'.PHP_MAJOR_VERSION.'.'.PHP_MINOR_VERSION.'-fpm';
    foreach ($services as $service) if ($service!=='inconnu') tf_out($service.' : '.tf_service($service));
}
function tf_logs(string $root): void {
    $i=tf_infra($root);
    if ($i['docker']) { tf_out('Sur l’hôte : docker compose logs --tail 50 app db worker'.($i['web']==='nginx'?' nginx':'')); return; }
    tf_out('Journal système : journalctl -u '.$i['web'].' -u '.$i['db'].' --since today');
    if($i['web']==='nginx') tf_out('PHP-FPM : journalctl -u php'.PHP_MAJOR_VERSION.'.'.PHP_MINOR_VERSION.'-fpm --since today');
    tf_out('Application : storage/logs/php-error.log ; tâches : storage/logs/cron.log');
    tf_out('Ne partagez pas les journaux sans retirer les données sensibles.');
}
function tf_help(): void {
    tf_out('TicketFlow Management Console (TFMC) - DEV10');
    tf_out('  sudo tfmc                       Menu interactif');
    tf_out('  sudo tfmc status                Informations système');
    tf_out('  sudo tfmc doctor                Diagnostics PHP / SQL / routes / sécurité');
    tf_out('  sudo tfmc services              État des services sélectionnés');
    tf_out('  sudo tfmc logs                  Emplacements des journaux');
    tf_out('  Docker : docker compose exec -u 0:33 app tfmc status');
    tf_out('  sudo tfmc users list           Liste limitée des comptes (aucun secret)');
    tf_out('  sudo tfmc sessions list        Sessions actives (sans IDs de session)');
    tf_out('  sudo tfmc sessions revoke ID   Révoquer les sessions de l’utilisateur ID');
    tf_out('  sudo tfmc maintenance status   État maintenance manuelle');
    tf_out('  sudo tfmc maintenance on       Activer maintenance manuelle');
    tf_out('  sudo tfmc maintenance off      Désactiver maintenance manuelle');
    tf_out('  sudo tfmc config show          Paramètres autorisés');
    tf_out('  sudo tfmc config session MIN   Expiration 5..480 min (DEV6)');
    tf_out('  sudo tfmc update status        Etat et version');
    tf_out('  sudo tfmc update backup        Sauvegarde SQL, fichiers et configuration');
    tf_out('  sudo tfmc update --help       Aide de mise à jour');
}
function tf_exec_php(string $script,string $root): int {
    $p=$root.'/scripts/'.$script;
    if (!is_file($p)) { tf_out("[WARN] Script non disponible : $script"); return 1; }
    $proc=proc_open(['/usr/bin/php',$p],[0=>STDIN,1=>STDOUT,2=>STDERR],$pipes,$root);
    if (!is_resource($proc)) tf_abort('Échec exécution : '.$script);
    $status=proc_close($proc);
    if($status!==0) tf_out("[WARN] Diagnostic $script : code de sortie $status");
    return $status;
}
/** Mise à jour native ; Docker est géré sur l'hôte, jamais depuis le conteneur. */
function tf_update(string $root, array $args): void {
    $op=$args[0]??'status';
    if(tf_infra($root)['docker']){
        tf_out('Docker : opérations à exécuter depuis le clone sur l’hôte.');
        tf_out('État : docker compose ps');
        tf_out('Sauvegarde : bash deploy/docker/backup.sh .ticketflow-backups/sauvegarde');
        tf_out('Mise à jour : bash deploy/docker/update.sh (consulter le guide de mise à jour)');
        return;
    }
    if(in_array($op,['--help','help'],true)){tf_out('tfmc update status | backup | apply');return;}
    $options=match($op){'status'=>['--status'],'backup'=>['--backup-only'],'apply'=>[],default=>null};
    if($options===null)tf_abort('Commande de mise à jour inconnue.');
    $proc=proc_open(array_merge(['/bin/bash',$root.'/update.sh'],$options),[0=>STDIN,1=>STDOUT,2=>STDERR],$pipes,$root);
    if(!is_resource($proc))tf_abort('Impossible de lancer le gestionnaire.');
    $rc=proc_close($proc);
    if($rc!==0)tf_out('[WARN] Gestionnaire de mise à jour : code '.$rc.'.');
}
function tf_run(string $cmd,string $sub,string $arg,string $root): void {
    if(in_array($cmd,['help','--help','-h'],true)){tf_help();return;}
    if($cmd==='update'){tf_update($root,array_slice($GLOBALS['argv'],2));return;}
    if($cmd==='services'){tf_services($root);return;}
    if($cmd==='logs'){tf_logs($root);return;}
    if($cmd==='status'){
        tf_out('TicketFlow : '.(is_file($root.'/VERSION')?trim((string)file_get_contents($root.'/VERSION')):'inconnue'));
        $i=tf_infra($root);
        tf_out('Déploiement : '.$i['deployment']);
        tf_out('Système : '.$i['os']);
        tf_out('Serveur web : '.$i['web_label']);
        tf_out('PHP : '.PHP_VERSION);
        tf_out('Moteur SQL : '.$i['db_label']);
        $pdo=tf_db($root);
        tf_out($i['db_label'].' : '.$pdo->getAttribute(PDO::ATTR_SERVER_VERSION));
        tf_out('Comptes : '.$pdo->query('SELECT COUNT(*) FROM users')->fetchColumn());
        tf_out('Tickets : '.$pdo->query('SELECT COUNT(*) FROM tickets')->fetchColumn());
        tf_out('Maintenance : '.(tf_setting($pdo,'maintenance_mode_enabled','0')==='1'?'activée':'désactivée'));
        return;
    }
    if($cmd==='doctor'){
        tf_services($root);
        $errors=tf_exec_php('healthcheck.php',$root);
        $errors|=tf_exec_php('route_check.php',$root);
        $errors|=tf_exec_php('security_audit.php',$root);
        if($errors!==0 && !stream_isatty(STDIN))exit(1);
        return;
    }
    if($cmd==='users'&&$sub==='list'){
        $pdo=tf_db($root);
        $rows=$pdo->query('SELECT u.id,u.username,r.name role,u.active FROM users u JOIN roles r ON r.id=u.role_id ORDER BY u.id LIMIT 100')->fetchAll();
        foreach($rows as $u)tf_out(sprintf('%5d | %-24s | %-16s | %s',$u['id'],$u['username'],$u['role'],$u['active']?'actif':'inactif'));
        return;
    }
    if($cmd==='sessions'&&$sub==='list'){
        $pdo=tf_db($root);
        $q=$pdo->query('SELECT us.user_id,u.username,COUNT(*) n,MAX(us.last_seen_at) last_seen FROM user_sessions us JOIN users u ON u.id=us.user_id WHERE us.revoked_at IS NULL AND us.expires_at>NOW() GROUP BY us.user_id,u.username ORDER BY n DESC LIMIT 100');
        foreach($q as $r)tf_out(sprintf('Utilisateur %d (%s) : %d session(s), dernière activité %s',$r['user_id'],$r['username'],$r['n'],$r['last_seen']));
        return;
    }
    if($cmd==='sessions'&&$sub==='revoke'){
        if(!ctype_digit($arg)||(int)$arg<1)tf_abort('ID utilisateur positif requis.');
        $pdo=tf_db($root); $check=$pdo->prepare('SELECT username FROM users WHERE id=:id');$check->execute(['id'=>(int)$arg]);
        $name=$check->fetchColumn();if($name===false)tf_abort('Utilisateur introuvable.');
        if(!tf_confirm("Révoquer toutes les sessions de $name (ID $arg) ?")){tf_out('Annulé.');return;}
        $pdo->beginTransaction();
        try{
            $s=$pdo->prepare('UPDATE user_sessions SET revoked_at=NOW() WHERE user_id=:id AND revoked_at IS NULL');
            $s->execute(['id'=>(int)$arg]); $n=$s->rowCount();
            tf_audit($pdo,'tfmc_sessions_revoked',['user_id'=>(int)$arg,'count'=>$n]);
            $pdo->commit(); tf_out("[OK] $n session(s) révoquée(s).");
        }catch(Throwable $e){$pdo->rollBack();throw $e;}
        return;
    }
    if($cmd==='maintenance'){
        $pdo=tf_db($root);
        if($sub==='status'){tf_out('Maintenance manuelle : '.(tf_setting($pdo,'maintenance_mode_enabled','0')==='1'?'active':'inactive'));return;}
        if(!in_array($sub,['on','off'],true))tf_abort('Commande maintenance inconnue.');
        if(!tf_confirm(($sub==='on'?'Activer':'Désactiver').' la maintenance manuelle ?')){tf_out('Annulé.');return;}
        $values=['maintenance_mode_enabled'=>$sub==='on'?'1':'0','maintenance_expected_end'=>''];
        if($sub==='on')$values['maintenance_message']='TicketFlow est actuellement en maintenance.';
        tf_set($pdo,$values);tf_out('[OK] Maintenance mise à jour.');return;
    }
    if($cmd==='config'){
        $pdo=tf_db($root);
        if($sub==='show'){
            tf_out('Session (minutes) : '.tf_setting($pdo,'session_idle_minutes','30'));
            tf_out('Langue par défaut : '.tf_setting($pdo,'default_language','fr'));
            return;
        }
        if($sub==='session'){
            if(!ctype_digit($arg)||(int)$arg<5||(int)$arg>480)tf_abort('Durée requise : entier de 5 à 480 minutes.');
            if(!tf_confirm("Modifier la durée d’inactivité à $arg minutes ?")){tf_out('Annulé.');return;}
            tf_set($pdo,['session_idle_minutes'=>(string)(int)$arg]);
            tf_out('[OK] Durée modifiée (si DEV6 est active).');return;
        }
    }
    tf_abort('Commande inconnue. Lancez : sudo tfmc help',2);
}
/** TFMC DEV9.3 — terminal UI. CLI operations remain unchanged. */
function tf_ansi(string $text, string $code): string {
    if (!stream_isatty(STDOUT) || getenv('NO_COLOR') !== false || getenv('TERM') === 'dumb') return $text;
    return "\033[".$code."m".$text."\033[0m";
}
function tf_pad(string $text, int $width): string {
    if (function_exists('mb_strimwidth')) {
        $text = mb_strimwidth($text, 0, $width, '…', 'UTF-8');
        $len = mb_strwidth($text, 'UTF-8');
    } else { $glyphs = preg_split('//u', $text, -1, PREG_SPLIT_NO_EMPTY) ?: []; $text = implode('', array_slice($glyphs, 0, $width)); $len = count(array_slice($glyphs, 0, $width)); }
    return $text . str_repeat(' ', max(0, $width - $len));
}
function tf_panel_line(string $text, int $width = 74, string $style = ''): void {
    $line='│ '.tf_pad($text,$width).' │';
    if ($style==='title') $line=tf_ansi($line,'1;36');
    elseif ($style==='section') $line=tf_ansi($line,'1;34');
    elseif ($style==='ok') $line=tf_ansi($line,'32');
    elseif ($style==='warn') $line=tf_ansi($line,'33');
    echo $line.PHP_EOL;
}
function tf_panel_divider(int $width=74): void { echo '├'.str_repeat('─',$width+2).'┤'.PHP_EOL; }
function tf_mem_info(): array {
    $raw=@file('/proc/meminfo',FILE_IGNORE_NEW_LINES|FILE_SKIP_EMPTY_LINES);
    if ($raw===false) return [0,0];
    $info=[];
    foreach($raw as $line) if(preg_match('/^(MemTotal|MemAvailable):\s+(\d+)\s+kB$/',$line,$m)) $info[$m[1]]=(int)$m[2]*1024;
    $total=$info['MemTotal']??0;
    $used=max(0,$total-($info['MemAvailable']??$total));
    return [$used,$total];
}
function tf_bytes(int|float $bytes): string {
    $value=(float)$bytes;
    foreach(['o','Kio','Mio','Gio','Tio'] as $unit){
        if($value<1024 || $unit==='Tio') return ($unit==='o'?sprintf('%.0f',$value):sprintf('%.1f',$value)).' '.$unit;
        $value/=1024;
    }
    return '?';
}
function tf_ips(): array {
    $out=[];
    if(is_executable('/usr/sbin/ip')) $ip='/usr/sbin/ip';
    elseif(is_executable('/usr/bin/ip')) $ip='/usr/bin/ip';
    else $ip=null;
    if ($ip!==null) {
        $proc=proc_open([$ip,'-o','-4','addr','show','scope','global'],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes);
        if(is_resource($proc)){
            fclose($pipes[0]);$result=stream_get_contents($pipes[1]);fclose($pipes[1]);fclose($pipes[2]);
            if(proc_close($proc)===0){
                foreach(explode("\n",(string)$result) as $line){
                    if(preg_match('/^\d+:\s+([^\s]+)\s+inet\s+(\d+\.\d+\.\d+\.\d+\/\d+)/',$line,$m)) $out[]=$m[1].'  '.$m[2];
                }
            }
        }
    }
    return array_slice(array_unique($out),0,3);
}
/** TFMC DEV9.4 — logo contour fin, tableau de bord sans cadres. Les opérations CLI restent inchangées. */
function tf_logo_lines(): array {
    return [
        '╭─────╮ ╭─────╮  ╭────╮ ╷    ╭╮ ╭─────╮ ╭─────╮ ╭─────╮ ╷        ╭───╮  ╷     ╷',
        '╰──┬──╯ ╰──┬──╯ ╭╯    ╰ │   ╭╯  │       ╰──┬──╯ │       │       ╭╯   ╰╮ │     │',
        '   │       │    │       │  ╭╯   │          │    │       │       │     │ │     │',
        '   │       │    │       ├──╯    ├────╮     │    ├────╮  │       │     │ │  ╷  │',
        '   │       │    │       │  ╰╮   │          │    │       │       │     │ │ ╭┴╮ │',
        '   │    ╭──┴──╮ ╰╮    ╭ │   ╰╮  │          │    │       │       ╰╮   ╭╯ ╰╮│ │╭╯',
        '   ╵    ╰─────╯  ╰────╯ ╵    ╰╯ ╰─────╯    ╵    ╵       ╰─────╯  ╰───╯   ╰╯ ╰╯',
    ];
}
function tf_section(string $label): void {
    echo PHP_EOL, tf_ansi($label, '1;34'), PHP_EOL;
    echo tf_ansi(str_repeat('─', 48), '2'), PHP_EOL;
}
function tf_pair(string $label, string $value, int $labelWidth = 19): string {
    return '  ' . tf_pad($label, $labelWidth) . $value;
}
function tf_dashboard(string $root): void {
    if (stream_isatty(STDOUT) && getenv('TERM') !== 'dumb' && getenv('NO_COLOR') === false) echo "\033[2J\033[H";
    echo PHP_EOL;
    foreach (tf_logo_lines() as $line) echo tf_ansi($line, '1;36'), PHP_EOL;
    echo tf_ansi('  TICKETFLOW MANAGEMENT CONSOLE', '1'), PHP_EOL;
    echo tf_ansi('  Administration locale  /  DEV10', '2'), PHP_EOL;

    $version = is_file($root.'/VERSION') ? trim((string)file_get_contents($root.'/VERSION')) : 'inconnue';
    [$mUsed, $mTotal] = tf_mem_info();
    $memory = $mTotal > 0 ? tf_bytes($mUsed).' / '.tf_bytes($mTotal).'  ('.round(100*$mUsed/$mTotal).' %)' : 'indisponible';
    $dt = @disk_total_space('/'); $df = @disk_free_space('/');
    $disk = ($dt !== false && $df !== false && $dt > 0)
        ? tf_bytes($dt-$df).' / '.tf_bytes($dt).'  ('.round(100*($dt-$df)/$dt).' %)' : 'indisponible';

    $infra=tf_infra($root);
    tf_section('SYSTÈME');
    echo tf_pair('Hôte', gethostname() ?: 'inconnu'), PHP_EOL;
    echo tf_pair('Système', $infra['os']), PHP_EOL;
    echo tf_pair('Version', 'TicketFlow v'.$version), PHP_EOL;
    echo tf_pair('Déploiement', $infra['deployment']), PHP_EOL;
    echo tf_pair('Mémoire RAM', $memory), PHP_EOL;
    echo tf_pair('Stockage', $disk), PHP_EOL;
    $ips = tf_ips();
    if (!$ips) echo tf_pair('IPv4', 'non détectée'), PHP_EOL;
    else foreach ($ips as $i => $ip) echo tf_pair($i === 0 ? 'IPv4' : '', $ip), PHP_EOL;

    tf_section('APPLICATION');
    echo tf_pair('Serveur web', $infra['web_label']), PHP_EOL;
    echo tf_pair('PHP', PHP_VERSION), PHP_EOL;
    try {
        if (!is_file($root.'/config/config.php')) throw new RuntimeException('Configuration manquante');
        $pdo = tf_db($root);
        $users = (int)$pdo->query('SELECT COUNT(*) FROM users')->fetchColumn();
        $tickets = (int)$pdo->query('SELECT COUNT(*) FROM tickets')->fetchColumn();
        $maintenance = tf_setting($pdo, 'maintenance_mode_enabled', '0') === '1' ? 'Activée' : 'Inactive';
        echo tf_pair($infra['db_label'], tf_ansi('Connectée', '32')), PHP_EOL;
        echo tf_pair('Utilisateurs', (string)$users), PHP_EOL;
        echo tf_pair('Tickets', (string)$tickets), PHP_EOL;
        echo tf_pair('Maintenance', $maintenance === 'Inactive' ? tf_ansi($maintenance,'32') : tf_ansi($maintenance,'33')), PHP_EOL;
    } catch (Throwable $e) {
        echo tf_pair($infra['db_label'], tf_ansi('Indisponible', '33')), PHP_EOL;
        echo tf_pair('Diagnostic', 'Utilisez l’option 2 pour identifier le problème.'), PHP_EOL;
    }

    tf_section('ADMINISTRATION');
    $entries = [
        [1,'Informations système',2,'Diagnostics'],
        [3,'Utilisateurs',4,'Sessions (gestion)'],
        [5,'Maintenance',6,'Configuration'],
        [7,'Audit de sécurité',8,'Terminal administrateur'],
        [9,'Actualiser',0,'Déconnexion'],
    ];
    foreach ($entries as [$lNo,$lLabel,$rNo,$rLabel]) {
        $left = sprintf('  %d) %s', $lNo, $lLabel);
        $right = sprintf('%d) %s', $rNo, $rLabel);
        echo tf_pad($left, 34).$right.PHP_EOL;
    }
    echo '  10) Gestion des mises à jour', PHP_EOL;
    echo PHP_EOL;
}
function tf_shell(): void {
    if(!stream_isatty(STDIN)) tf_abort('Terminal interactif requis pour le shell.');
    tf_out('Terminal administrateur TicketFlow — tapez exit pour revenir à TFMC.');
    $shell=is_executable('/bin/bash')?'/bin/bash':'/bin/sh';
    $command=$shell==='/bin/bash'?['/bin/bash','--noprofile','--norc','-i']:['/bin/sh','-i'];
    $env=[];
    foreach(['PATH','HOME','TERM','LANG','LC_ALL','USER','LOGNAME','SHELL','NO_COLOR'] as $key){
        $v=getenv($key);if($v!==false)$env[$key]=$v;
    }
    $env['TFMC_ACTIVE']='1';
    $env['TFMC_BYPASS']='1';
    $env['PS1']='root@ticketflow:\\w# ';
    $proc=proc_open($command,[0=>STDIN,1=>STDOUT,2=>STDERR],$pipes,null,$env);
    if(!is_resource($proc))tf_abort('Impossible d’ouvrir le terminal.');
    proc_close($proc);
}
try {
    if($cmd==='menu'){
        if(!stream_isatty(STDIN))tf_abort('Menu interactif : terminal requis. Utilisez sudo tfmc help.');
        while(true){
            tf_dashboard($root);
            $choice=tf_read('TFMC > Choix [0-10] : ');
            if(feof(STDIN))break;
            if($choice==='0') { tf_out('Déconnexion de TFMC.'); exit(42); }
            if($choice==='9') continue;
            if($choice==='10') { tf_update($root,['status']); tf_out('Pour une sauvegarde native : tfmc update backup ; Docker : sur l’hôte.'); tf_read("\nEntrée pour revenir au menu… " ); continue; }
            if($choice==='8') { tf_shell(); continue; }
            $args=match($choice){
                '1'=>['status','',''],
                '2'=>['doctor','',''],
                '3'=>['users','list',''],
                '4'=>['sessions','list',''],
                '5'=>['maintenance','status',''],
                '6'=>['config','show',''],
                '7'=>['doctor','',''],
                default=>['help','',''],
            };
            echo PHP_EOL;
            if($choice==='7')tf_exec_php('security_audit.php',$root);
            else tf_run(...[...$args,$root]);
            tf_read("\nEntrée pour revenir au menu… ");
        }
        tf_out('TFMC fermé.');
    } else tf_run($cmd,$sub,$arg,$root);
} catch(Throwable $e){tf_abort('Opération impossible. Vérifiez le diagnostic local sans partager de secrets.');}
