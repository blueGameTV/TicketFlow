# V1.4.0 — Security policy (development)

The security work covers TOTP MFA, recovery codes, brute-force protection, configurable idle timeout, password complexity and rotation, Services administration, root TFMC, Apache/MariaDB hardening, auditing and backups.

Password minimum: 12 characters. Complexity (uppercase, lowercase, number and symbol) is **enabled by default** and must be enforced server-side across all password-setting flows. MFA requirements must be enforced on every authorized account flow, including recovery and disabling MFA.

TFMC privileged actions must require root. The menu's exit option must not unexpectedly log out the system session. Never commit `config/config.php`, `config/mfa.key`, dumps, logs, sessions, backup archives or uploaded client files. A SHA-256 hash alone is not a publisher signature.

Security reporting should be private until coordinated remediation. Presence and syntax checks do not replace functional and penetration testing.
