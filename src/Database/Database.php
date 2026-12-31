<?php

declare(strict_types=1);

namespace App\Database;

use App\Support\TechnicalException;
use PDO;
use PDOException;
use InvalidArgumentException;

require_once __DIR__ . '/../Support/TechnicalException.php';
require_once __DIR__ . '/SqlDialect.php';

final class Database
{
    private PDO $pdo;

    public function __construct(#[\SensitiveParameter] array $config, ?int $timeout = null)
    {
        $dsn = self::dsn($config);
        $options = [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ];
        if ($timeout !== null && self::engine($config) === 'mariadb') {
            $options[PDO::ATTR_TIMEOUT] = $timeout;
        }

        try {
            $this->pdo = new PDO($dsn, (string) ($config['user'] ?? ''), (string) ($config['password'] ?? ''), $options);
            if (self::engine($config) === 'postgresql') {
                $this->pdo->exec("SET client_encoding TO 'UTF8'");
            }
        } catch (PDOException) {
            // Do not attach the PDO exception: its trace or driver message can contain connection details.
            throw new TechnicalException('TE-002', 'Connexion à la base de données impossible.');
        }
    }

    /** Old configurations without an engine always remain on MariaDB. */
    public static function engine(#[\SensitiveParameter] array $config): string
    {
        $engine = $config['engine'] ?? 'mariadb';
        if (!is_string($engine)) {
            throw new InvalidArgumentException('Moteur de base de données invalide.');
        }

        return match (strtolower(trim($engine))) {
            'mariadb', 'mysql' => 'mariadb',
            'postgresql', 'pgsql' => 'postgresql',
            default => throw new InvalidArgumentException('Moteur de base de données non pris en charge.'),
        };
    }

    public static function driver(#[\SensitiveParameter] array $config): string
    {
        return self::engine($config) === 'mariadb' ? 'mysql' : 'pgsql';
    }

    /** Build the DSN separately from credentials; never interpolate an unvalidated DSN component. */
    public static function dsn(#[\SensitiveParameter] array $config): string
    {
        $driver = self::driver($config);
        $host = self::dsnPart($config['host'] ?? '127.0.0.1');
        $name = self::dsnPart($config['name'] ?? 'ticketflow');
        $port = filter_var($config['port'] ?? ($driver === 'mysql' ? 3306 : 5432), FILTER_VALIDATE_INT, [
            'options' => ['min_range' => 1, 'max_range' => 65535],
        ]);
        if ($port === false) {
            throw new InvalidArgumentException('Port de base de données invalide.');
        }

        $dsn = sprintf('%s:host=%s;port=%d;dbname=%s', $driver, $host, $port, $name);
        if ($driver === 'mysql') {
            $charset = $config['charset'] ?? 'utf8mb4';
            if (!is_string($charset) || !preg_match('/\A[a-zA-Z0-9_]+\z/', $charset)) {
                throw new InvalidArgumentException('Encodage de base de données invalide.');
            }
            $dsn .= ';charset=' . $charset;
        }
        return $dsn;
    }

    private static function dsnPart(mixed $value): string
    {
        // Prevent DSN parameter injection while supporting DNS, IP and socket paths.
        if (!is_string($value) || !preg_match('/\A[a-zA-Z0-9_.:\/\-\[\]]+\z/', $value)) {
            throw new InvalidArgumentException('Paramètre de connexion à la base de données invalide.');
        }
        return $value;
    }

    public function pdo(): PDO
    {
        return $this->pdo;
    }
}
