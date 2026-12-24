<?php
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
require_once __DIR__ . '/../src/Security/TotpService.php';

if ($auth->check()) { header('Location: dashboard.php'); exit; }
$pending = $_SESSION['tf_mfa_pending'] ?? null;
if (!is_array($pending) || ($pending['until'] ?? 0) < time() || ($pending['uid'] ?? 0) < 1 ||
    !hash_equals((string)($pending['ua'] ?? ''), hash('sha256', (string)($_SERVER['HTTP_USER_AGENT'] ?? '')))) {
    unset($_SESSION['tf_mfa_pending']);
    header('Location: login.php'); exit;
}
$error = '';
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $error = t('mfa_challenge.form_expired');
    } else {
        try {
            $service = new \App\Security\TotpService($pdo, __DIR__ . '/../config/mfa.key');
            $valid = $service->verify((int) $pending['uid'], trim((string)($_POST['code'] ?? '')));
            if ($valid) {
                $_SESSION['tf_mfa_verified'] = ['uid' => (int)$pending['uid'], 'until' => time() + 30];
                $auth->completePendingMfa();
                header('Location: dashboard.php'); exit;
            }
            $error = t('mfa_challenge.code_invalid');
            $auditService->log((int)$pending['uid'], 'mfa_totp_failed', 'user', (int)$pending['uid']);
        } catch (Throwable $e) {
            $error = t('mfa_challenge.unavailable');
        }
    }
}
header('Cache-Control: no-store');
?>
<!doctype html>
<html lang="<?= htmlspecialchars($translator->locale(), ENT_QUOTES, 'UTF-8') ?>" data-theme="<?= htmlspecialchars((string)($_COOKIE['ticketflow_theme'] ?? 'light'), ENT_QUOTES, 'UTF-8') ?>">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light dark"><title><?= htmlspecialchars(t('mfa_challenge.title')) ?> — TicketFlow</title><link rel="stylesheet" href="assets/css/app.css?v=1.4.0-fix10"></head>
<body class="tf-mfa-page" data-theme="<?= htmlspecialchars((string)($_COOKIE['ticketflow_theme'] ?? 'light'), ENT_QUOTES, 'UTF-8') ?>">
<main class="tf-mfa-layout tf-mfa-stage">
<section class="tf-mfa-form-side tf-mfa-card">
<nav class="tf-mfa-topbar" aria-label="<?= htmlspecialchars(t('mfa_challenge.title')) ?>"><a href="login.php">← <?= htmlspecialchars(t('mfa_challenge.back')) ?></a></nav><div class="tf-mfa-content tf-mfa-auth-content">
<div class="tf-mfa-mark"><span class="tf-mfa-mark-icon" aria-hidden="true">T</span> TicketFlow</div>
<span class="tf-mfa-kicker"><?= htmlspecialchars(t('mfa_challenge.kicker')) ?></span><h1><?= htmlspecialchars(t('mfa_challenge.heading')) ?></h1>
<p><?= htmlspecialchars(t('mfa_challenge.subtitle')) ?></p>
<?php if ($error): ?><div class="tf-mfa-error" role="alert"><?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?></div><?php endif; ?>
<form method="post" autocomplete="off"><input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token(), ENT_QUOTES, 'UTF-8') ?>">
<div class="tf-mfa-input"><label for="code"><?= htmlspecialchars(t('mfa_challenge.code_label')) ?></label><input id="code" name="code" type="text" autofocus required autocomplete="one-time-code" maxlength="19" inputmode="text" placeholder="000 000" aria-describedby="mfa-help"></div>
<p id="mfa-help"><?= htmlspecialchars(t('mfa_challenge.help')) ?></p><button class="tf-mfa-submit" type="submit"><?= htmlspecialchars(t('mfa_challenge.verify')) ?></button></form>
<a class="tf-mfa-return" href="login.php">← <?= htmlspecialchars(t('mfa_challenge.back')) ?></a>
</div></section>
<aside class="tf-mfa-right"><div class="tf-mfa-illustration" aria-hidden="true">✦</div><h2><?= htmlspecialchars(t('mfa_challenge.aside_heading')) ?></h2><p><?= htmlspecialchars(t('mfa_challenge.aside_text')) ?></p><ul><li><?= htmlspecialchars(t('mfa_challenge.feature_totp')) ?></li><li><?= htmlspecialchars(t('mfa_challenge.feature_recovery')) ?></li><li><?= htmlspecialchars(t('mfa_challenge.feature_session')) ?></li></ul></aside>
</main></body></html>
