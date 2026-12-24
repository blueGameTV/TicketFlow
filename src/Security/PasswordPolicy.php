<?php

declare(strict_types=1);

namespace App\Security;

/** Politique uniforme de création / changement de mot de passe TicketFlow DEV4. */
final class PasswordPolicy
{
    public const REQUIREMENTS = '12 caractères minimum, une majuscule, une minuscule, un chiffre et un symbole.';

    // TICKETFLOW_FIX8_PASSWORD_POLICY: the policy applies to all DEV4 flows.
    private static function complexRequired(): bool
    {
        $pdo = $GLOBALS['pdo'] ?? null;
        if (!$pdo instanceof \PDO) return true; // Fail closed on missing DB/bootstrap.
        try {
            require_once __DIR__ . '/ServiceSecurityPolicy.php';
            return ServiceSecurityPolicy::get($pdo, 'security_password_complexity_required', '1') !== '0';
        } catch (\Throwable) { return true; }
    }

    public static function valid(string $password): bool
    {
        return strlen($password) >= 12
            && strlen($password) <= 4096
            && (!self::complexRequired() || ((bool) preg_match('/[A-Z]/', $password)
            && (bool) preg_match('/[a-z]/', $password)
            && (bool) preg_match('/[0-9]/', $password)
            && (bool) preg_match('/[^A-Za-z0-9]/', $password)));
    }

    public static function error(): string
    {
        return self::complexRequired() ? 'Le mot de passe doit contenir au moins ' . self::REQUIREMENTS : 'Le mot de passe doit contenir au minimum 12 caractères.';
    }
}
