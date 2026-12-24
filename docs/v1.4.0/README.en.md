# TicketFlow V1.4.0 — Development documentation

> **Security Update — Unreleased development preview.** The stable version remains V1.3.2 on `main`.

The `v1.4.0` branch now includes code imported from the Debian development VM and ongoing installer/documentation adaptations. **Imported files are not proof that a clean installation, secure upgrade or rollback has passed.**

## Roadmap

- DEV1–DEV3: hardening, prerequisites and first-admin CLI setup.
- DEV4–DEV6: password policy, login rate limiting, configurable idle session timeout.
- DEV7: TOTP MFA and recovery codes; DEV8 email MFA deferred.
- DEV9–DEV9.4: TFMC console; DEV10 update manager under validation.
- DEV11: ticket presence; DEV12: pre-release audit.
- FIX1–FIX8: Services, company policies, new login/MFA interface, sidebar, dropdowns, auditing and account recovery.

## Documentation

- [Release notes](RELEASE-NOTES.en.md) · [Notes FR](RELEASE-NOTES.fr.md)
- [Install (EN)](INSTALLATION.en.md) · [Installation (FR)](../installation.md)
- [Upgrade (EN)](MIGRATION.en.md) · [Migration (FR)](../upgrade.md)
- [Security](SECURITE.en.md) · [Sécurité](SECURITE.fr.md)
- [Tests](TESTS.en.md) · [Tests FR](TESTS.fr.md)
- [Release gates](RELEASE-GATES.fr.md)

**Do not publish a stable release or merge to `main` until all release gates are satisfied.**
