<?php

declare(strict_types=1);

require_once __DIR__ . '/../src/bootstrap.php';

$auth->requireLogin();
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = t('nav.dashboard');

if (!in_array($user['role'], ['Administrateur','IT','Manager','Collaborateur'], true)) {
    http_response_code(403);
    exit(htmlspecialchars(t('dashboard.access_denied'), ENT_QUOTES, 'UTF-8'));
}

require __DIR__ . '/../templates/shared/header.php';
require __DIR__ . '/../templates/dashboard.php';
require __DIR__ . '/../templates/shared/footer.php';
