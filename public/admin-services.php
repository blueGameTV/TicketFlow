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
        $errors[] = 'Formulaire expiré : rechargez la page.';
    } else {
        $idle = filter_var($_POST['session_idle_minutes'] ?? '', FILTER_VALIDATE_INT);
        $days = filter_var($_POST['security_password_max_age_days'] ?? '', FILTER_VALIDATE_INT);
        if (!$engine) $errors[] = 'Le moteur DEV6 des sessions est indisponible.';
        if ($idle === false || $idle < 5 || $idle > 480) $errors[] = 'Inactivité : entre 5 et 480 minutes.';
        if ($days === false || $days < 0 || $days > 365) $errors[] = 'Renouvellement : 0 à 365 jours.';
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
        if (mb_strlen($new['company_support_name']) > 80) $errors[] = 'Nom du service : maximum 80 caractères.';
        if (mb_strlen($new['company_support_notice']) > 300) $errors[] = 'Message d’assistance : maximum 300 caractères.';
        if ($new['company_support_email'] !== '' && (strlen($new['company_support_email']) > 190 || !filter_var($new['company_support_email'], FILTER_VALIDATE_EMAIL))) $errors[] = 'Adresse e-mail d’assistance invalide.';
        if (!$errors) {
            try {
                $appSettingService->setMany($new);
                $auditService->log((int)$user['id'], 'enterprise_services_policy_updated', 'application', null,
                    ['changed_keys' => array_keys($new)]);
                $_SESSION['tf_services_success'] = 'Configuration de l’entreprise enregistrée.';
                header('Location: admin-services.php'); exit;
            } catch (Throwable $e) { $errors[] = 'Enregistrement impossible. Vérifiez la table app_settings et les logs PHP.'; }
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
    <div><span class="tf-enterprise-kicker">Administration de l'organisation</span><h1>Services et politiques</h1><p>Contrôlez les règles d’accès, l’authentification et les préférences appliquées à TicketFlow.</p></div>
    <button class="btn primary tf-enterprise-save" type="submit" form="tf-enterprise-form"><i class="fa-solid fa-floppy-disk"></i> Enregistrer</button>
  </div>
  <?php if (!$engine): ?><div class="alert error">Le moteur d’expiration DEV6 n’est pas opérationnel : l’enregistrement est désactivé.</div><?php endif; ?>
  <?php if ($success): ?><div class="alert success" role="status"><?= $e($success) ?></div><?php endif; ?>
  <?php if ($errors): ?><div class="alert error" role="alert"><ul><?php foreach ($errors as $error): ?><li><?= $e($error) ?></li><?php endforeach; ?></ul></div><?php endif; ?>
  <form method="post" id="tf-enterprise-form">
  <input type="hidden" name="csrf_token" value="<?= $e($csrf->token()) ?>">
  <div class="tf-enterprise-grid">
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-clock"></i></span><div><h2>Sessions et identifiants</h2><p>Durée des connexions et rotation des secrets.</p></div></div>
      <div class="tf-enterprise-field"><label for="tf-idle">Inactivité maximale (minutes)</label><input id="tf-idle" type="number" min="5" max="480" step="1" name="session_idle_minutes" value="<?= $e($settings['session_idle_minutes']) ?>" required><small>5 à 480 minutes — contrôlé par le moteur de session DEV6.</small></div>
      <div class="tf-enterprise-field"><label for="tf-age">Renouvellement du mot de passe (jours)</label><input id="tf-age" type="number" min="0" max="365" step="1" name="security_password_max_age_days" value="<?= $e($settings['security_password_max_age_days']) ?>" required><small>0 = désactivé. Exemple : 90 jours pour une politique interne.</small></div>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-shield-halved"></i></span><div><h2>Authentification multifacteur</h2><p>Obligation TOTP globale ou ciblée par rôle.</p></div></div>
      <label class="tf-enterprise-check"><span><strong>Imposer la MFA à tous les comptes</strong><small>Les utilisateurs non inscrits devront configurer un second facteur.</small></span><input type="checkbox" name="security_mfa_required" value="1" <?= $checked('security_mfa_required') ?>></label>
      <label class="tf-enterprise-check"><span><strong>Imposer la MFA aux Administrateurs</strong><small>Protection renforcée des comptes à privilèges.</small></span><input type="checkbox" name="security_mfa_required_admin" value="1" <?= $checked('security_mfa_required_admin') ?>></label>
      <label class="tf-enterprise-check"><span><strong>Imposer la MFA au Support IT</strong><small>Protection des interventions techniques.</small></span><input type="checkbox" name="security_mfa_required_it" value="1" <?= $checked('security_mfa_required_it') ?>></label>
      <label class="tf-enterprise-check"><span><strong>Imposer la MFA aux Manageurs</strong><small>Protection des validations d’entreprise.</small></span><input type="checkbox" name="security_mfa_required_manager" value="1" <?= $checked('security_mfa_required_manager') ?>></label>
      <label class="tf-enterprise-check"><span><strong>Autoriser la désactivation personnelle du MFA</strong><small>Interdit automatiquement pour les rôles soumis à une obligation MFA.</small></span><input type="checkbox" name="security_mfa_self_disable" value="1" <?= $checked('security_mfa_self_disable') ?>></label>
    </section>
    <section class="tf-enterprise-card tf-fix8-password-policy">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-lock"></i></span><div><h2>Complexité des mots de passe</h2><p>Définissez la robustesse exigée à la création ou au renouvellement des identifiants.</p></div></div>
      <label class="tf-enterprise-check"><span><strong>Exiger un mot de passe complexe</strong><small>Activé par défaut : 12 caractères minimum, majuscule, minuscule, chiffre et symbole. Désactivé : 12 caractères minimum, sans exigences sur les types de caractères.</small></span><input type="checkbox" name="security_password_complexity_required" value="1" <?= $checked('security_password_complexity_required') ?>></label>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-ticket"></i></span><div><h2>Collaboration et confidentialité</h2><p>Fonctionnalités actives sur les tickets.</p></div></div>
      <label class="tf-enterprise-check"><span><strong>Afficher la présence sur les tickets</strong><small>La désactivation arrête l’API de présence et n’expose plus les visiteurs.</small></span><input type="checkbox" name="security_ticket_presence_enabled" value="1" <?= $checked('security_ticket_presence_enabled') ?>></label>
    </section>
    <section class="tf-enterprise-card">
      <div class="tf-enterprise-card-header"><span class="tf-enterprise-icon"><i class="fa-solid fa-headset"></i></span><div><h2>Coordonnées du support</h2><p>Personnalisez les informations d’assistance affichées à la connexion.</p></div></div>
      <div class="tf-enterprise-field"><label for="tf-support-name">Nom du service</label><input id="tf-support-name" type="text" maxlength="80" name="company_support_name" value="<?= $e($settings['company_support_name']) ?>" placeholder="Ex. Centre de services informatiques"></div>
      <div class="tf-enterprise-field"><label for="tf-support-email">E-mail d’assistance</label><input id="tf-support-email" type="email" maxlength="190" name="company_support_email" value="<?= $e($settings['company_support_email']) ?>" placeholder="support@entreprise.fr"></div>
      <div class="tf-enterprise-field"><label for="tf-support-notice">Message aux utilisateurs</label><textarea id="tf-support-notice" name="company_support_notice" rows="3" maxlength="300" placeholder="Ex. Contacter le service IT en cas de difficulté."><?= $e($settings['company_support_notice']) ?></textarea><small>Maximum 300 caractères. Texte affiché sur la page de connexion.</small></div>
    </section>
  </div>
  <div class="tf-enterprise-foot"><button type="submit" class="btn primary" <?= !$engine ? 'disabled' : '' ?>><i class="fa-solid fa-floppy-disk"></i> Enregistrer les paramètres</button></div>
  <p class="tf-enterprise-notice">Les modifications de sécurité sont journalisées et s’appliquent aux requêtes suivantes. Avant d’imposer le MFA, vérifiez l’enrôlement TOTP des administrateurs.</p>
  </form>
</div>
<script>
document.addEventListener('DOMContentLoaded',()=>{
const all=document.querySelector('[name="security_mfa_required"]'),self=document.querySelector('[name="security_mfa_self_disable"]');
if(all && self){ const sync=()=>{if(all.checked){self.checked=false;self.disabled=true;}else{self.disabled=false;}}; all.addEventListener('change',sync);sync(); }
});
</script>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
