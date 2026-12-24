<?php
/** TF_V140_SERVICES_UI_FIX1 — old address redirects to Services, authorization preserved */
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
$auth->requireRole('Administrateur');
header('Location: admin-services.php', true, 302);
exit;
