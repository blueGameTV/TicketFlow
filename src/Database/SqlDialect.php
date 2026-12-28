<?php

declare(strict_types=1);

namespace App\Database;

use InvalidArgumentException;
use PDO;
use PDOException;
use PDOStatement;
use RuntimeException;

/**
 * Explicit helpers for SQL fragments that cannot be shared between engines.
 * Only application-controlled identifiers/expressions belong in SQL fragments;
 * user values must still be passed to prepared statements.
 */
final class SqlDialect
{
    public function __construct(private readonly string $driver)
    {
        if (!in_array($driver, ['mysql', 'pgsql'], true)) {
            throw new InvalidArgumentException('Pilote SQL non pris en charge.');
        }
    }

    public static function forPdo(PDO $pdo): self
    {
        return new self((string) $pdo->getAttribute(PDO::ATTR_DRIVER_NAME));
    }

    public function isPostgreSQL(): bool
    {
        return $this->driver === 'pgsql';
    }

    private static function identifier(string $value): string
    {
        if (!preg_match('/\A[a-z_][a-z0-9_]*\z/i', $value)) {
            throw new InvalidArgumentException('Identifiant SQL invalide.');
        }
        return $value;
    }

    /** An UPSERT's keys and columns must come from the schema, not request data. */
    public function upsert(array $keys, array $columns, array $assignments = []): string
    {
        if ($keys === [] || ($columns === [] && $assignments === [])) {
            throw new InvalidArgumentException('UPSERT incomplet.');
        }
        $keys = array_map(self::identifier(...), $keys);
        $updates = [];
        foreach ($columns as $column) {
            $column = self::identifier($column);
            $updates[] = $column . '=' . ($this->isPostgreSQL() ? 'EXCLUDED.' . $column : 'VALUES(' . $column . ')');
        }
        // Constants only. More complex expressions should have a dedicated helper.
        foreach ($assignments as $column => $value) {
            $column = self::identifier($column);
            if ($value !== null && !is_int($value)) {
                throw new InvalidArgumentException('Valeur constante UPSERT invalide.');
            }
            $updates[] = $column . '=' . ($value === null ? 'NULL' : (string) $value);
        }
        $prefix = $this->isPostgreSQL()
            ? 'ON CONFLICT (' . implode(', ', $keys) . ') DO UPDATE SET '
            : 'ON DUPLICATE KEY UPDATE ';
        return $prefix . implode(', ', $updates);
    }

    /** Preserve native prepared parameters for time offsets. */
    public function dateOffset(string $base, int|string $amount, string $unit, bool $subtract = false): string
    {
        $unit = strtoupper($unit);
        if (!in_array($unit, ['SECOND', 'MINUTE', 'HOUR', 'DAY'], true)
            || !(in_array($base, ['NOW()', 'NOW(6)'], true) || preg_match('/\A:[a-z_][a-z0-9_]*\z/i', $base))
            || (is_int($amount) ? $amount < 0 : !preg_match('/\A:[a-z_][a-z0-9_]*\z/i', $amount))) {
            throw new InvalidArgumentException('Intervalle SQL invalide.');
        }
        if (!$this->isPostgreSQL()) {
            return ($subtract ? 'DATE_SUB' : 'DATE_ADD') . "($base, INTERVAL $amount $unit)";
        }
        $timestamp = str_starts_with($base, ':') ? 'CAST(' . $base . ' AS timestamp)' : 'statement_timestamp()';
        $quantity = is_int($amount) ? (string) $amount : 'CAST(' . $amount . ' AS bigint)';
        return '(' . $timestamp . ($subtract ? ' - ' : ' + ') . '(' . $quantity . " * INTERVAL '1 " . strtolower($unit) . "'))";
    }

    public function nowMicroseconds(): string
    {
        return $this->isPostgreSQL() ? 'statement_timestamp()' : 'NOW(6)';
    }

    /** Minutes truncated toward zero on both engines. Expressions are fixed SQL column names. */
    public function minutesBetween(string $start, string $end): string
    {
        foreach ([$start, $end] as $column) {
            foreach (explode('.', $column) as $part) {
                self::identifier($part);
            }
        }
        return $this->isPostgreSQL()
            ? "TRUNC(EXTRACT(EPOCH FROM ($end - $start)) / 60)"
            : "TIMESTAMPDIFF(MINUTE, $start, $end)";
    }

    public function likeOperator(): string
    {
        // MariaDB retains its configured collation; PostgreSQL ILIKE preserves case-insensitive search.
        return $this->isPostgreSQL() ? 'ILIKE' : 'LIKE';
    }

    public function castText(string $column): string
    {
        foreach (explode('.', $column) as $part) {
            self::identifier($part);
        }
        return 'CAST(' . $column . ($this->isPostgreSQL() ? ' AS text)' : ' AS CHAR)');
    }

    /** Return the generated ID from the same statement on PostgreSQL, never from MAX(id). */
    public static function prepareInsert(PDO $pdo, string $sql): PDOStatement
    {
        if (self::forPdo($pdo)->isPostgreSQL()) {
            $sql .= ' RETURNING id';
        }
        return $pdo->prepare($sql);
    }

    public static function insertedId(PDO $pdo, PDOStatement $stmt): int
    {
        if (self::forPdo($pdo)->isPostgreSQL()) {
            $id = $stmt->fetchColumn();
            $stmt->closeCursor();
        } else {
            $id = $pdo->lastInsertId();
        }
        if ($id === false || !ctype_digit((string) $id) || (int) $id < 1) {
            throw new RuntimeException('La base de données n’a pas retourné un identifiant valide.');
        }
        return (int) $id;
    }

    public static function isUniqueViolation(PDOException $e): bool
    {
        return (string) $e->getCode() === '23505'
            || ((string) $e->getCode() === '23000' && (int) ($e->errorInfo[1] ?? 0) === 1062);
    }

    /** Use numeric flags (0/1) consistently; the PostgreSQL schema will retain this contract. */
    public function flag(bool $value): int
    {
        return $value ? 1 : 0;
    }

    public function tables(PDO $pdo): array
    {
        $sql = $this->isPostgreSQL()
            ? "SELECT table_name FROM information_schema.tables WHERE table_schema = current_schema() AND table_type = 'BASE TABLE'"
            : 'SHOW TABLES';
        return array_map('strval', $pdo->query($sql)->fetchAll(PDO::FETCH_COLUMN));
    }

    public function columns(PDO $pdo, string $table): array
    {
        self::identifier($table);
        if ($this->isPostgreSQL()) {
            $stmt = $pdo->prepare('SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = :table');
            $stmt->execute(['table' => $table]);
        } else {
            $stmt = $pdo->query('SHOW COLUMNS FROM `' . $table . '`');
        }
        return array_map('strval', $stmt->fetchAll(PDO::FETCH_COLUMN));
    }
}
