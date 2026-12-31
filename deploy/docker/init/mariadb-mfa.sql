-- Fresh installations only; same definitions as scripts/mfa-migrate.php.
USE ticketflow;
CREATE TABLE IF NOT EXISTS user_totp (
 user_id INT UNSIGNED NOT NULL PRIMARY KEY,
 secret_box TEXT NOT NULL,
 enabled_at DATETIME NULL,
 last_used_step BIGINT UNSIGNED NULL,
 failed_count TINYINT UNSIGNED NOT NULL DEFAULT 0,
 locked_until DATETIME NULL,
 CONSTRAINT fk_user_totp_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS user_totp_recovery (
 user_id INT UNSIGNED NOT NULL,
 code_hash CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 PRIMARY KEY (user_id, code_hash),
 CONSTRAINT fk_user_totp_recovery_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
