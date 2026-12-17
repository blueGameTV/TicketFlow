# TicketFlow V1.4.0 — Security Update (development release notes)

> **Development preview; NOT a stable production release.** V1.3.2 on `main` remains the stable version.

This cycle includes CLI-only initial administrator setup, configurable session idle timeouts and password policy (minimum 12 characters, complexity enabled by default), login hardening, TOTP MFA and recovery codes, Services administration settings, TFMC local console, ticket viewer presence, audit improvements, and refreshed login/MFA and application interfaces.

**Deferred:** email MFA (DEV8), while email remains BETA. **Not yet validated for production:** unattended database migrations, update artifact authenticity, complete restore/rollback and clean installation.

The `VERSION` file intentionally reads `1.4.0-dev`. A stable tag and merge into `main` must wait for the [release checklist](RELEASE-GATES.fr.md).

[French notes](RELEASE-NOTES.fr.md) · [Acceptance tests](TESTS.en.md)
