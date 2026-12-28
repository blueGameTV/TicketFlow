<?php

declare(strict_types=1);

namespace App\Security;

use PDO;

/**
 * DEV5: rate-limit authentication with the existing login_attempts table.
 * This class does not create tables, change passwords, or trust client-supplied headers.
 */
final class LoginRateLimiter
{
    private const WINDOW_MINUTES = 15;
    private const MAX_IP_FAILURES = 25;
    private const MAX_IDENTIFIER_FAILURES = 8;

    public function __construct(private PDO $pdo)
    {
    }

    /** Generic result, independent of whether the account exists. */
    public function blocked(string $identifier, string $ip): bool
    {
        $stmt = $this->pdo->prepare(
            'SELECT COUNT(*) FROM login_attempts
             WHERE success = 0 AND created_at >= ' . \App\Database\SqlDialect::forPdo($this->pdo)->dateOffset("NOW()", 15, 'MINUTE', true) . '
             AND ip_address = :ip'
        );
        $stmt->execute(['ip' => $ip]);
        if ((int) $stmt->fetchColumn() >= self::MAX_IP_FAILURES) {
            return true;
        }

        $stmt = $this->pdo->prepare(
            'SELECT COUNT(*) FROM login_attempts
             WHERE success = 0 AND created_at >= ' . \App\Database\SqlDialect::forPdo($this->pdo)->dateOffset("NOW()", 15, 'MINUTE', true) . '
             AND email = :identifier'
        );
        $stmt->execute(['identifier' => $identifier]);
        return (int) $stmt->fetchColumn() >= self::MAX_IDENTIFIER_FAILURES;
    }

    public static function limits(): array
    {
        return [
            'window_minutes' => self::WINDOW_MINUTES,
            'max_ip_failures' => self::MAX_IP_FAILURES,
            'max_identifier_failures' => self::MAX_IDENTIFIER_FAILURES,
        ];
    }
}
