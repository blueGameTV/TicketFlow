<?php
declare(strict_types=1);

require_once __DIR__ . '/../src/bootstrap.php';

$auth->requireRole('Administrateur');
$format = strtolower((string) ($_GET['format'] ?? 'csv'));
if (!in_array($format, ['csv', 'xlsx'], true)) {
    http_response_code(400);
    header('Content-Type: text/plain; charset=utf-8');
    exit('Unsupported export format.');
}

// A single, read-only dataset for both formats. No private user details
// (e-mail addresses or account identifiers) are exported.
$statement = $pdo->query(
    'SELECT g.id, g.name, g.active, g.created_at,
            m.firstname AS manager_firstname, m.lastname AS manager_lastname,
            COUNT(DISTINCT u.id) AS member_count
     FROM groups_company g
     LEFT JOIN users m ON m.id = g.manager_id
     LEFT JOIN users u ON u.group_id = g.id
     GROUP BY g.id, g.name, g.active, g.created_at, m.firstname, m.lastname
     ORDER BY g.name ASC'
);
$groups = $statement->fetchAll(PDO::FETCH_ASSOC);
$en = str_starts_with(strtolower((string) $translator->locale()), 'en');
$headers = $en
    ? ['ID', 'Group', 'Manager', 'Members', 'Status', 'Created']
    : ['ID', 'Groupe', 'Manager', 'Membres', 'Statut', 'Création'];
$rows = [];
foreach ($groups as $group) {
    $manager = trim((string) ($group['manager_firstname'] ?? '') . ' ' . (string) ($group['manager_lastname'] ?? ''));
    $rows[] = [
        (int) $group['id'],
        (string) $group['name'],
        $manager,
        (int) $group['member_count'],
        ((int) $group['active'] === 1) ? ($en ? 'Active' : 'Actif') : ($en ? 'Inactive' : 'Inactif'),
        substr((string) $group['created_at'], 0, 10),
    ];
}
$filename = 'ticketflow-groups-' . date('Y-m-d');
if ($format === 'xlsx') {
    try {
        $path = $excelExportService->createXlsx($en ? 'Groups' : 'Groupes', $headers, $rows);
        $auditService->log((int) $auth->id(), 'groups_exported', 'group', 0, ['format' => 'xlsx', 'rows' => count($rows)]);
        $excelExportService->sendDownload($path, $filename . '.xlsx');
    } catch (Throwable $e) {
        error_log('[TicketFlow] Group export XLSX failed: ' . $e->getMessage());
        http_response_code(500);
        header('Content-Type: text/plain; charset=utf-8');
        exit($en ? 'Excel export could not be generated.' : "L'export Excel n'a pas pu être généré.");
    }
}

$auditService->log((int) $auth->id(), 'groups_exported', 'group', 0, ['format' => 'csv', 'rows' => count($rows)]);
while (ob_get_level() > 0) ob_end_clean();
header('Content-Type: text/csv; charset=utf-8');
header('Content-Disposition: attachment; filename="' . $filename . '.csv"');
header('Cache-Control: private, no-store');
header('X-Content-Type-Options: nosniff');
$out = fopen('php://output', 'wb');
if (!$out) exit;
// BOM lets Excel detect UTF-8. Prefix potentially executable spreadsheet
// cells to prevent formula injection in both LibreOffice and Excel.
fwrite($out, "\xEF\xBB\xBF");
fputcsv($out, $headers, ';', '"', '');
foreach ($rows as $row) {
    $safe = array_map(static function (mixed $value): string {
        $cell = (string) $value;
        return preg_match('/^[\\s]*[=+@\\-]/u', $cell) ? "'" . $cell : $cell;
    }, $row);
    fputcsv($out, $safe, ';', '"', '');
}
fclose($out);
exit;
