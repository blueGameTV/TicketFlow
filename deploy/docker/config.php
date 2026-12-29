<?php
declare(strict_types=1);

// Immutable Docker configuration: secrets are files mounted at runtime.
return (static function (): array {
    $env = static function (string $name, string $default = ''): string {
        $v = getenv($name);
        return $v === false ? $default : $v;
    };
    $secret = static function (string $path): string {
        if (!is_file($path) || !is_readable($path)) {
            throw new RuntimeException('Fichier secret Docker absent ou illisible.');
        }
        $value = rtrim((string) file_get_contents($path), "\r\n");
        if ($value === '') throw new RuntimeException('Fichier secret Docker vide.');
        return $value;
    };
    $engine = $env('TF_DB_ENGINE', 'mariadb');
    if (!in_array($engine, ['mariadb', 'postgresql'], true)) throw new RuntimeException('Moteur SQL Docker invalide.');
    $port = filter_var($env('TF_DB_PORT', $engine === 'postgresql' ? '5432' : '3306'), FILTER_VALIDATE_INT, ['options'=>['min_range'=>1,'max_range'=>65535]]);
    if ($port === false) throw new RuntimeException('Port SQL invalide.');
    $base = $env('TF_BASE_URL', 'http://localhost:8080');
    $parts = parse_url($base);
    if (!is_array($parts) || !in_array($parts['scheme'] ?? '', ['http','https'], true) || empty($parts['host']) || isset($parts['user']) || isset($parts['pass']) || isset($parts['query']) || isset($parts['fragment']) || !in_array($parts['path'] ?? '', ['', '/'], true)) {
        throw new RuntimeException('TF_BASE_URL doit être une URL HTTP(S) absolue à la racine.');
    }
    $zone = $env('TF_TIMEZONE', 'Europe/Paris');
    if (!in_array($zone, timezone_identifiers_list(), true)) throw new RuntimeException('Fuseau horaire invalide.');
    $transport = $env('TF_MAIL_TRANSPORT', 'log');
    if (!in_array($transport, ['log','smtp','disabled'], true)) throw new RuntimeException('Transport e-mail invalide.');
    $mailSecret = $env('TF_MAIL_PASSWORD_FILE');
    return [
        'app' => ['name'=>'TicketFlow','base_url'=>rtrim($base,'/'),'environment'=>'production','timezone'=>$zone],
        'mail' => [
            'transport'=>$transport,'host'=>$env('TF_MAIL_HOST','127.0.0.1'),'port'=>(int)$env('TF_MAIL_PORT','1025'),
            'encryption'=>$env('TF_MAIL_ENCRYPTION','none'),'username'=>$env('TF_MAIL_USERNAME'),
            'password'=>$mailSecret === '' ? '' : $secret($mailSecret),
            'from_email'=>$env('TF_MAIL_FROM','ticketflow@example.local'),'from_name'=>'TicketFlow','timeout'=>15,
        ],
        'uploads' => ['max_file_size'=>10*1024*1024,'max_files_per_upload'=>5],
        'database' => [
            'engine'=>$engine,'host'=>$env('TF_DB_HOST','db'),'port'=>$port,'name'=>$env('TF_DB_NAME','ticketflow'),
            'user'=>$env('TF_DB_USER','ticketflow_user'),'password'=>$secret($env('TF_DB_PASSWORD_FILE','/run/secrets/ticketflow_db_password')),
            'charset'=>'utf8mb4',
        ],
    ];
})();
