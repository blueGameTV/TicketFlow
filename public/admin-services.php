<?php
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
require_once __DIR__ . '/../src/Security/ServiceSecurityPolicy.php';
$auth->requireRole('Administrateur');
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = 'Services';
$errors = [];
$success = $_SESSION['tf_services_success'] ?? null;
if ($success === 'admin_services.saved') $success = t('admin_services.saved');
unset($_SESSION['tf_services_success']);
$policy = \App\Security\ServiceSecurityPolicy::class;
$engine = is_file(__DIR__.'/../src/Security/SessionTimeout.php') && str_contains((string)@file_get_contents(__DIR__.'/../src/Security/Auth.php'), 'SessionTimeout::seconds(');
$settings = [
    'session_idle_minutes' => '30',
    'security_mfa_required' => '0',
    'security_mfa_self_disable' => '1',
    'security_password_max_age_days' => '0',
    'security_mfa_required_admin' => '0',
    'security_mfa_required_it' => '0',
    'security_mfa_required_manager' => '0',
    'security_ticket_presence_enabled' => '1',
    'security_password_complexity_required' => '1',
    'company_support_name' => '',
    'company_support_email' => '',
    'company_support_notice' => '',
];
foreach ($settings as $key => $default) {
    $settings[$key] = $policy::get($pdo, $key, $default);
}
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $errors[] = t('admin_services.error_csrf');
    } else {
        $idle = filter_var($_POST['session_idle_minutes'] ?? '', FILTER_VALIDATE_INT);
        $days = filter_var($_POST['security_password_max_age_days'] ?? '', FILTER_VALIDATE_INT);
        if (!$engine) $errors[] = t('admin_services.error_engine');
        if ($idle === false || $idle < 5 || $idle > 480) $errors[] = t('admin_services.error_idle');
        if ($days === false || $days < 0 || $days > 365) $errors[] = t('admin_services.error_days');
        $new = [
            'session_idle_minutes' => (string)($idle === false ? 30 : $idle),
            'security_password_max_age_days' => (string)($days === false ? 0 : $days),
        ];
        foreach (['security_mfa_required', 'security_mfa_self_disable', 'security_mfa_required_admin',
            'security_mfa_required_it', 'security_mfa_required_manager', 'security_ticket_presence_enabled',
            'security_password_complexity_required'] as $key) {
            $new[$key] = isset($_POST[$key]) ? '1' : '0';
        }
        if ($new['security_mfa_required'] === '1') $new['security_mfa_self_disable'] = '0';
        $new['company_support_name'] = trim((string)($_POST['company_support_name'] ?? ''));
        $new['company_support_email'] = trim((string)($_POST['company_support_email'] ?? ''));
        $new['company_support_notice'] = trim((string)($_POST['company_support_notice'] ?? ''));
        if (mb_strlen($new['company_support_name']) > 80) $errors[] = t('admin_services.error_name');
        if (mb_strlen($new['company_support_notice']) > 300) $errors[] = t('admin_services.error_notice');
        if ($new['company_support_email'] !== '' && (strlen($new['company_support_email']) > 190 || !filter_var($new['company_support_email'], FILTER_VALIDATE_EMAIL))) $errors[] = t('admin_services.error_email');
        if (!$errors) {
            try {
                $appSettingService->setMany($new);
                $auditService->log((int)$user['id'], 'enterprise_services_policy_updated', 'application', null,
                    ['changed_keys' => array_keys($new)]);
                $_SESSION['tf_services_success'] = 'admin_services.saved';
                header('Location: admin-services.php'); exit;
            } catch (Throwable $e) { $errors[] = t('admin_services.error_save'); }
        }
        $settings = $new;
    }
}
$checked = static fn(string $key): string => $settings[$key] === '1' ? 'checked' : '';
$e = static fn(string $value): string => htmlspecialchars($value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
require __DIR__ . '/../templates/shared/header.php';
?>
<div class="tf-enterprise-page">
  <div class="tf-enterprise-heading">
    <div><span class="tf-enterprise-kicker"><?= $e(t('admin_services.kicker')) ?></span><h1><?= $e(t('admin_services.title')) ?></h1><p><?= $e(t('admin_services.subtitle')) ?></p></div>
    <button class="btn primary tf-enterprise-save" type="submit" form="tf-enterprise-form"><i class="fa-solid fa-floppy-disk"></i> <?= $e(t('admin_services.save')) ?></button>
  </div>
  <?php if (!$engine): ?><div class="alert error"><?= $e(t('admin_services.engine_unavailable')) ?></div><?php endif; ?>
  <?php if ($success): ?><div class="alert success" role="status"><?= $e($success) ?></div><?php endif; ?>
  <?php if ($errors): ?><div class="alert error" role="alert"><ul><?php foreach ($errors as $error): ?><li><?= $e($error) ?></li><?php endforeach; ?></ul></div><?php endif; ?>
  <form method="post" id="tf-enterprise-form">
  <input type="hidden" name="csrf_token" value="<?= $e($csrf->token()) ?>">
  <div class="tf-enterprise-grid">
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-clock"></i></span><div><h2><?= $e(t('admin_services.sessions')) ?></h2><p><?= $e(t('admin_services.sessions_help')) ?></p></div></div>
      <div class="tf-enterprise-field"><label for="tf-idle"><?= $e(t('admin_services.idle')) ?></label><input id="tf-idle" type="number" min="5" max="480" step="1" name="session_idle_minutes" value="<?= $e($settings['session_idle_minutes']) ?>" required><small><?= $e(t('admin_services.idle_help')) ?></small></div>
      <div class="tf-enterprise-field"><label for="tf-age"><?= $e(t('admin_services.password_days')) ?></label><input id="tf-age" type="number" min="0" max="365" step="1" name="security_password_max_age_days" value="<?= $e($settings['security_password_max_age_days']) ?>" required><small><?= $e(t('admin_services.password_days_help')) ?></small></div>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-shield-halved"></i></span><div><h2><?= $e(t('admin_services.mfa')) ?></h2><p><?= $e(t('admin_services.mfa_help')) ?></p></div></div>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.mfa_all')) ?></strong><small><?= $e(t('admin_services.mfa_all_help')) ?></small></span><input type="checkbox" name="security_mfa_required" value="1" <?= $checked('security_mfa_required') ?>></label>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.mfa_admin')) ?></strong><small><?= $e(t('admin_services.mfa_admin_help')) ?></small></span><input type="checkbox" name="security_mfa_required_admin" value="1" <?= $checked('security_mfa_required_admin') ?>></label>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.mfa_it')) ?></strong><small><?= $e(t('admin_services.mfa_it_help')) ?></small></span><input type="checkbox" name="security_mfa_required_it" value="1" <?= $checked('security_mfa_required_it') ?>></label>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.mfa_manager')) ?></strong><small><?= $e(t('admin_services.mfa_manager_help')) ?></small></span><input type="checkbox" name="security_mfa_required_manager" value="1" <?= $checked('security_mfa_required_manager') ?>></label>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.mfa_self_disable')) ?></strong><small><?= $e(t('admin_services.mfa_self_disable_help')) ?></small></span><input type="checkbox" name="security_mfa_self_disable" value="1" <?= $checked('security_mfa_self_disable') ?>></label>
    </section>
    <section class="tf-enterprise-card tf-fix8-password-policy">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-lock"></i></span><div><h2><?= $e(t('admin_services.complexity')) ?></h2><p><?= $e(t('admin_services.complexity_help')) ?></p></div></div>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.complexity_toggle')) ?></strong><small><?= $e(t('admin_services.complexity_toggle_help')) ?></small></span><input type="checkbox" name="security_password_complexity_required" value="1" <?= $checked('security_password_complexity_required') ?>></label>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-ticket"></i></span><div><h2><?= $e(t('admin_services.collaboration')) ?></h2><p><?= $e(t('admin_services.collaboration_help')) ?></p></div></div>
      <label class="tf-enterprise-check"><span><strong><?= $e(t('admin_services.presence')) ?></strong><small><?= $e(t('admin_services.presence_help')) ?></small></span><input type="checkbox" name="security_ticket_presence_enabled" value="1" <?= $checked('security_ticket_presence_enabled') ?>></label>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-headset"></i></span><div><h2><?= $e(t('admin_services.support')) ?></h2><p><?= $e(t('admin_services.support_help')) ?></p></div></div>
      <div class="tf-enterprise-field"><label for="tf-support-name"><?= $e(t('admin_services.support_name')) ?></label><input id="tf-support-name" type="text" maxlength="80" name="company_support_name" value="<?= $e($settings['company_support_name']) ?>" placeholder="<?= $e(t('admin_services.placeholder_name')) ?>"></div>
      <div class="tf-enterprise-field"><label for="tf-support-email"><?= $e(t('admin_services.support_email')) ?></label><input id="tf-support-email" type="email" maxlength="190" name="company_support_email" value="<?= $e($settings['company_support_email']) ?>" placeholder="support@entreprise.fr"></div>
      <div class="tf-enterprise-field"><label for="tf-support-notice"><?= $e(t('admin_services.support_notice')) ?></label><textarea id="tf-support-notice" name="company_support_notice" rows="3" maxlength="300" placeholder="<?= $e(t('admin_services.placeholder_notice')) ?>"><?= $e($settings['company_support_notice']) ?></textarea><small><?= $e(t('admin_services.support_notice_help')) ?></small></div>
    </section>
  </div>
  <div class="tf-enterprise-foot"><button type="submit" class="btn primary" <?= !$engine ? 'disabled' : '' ?>><i class="fa-solid fa-floppy-disk"></i> <?= $e(t('admin_services.save_settings')) ?></button></div>
  <p class="tf-enterprise-notice"><?= $e(t('admin_services.footer_help')) ?></p>
  </form>
</div>
<script>
document.addEventListener('DOMContentLoaded',()=>{
const all=document.querySelector('[name="security_mfa_required"]'),self=document.querySelector('[name="security_mfa_self_disable"]');
if(all && self){ const sync=()=>{if(all.checked){self.checked=false;self.disabled=true;}else{self.disabled=false;}}; all.addEventListener('change',sync);sync(); }
});
</script>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
