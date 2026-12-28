<?php
/** TicketFlow FIX7 — export filtered audit logs. Restricted to Administrateur. */
declare(strict_types=1);
require_once __DIR__ . '/../src/bootstrap.php';
$auth->requireRole('Administrateur');
$user = $auth->user();
if ($_SERVER['REQUEST_METHOD'] !== 'GET') { http_response_code(405); exit; }
$q = trim((string)($_GET['q'] ?? ''));
$action = trim((string)($_GET['action'] ?? ''));
$from = trim((string)($_GET['from'] ?? ''));
$to = trim((string)($_GET['to'] ?? ''));
$validDate = static function (string $value): bool {
    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
    return $date !== false && $date->format('Y-m-d') === $value;
};
if (!$validDate($from)) $from = '';
if (!$validDate($to)) $to = '';
$where = ' WHERE 1=1';
$params = [];
if ($q !== '') {
    $term = '%' . mb_substr($q, 0, 150) . '%';
    $where .= ' AND (u.email ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :e OR u.firstname ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :f OR u.lastname ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :l OR ' . \App\Database\SqlDialect::forPdo($pdo)->castText('a.entity_id') . ' ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :n OR a.details ' . \App\Database\SqlDialect::forPdo($pdo)->likeOperator() . ' :d)';
    $params += ['e'=>$term,'f'=>$term,'l'=>$term,'n'=>$term,'d'=>$term];
}
if ($action !== '') { $where .= ' AND a.action=:a'; $params['a'] = mb_substr($action, 0, 150); }
if ($from !== '') { $where .= ' AND a.created_at >= :dtf'; $params['dtf'] = $from . ' 00:00:00'; }
if ($to !== '') { $where .= ' AND a.created_at < ' . \App\Database\SqlDialect::forPdo($pdo)->dateOffset(":dtt", 1, 'DAY') . ''; $params['dtt'] = $to; }
$sql = 'SELECT a.*, CONCAT(u.firstname,\' \',u.lastname) AS user_name,u.email FROM audit_logs a LEFT JOIN users u ON u.id=a.user_id' . $where . ' ORDER BY a.created_at DESC,a.id DESC LIMIT 10000';
$st = $pdo->prepare($sql);
$st->execute($params);
header('Content-Type: text/csv; charset=utf-8');
header('Content-Disposition: attachment; filename="ticketflow-audit-' . date('Ymd-His') . '.csv"');
header('Cache-Control: no-store');
$out = fopen('php://output', 'wb');
fwrite($out, "\xEF\xBB\xBF");
fputcsv($out, ['Date','Action','Utilisateur','Email','Type cible','ID cible','Adresse IP','Détails'], ';');
$cell = static function ($value): string {
    $str = str_replace(["\r", "\n"], ' ', (string)($value ?? ''));
    return preg_match('/^\s*[=+@\-\t]/u', $str) ? "'" . $str : $str;
};
while ($row = $st->fetch(PDO::FETCH_ASSOC)) {
    fputcsv($out, array_map($cell, [$row['created_at'] ?? '',$row['action'] ?? '',$row['user_name'] ?? '',$row['email'] ?? '',$row['entity_type'] ?? '',$row['entity_id'] ?? '',$row['ip_address'] ?? '',$row['details'] ?? '']), ';');
}
fclose($out);
