<?php

declare(strict_types=1);

require_once __DIR__ . '/../../src/bootstrap.php';

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store, private, max-age=0');
header('X-Content-Type-Options: nosniff');

function presenceResponse(int $status, array $data): never
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

// Ne jamais retourner de page HTML de connexion dans une requête JSON.
if (!$auth->check()) {
    presenceResponse(401, ['ok' => false, 'error' => 'Session expirée.']);
}
$user = $auth->user();

// TF_V140_FIX6: politique d'organisation — aucun accès à la présence désactivée.
require_once __DIR__ . '/../../src/Security/ServiceSecurityPolicy.php';
if (\App\Security\ServiceSecurityPolicy::get($pdo, 'security_ticket_presence_enabled', '1') !== '1') {
    presenceResponse(200, ['ok' => true, 'viewers' => [], 'disabled' => true]);
}

$number = trim((string) ($_POST['number'] ?? $_GET['number'] ?? ''));
if ($number === '' || strlen($number) > 40) {
    presenceResponse(400, ['ok' => false, 'error' => 'Référence invalide.']);
}

$ticketStmt = $pdo->prepare(
    'SELECT t.id, t.requester_id, t.ticket_number
     FROM tickets t WHERE t.ticket_number = :number AND t.deleted_at IS NULL LIMIT 1'
);
$ticketStmt->execute(['number' => $number]);
$ticket = $ticketStmt->fetch(PDO::FETCH_ASSOC);
if (!$ticket || !$ticketService->canView($ticket, $user)) {
    presenceResponse(403, ['ok' => false, 'error' => 'Accès refusé.']);
}

$ticketId = (int) $ticket['id'];
$userId = (int) $user['id'];
$role = (string) $user['role'];
$isRequester = $userId === (int) $ticket['requester_id'];
$staffRoles = ['IT', 'Manager', 'Administrateur'];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!$csrf->validate($_POST['csrf_token'] ?? null)) {
        presenceResponse(403, ['ok' => false, 'error' => 'Formulaire expiré.']);
    }
    $token = (string) ($_POST['tab_token'] ?? '');
    if (!preg_match('/\A[a-f0-9]{32}\z/D', $token)) {
        presenceResponse(400, ['ok' => false, 'error' => 'Identifiant d’onglet invalide.']);
    }
    $action = (string) ($_POST['action'] ?? 'heartbeat');
    if ($action === 'heartbeat') {
        $stmt = $pdo->prepare(
            'INSERT INTO ticket_view_presence(ticket_id,user_id,tab_token,last_seen_at)
             VALUES (:ticket,:user,:token,' . \App\Database\SqlDialect::forPdo($pdo)->nowMicroseconds() . ') ' . \App\Database\SqlDialect::forPdo($pdo)->upsert(['ticket_id', 'user_id', 'tab_token'], ['last_seen_at'])
        );
        $stmt->execute(['ticket' => $ticketId, 'user' => $userId, 'token' => $token]);
    } elseif ($action === 'leave') {
        $stmt = $pdo->prepare(
            'DELETE FROM ticket_view_presence
             WHERE ticket_id = :ticket AND user_id = :user AND tab_token = :token'
        );
        $stmt->execute(['ticket' => $ticketId, 'user' => $userId, 'token' => $token]);
        presenceResponse(200, ['ok' => true]);
    } else {
        presenceResponse(400, ['ok' => false, 'error' => 'Action invalide.']);
    }
} elseif ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    header('Allow: GET, POST');
    presenceResponse(405, ['ok' => false]);
}

// Pas d’historique permanent : ignorer les onglets silencieux depuis plus de 45 secondes.
// Le nombre de lignes est plafonné par ticket; un nettoyage périodique global
// pourra être ajouté au cron lors de la finalisation DEV12.
$allowed = $isRequester ? "AND r.name IN ('IT','Manager','Administrateur')"
    : "AND (p.user_id = :requester OR r.name IN ('IT','Manager','Administrateur'))";
$sql = 'SELECT p.user_id, u.firstname, u.lastname, r.name AS role_name, MAX(p.last_seen_at) AS recent
        FROM ticket_view_presence p
        INNER JOIN users u ON u.id = p.user_id AND u.active = 1
        INNER JOIN roles r ON r.id = u.role_id
        WHERE p.ticket_id = :ticket
          AND p.user_id <> :viewer
          AND p.last_seen_at >= ' . \App\Database\SqlDialect::forPdo($pdo)->dateOffset("NOW(6)", 45, 'SECOND', true) . ' '
        . $allowed . '
        GROUP BY p.user_id, u.firstname, u.lastname, r.name
        ORDER BY recent DESC LIMIT 50';
$stmt = $pdo->prepare($sql);
$params = ['ticket' => $ticketId, 'viewer' => $userId];
if (!$isRequester) {
    $params['requester'] = (int) $ticket['requester_id'];
}
$stmt->execute($params);
$people = [];
foreach ($stmt->fetchAll(PDO::FETCH_ASSOC) as $person) {
    $personId = (int) $person['user_id'];
    $label = $personId === (int) $ticket['requester_id'] ? 'Demandeur' : match ($person['role_name']) {
        'IT' => 'Support IT',
        'Manager' => 'Manageur',
        'Administrateur' => 'Administrateur',
        default => 'Utilisateur',
    };
    $people[] = [
        'name' => trim((string) $person['firstname'] . ' ' . (string) $person['lastname']),
        'role' => $label,
    ];
}
presenceResponse(200, ['ok' => true, 'viewers' => $people]);
