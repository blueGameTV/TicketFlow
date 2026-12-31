<?php
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
$auth->requireRole('Administrateur');
$user = $auth->user();
$appName = $config['app']['name'] ?? 'TicketFlow';
$id = isset($_GET['id']) ? (int) $_GET['id'] : (int) ($_POST['id'] ?? 0);
$isEdit = $id > 0;
$pageTitle = t($isEdit ? 'groups.form.edit_title' : 'groups.form.create_title');
$h = static fn(mixed $v): string => htmlspecialchars((string) $v, ENT_QUOTES, 'UTF-8');
$managers = $pdo->query("SELECT u.id, u.firstname, u.lastname, u.email FROM users u INNER JOIN roles r ON r.id=u.role_id WHERE r.name='Manager' AND u.active=1 ORDER BY u.lastname,u.firstname")->fetchAll(PDO::FETCH_ASSOC);
$form = ['name'=>'', 'manager_id'=>'', 'active'=>1];
$errors = [];
if ($isEdit) {
    $stmt = $pdo->prepare('SELECT id,name,manager_id,active FROM groups_company WHERE id=:id LIMIT 1');
    $stmt->execute(['id'=>$id]);
    $existing = $stmt->fetch(PDO::FETCH_ASSOC);
    if (!$existing) { http_response_code(404); exit($h(t('groups.form.not_found'))); }
    $form = $existing;
}
$usersStmt = $pdo->prepare(
    'SELECT u.id, u.firstname, u.lastname, u.username, u.active, u.group_id, r.name AS role_name
     FROM users u INNER JOIN roles r ON r.id=u.role_id
     WHERE u.group_id IS NULL OR u.group_id = :group_id
     ORDER BY CASE WHEN u.group_id = :group_id2 THEN 0 ELSE 1 END, u.lastname, u.firstname'
);
$usersStmt->execute(['group_id'=>$id ?: 0,'group_id2'=>$id ?: 0]);
$candidates = $usersStmt->fetchAll(PDO::FETCH_ASSOC);
$selected = [];
foreach ($candidates as $candidate) {
    if ($isEdit && (int) ($candidate['group_id'] ?? 0) === $id) $selected[] = (int) $candidate['id'];
}
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        $errors[] = t('groups.form.expired');
    }
    $form['name'] = trim((string) ($_POST['name'] ?? ''));
    $form['manager_id'] = (int) ($_POST['manager_id'] ?? 0);
    $form['active'] = isset($_POST['active']) ? 1 : 0;
    $rawIds = $_POST['member_ids'] ?? [];
    if (!is_array($rawIds)) { $rawIds = []; $errors[] = t('groups.form.invalid_members'); }
    if (count($rawIds) > 5000) $errors[] = t('groups.form.invalid_members');
    $selected = [];
    foreach ($rawIds as $value) {
        if (!is_scalar($value) || !ctype_digit((string) $value) || (int) $value < 1) {
            $errors[] = t('groups.form.invalid_members');
            continue;
        }
        $selected[] = (int) $value;
    }
    $selected = array_values(array_unique($selected));
    $allowed = array_map(static fn(array $row): int => (int) $row['id'], $candidates);
    if (array_diff($selected, $allowed)) $errors[] = t('groups.form.invalid_members');
    if (mb_strlen($form['name']) < 2 || mb_strlen($form['name']) > 100) $errors[] = t('groups.form.invalid_name');
    if (!in_array($form['manager_id'], array_map(static fn(array $m): int => (int) $m['id'], $managers), true)) {
        $errors[] = t('groups.form.invalid_manager');
    }
    $check = $pdo->prepare('SELECT id FROM groups_company WHERE name=:name AND id<>:id LIMIT 1');
    $check->execute(['name'=>$form['name'], 'id'=>$id]);
    if ($check->fetchColumn()) $errors[] = t('groups.form.duplicate_name');
    if (!$errors) {
        try {
            $pdo->beginTransaction();
            if ($isEdit) {
                $stmt = $pdo->prepare('UPDATE groups_company SET name=:name,manager_id=:manager_id,active=:active WHERE id=:id');
                $stmt->execute(['name'=>$form['name'],'manager_id'=>$form['manager_id'],'active'=>$form['active'],'id'=>$id]);
                $groupId = $id;
            } else {
                $stmt = \App\Database\SqlDialect::prepareInsert($pdo, 'INSERT INTO groups_company(name,manager_id,active) VALUES(:name,:manager_id,:active)');
                $stmt->execute(['name'=>$form['name'],'manager_id'=>$form['manager_id'],'active'=>$form['active']]);
                $groupId = \App\Database\SqlDialect::insertedId($pdo, $stmt);
            }
            // Only remove users who belonged to THIS group. Another group's
            // membership is never changed by this form.
            if ($isEdit) {
                if ($selected) {
                    $placeholders = implode(',', array_fill(0, count($selected), '?'));
                    $remove = $pdo->prepare("UPDATE users SET group_id=NULL WHERE group_id=? AND id NOT IN ($placeholders)");
                    $remove->execute(array_merge([$groupId], $selected));
                } else {
                    $remove = $pdo->prepare('UPDATE users SET group_id=NULL WHERE group_id=?');
                    $remove->execute([$groupId]);
                }
            }
            $assign = $pdo->prepare('UPDATE users SET group_id=:new_group WHERE id=:user_id AND (group_id IS NULL OR group_id=:current_group)');
            $validate = $pdo->prepare('SELECT group_id FROM users WHERE id=:uid FOR UPDATE');
            foreach ($selected as $memberId) {
                $validate->execute(['uid'=>$memberId]);
                $current = $validate->fetchColumn();
                if ($current === false || ($current !== null && (int)$current !== $groupId)) {
                    throw new RuntimeException('Member assignment conflict');
                }
                $assign->execute(['new_group'=>$groupId,'user_id'=>$memberId,'current_group'=>$groupId]);
            }
            $auditService->log((int)$user['id'], $isEdit ? 'group_updated' : 'group_created',
                'group', $groupId, ['name'=>$form['name'], 'member_count'=>count($selected)]);
            $pdo->commit();
            $_SESSION['flash_success'] = t($isEdit ? 'groups.form.saved' : 'groups.form.created');
            header('Location: admin-groups.php');
            exit;
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            error_log('[TicketFlow] Group editor: '.$e->getMessage());
            $errors[] = t('groups.form.save_failed');
        }
    }
}
require __DIR__ . '/../templates/shared/header.php';
?>
<section class="page-heading group-form-heading page-heading-enhanced tf-admin-edit-heading">
  <div><span class="badge"><i class="fa-solid fa-people-group"></i> <?= $h(t('common.administration')) ?></span>
    <h1><?= $h($pageTitle) ?></h1><p><?= $h(t('groups.form.manager_required')) ?></p></div>
  <a class="btn secondary" href="admin-groups.php"><i class="fa-solid fa-arrow-left"></i> <?= $h(t('groups.form.back')) ?></a>
</section>
<?php if (!$managers): ?><div class="alert warning" role="alert"><?= $h(t('groups.form.no_managers')) ?></div><?php endif; ?>
<?php if ($errors): ?><div class="alert error" role="alert"><strong><?= $h(t('groups.form.errors')) ?></strong>
<ul><?php foreach (array_unique($errors) as $error): ?><li><?= $h($error) ?></li><?php endforeach; ?></ul></div><?php endif; ?>
<form method="post" class="tf-group-bulk-form" autocomplete="off">
  <input type="hidden" name="csrf_token" value="<?= $h($csrf->token()) ?>">
  <?php if ($isEdit): ?><input type="hidden" name="id" value="<?= $id ?>"><?php endif; ?>
  <div class="tf-group-bulk-layout">
    <section class="panel tf-admin-edit-panel tf-group-editor-main">
      <div class="form-section-heading"><span class="form-section-icon"><i class="fa-solid fa-people-group"></i></span>
        <div><h2><?= $h(t('groups.form.information')) ?></h2><p><?= $h(t('groups.form.description')) ?></p></div></div>
      <div class="tf-group-editor-fields">
        <div class="field"><label for="name"><?= $h(t('groups.form.name')) ?> *</label>
          <input id="name" name="name" maxlength="100" required value="<?= $h($form['name']) ?>" placeholder="<?= $h(t('groups.form.name_example')) ?>"></div>
        <div class="field"><label for="manager_id"><?= $h(t('groups.form.manager')) ?> *</label>
          <select id="manager_id" name="manager_id" required>
            <option value=""><?= $h(t('groups.form.choose_manager')) ?></option>
            <?php foreach($managers as $manager): ?>
              <option value="<?= (int)$manager['id'] ?>" <?= (int)$form['manager_id']===(int)$manager['id']?'selected':'' ?>><?= $h($manager['firstname'].' '.$manager['lastname']) ?></option>
            <?php endforeach; ?>
          </select><small><?= $h(t('groups.form.manager_hint')) ?></small>
        </div>
        <label class="tf-group-active-toggle"><input type="checkbox" name="active" value="1" <?= !empty($form['active'])?'checked':'' ?>>
          <span><?= $h(t('groups.form.active')) ?></span></label>
      </div>
      <div class="tf-admin-edit-actions tf-group-form-footer">
        <a class="btn ghost" href="admin-groups.php"><?= $h(t('groups.form.cancel')) ?></a>
        <button class="btn primary" type="submit" <?= !$managers?'disabled':'' ?>><i class="fa-solid fa-floppy-disk"></i> <?= $h(t($isEdit?'groups.form.save':'groups.form.create')) ?></button>
      </div>
    </section>
    <aside class="panel tf-group-member-panel" aria-label="<?= $h(t('groups.form.members')) ?>">
      <div class="tf-group-member-head"><div><h2><?= $h(t('groups.form.members')) ?></h2><p><?= $h(t('groups.form.members_help')) ?></p></div>
        <strong class="tf-group-member-count" id="tf-group-count"><?= count($selected) ?></strong></div>
      <label class="tf-group-member-search-label" for="tf-group-member-search"><?= $h(t('groups.form.search')) ?></label>
      <input id="tf-group-member-search" class="tf-group-member-search" type="search" autocomplete="off" placeholder="<?= $h(t('groups.form.search_placeholder')) ?>">
      <div class="tf-group-member-controls">
        <button class="btn small secondary" type="button" id="tf-group-select-visible"><?= $h(t('groups.form.select_visible')) ?></button>
        <button class="btn small ghost" type="button" id="tf-group-clear-visible"><?= $h(t('groups.form.clear_visible')) ?></button>
      </div>
      <div class="tf-group-member-list" id="tf-group-member-list">
        <?php foreach ($candidates as $candidate):
          $mid=(int)$candidate['id']; $full=trim($candidate['firstname'].' '.$candidate['lastname']); ?>
          <label class="tf-group-member-row" data-search="<?= $h(mb_strtolower($full.' '.$candidate['username'].' '.$candidate['role_name'])) ?>">
            <input type="checkbox" name="member_ids[]" value="<?= $mid ?>" <?= in_array($mid,$selected,true)?'checked':'' ?>>
            <span class="tf-group-member-avatar" aria-hidden="true"><?= $h(mb_strtoupper(mb_substr($candidate['firstname'],0,1).mb_substr($candidate['lastname'],0,1))) ?></span>
            <span class="tf-group-member-name"><strong><?= $h($full) ?></strong><small><?= $h($candidate['username'].' · '.$candidate['role_name']) ?></small></span>
            <?php if (!(int)$candidate['active']): ?><span class="tf-group-member-inactive"><?= $h(t('common.inactive')) ?></span><?php endif; ?>
          </label>
        <?php endforeach; ?>
        <?php if (!$candidates): ?><p class="muted"><?= $h(t('groups.form.no_candidates')) ?></p><?php endif; ?>
      </div>
      <p class="tf-group-member-foot"><?= $h(t('groups.form.other_group_notice')) ?></p>
    </aside>
  </div>
</form>
<script>
(() => {
  const box=document.getElementById('tf-group-member-list');
  const search=document.getElementById('tf-group-member-search');
  const count=document.getElementById('tf-group-count');
  if(!box||!search||!count)return;
  const rows=[...box.querySelectorAll('.tf-group-member-row')];
  const refresh=()=>{
    count.textContent=String(box.querySelectorAll('input[type="checkbox"]:checked').length);
    const query=search.value.trim().toLocaleLowerCase();
    rows.forEach(row=>{row.hidden=!!query&&!row.dataset.search.includes(query);});
  };
  search.addEventListener('input',refresh);
  box.addEventListener('change',refresh);
  for(const [id,checked] of [['tf-group-select-visible',true],['tf-group-clear-visible',false]]){
    document.getElementById(id)?.addEventListener('click',()=>{
      rows.filter(row=>!row.hidden).forEach(row=>{row.querySelector('input').checked=checked;});
      refresh();
    });
  }
  refresh();
})();
</script>
<?php require __DIR__.'/../templates/shared/footer.php'; ?>
