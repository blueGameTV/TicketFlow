<?php
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
require_once __DIR__ . '/../src/Security/TotpService.php';
require_once __DIR__ . '/../src/Security/ServiceSecurityPolicy.php'; // TF_V140_SERVICES_UI_FIX1
header('Cache-Control: no-store');
header('Pragma: no-cache');

$auth->requireLogin();
$user = $auth->user();
$uid = (int) $user['id'];
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = 'Double authentification';
$service = new \App\Security\TotpService($pdo, __DIR__ . '/../config/mfa.key');
$enabled = \App\Security\TotpService::isEnabled($pdo, $uid);
$error = '';
$success = '';
$recoveryCodes = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $error = 'Formulaire expiré : rechargez la page.';
    } else {
        $action = (string) ($_POST['action'] ?? '');
        if ($action === 'start' && !$enabled) {
            $pw = (string) ($_POST['password'] ?? '');
            $s = $pdo->prepare('SELECT password_hash FROM users WHERE id=:uid AND active=1');
            $s->execute(['uid' => $uid]);
            if (!password_verify($pw, (string) $s->fetchColumn())) {
                $error = 'Mot de passe incorrect.';
            } else {
                $_SESSION['tf_mfa_setup'] = [
                    'secret' => \App\Security\TotpService::newSecret(),
                    'until' => time() + 600,
                    'uid' => $uid,
                ];
                $success = 'Scannez le QR Code, puis confirmez avec un code à 6 chiffres.';
            }
        } elseif ($action === 'confirm' && !$enabled) {
            $draft = $_SESSION['tf_mfa_setup'] ?? null;
            if (!is_array($draft) || ($draft['uid'] ?? 0) !== $uid || ($draft['until'] ?? 0) < time()) {
                $error = 'Configuration expirée, recommencez.';
            } else {
                try {
                    $recoveryCodes = $service->enable($uid, $draft['secret'], trim((string) ($_POST['code'] ?? '')));
                    unset($_SESSION['tf_mfa_setup']);
                    $enabled = true;
                    $auditService->log($uid, 'mfa_totp_enabled', 'user', $uid);
                    $success = 'MFA activée. Conservez ces codes de récupération dans un endroit sûr : ils ne seront plus affichés.';
                } catch (Throwable $e) {
                    $error = 'Code incorrect ou activation impossible.';
                }
            }
        } elseif ($action === 'disable' && $enabled && \App\Security\ServiceSecurityPolicy::canDisableMfa($pdo)) {
            $pw = (string) ($_POST['password'] ?? '');
            $code = (string) ($_POST['code'] ?? '');
            $s = $pdo->prepare('SELECT password_hash FROM users WHERE id=:uid AND active=1');
            $s->execute(['uid' => $uid]);
            if (!password_verify($pw, (string) $s->fetchColumn()) || !$service->verify($uid, $code)) {
                $error = 'Mot de passe ou code MFA incorrect.';
            } else {
                $service->disable($uid);
                $pdo->prepare('UPDATE user_sessions SET revoked_at=NOW() WHERE user_id=:uid AND revoked_at IS NULL AND session_id<>:sid')
                    ->execute(['uid' => $uid, 'sid' => session_id()]);
                $auditService->log($uid, 'mfa_totp_disabled', 'user', $uid);
                $enabled = false;
                $success = 'MFA désactivée. Les autres sessions ont été révoquées.';
            }
        }
    }
}

$setup = !$enabled ? ($_SESSION['tf_mfa_setup'] ?? null) : null;
if (!is_array($setup) || ($setup['uid'] ?? 0) !== $uid || ($setup['until'] ?? 0) < time()) $setup = null;
$qrSvg = '';
if ($setup) {
    $uri = \App\Security\TotpService::uri($setup['secret'], (string) $user['username']);
    if (function_exists('proc_open')) {
        $proc = @proc_open(['python3', __DIR__ . '/../scripts/mfa-qr.py', $uri], [1 => ['pipe','w'], 2 => ['pipe','w']], $pipes);
        if (is_resource($proc)) {
            $qrSvg = (string) stream_get_contents($pipes[1]);
            fclose($pipes[1]);
            fclose($pipes[2]);
            if (proc_close($proc) !== 0 || !str_contains($qrSvg, '<svg')) $qrSvg = '';
        }
    }
}
require __DIR__ . '/../templates/shared/header.php';
?>
<section class="page-heading page-heading-enhanced"><div><span class="badge"><i class="fa-solid fa-shield-halved"></i> Sécurité</span><h1>Double authentification (TOTP)</h1><p>Protégez votre compte avec une application d'authentification.</p></div></section>
<?php if ($error): ?><div class="alert error"><?= htmlspecialchars($error) ?></div><?php endif; ?>
<?php if ($success): ?><div class="alert success"><?= htmlspecialchars($success) ?></div><?php endif; ?>
<section class="panel" style="max-width:760px;padding:24px">
<?php if ($recoveryCodes): ?>
<h2>Codes de récupération (affichés une seule fois)</h2>
<p>Chaque code est à usage unique. Enregistrez-les avant de quitter cette page.</p>
<pre style="white-space:pre-wrap;word-break:break-all"><?= htmlspecialchars(implode("\n", $recoveryCodes)) ?></pre>
<?php elseif ($enabled): ?>
<h2>Protection activée</h2><p>Votre connexion exige un code TOTP ou un code de récupération.</p>
<?php if (\App\Security\ServiceSecurityPolicy::canDisableMfa($pdo)): ?><h3>Désactiver la MFA</h3>
<form method="post" class="settings-form" autocomplete="off">
<input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token()) ?>"><input type="hidden" name="action" value="disable">
<div class="field"><label>Mot de passe actuel</label><input type="password" name="password" autocomplete="current-password" required></div>
<div class="field"><label>Code TOTP ou de récupération</label><input name="code" autocomplete="one-time-code" required></div>
<button class="btn secondary" type="submit">Désactiver la double authentification</button>
</form>
<?php endif; ?>
<?php elseif ($setup): ?>
<h2>1. Associer l'application</h2><p>Scannez le QR Code dans votre application (Aegis, 2FAS, Microsoft Authenticator, etc.).</p>
<?php if ($qrSvg): ?><div style="background:white;padding:18px;display:inline-block;max-width:320px"><?= $qrSvg ?></div><?php else: ?><p>QR Code indisponible : saisissez manuellement la clé ci-dessous.</p><?php endif; ?>
<p><strong>Clé de configuration :</strong> <code><?= htmlspecialchars($setup['secret']) ?></code></p>
<h2>2. Confirmer l'activation</h2>
<form method="post" class="settings-form" autocomplete="off">
<input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token()) ?>"><input type="hidden" name="action" value="confirm">
<div class="field"><label>Code à 6 chiffres</label><input type="text" name="code" inputmode="numeric" pattern="[0-9]{6}" maxlength="6" autocomplete="one-time-code" required></div>
<button class="btn primary" type="submit">Activer la MFA</button></form>
<?php else: ?>
<h2>Activer la double authentification</h2>
<p>Vous devrez fournir votre mot de passe avant de générer un secret. Aucune activation ne sera effective tant que le premier code n'aura pas été vérifié.</p>
<form method="post" class="settings-form" autocomplete="off">
<input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token()) ?>"><input type="hidden" name="action" value="start">
<div class="field"><label>Mot de passe actuel</label><input type="password" name="password" autocomplete="current-password" required></div>
<button class="btn primary" type="submit">Configurer mon application</button></form>
<?php endif; ?>
</section>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
