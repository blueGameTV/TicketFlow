# V1.4.0 — Acceptance test plan

Run healthcheck, route_check, PHP syntax checks and the security audit on a disposable Debian installation. Verify fresh CLI setup, upgrade from V1.3.2, backups and full restore, passwords, login rate limits, TOTP MFA and recovery, Services policies, TFMC root behavior, ticket presence and role permissions, audit pagination/export, sidebar and dropdowns at 1920×1080 and 2560×1290, dark/light themes, login/MFA responsive views and secret exposure.

The previous DEV12 audit reported **36 PASS, 7 WARN, 1 FAIL and 1 INFO**. The failing route checker referred to removed CSS; a corrective patch was prepared, but a full subsequent PASS is not yet demonstrated.
