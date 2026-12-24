<?php

declare(strict_types=1);

namespace App\Security;

use PDO;
use Throwable;

/** DEV6: Configuration globale du délai d'inactivité, lue côté serveur. */
final class SessionTimeout
{
    public const DEFAULT_MINUTES = 30;
    public const MIN_MINUTES = 5;
    public const MAX_MINUTES = 480;

    private static ?int $cachedMinutes = null;

    public static function minutes(PDO $pdo): int
    {
        if (self::$cachedMinutes !== null) {
            return self::$cachedMinutes;
        }
        try {
            $stmt = $pdo->prepare('SELECT setting_value FROM app_settings WHERE setting_key = :setting_key LIMIT 1');
            $stmt->execute(['setting_key' => 'session_idle_minutes']);
            $raw = $stmt->fetchColumn();
            if ($raw === false || !is_string($raw) || !preg_match('/^[0-9]{1,3}$/D', $raw)) {
                return self::$cachedMinutes = self::DEFAULT_MINUTES;
            }
            $value = (int) $raw;
            if ($value < self::MIN_MINUTES || $value > self::MAX_MINUTES) {
                return self::$cachedMinutes = self::DEFAULT_MINUTES;
            }
            return self::$cachedMinutes = $value;
        } catch (Throwable) {
            // En cas d'indisponibilité des paramètres, comportement restrictif par défaut.
            return self::$cachedMinutes = self::DEFAULT_MINUTES;
        }
    }

    public static function seconds(PDO $pdo): int
    {
        return self::minutes($pdo) * 60;
    }
}
