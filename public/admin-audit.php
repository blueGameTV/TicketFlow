<?php

declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';

$auth->requireRole('Administrateur');
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = t('audit.title');

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $_SESSION['flash_error'] = 'La session du formulaire a expiré.';
    } elseif (($_POST['action'] ?? '') === 'clear_audit') {
        $count = (int) $pdo->query('SELECT COUNT(*) FROM audit_logs')->fetchColumn();
        $pdo->exec('DELETE FROM audit_logs');
        $_SESSION['flash_success'] = $count > 0
            ? $count . ' entrée' . ($count > 1 ? 's' : '') . ' du journal supprimée' . ($count > 1 ? 's' : '') . '.'
            : 'Le journal d’audit était déjà vide.';
    }
    header('Location: admin-audit.php');
    exit;
}


// TICKETFLOW_FIX7_AUDIT_START
$tf7From = trim((string) ($_GET['from'] ?? ''));
$tf7To = trim((string) ($_GET['to'] ?? ''));
$tf7ValidDate = static function (string $value): bool {
    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
    return $date !== false && $date->format('Y-m-d') === $value;
};
if (!$tf7ValidDate($tf7From)) $tf7From = '';
if (!$tf7ValidDate($tf7To)) $tf7To = '';
$tf7Page = max(1, min(100000, (int) ($_GET['page'] ?? 1)));
$tf7PerPage = 30;
// TICKETFLOW_FIX7_AUDIT_END

$q = trim((string) ($_GET['q'] ?? ''));
$action = trim((string) ($_GET['action'] ?? ''));
$sql = 'SELECT a.*, CONCAT(u.firstname,\' \',u.lastname) user_name,u.email FROM audit_logs a LEFT JOIN users u ON u.id=a.user_id WHERE 1=1';
$params = [];
if ($q !== '') {
    $term = '%' . $q . '%';
    $sql .= ' AND (u.email ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :q_email OR u.firstname ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :q_firstname OR u.lastname ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :q_lastname OR ' . \App\Database\SqlDialect::forPdo($pdo)->castText('a.entity_id') . ' ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :q_entity OR a.details ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :q_details)';
    $params['q_email'] = $term;
    $params['q_firstname'] = $term;
    $params['q_lastname'] = $term;
    $params['q_entity'] = $term;
    $params['q_details'] = $term;
}
if ($action !== '') {
    $sql .= ' AND a.action=:action';
    $params['action'] = $action;
}
if ($tf7From !== '') { $sql .= ' AND a.created_at >= :tf7_from'; $params['tf7_from'] = $tf7From . ' 00:00:00'; }
if ($tf7To !== '') { $sql .= ' AND a.created_at < ' . \App\Database\SqlDialect::forPdo($pdo)->dateOffset(":tf7_to", 1, 'DAY') . ''; $params['tf7_to'] = $tf7To; }
$tf7CountSql = 'SELECT COUNT(*) FROM (' . str_replace('SELECT a.*, CONCAT(u.firstname,\' \',u.lastname) user_name,u.email', 'SELECT a.id', $sql) . ') tf7_count';
$tf7CountStmt = $pdo->prepare($tf7CountSql);
$tf7CountStmt->execute($params);
$tf7Total = (int) $tf7CountStmt->fetchColumn();
$tf7Pages = max(1, (int) ceil($tf7Total / $tf7PerPage));
$tf7Page = min($tf7Page, $tf7Pages);
$sql .= ' ORDER BY a.created_at DESC,a.id DESC LIMIT ' . $tf7PerPage . ' OFFSET ' . (($tf7Page - 1) * $tf7PerPage);
$st = $pdo->prepare($sql);
$st->execute($params);
$logs = $st->fetchAll();
$actions = $pdo->query('SELECT DISTINCT action FROM audit_logs ORDER BY action')->fetchAll(PDO::FETCH_COLUMN);
$success = $_SESSION['flash_success'] ?? null;
$error = $_SESSION['flash_error'] ?? null;
unset($_SESSION['flash_success'], $_SESSION['flash_error']);

require __DIR__ . '/../templates/shared/header.php';
?>
<section class="page-heading page-heading-enhanced audit-heading-v0135">
    <div><span class="badge"><i class="fa-solid fa-shield-halved"></i> <?= htmlspecialchars(t('common.security')) ?></span><h1><?= htmlspecialchars(t('audit.title')) ?></h1><p><?= htmlspecialchars(t('audit.subtitle')) ?></p></div>
    <div class="queue-summary"><i class="fa-solid fa-list-ul"></i><div><strong><?= count($logs) ?></strong><span><?= htmlspecialchars(t('audit.entries_displayed',['count'=>count($logs)])) ?></span></div></div>
</section>
<?php if ($success): ?><div class="alert success"><?= htmlspecialchars($success) ?></div><?php endif; ?>
<?php if ($error): ?><div class="alert error"><?= htmlspecialchars($error) ?></div><?php endif; ?>
<section class="panel queue-filter-panel audit-filter-panel audit-filter-v0135">
    <div class="panel-heading-inline queue-filter-heading"><div><h2><i class="fa-solid fa-filter"></i> <?= htmlspecialchars(t('audit.filters')) ?></h2><p><?= htmlspecialchars(t('audit.filters_help')) ?></p></div><form method="post" onsubmit="return confirm('<?= htmlspecialchars(addslashes(t('audit.clear_confirm'))) ?>');"><input type="hidden" name="csrf_token" value="<?= htmlspecialchars($csrf->token()) ?>"><input type="hidden" name="action" value="clear_audit"><button class="btn danger" type="submit"><i class="fa-solid fa-trash-can"></i> <?= htmlspecialchars(t('audit.clear')) ?></button></form></div>
    <form method="get" class="filter-bar ticket-it-filter"><label class="search-field"><i class="fa-solid fa-magnifying-glass"></i><input name="q" value="<?= htmlspecialchars($q) ?>" placeholder="<?= htmlspecialchars(t('audit.search_placeholder')) ?>"></label><select name="action"><option value=""><?= htmlspecialchars(t('audit.all_actions')) ?></option><?php foreach ($actions as $a): ?><option <?= $a === $action ? 'selected' : '' ?> value="<?= htmlspecialchars($a) ?>"><?= htmlspecialchars($a) ?></option><?php endforeach; ?></select><button class="btn primary" type="submit"><i class="fa-solid fa-filter"></i> <?= htmlspecialchars(t('common.filter')) ?></button><a class="btn ghost" href="admin-audit.php"><i class="fa-solid fa-rotate-left"></i> <?= htmlspecialchars(t('common.reset')) ?></a></form>
</section>
<section class="panel tf-fix7-audit-tools-panel">
  <div class="tf-fix7-audit-tools">
    <form method="get" class="tf-fix7-audit-tools">
      <input type="hidden" name="q" value="<?= htmlspecialchars($q, ENT_QUOTES, 'UTF-8') ?>">
      <input type="hidden" name="action" value="<?= htmlspecialchars($action, ENT_QUOTES, 'UTF-8') ?>">
      <label>Depuis <input type="date" name="from" value="<?= htmlspecialchars($tf7From, ENT_QUOTES, 'UTF-8') ?>"></label>
      <label>Jusqu'au <input type="date" name="to" value="<?= htmlspecialchars($tf7To, ENT_QUOTES, 'UTF-8') ?>"></label>
      <button class="btn primary" type="submit">Appliquer les dates</button>
    </form>
    <a class="btn secondary" href="admin-audit-export.php?<?= htmlspecialchars(http_build_query(['q'=>$q,'action'=>$action,'from'=>$tf7From,'to'=>$tf7To]), ENT_QUOTES, 'UTF-8') ?>">Exporter CSV (10 000 max)</a>
    <span class="muted"><?= $tf7Total ?> événement(s) trouvés · Page <?= $tf7Page ?>/<?= $tf7Pages ?></span>
  </div>
</section>

<section class="panel audit-list-panel-v0135">
    <div class="table-header"><div><h2><?= htmlspecialchars(t('audit.recent')) ?></h2><p class="muted"><?= htmlspecialchars(t('audit.trace')) ?></p></div><span class="queue-page-chip"><i class="fa-solid fa-shield"></i> 30 par page</span></div>
    <?php if (!$logs): ?><div class="empty-state queue-empty"><i class="fa-solid fa-shield-circle-check"></i><strong><?= htmlspecialchars(t('audit.empty')) ?></strong><span><?= htmlspecialchars(t('audit.empty_help')) ?></span></div><?php else: ?>
    <div class="audit-event-list">
        <?php foreach ($logs as $l): ?>
        <?php $eventIcon = str_contains((string)$l['action'],'login') ? 'fa-right-to-bracket' : (str_contains((string)$l['action'],'logout') ? 'fa-right-from-bracket' : (str_contains((string)$l['action'],'delete') ? 'fa-trash' : 'fa-shield')); ?>
        <article class="audit-event-card">
            <span class="audit-event-icon"><i class="fa-solid <?= $eventIcon ?>"></i></span>
            <div class="audit-event-main"><strong><?= htmlspecialchars($l['action']) ?></strong><span><?= htmlspecialchars($l['user_name'] ?: t('common.system')) ?><?= !empty($l['email']) ? ' · '.htmlspecialchars($l['email']) : '' ?></span></div>
            <div class="audit-event-meta"><span><?= htmlspecialchars(t('common.date')) ?></span><strong><?= htmlspecialchars(date('d/m/Y H:i:s', strtotime($l['created_at']))) ?></strong></div>
            <div class="audit-event-meta"><span><?= htmlspecialchars(t('common.target')) ?></span><strong><?= htmlspecialchars(trim(($l['entity_type'] ?? '') . ' ' . ($l['entity_id'] ?? ''))) ?: '—' ?></strong></div>
            <div class="audit-event-meta"><span><?= htmlspecialchars(t('common.ip_address')) ?></span><strong><?= htmlspecialchars($l['ip_address'] ?? '') ?: '—' ?></strong></div>
            <div class="audit-event-details"><?= $l['details'] ? htmlspecialchars($l['details']) : '<span class="muted">'.htmlspecialchars(t('common.details_none')).'</span>' ?></div>
        </article>
        <?php endforeach; ?>
    </div><?php endif; ?>
</section>
<nav class="tf-fix7-audit-pages" aria-label="Pagination du journal d'audit">
<?php if ($tf7Page > 1): ?><a class="btn secondary" href="admin-audit.php?<?= htmlspecialchars(http_build_query(['q'=>$q,'action'=>$action,'from'=>$tf7From,'to'=>$tf7To,'page'=>$tf7Page-1]), ENT_QUOTES, 'UTF-8') ?>">Précédent</a><?php endif; ?>
<span><?= $tf7Page ?> / <?= $tf7Pages ?></span>
<?php if ($tf7Page < $tf7Pages): ?><a class="btn secondary" href="admin-audit.php?<?= htmlspecialchars(http_build_query(['q'=>$q,'action'=>$action,'from'=>$tf7From,'to'=>$tf7To,'page'=>$tf7Page+1]), ENT_QUOTES, 'UTF-8') ?>">Suivant</a><?php endif; ?>
</nav>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
