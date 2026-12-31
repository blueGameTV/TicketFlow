<?php

declare(strict_types=1);

namespace App\Security;

use PDO;
use RuntimeException;

/** TicketFlow DEV7. Secrets chiffrés sur disque, jamais envoyés à un service QR tiers. */
final class TotpService
{
    public function __construct(private PDO $pdo, private string $keyFile)
    {
    }

    public static function isEnabled(PDO $pdo, int $userId): bool
    {
        $stmt = $pdo->prepare('SELECT 1 FROM user_totp WHERE user_id = :uid AND enabled_at IS NOT NULL LIMIT 1');
        $stmt->execute(['uid' => $userId]);
        return (bool) $stmt->fetchColumn();
    }

    public static function newSecret(): string
    {
        $alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
        $bytes = random_bytes(20);
        $bits = '';
        foreach (str_split($bytes) as $byte) $bits .= str_pad(decbin(ord($byte)), 8, '0', STR_PAD_LEFT);
        $out = '';
        foreach (str_split($bits, 5) as $chunk) $out .= $alphabet[bindec($chunk)];
        return $out;
    }

    public static function uri(string $secret, string $username): string
    {
        return 'otpauth://totp/' . rawurlencode('TicketFlow:' . $username) . '?secret=' . rawurlencode($secret)
            . '&issuer=' . rawurlencode('TicketFlow') . '&algorithm=SHA1&digits=6&period=30';
    }

    private function key(): string
    {
        if (!is_file($this->keyFile)) throw new RuntimeException('Clé MFA absente. Contactez l’administrateur.');
        $encoded = trim((string) file_get_contents($this->keyFile));
        $key = base64_decode($encoded, true);
        if (!is_string($key) || strlen($key) !== SODIUM_CRYPTO_SECRETBOX_KEYBYTES) {
            throw new RuntimeException('Clé MFA invalide.');
        }
        return $key;
    }

    private function seal(string $secret): string
    {
        $nonce = random_bytes(SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        return base64_encode($nonce . sodium_crypto_secretbox($secret, $nonce, $this->key()));
    }

    private function unseal(string $encrypted): string
    {
        $raw = base64_decode($encrypted, true);
        if (!is_string($raw) || strlen($raw) <= SODIUM_CRYPTO_SECRETBOX_NONCEBYTES) throw new RuntimeException('Secret MFA corrompu.');
        $nonce = substr($raw, 0, SODIUM_CRYPTO_SECRETBOX_NONCEBYTES);
        $plain = sodium_crypto_secretbox_open(substr($raw, SODIUM_CRYPTO_SECRETBOX_NONCEBYTES), $nonce, $this->key());
        if ($plain === false) throw new RuntimeException('Impossible de déchiffrer le secret MFA.');
        return $plain;
    }

    private static function decodeBase32(string $s): string
    {
        $alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
        $bits = '';
        foreach (str_split(strtoupper($s)) as $ch) {
            $v = strpos($alphabet, $ch);
            if ($v === false) throw new RuntimeException('Secret TOTP invalide.');
            $bits .= str_pad(decbin($v), 5, '0', STR_PAD_LEFT);
        }
        $result = '';
        for ($i = 0; $i + 8 <= strlen($bits); $i += 8) $result .= chr(bindec(substr($bits, $i, 8)));
        return $result;
    }

    public static function codeAt(string $secret, int $step): string
    {
        $key = self::decodeBase32($secret);
        $counter = pack('N2', intdiv($step, 4294967296), $step % 4294967296);
        $hash = hash_hmac('sha1', $counter, $key, true);
        $offset = ord($hash[19]) & 15;
        $value = unpack('N', substr($hash, $offset, 4))[1] & 0x7fffffff;
        return str_pad((string) ($value % 1000000), 6, '0', STR_PAD_LEFT);
    }

    private static function matchStep(string $secret, string $code): ?int
    {
        if (!preg_match('/^[0-9]{6}$/D', $code)) return null;
        $now = intdiv(time(), 30);
        foreach ([$now - 1, $now, $now + 1] as $step) {
            if (hash_equals(self::codeAt($secret, $step), $code)) return $step;
        }
        return null;
    }

    public function enable(int $uid, string $secret, string $code): array
    {
        if (self::matchStep($secret, $code) === null) throw new RuntimeException('Code incorrect. Vérifiez l’heure de votre téléphone.');
        $codes = [];
        for ($i = 0; $i < 10; $i++) {
            $hex = strtoupper(bin2hex(random_bytes(8)));
            $codes[] = substr($hex, 0, 8) . '-' . substr($hex, 8, 8);
        }
        $this->pdo->beginTransaction();
        try {
            if (self::isEnabled($this->pdo, $uid)) throw new RuntimeException('MFA déjà active.');
            $stmt = $this->pdo->prepare('INSERT INTO user_totp (user_id, secret_box, enabled_at) VALUES (:uid, :secret, NOW()) ' . \App\Database\SqlDialect::forPdo($this->pdo)->upsert(['user_id'], ['secret_box', 'enabled_at'], ['last_used_step' => null, 'failed_count' => 0, 'locked_until' => null]));
            $stmt->execute(['uid' => $uid, 'secret' => $this->seal($secret)]);
            $this->pdo->prepare('DELETE FROM user_totp_recovery WHERE user_id=:uid')->execute(['uid' => $uid]);
            $insert = $this->pdo->prepare('INSERT INTO user_totp_recovery (user_id, code_hash) VALUES (:uid, :hash)');
            foreach ($codes as $codeText) $insert->execute(['uid' => $uid, 'hash' => hash_hmac('sha256', str_replace('-', '', $codeText), $this->key())]);
            $this->pdo->commit();
            return $codes;
        } catch (\Throwable $e) {
            if ($this->pdo->inTransaction()) $this->pdo->rollBack();
            throw $e;
        }
    }

    public function verify(int $uid, string $entered): bool
    {
        $code = strtoupper(str_replace([' ', '-'], '', trim($entered)));
        $this->pdo->beginTransaction();
        try {
            $s = $this->pdo->prepare('SELECT secret_box, last_used_step, failed_count, locked_until FROM user_totp WHERE user_id=:uid AND enabled_at IS NOT NULL FOR UPDATE');
            $s->execute(['uid' => $uid]);
            $row = $s->fetch(PDO::FETCH_ASSOC);
            if (!$row || ($row['locked_until'] && strtotime($row['locked_until']) > time())) {
                $this->pdo->commit();
                return false;
            }
            $success = false;
            if (preg_match('/^[0-9]{6}$/D', $code)) {
                $step = self::matchStep($this->unseal($row['secret_box']), $code);
                if ($step !== null && ($row['last_used_step'] === null || $step > (int) $row['last_used_step'])) {
                    $this->pdo->prepare('UPDATE user_totp SET last_used_step=:step WHERE user_id=:uid')->execute(['step' => $step, 'uid' => $uid]);
                    $success = true;
                }
            } elseif (preg_match('/^[A-F0-9]{16}$/D', $code)) {
                $digest = hash_hmac('sha256', $code, $this->key());
                $d = $this->pdo->prepare('DELETE FROM user_totp_recovery WHERE user_id=:uid AND code_hash=:hash');
                $d->execute(['uid' => $uid, 'hash' => $digest]);
                $success = $d->rowCount() === 1;
            }
            if ($success) {
                $this->pdo->prepare('UPDATE user_totp SET failed_count=0, locked_until=NULL WHERE user_id=:uid')->execute(['uid' => $uid]);
            } else {
                $failed = (int) $row['failed_count'] + 1;
                $locked = $failed >= 5;
                $this->pdo->prepare('UPDATE user_totp SET failed_count=:n, locked_until=CASE WHEN :lock=1 THEN ' . \App\Database\SqlDialect::forPdo($this->pdo)->dateOffset('NOW()', 15, 'MINUTE') . ' ELSE NULL END WHERE user_id=:uid')
                    ->execute(['n' => $locked ? 0 : $failed, 'lock' => $locked ? 1 : 0, 'uid' => $uid]);
            }
            $this->pdo->commit();
            return $success;
        } catch (\Throwable $e) {
            if ($this->pdo->inTransaction()) $this->pdo->rollBack();
            throw $e;
        }
    }

    public function disable(int $uid): void
    {
        $this->pdo->beginTransaction();
        try {
            $this->pdo->prepare('DELETE FROM user_totp_recovery WHERE user_id=:uid')->execute(['uid' => $uid]);
            $this->pdo->prepare('DELETE FROM user_totp WHERE user_id=:uid')->execute(['uid' => $uid]);
            $this->pdo->commit();
        } catch (\Throwable $e) {
            if ($this->pdo->inTransaction()) $this->pdo->rollBack();
            throw $e;
        }
    }
}
