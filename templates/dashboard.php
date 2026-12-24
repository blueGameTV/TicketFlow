<?php
$role = (string) $user['role'];
$quickCards = [];
$secondaryActions = [];

if ($role === 'Administrateur') {
    $dashboardStats = $adminStatisticsService->dashboard(30);
    $summary = $dashboardStats['summary'];
    $quickCards = [
        ['icon'=>'fa-ticket','value'=>$summary['open'],'label'=>t('dashboard.open_tickets'),'text'=>t('dashboard.open_help'),'href'=>'it-tickets.php?scope=all'],
        ['icon'=>'fa-user-clock','value'=>$summary['unassigned'],'label'=>t('dashboard.unassigned'),'text'=>t('dashboard.unassigned_help'),'href'=>'it-tickets.php?scope=unassigned'],
        ['icon'=>'fa-triangle-exclamation','value'=>$summary['critical_open'],'label'=>t('dashboard.critical'),'text'=>t('dashboard.critical_help'),'href'=>'it-tickets.php?scope=all'],
        ['icon'=>'fa-user-check','value'=>$summary['pending_manager'],'label'=>t('dashboard.validations'),'text'=>t('dashboard.validations_help'),'href'=>'it-tickets.php?scope=all'],
    ];
    $secondaryActions = [
        ['icon'=>'fa-users','label'=>t('dashboard.users'),'text'=>t('dashboard.manage_users'),'href'=>'admin-users.php'],
        ['icon'=>'fa-people-group','label'=>t('dashboard.groups'),'text'=>t('dashboard.manage_groups'),'href'=>'admin-groups.php'],
        ['icon'=>'fa-chart-line','label'=>t('dashboard.statistics'),'text'=>t('dashboard.analyze'),'href'=>'admin-statistics.php'],
        ['icon'=>'fa-file-export','label'=>t('dashboard.exports'),'text'=>t('dashboard.export'),'href'=>'admin-exports.php'],
    ];
} elseif ($role === 'IT') {
    $statsStmt = $pdo->prepare(
        "SELECT
            SUM(CASE WHEN t.assigned_it_id = :uid_mine AND ts.code NOT IN ('resolved','closed','cancelled') THEN 1 ELSE 0 END) AS mine_count,
            SUM(CASE WHEN t.assigned_it_id IS NULL AND ts.code NOT IN ('resolved','closed','cancelled') THEN 1 ELSE 0 END) AS unassigned_count,
            SUM(CASE WHEN ts.code = 'waiting_manager' THEN 1 ELSE 0 END) AS manager_wait_count,
            SUM(CASE WHEN assigned_it.group_id = :team_group_id AND ts.code NOT IN ('resolved','closed','cancelled') THEN 1 ELSE 0 END) AS team_count
         FROM tickets t
         INNER JOIN ticket_statuses ts ON ts.id = t.status_id
         LEFT JOIN users assigned_it ON assigned_it.id = t.assigned_it_id
         WHERE t.deleted_at IS NULL"
    );
    $statsStmt->execute([
        'uid_mine' => (int) $user['id'],
        'team_group_id' => $user['group_id'] !== null ? (int) $user['group_id'] : -1,
    ]);
    $stats = $statsStmt->fetch() ?: [];

    $quickCards = [
        ['icon'=>'fa-inbox','value'=>(int)($stats['mine_count']??0),'label'=>t('dashboard.my_tickets'),'text'=>t('dashboard.my_tickets_help'),'href'=>'it-tickets.php?scope=mine'],
        ['icon'=>'fa-box-open','value'=>(int)($stats['unassigned_count']??0),'label'=>t('dashboard.unassigned'),'text'=>t('dashboard.available'),'href'=>'it-tickets.php?scope=unassigned'],
        ['icon'=>'fa-user-check','value'=>(int)($stats['manager_wait_count']??0),'label'=>t('dashboard.validations'),'text'=>t('dashboard.validations_help'),'href'=>'it-tickets.php?scope=mine&status=waiting_manager'],
        ['icon'=>'fa-users-gear','value'=>(int)($stats['team_count']??0),'label'=>t('dashboard.team'),'text'=>t('dashboard.team_help'),'href'=>'it-tickets.php?scope=team'],
    ];
    $secondaryActions = [
        ['icon'=>'fa-inbox','label'=>t('dashboard.personal_queue'),'text'=>t('dashboard.personal_queue_help'),'href'=>'it-tickets.php?scope=mine'],
        ['icon'=>'fa-box-open','label'=>t('dashboard.unassigned_action'),'text'=>t('dashboard.take_request'),'href'=>'it-tickets.php?scope=unassigned'],
        ['icon'=>'fa-user-group','label'=>t('dashboard.team'),'text'=>t('dashboard.follow_group'),'href'=>'it-tickets.php?scope=team'],
    ];
} elseif ($role === 'Manager') {
    $ticketStmt=$pdo->prepare("SELECT SUM(CASE WHEN ts.code NOT IN ('resolved','closed','cancelled') THEN 1 ELSE 0 END) open_count, SUM(CASE WHEN ts.code='waiting_confirmation' THEN 1 ELSE 0 END) confirmation_count FROM tickets t INNER JOIN ticket_statuses ts ON ts.id=t.status_id WHERE t.requester_id=:id AND t.deleted_at IS NULL");
    $ticketStmt->execute(['id'=>$user['id']]); $s=$ticketStmt->fetch();
    $ap=$pdo->prepare("SELECT COUNT(*) FROM manager_approvals WHERE manager_id=:id AND status='pending'"); $ap->execute(['id'=>$user['id']]);
    $quickCards = [
        ['icon'=>'fa-circle-check','value'=>(int)$ap->fetchColumn(),'label'=>t('dashboard.validations'),'text'=>t('dashboard.manager_validations_help'),'href'=>'manager-approvals.php'],
        ['icon'=>'fa-ticket','value'=>(int)($s['open_count']??0),'label'=>t('dashboard.my_tickets'),'text'=>t('dashboard.user_open_help'),'href'=>'my-tickets.php'],
        ['icon'=>'fa-hourglass-half','value'=>(int)($s['confirmation_count']??0),'label'=>t('dashboard.confirm'),'text'=>t('dashboard.to_confirm_help'),'href'=>'my-tickets.php?status=waiting_confirmation'],
    ];
    $secondaryActions = [['icon'=>'fa-plus','label'=>t('nav.new_ticket'),'text'=>t('dashboard.new_request'),'href'=>'ticket-create.php']];
} else {
    $ticketStmt=$pdo->prepare("SELECT SUM(CASE WHEN ts.code NOT IN ('resolved','closed','cancelled') THEN 1 ELSE 0 END) open_count, SUM(CASE WHEN ts.code='waiting_confirmation' THEN 1 ELSE 0 END) confirmation_count FROM tickets t INNER JOIN ticket_statuses ts ON ts.id=t.status_id WHERE t.requester_id=:id AND t.deleted_at IS NULL");
    $ticketStmt->execute(['id'=>$user['id']]); $s=$ticketStmt->fetch();
    $quickCards = [
        ['icon'=>'fa-ticket','value'=>(int)($s['open_count']??0),'label'=>t('dashboard.open_tickets'),'text'=>t('dashboard.employee_open_help'),'href'=>'my-tickets.php'],
        ['icon'=>'fa-hourglass-half','value'=>(int)($s['confirmation_count']??0),'label'=>t('dashboard.confirm'),'text'=>t('dashboard.employee_confirm_help'),'href'=>'my-tickets.php?status=waiting_confirmation'],
    ];
    $secondaryActions = [['icon'=>'fa-plus','label'=>t('nav.new_ticket'),'text'=>t('dashboard.report_request'),'href'=>'ticket-create.php']];
}
/* Dashboard V1.4.0 — agrégations ciblées et limitées.
 * Aucune donnée étrangère aux droits du rôle n'est envoyée au HTML.
 */
$dashboardStaff = in_array($role, ['Administrateur', 'IT'], true);
$dashboardIsManager = $role === 'Manager';
$dashboardUserId = (int) $user['id'];
$dashboardGroupId = $user['group_id'] !== null ? (int) $user['group_id'] : -1;
$dashboardTicketBase = ' FROM tickets t
    INNER JOIN ticket_statuses ts ON ts.id = t.status_id
    INNER JOIN priorities p ON p.id = t.priority_id
    LEFT JOIN users assigned ON assigned.id = t.assigned_it_id
    LEFT JOIN users requester ON requester.id = t.requester_id
    WHERE t.deleted_at IS NULL ';
$dashboardParams = [];
$dashboardScopeSql = '';
if ($role === 'IT') {
    // Une file d'équipe cohérente avec les tickets accessibles au Support IT.
    $dashboardScopeSql = ' AND (t.assigned_it_id = :d_uid OR t.assigned_it_id IS NULL OR assigned.group_id = :d_gid) ';
    $dashboardParams = ['d_uid' => $dashboardUserId, 'd_gid' => $dashboardGroupId];
} elseif (!$dashboardStaff) {
    $dashboardScopeSql = ' AND t.requester_id = :d_uid ';
    $dashboardParams = ['d_uid' => $dashboardUserId];
}
$dashboardStatusCounts = ['new' => 0, 'active' => 0, 'done' => 0];
$dashboardStatusQuery = $pdo->prepare(
    'SELECT ts.code, COUNT(*) AS quantity' . $dashboardTicketBase . $dashboardScopeSql . ' GROUP BY ts.code'
);
$dashboardStatusQuery->execute($dashboardParams);
foreach ($dashboardStatusQuery->fetchAll(PDO::FETCH_ASSOC) as $dashboardStatusRow) {
    $dashboardStatusCode = (string) $dashboardStatusRow['code'];
    $dashboardBucket = $dashboardStatusCode === 'new'
        ? 'new'
        : (in_array($dashboardStatusCode, ['resolved', 'closed', 'cancelled'], true) ? 'done' : 'active');
    $dashboardStatusCounts[$dashboardBucket] += (int) $dashboardStatusRow['quantity'];
}
$dashboardStatusTotal = array_sum($dashboardStatusCounts);

$dashboardPriorityCounts = [];
if ($dashboardStaff) {
    $dashboardPriorityQuery = $pdo->prepare(
        'SELECT p.level, p.name, COUNT(*) AS quantity' . $dashboardTicketBase . $dashboardScopeSql
        . ' GROUP BY p.id, p.level, p.name ORDER BY p.level ASC'
    );
    $dashboardPriorityQuery->execute($dashboardParams);
    foreach ($dashboardPriorityQuery->fetchAll(PDO::FETCH_ASSOC) as $dashboardPriorityRow) {
        $dashboardPriorityCounts[] = [
            'label' => (string) $dashboardPriorityRow['name'],
            'value' => (int) $dashboardPriorityRow['quantity'],
            'level' => (int) $dashboardPriorityRow['level'],
        ];
    }
}

$dashboardRecentQuery = $pdo->prepare(
    'SELECT t.ticket_number, t.title, t.created_at, ts.code AS status_code, ts.name AS status_name, '
    . 'p.name AS priority_name, CONCAT(requester.firstname, " ", requester.lastname) AS requester_name'
    . $dashboardTicketBase
    . ($dashboardStaff ? $dashboardScopeSql : ' AND t.requester_id = :d_uid ')
    . ' ORDER BY t.created_at DESC, t.id DESC LIMIT 6'
);
$dashboardRecentQuery->execute($dashboardStaff ? $dashboardParams : ['d_uid' => $dashboardUserId]);
$dashboardRecentTickets = $dashboardRecentQuery->fetchAll(PDO::FETCH_ASSOC);

$dashboardAssignedTickets = [];
if ($dashboardStaff) {
    $dashboardAssignedParams = $role === 'IT' ? ['d_assigned' => $dashboardUserId] : [];
    $dashboardAssignedWhere = $role === 'IT' ? ' AND t.assigned_it_id = :d_assigned ' : ' AND t.assigned_it_id IS NOT NULL ';
    $dashboardAssignedQuery = $pdo->prepare(
        'SELECT t.ticket_number, t.title, t.updated_at, ts.code AS status_code, '
        . 'ts.name AS status_name, CONCAT(assigned.firstname, " ", assigned.lastname) AS assigned_name'
        . $dashboardTicketBase . $dashboardAssignedWhere
        . " AND ts.code NOT IN ('resolved','closed','cancelled') "
        . ' ORDER BY COALESCE(t.assigned_at, t.updated_at) DESC, t.id DESC LIMIT 6'
    );
    $dashboardAssignedQuery->execute($dashboardAssignedParams);
    $dashboardAssignedTickets = $dashboardAssignedQuery->fetchAll(PDO::FETCH_ASSOC);
}

// Collaborateur : liste des tickets personnels déjà pris en charge par le Support IT.
if ($role === 'Collaborateur') {
    $dashboardAssignedQuery = $pdo->prepare(
        'SELECT t.ticket_number, t.title, t.updated_at, ts.code AS status_code, '
        . 'ts.name AS status_name, CONCAT(assigned.firstname, " ", assigned.lastname) AS assigned_name'
        . $dashboardTicketBase
        . ' AND t.requester_id = :d_uid AND t.assigned_it_id IS NOT NULL '
        . " AND ts.code NOT IN ('resolved','closed','cancelled') "
        . ' ORDER BY COALESCE(t.assigned_at, t.updated_at) DESC, t.id DESC LIMIT 6'
    );
    $dashboardAssignedQuery->execute(['d_uid' => $dashboardUserId]);
    $dashboardAssignedTickets = $dashboardAssignedQuery->fetchAll(PDO::FETCH_ASSOC);
}

$dashboardApprovals = [];
if ($dashboardIsManager) {
    $dashboardApprovalQuery = $pdo->prepare(
        "SELECT ma.stage, ma.requested_at, t.ticket_number, t.title,
                CONCAT(requester.firstname, ' ', requester.lastname) AS requester_name
         FROM manager_approvals ma
         INNER JOIN tickets t ON t.id = ma.ticket_id
         INNER JOIN users requester ON requester.id = t.requester_id
         WHERE ma.manager_id = :d_uid AND ma.status = 'pending' AND t.deleted_at IS NULL
         ORDER BY ma.requested_at DESC, ma.id DESC LIMIT 6"
    );
    $dashboardApprovalQuery->execute(['d_uid' => $dashboardUserId]);
    $dashboardApprovals = $dashboardApprovalQuery->fetchAll(PDO::FETCH_ASSOC);
}

$dashboardEscape = static fn ($value): string => htmlspecialchars((string) $value, ENT_QUOTES, 'UTF-8');
$dashboardDonut = static function (array $parts, int $total): string {
    if ($total === 0) return 'conic-gradient(#d7dfeb 0 100%)';
    $start = 0.0;
    $pieces = [];
    foreach ($parts as $part) {
        $quantity = max(0, (int) $part['value']);
        if ($quantity === 0) continue;
        $end = $start + ($quantity / $total) * 100;
        $color = (string) $part['color']; // Couleurs fixes issues du tableau PHP.
        $pieces[] = sprintf('%s %.4f%% %.4f%%', $color, $start, min(100, $end));
        $start = $end;
    }
    return $pieces ? 'conic-gradient(' . implode(', ', $pieces) . ')' : 'conic-gradient(#d7dfeb 0 100%)';
};
$dashboardStatusParts = [
    ['label' => t('dashboard.chart.created'), 'value' => $dashboardStatusCounts['new'], 'color' => '#5785ef'],
    ['label' => t('dashboard.chart.in_progress'), 'value' => $dashboardStatusCounts['active'], 'color' => '#eead53'],
    ['label' => t('dashboard.chart.processed'), 'value' => $dashboardStatusCounts['done'], 'color' => '#36a686'],
];
$dashboardPriorityPalette = [1 => '#5c9fe9', 2 => '#36aa99', 3 => '#e8a44b', 4 => '#db6978'];
$dashboardPriorityParts = array_map(static function (array $item) use ($dashboardPriorityPalette): array {
    return [
        'label' => t('priority.' . match ((int) $item['level']) { 1 => 'faible', 2 => 'normale', 3 => 'haute', default => 'critique' }),
        'value' => $item['value'],
        'color' => $dashboardPriorityPalette[$item['level']] ?? '#8d82d9',
    ];
}, $dashboardPriorityCounts);
$dashboardPriorityTotal = array_sum(array_column($dashboardPriorityParts, 'value'));
?>
<section class="dashboard-hero-v013 tf-dash-header" aria-label="<?= htmlspecialchars(t('nav.dashboard')) ?>">
    <div class="tf-dash-header-copy"><span class="eyebrow"><?= htmlspecialchars(t('role.' . $role)) ?></span><h1><?= htmlspecialchars(t('dashboard.hello', ['name' => $user['firstname']])) ?></h1></div>
    <?php if (in_array($role,['Collaborateur','Manager'],true)): ?><a class="btn primary" href="ticket-create.php"><i class="fa-solid fa-plus"></i> <?= htmlspecialchars(t('nav.new_ticket')) ?></a><?php endif; ?>
</section>

<div class="tf-dashboard-main tf-dash-layout-v140">
<section class="metric-grid-v013 tf-dash-summary" aria-label="<?= htmlspecialchars(t('dashboard.analytics.kicker')) ?>">
<?php foreach ($quickCards as $card): ?>
    <a class="metric-card-v013" href="<?= htmlspecialchars($card['href']) ?>">
        <div class="metric-icon-v013"><i class="fa-solid <?= htmlspecialchars($card['icon']) ?>"></i></div>
        <div><span class="metric-value-v013"><?= (int)$card['value'] ?></span><h2><?= htmlspecialchars($card['label']) ?></h2><p><?= htmlspecialchars($card['text']) ?></p></div>
        <i class="fa-solid fa-arrow-right metric-arrow"></i>
    </a>
<?php endforeach; ?>
</section>


<section class="tf-dash-v140 tf-dash-analytics" aria-label="<?= $dashboardEscape(t('dashboard.analytics.title')) ?>">
    <div class="tf-dash-section-heading">
        <div><span class="tf-dash-kicker"><?= $dashboardEscape(t('dashboard.analytics.kicker')) ?></span><h2><?= $dashboardEscape(t('dashboard.analytics.title')) ?></h2></div>
        <span class="tf-dash-data-note"><i class="fa-solid fa-circle-check"></i> <?= $dashboardEscape(t('dashboard.analytics.live')) ?></span>
    </div>
    <div class="tf-dash-charts<?= $dashboardStaff ? ' has-priority' : '' ?>">
        <section class="tf-dash-card tf-dash-chart-card" aria-label="<?= $dashboardEscape(t('dashboard.chart.status_title')) ?>">
            <div class="tf-dash-card-header"><div><h3><?= $dashboardEscape(t('dashboard.chart.status_title')) ?></h3></div><i class="fa-solid fa-chart-pie" aria-hidden="true"></i></div>
            <div class="tf-dash-chart-body">
                <div class="tf-dash-donut" role="img" aria-label="<?= $dashboardEscape(t('dashboard.chart.status_title') . ' : ' . implode(', ', array_map(static fn(array $p): string => $p['label'] . ' ' . $p['value'], $dashboardStatusParts))) ?>" style="--tf-donut-fill: <?= $dashboardEscape($dashboardDonut($dashboardStatusParts, $dashboardStatusTotal)) ?>">
                    <div class="tf-dash-donut-center"><strong><?= $dashboardStatusTotal ?></strong><span><?= $dashboardEscape(t('dashboard.chart.tickets')) ?></span></div>
                </div>
                <div class="tf-dash-legend">
                    <?php foreach ($dashboardStatusParts as $item): ?>
                        <div class="tf-dash-legend-row"><span class="tf-dash-legend-dot" style="--tf-dot: <?= $item['color'] ?>"></span><span><?= $dashboardEscape($item['label']) ?></span><strong><?= (int) $item['value'] ?></strong></div>
                    <?php endforeach; ?>
                </div>
            </div>
        </section>
        <?php if ($dashboardStaff): ?>
        <section class="tf-dash-card tf-dash-chart-card" aria-label="<?= $dashboardEscape(t('dashboard.chart.priority_title')) ?>">
            <div class="tf-dash-card-header"><div><h3><?= $dashboardEscape(t('dashboard.chart.priority_title')) ?></h3></div><i class="fa-solid fa-flag" aria-hidden="true"></i></div>
            <div class="tf-dash-chart-body">
                <div class="tf-dash-donut" role="img" aria-label="<?= $dashboardEscape(t('dashboard.chart.priority_title') . ' : ' . implode(', ', array_map(static fn(array $p): string => $p['label'] . ' ' . $p['value'], $dashboardPriorityParts))) ?>" style="--tf-donut-fill: <?= $dashboardEscape($dashboardDonut($dashboardPriorityParts, $dashboardPriorityTotal)) ?>">
                    <div class="tf-dash-donut-center"><strong><?= $dashboardPriorityTotal ?></strong><span><?= $dashboardEscape(t('dashboard.chart.tickets')) ?></span></div>
                </div>
                <div class="tf-dash-legend">
                    <?php foreach ($dashboardPriorityParts as $item): ?>
                        <div class="tf-dash-legend-row"><span class="tf-dash-legend-dot" style="--tf-dot: <?= $item['color'] ?>"></span><span><?= $dashboardEscape($item['label']) ?></span><strong><?= (int) $item['value'] ?></strong></div>
                    <?php endforeach; ?>
                    <?php if (!$dashboardPriorityParts): ?><p class="tf-dash-empty-inline"><?= $dashboardEscape(t('dashboard.chart.empty')) ?></p><?php endif; ?>
                </div>
            </div>
        </section>
        <?php endif; ?>
    </div>

</section>
</div>
<section class="tf-dash-v140 tf-dash-lower tf-dash-worklists" aria-label="<?= $dashboardEscape(t('dashboard.lists.title')) ?>">
    <div class="tf-dash-section-heading tf-dash-lists-heading">
        <div><span class="tf-dash-kicker"><?= $dashboardEscape(t('dashboard.lists.kicker')) ?></span><h2><?= $dashboardEscape(t('dashboard.lists.title')) ?></h2></div>
    </div>
    <div class="tf-dash-lists">
        <section class="tf-dash-card tf-dash-list-card">
            <div class="tf-dash-card-header">
                <div><h3><?= $dashboardEscape(t($dashboardStaff ? 'dashboard.lists.recent_staff' : 'dashboard.lists.recent_personal')) ?></h3></div>
                <a class="tf-dash-see-all" href="<?= $dashboardStaff ? ($role === 'IT' ? 'it-tickets.php?scope=unassigned' : 'it-tickets.php?scope=all') : 'my-tickets.php' ?>"> <?= $dashboardEscape(t('dashboard.lists.see_all')) ?> <i class="fa-solid fa-arrow-up-right-from-square"></i></a>
            </div>
            <div class="tf-dash-ticket-list">
            <?php if (!$dashboardRecentTickets): ?>
                <div class="tf-dash-empty"><i class="fa-regular fa-folder-open"></i><strong><?= $dashboardEscape(t('dashboard.lists.empty_recent')) ?></strong></div>
            <?php else: foreach ($dashboardRecentTickets as $item): ?>
                <a class="tf-dash-ticket-row" href="ticket.php?number=<?= rawurlencode((string) $item['ticket_number']) ?>">
                    <span class="tf-dash-ticket-icon"><i class="fa-regular fa-file-lines"></i></span>
                    <span class="tf-dash-ticket-main"><strong><?= $dashboardEscape($item['title']) ?></strong><small><?= $dashboardEscape($item['ticket_number']) ?><?= $dashboardStaff ? ' · ' . $dashboardEscape($item['requester_name']) : '' ?></small></span>
                    <span class="tf-dash-ticket-end"><span class="tf-dash-state tf-dash-state-<?= $dashboardEscape(in_array($item['status_code'], ['resolved','closed','cancelled'], true) ? 'done' : ($item['status_code'] === 'new' ? 'new' : 'active')) ?>"><?= $dashboardEscape(t('status.' . $item['status_code'])) ?></span><time datetime="<?= $dashboardEscape($item['created_at']) ?>"><?= $dashboardEscape(date('d/m/Y', strtotime((string) $item['created_at']))) ?></time></span>
                </a>
            <?php endforeach; endif; ?>
            </div>
        </section>
        <?php if ($dashboardStaff): ?>
        <section class="tf-dash-card tf-dash-list-card">
            <div class="tf-dash-card-header"><div><h3><?= $dashboardEscape(t($role === 'IT' ? 'dashboard.lists.assigned_mine' : 'dashboard.lists.assigned_all')) ?></h3></div><a class="tf-dash-see-all" href="<?= $role === 'IT' ? 'it-tickets.php?scope=mine' : 'it-tickets.php?scope=all' ?>"> <?= $dashboardEscape(t('dashboard.lists.see_queue')) ?> <i class="fa-solid fa-arrow-right"></i></a></div>
            <div class="tf-dash-ticket-list">
            <?php if (!$dashboardAssignedTickets): ?>
                <div class="tf-dash-empty"><i class="fa-solid fa-user-check"></i><strong><?= $dashboardEscape(t('dashboard.lists.empty_assigned')) ?></strong></div>
            <?php else: foreach ($dashboardAssignedTickets as $item): ?>
                <a class="tf-dash-ticket-row" href="ticket.php?number=<?= rawurlencode((string) $item['ticket_number']) ?>">
                    <span class="tf-dash-ticket-icon is-assigned"><i class="fa-solid fa-headset"></i></span>
                    <span class="tf-dash-ticket-main"><strong><?= $dashboardEscape($item['title']) ?></strong><small><?= $dashboardEscape($item['ticket_number']) ?> · <?= $dashboardEscape($item['assigned_name']) ?></small></span>
                    <span class="tf-dash-ticket-end"><span class="tf-dash-state tf-dash-state-active"><?= $dashboardEscape(t('status.' . $item['status_code'])) ?></span><time datetime="<?= $dashboardEscape($item['updated_at']) ?>"><?= $dashboardEscape(date('d/m/Y', strtotime((string) $item['updated_at']))) ?></time></span>
                </a>
            <?php endforeach; endif; ?>
            </div>
        </section>
        <?php elseif ($dashboardIsManager): ?>
        <section class="tf-dash-card tf-dash-list-card">
            <div class="tf-dash-card-header"><div><h3><?= $dashboardEscape(t('dashboard.lists.pending_approvals')) ?></h3></div><a class="tf-dash-see-all" href="manager-approvals.php?scope=pending"> <?= $dashboardEscape(t('dashboard.lists.see_all')) ?> <i class="fa-solid fa-arrow-right"></i></a></div>
            <div class="tf-dash-ticket-list">
            <?php if (!$dashboardApprovals): ?>
                <div class="tf-dash-empty"><i class="fa-regular fa-circle-check"></i><strong><?= $dashboardEscape(t('dashboard.lists.empty_approvals')) ?></strong></div>
            <?php else: foreach ($dashboardApprovals as $approval): ?>
                <a class="tf-dash-ticket-row" href="ticket.php?number=<?= rawurlencode((string) $approval['ticket_number']) ?>">
                    <span class="tf-dash-ticket-icon is-approval"><i class="fa-solid fa-clipboard-check"></i></span>
                    <span class="tf-dash-ticket-main"><strong><?= $dashboardEscape($approval['title']) ?></strong><small><?= $dashboardEscape($approval['ticket_number']) ?> · <?= $dashboardEscape($approval['requester_name']) ?></small></span>
                    <span class="tf-dash-ticket-end"><span class="tf-dash-state tf-dash-state-active"><?= $dashboardEscape(t($approval['stage'] === 'target' ? 'dashboard.lists.approval_final' : 'dashboard.lists.approval_n1')) ?></span><time datetime="<?= $dashboardEscape($approval['requested_at']) ?>"><?= $dashboardEscape(date('d/m/Y', strtotime((string) $approval['requested_at']))) ?></time></span>
                </a>
            <?php endforeach; endif; ?>
            </div>
        </section>
        <?php else: ?>
        <section class="tf-dash-card tf-dash-list-card">
            <div class="tf-dash-card-header"><div><h3><?= $dashboardEscape(t('dashboard.lists.assigned_personal')) ?></h3></div><a class="tf-dash-see-all" href="my-tickets.php"><?= $dashboardEscape(t('dashboard.lists.see_all')) ?><i class="fa-solid fa-arrow-right"></i></a></div>
            <div class="tf-dash-ticket-list">
            <?php if (!$dashboardAssignedTickets): ?>
                <div class="tf-dash-empty"><i class="fa-regular fa-circle-check"></i><strong><?= $dashboardEscape(t('dashboard.lists.empty_assigned')) ?></strong></div>
            <?php else: foreach ($dashboardAssignedTickets as $item): ?>
                <a class="tf-dash-ticket-row" href="ticket.php?number=<?= rawurlencode((string) $item['ticket_number']) ?>">
                    <span class="tf-dash-ticket-icon is-assigned"><i class="fa-solid fa-headset"></i></span>
                    <span class="tf-dash-ticket-main"><strong><?= $dashboardEscape($item['title']) ?></strong><small><?= $dashboardEscape($item['ticket_number']) ?> · <?= $dashboardEscape($item['assigned_name']) ?></small></span>
                    <span class="tf-dash-ticket-end"><span class="tf-dash-state tf-dash-state-active"><?= $dashboardEscape(t('status.' . $item['status_code'])) ?></span></span>
                </a>
            <?php endforeach; endif; ?>
            </div>
        </section>
        <?php endif; ?>
        <section class="panel panel-v013 dashboard-actions-panel tf-dash-shortcuts tf-dash-worklist-actions">
            <div class="panel-heading-v013"><div><span class="eyebrow"><?= htmlspecialchars(t('dashboard.quick_access')) ?></span><h2><?= htmlspecialchars(t('dashboard.actions')) ?></h2></div></div>
            <div class="quick-action-grid-v013">
            <?php foreach ($secondaryActions as $action): ?>
                <a href="<?= htmlspecialchars($action['href']) ?>" class="quick-action-v013"><span><i class="fa-solid <?= htmlspecialchars($action['icon']) ?>"></i></span><div><strong><?= htmlspecialchars($action['label']) ?></strong><small><?= htmlspecialchars($action['text']) ?></small></div><i class="fa-solid fa-chevron-right"></i></a>
            <?php endforeach; ?>
                <a href="notifications.php" class="quick-action-v013"><span><i class="fa-regular fa-bell"></i></span><div><strong><?= htmlspecialchars(t('nav.notifications')) ?></strong><small><?= htmlspecialchars(t('dashboard.notifications_help')) ?></small></div><i class="fa-solid fa-chevron-right"></i></a>
                <a href="settings.php" class="quick-action-v013"><span><i class="fa-solid fa-gear"></i></span><div><strong><?= htmlspecialchars(t('nav.settings')) ?></strong><small><?= htmlspecialchars(t('dashboard.settings_help')) ?></small></div><i class="fa-solid fa-chevron-right"></i></a>
            </div>
        </section>
    </div>
</section>

