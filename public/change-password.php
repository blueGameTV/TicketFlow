<?php

declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
require_once __DIR__ . '/../src/Security/PasswordPolicy.php';
$auth->requireLogin();
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = t('password.title');
$errors = [];
$success = null;
if (!empty($user['must_change_password'])) {
    header('Location: dashboard.php?password_required=1');
    exit;
}
$required = false;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $errors[] = t('password.error_expired');
    } else {
        $current = (string)($_POST['current_password'] ?? '');
        $new = (string)($_POST['new_password'] ?? '');
        $confirm = (string)($_POST['confirm_password'] ?? '');
        $stmt = $pdo->prepare('SELECT password_hash FROM users WHERE id=:id');
        $stmt->execute(['id'=>$user['id']]);
        $hash = (string)$stmt->fetchColumn();
        if (!password_verify($current, $hash)) $errors[]=t('password.error_current');
        if (!\App\Security\PasswordPolicy::valid($new)) $errors[] = \App\Security\PasswordPolicy::error();
        if ($new !== $confirm) $errors[]=t('password.error_match');
        if ($current !== '' && hash_equals($current, $new)) $errors[]=t('password.error_same');
        if (!$errors) {
            $pdo->prepare('UPDATE users SET password_hash=:hash,must_change_password=0,password_changed_at=NOW() WHERE id=:id')->execute(['hash'=>password_hash($new,PASSWORD_DEFAULT),'id'=>$user['id']]);
            $auditService->log((int)$user['id'],'password_changed','user',(int)$user['id']);
            $auth->refreshUser();
            $success=t('password.success');
            $required=false;
        }
    }
}
require __DIR__ . '/../templates/shared/header.php';
?>
<section class="page-heading page-heading-enhanced password-heading-v1206">
    <div><span class="badge"><i class="fa-solid fa-shield-halved"></i> <?= htmlspecialchars(t('password.badge')) ?></span><h1><?= htmlspecialchars(t('password.title')) ?></h1><p><?= htmlspecialchars(t('password.subtitle')) ?></p></div>
    <div class="password-heading-security-v1206"><i class="fa-solid fa-lock"></i><span><?= htmlspecialchars(t('password.minimum')) ?></span></div>
</section>
<?php if ($required): ?><div class="alert warning"><?= htmlspecialchars(t('password.required')) ?></div><?php endif; ?>
<?php if ($success): ?><div class="alert success"><i class="fa-solid fa-circle-check"></i> <?= htmlspecialchars($success) ?></div><?php endif; ?>
<?php if ($errors): ?><div class="alert error"><ul><?php foreach($errors as $e): ?><li><?= htmlspecialchars($e) ?></li><?php endforeach; ?></ul></div><?php endif; ?>
<section class="panel password-card-v1206">
    <div class="password-card-intro-v1206"><span class="panel-icon"><i class="fa-solid fa-key"></i></span><div><h2><?= htmlspecialchars(t('password.new')) ?></h2><p><?= htmlspecialchars(t('password.new_help')) ?></p></div></div>
    <form method="post" class="form-grid password-form-v1206" autocomplete="off">
        <input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token()) ?>">
        <div class="field span-2"><label for="current_password"><i class="fa-solid fa-lock-open"></i> <?= htmlspecialchars(t('password.current')) ?></label><input id="current_password" type="password" name="current_password" required autocomplete="current-password" placeholder="••••••••••••"></div>
        <div class="field"><label for="new_password"><i class="fa-solid fa-key"></i> <?= htmlspecialchars(t('password.new')) ?></label><input id="new_password" type="password" name="new_password" minlength="12" required autocomplete="new-password" placeholder="<?= htmlspecialchars(t('password.minimum')) ?>"></div>
        <div class="field"><label for="confirm_password"><i class="fa-solid fa-check-double"></i> <?= htmlspecialchars(t('password.confirm')) ?></label><input id="confirm_password" type="password" name="confirm_password" minlength="12" required autocomplete="new-password" placeholder="<?= htmlspecialchars(t('password.confirm')) ?>"></div>
        <div class="password-strength-v12061 span-2" data-password-strength>
            <div class="password-strength-head-v12061"><div><strong><?= htmlspecialchars(t('password.strength')) ?></strong><small><?= htmlspecialchars(t('password.strength_help')) ?></small></div><span class="password-strength-label-v12061" data-strength-label><?= htmlspecialchars(t('password.not_evaluated')) ?></span></div>
            <div class="password-strength-track-v12061" aria-hidden="true"><span></span><span></span><span></span><span></span></div>
        </div>
        <div class="password-rules-v1206 span-2" data-password-rules>
            <span data-rule="length"><i class="fa-regular fa-circle"></i> <?= htmlspecialchars(t('password.rule_length')) ?></span>
            <span data-rule="upper"><i class="fa-regular fa-circle"></i> <?= htmlspecialchars(t('password.rule_upper')) ?></span>
            <span data-rule="lower"><i class="fa-regular fa-circle"></i> <?= htmlspecialchars(t('password.rule_lower')) ?></span>
            <span data-rule="digit"><i class="fa-regular fa-circle"></i> <?= htmlspecialchars(t('password.rule_digit')) ?></span>
            <span data-rule="symbol"><i class="fa-regular fa-circle"></i> Symbole</span>
            <span data-rule="match"><i class="fa-regular fa-circle"></i> <?= htmlspecialchars(t('password.rule_match')) ?></span>
        </div>
        <div class="form-actions span-2"><button class="btn primary" type="submit"><i class="fa-solid fa-floppy-disk"></i> <?= htmlspecialchars(t('password.save')) ?></button><?php if(!$required): ?><a class="btn ghost" href="dashboard.php"><i class="fa-solid fa-arrow-left"></i> <?= htmlspecialchars(t('password.back')) ?></a><?php endif; ?></div>
    </form>
</section>
<script src="assets/js/password-strength.js?v=1.2.0" defer></script>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
