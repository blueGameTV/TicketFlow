# TicketFlow V1.4.0 — Development guide

**Status: development and acceptance testing; NOT a stable release.** The current stable baseline is V1.3.2 on `main`.

## Development roadmap

- **DEV1**: Apache/MariaDB hardening, backup, diagnostics.
- **DEV2–DEV3**: secure first-admin CLI setup and standalone installer.
- **DEV4–DEV6**: password requirements, login protection, configurable idle-session timeouts.
- **DEV7**: TOTP MFA, QR setup, recovery codes and second-factor challenge.
- **DEV8**: email MFA intentionally deferred because email remains BETA.
- **DEV9–DEV9.4**: TicketFlow Management Console (TFMC), root console integration, refined terminal UI.
- **DEV10**: update manager, backups and archive checks; automatic migrations still require validation.
- **DEV11**: ticket viewer presence with access controls.
- **DEV12**: final pre-release audit.
- **FIX1–FIX8**: organizational Service settings, refreshed login/MFA design, sidebar, selects, audit, error catalog, account recovery and password policy.

## Source of truth and synchronization

The development work was applied to a Debian VM. A GitHub branch does **not** contain that VM's changes until the final files are explicitly synchronized. Never replace VM-modified files with an old `main` copy. See the [sync guide](SYNCHRONISATION.en.md).

Do not assume that features described here have all been merged into the GitHub source tree. No stable release or merge to `main` is authorized yet.

## Guides

- [Synchronization](SYNCHRONISATION.en.md)
- [Security](SECURITE.en.md)
- [Acceptance tests](TESTS.en.md)
- [Release gates](RELEASE-GATES.fr.md) (FR)
- [French overview](README.fr.md)
