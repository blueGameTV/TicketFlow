<?php
/** TicketFlow V1.4.0 — enterprise policy */
declare(strict_types=1);
namespace App\Security;
use PDO;
final class ServiceSecurityPolicy {
    public static function get(PDO $pdo, string $key, string $default): string {
        $stmt = $pdo->prepare('SELECT setting_value FROM app_settings WHERE setting_key=:key LIMIT 1');
        $stmt->execute(['key'=>$key]);
        $value = $stmt->fetchColumn();
        return $value === false ? $default : (string)$value;
    }
    public static function mfaRequired(PDO $pdo): bool {
        return self::get($pdo,'security_mfa_required','0') === '1';
    }
    public static function mfaRequiredForUser(PDO $pdo, array $user): bool {
        if (self::mfaRequired($pdo)) return true;
        // Admin-only per-account switch. Read it directly from the database
        // so an already-open session cannot bypass a newly enabled policy.
        $id = (int)($user['id'] ?? 0);
        if ($id > 0) {
            $stmt = $pdo->prepare('SELECT mfa_required FROM users WHERE id=:uid LIMIT 1');
            $stmt->execute(['uid' => $id]);
            if ((int)$stmt->fetchColumn() === 1) return true;
        }
        $role = (string)($user['role'] ?? '');
        $byRole = ['Administrateur'=>'security_mfa_required_admin','IT'=>'security_mfa_required_it','Manager'=>'security_mfa_required_manager'];
        return isset($byRole[$role]) && self::get($pdo,$byRole[$role],'0') === '1';
    }
    public static function canDisableMfa(PDO $pdo): bool {
        $user = (array)($_SESSION['auth_user'] ?? []);
        return !self::mfaRequiredForUser($pdo, $user) && self::get($pdo,'security_mfa_self_disable','1') === '1';
    }
    public static function passwordMaxAgeDays(PDO $pdo): int {
        $days = (int) self::get($pdo,'security_password_max_age_days','0');
        return $days >= 1 && $days <= 365 ? $days : 0;
    }
}
