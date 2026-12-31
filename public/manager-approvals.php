<?php

declare(strict_types=1);

require_once __DIR__ . '/../src/bootstrap.php';

$auth->requireRole('Manager');
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$pageTitle = t('manager_approvals.title');

$scope = (string) ($_GET['scope'] ?? 'pending');
if (!in_array($scope, ['pending', 'all'], true)) {
    $scope = 'pending';
}

$sql = 'SELECT ma.id, ma.status, ma.comment, ma.requested_at, ma.responded_at,
               ma.stage, ma.target_manager_id,
               t.ticket_number, t.title, t.created_at,
               ts.code AS ticket_status_code, ts.name AS ticket_status_name,
               p.name AS priority_name, p.level AS priority_level,
               CONCAT(requester.firstname, \' \', requester.lastname) AS requester_name,
               CONCAT(requested_by.firstname, \' \', requested_by.lastname) AS requested_by_name,
               CONCAT(target.firstname, \' \', target.lastname) AS target_manager_name
        FROM manager_approvals ma
        INNER JOIN tickets t ON t.id = ma.ticket_id
        INNER JOIN ticket_statuses ts ON ts.id = t.status_id
        INNER JOIN priorities p ON p.id = t.priority_id
        INNER JOIN users requester ON requester.id = t.requester_id
        INNER JOIN users requested_by ON requested_by.id = ma.requested_by
        LEFT JOIN users target ON target.id = ma.target_manager_id
        WHERE ma.manager_id = :manager_id AND t.deleted_at IS NULL';

if ($scope === 'pending') {
    $sql .= " AND ma.status = 'pending'";
}
$sql .= ' ORDER BY CASE WHEN ma.status = \'pending\' THEN 0 ELSE 1 END, ma.requested_at DESC, ma.id DESC';

$stmt = $pdo->prepare($sql);
$stmt->execute(['manager_id' => $user['id']]);
$approvals = $stmt->fetchAll();

$countStmt = $pdo->prepare("SELECT COUNT(*) FROM manager_approvals WHERE manager_id = :manager_id AND status = 'pending'");
$countStmt->execute(['manager_id' => $user['id']]);
$pendingCount = (int) $countStmt->fetchColumn();

$labels = [
    'pending' => [t('manager_approvals.pending'), 'waiting'],
    'approved' => [t('manager_approvals.approved'), 'approved'],
    'rejected' => [t('manager_approvals.rejected'), 'rejected'],
    'more_info' => [t('manager_approvals.more_info'), 'more-info'],
];

require __DIR__ . '/../templates/shared/header.php';
?>
<section class="page-heading ticket-queue-heading manager-validation-heading-v0135">
    <div>
        <span class="badge"><i class="fa-solid fa-user-tie"></i> Manager</span>
        <h1><?= htmlspecialchars(t('manager_approvals.title')) ?></h1>
        <p><?= htmlspecialchars(t('manager_approvals.subtitle')) ?></p>
    </div>
    <div class="queue-summary manager-validation-summary">
        <i class="fa-solid fa-list-check"></i>
        <div><strong><?= $pendingCount ?></strong><span><?= htmlspecialchars(t('manager_approvals.pending_count')) ?></span></div>
    </div>
</section>

<div class="ticket-scope-tabs queue-tabs manager-validation-tabs">
    <a class="<?= $scope === 'pending' ? 'active' : '' ?>" href="manager-approvals.php?scope=pending"><i class="fa-solid fa-hourglass-half"></i> <?= htmlspecialchars(t('manager_approvals.pending')) ?><?= $pendingCount > 0 ? ' (' . $pendingCount . ')' : '' ?></a>
    <a class="<?= $scope === 'all' ? 'active' : '' ?>" href="manager-approvals.php?scope=all"><i class="fa-solid fa-clock-rotate-left"></i> <?= htmlspecialchars(t('manager_approvals.history')) ?></a>
</div>

<section class="panel table-panel ticket-queue-panel manager-validation-list-panel">
    <div class="table-header">
        <div><h2><?= htmlspecialchars(t($scope === 'pending' ? 'manager_approvals.to_review' : 'manager_approvals.history_title')) ?></h2><p class="muted"><?= htmlspecialchars(t('manager_approvals.results', ['count'=>count($approvals)])) ?></p></div>
        <span class="queue-page-chip"><i class="fa-solid <?= $scope === 'pending' ? 'fa-list-check' : 'fa-clock-rotate-left' ?>"></i> <?= htmlspecialchars(t($scope === 'pending' ? 'manager_approvals.pending' : 'manager_approvals.history')) ?></span>
    </div>
    <?php if (!$approvals): ?>
        <div class="empty-state queue-empty"><i class="fa-regular fa-circle-check"></i><strong><?= htmlspecialchars(t('manager_approvals.empty')) ?></strong><span><?= htmlspecialchars(t($scope === 'pending' ? 'manager_approvals.empty_pending' : 'manager_approvals.empty_history')) ?></span></div>
    <?php else: ?>
        <div class="ticket-queue-list manager-validation-list">
        <?php foreach ($approvals as $approval): $label = $labels[$approval['status']] ?? [$approval['status'], '']; ?>
            <article class="ticket-queue-item manager-validation-item priority-border-<?= (int) $approval['priority_level'] ?>">
                <div class="queue-type-icon"><i class="fa-solid fa-user-check"></i></div>
                <div class="queue-ticket-main">
                    <div class="queue-ticket-topline"><strong><?= htmlspecialchars($approval['ticket_number']) ?></strong><span><?= htmlspecialchars(t($approval['stage'] === 'target' ? 'dashboard.lists.approval_final' : 'dashboard.lists.approval_n1')) ?></span></div>
                    <h3><?= htmlspecialchars($approval['title']) ?></h3>
                    <div class="queue-ticket-meta">
                        <span><i class="fa-regular fa-user"></i> <?= htmlspecialchars($approval['requester_name']) ?></span>
                        <span><i class="fa-solid fa-headset"></i> <?= htmlspecialchars(t('manager_approvals.requested_by')) ?> <?= htmlspecialchars($approval['requested_by_name']) ?></span>
                        <?php if ($approval['stage'] === 'n1' && $approval['target_manager_name']): ?>
                            <span><i class="fa-solid fa-arrow-right"></i> <?= htmlspecialchars(t('manager_approvals.then')) ?> <?= htmlspecialchars($approval['target_manager_name']) ?></span>
                        <?php elseif ($approval['stage'] === 'target'): ?>
                            <span><i class="fa-solid fa-check-double"></i> <?= htmlspecialchars(t('manager_approvals.n1_done')) ?></span>
                        <?php endif; ?>
                        <span><i class="fa-regular fa-clock"></i> <?= htmlspecialchars(date('d/m/Y H:i', strtotime($approval['requested_at']))) ?></span>
                    </div>
                </div>
                <div class="queue-ticket-badges">
                    <span class="priority-pill priority-level-<?= (int) $approval['priority_level'] ?>"><i class="fa-solid fa-flag"></i> <?= htmlspecialchars(t('priority.' . match ((int) $approval['priority_level']) {1=>'faible',2=>'normale',3=>'haute',default=>'critique'})) ?></span>
                    <span class="v120-approval-stage <?= $approval['stage'] === 'target' ? 'is-final' : 'is-n1' ?>"><?= htmlspecialchars(t($approval['stage'] === 'target' ? 'manager_approvals.step_two' : 'manager_approvals.step_one')) ?></span>
                    <span class="approval-status approval-<?= htmlspecialchars($label[1]) ?>"><i class="fa-solid <?= $approval['status'] === 'pending' ? 'fa-hourglass-half' : ($approval['status'] === 'approved' ? 'fa-check' : ($approval['status'] === 'rejected' ? 'fa-xmark' : 'fa-circle-info')) ?>"></i> <?= htmlspecialchars($label[0]) ?></span>
                </div>
                <div class="queue-assignee manager-validation-decision">
                    <span><?= htmlspecialchars(t('manager_approvals.decision')) ?></span>
                    <strong><?= $approval['comment'] ? htmlspecialchars($approval['comment']) : ($approval['status'] === 'pending' ? t('manager_approvals.awaiting_reply') : t('manager_approvals.no_comment')) ?></strong>
                </div>
                <a class="btn secondary queue-open-btn" href="ticket.php?number=<?= urlencode($approval['ticket_number']) ?>"><i class="fa-solid <?= $approval['status'] === 'pending' ? 'fa-reply' : 'fa-eye' ?>"></i> <?= htmlspecialchars(t($approval['status'] === 'pending' ? 'manager_approvals.reply' : 'manager_approvals.view')) ?></a>
            </article>
        <?php endforeach; ?>
        </div>
    <?php endif; ?>
</section>
<?php require __DIR__ . '/../templates/shared/footer.php'; ?>
