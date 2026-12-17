# TicketFlow V1.4.0 — Test installation (English)

**Development branch only. Do not deploy in production.**

On an isolated Debian/Ubuntu VM, provision Apache, MariaDB and PHP 8.4+ with `pdo_mysql`, `mbstring`, `sodium` and the extensions required by TicketFlow. The V1.4.0 installer checks prerequisites and does **not** run apt automatically.

```bash
git clone --branch v1.4.0 --single-branch https://github.com/blueGameTV/TicketFlow.git /root/ticketflow-v140-src
cd /root/ticketflow-v140-src
sudo TICKETFLOW_ALLOW_DEV=1 bash install.sh
cd /var/www/ticketflow
sudo php scripts/setup-status.php
sudo php scripts/setup-admin.php
```

The previous `setup.php?token` web setup is no longer available. This test installer refuses an existing application, database, or competing Apache site, and expects MariaDB root socket authentication.

Run `php scripts/healthcheck.php`, `php scripts/route_check.php`, and `php scripts/security_audit.php`, then test TOTP and Services manually. **A passing installation has not been demonstrated on a clean VM yet.**

[Instructions françaises](../installation.md) · [Release requirements](RELEASE-GATES.fr.md)
