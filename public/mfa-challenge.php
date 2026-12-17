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
        $error = 'Formulaire expiré.';
    } else {
        try {
            $service = new \App\Security\TotpService($pdo, __DIR__ . '/../config/mfa.key');
            $valid = $service->verify((int) $pending['uid'], trim((string)($_POST['code'] ?? '')));
            if ($valid) {
                $_SESSION['tf_mfa_verified'] = ['uid' => (int)$pending['uid'], 'until' => time() + 30];
                $auth->completePendingMfa();
                header('Location: dashboard.php'); exit;
            }
            $error = 'Code invalide, déjà utilisé ou temporairement bloqué.';
            $auditService->log((int)$pending['uid'], 'mfa_totp_failed', 'user', (int)$pending['uid']);
        } catch (Throwable $e) {
            $error = 'La validation MFA est momentanément indisponible.';
        }
    }
}
header('Cache-Control: no-store');
?>
<!doctype html>
<html lang="fr" data-theme="<?= htmlspecialchars((string)($_COOKIE['ticketflow_theme'] ?? 'light'), ENT_QUOTES, 'UTF-8') ?>">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light dark"><title>Vérification MFA — TicketFlow</title><link rel="stylesheet" href="assets/css/app.css"><link rel="stylesheet" href="assets/css/security-refresh.css"><link rel="stylesheet" href="assets/css/mfa-wave-fix5.css?v=1.4.0-fix5.1">
</head>
<body class="tf-mfa-page" data-theme="<?= htmlspecialchars((string)($_COOKIE['ticketflow_theme'] ?? 'light'), ENT_QUOTES, 'UTF-8') ?>">
<main class="tf-mfa-layout tf-mfa-stage">
<section class="tf-mfa-form-side tf-mfa-card">
<nav class="tf-mfa-topbar" aria-label="Navigation MFA"><a href="login.php">← Retour à la connexion</a></nav><div class="tf-mfa-content tf-mfa-auth-content">
<div class="tf-mfa-mark"><span class="tf-mfa-mark-icon" aria-hidden="true">T</span> TicketFlow</div>
<span class="tf-mfa-kicker">Vérification d'identité</span><h1>Sécurisez votre connexion.</h1>
<p>Entrez le code à six chiffres de votre application d’authentification, ou un code de récupération disponible.</p>
<?php if ($error): ?><div class="tf-mfa-error" role="alert"><?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?></div><?php endif; ?>
<form method="post" autocomplete="off"><input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token(), ENT_QUOTES, 'UTF-8') ?>">
<div class="tf-mfa-input"><label for="code">Code d'authentification</label><input id="code" name="code" type="text" autofocus required autocomplete="one-time-code" maxlength="19" inputmode="text" placeholder="000 000" aria-describedby="mfa-help"></div>
<p id="mfa-help">Ce code change régulièrement. Ne le communiquez à personne.</p><button class="tf-mfa-submit" type="submit">Vérifier et continuer</button></form>
<a class="tf-mfa-return" href="login.php">← Retour à la connexion</a>
</div></section>
<aside class="tf-mfa-right"><div class="tf-mfa-illustration" aria-hidden="true">✦</div><h2>Une étape supplémentaire pour protéger vos données.</h2><p>TicketFlow protège les informations de votre organisation avec un contrôle d'accès renforcé.</p><ul><li>Validation par application TOTP</li><li>Codes de récupération individuels</li><li>Session sécurisée après vérification</li></ul></aside>
</main></body></html>
