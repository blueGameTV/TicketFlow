# TicketFlow V1.4.0 — Test upgrade (English)

**Not a production upgrade.** Use a disposable VM restored from V1.3.2.

1. Snapshot the VM.
2. Back up SQL, user uploads, application code, local configuration and MFA encryption key.
3. Ensure no uncommitted changes exist in the Git installation.
4. Only then run:

```bash
cd /var/www/ticketflow
sudo TICKETFLOW_ALLOW_DEV=1 TICKETFLOW_BRANCH=v1.4.0 bash update.sh
```

The updater explicitly fetches the branch ref (not the identically named tag), checks Git cleanliness, backs up local settings and SQL, performs additive MFA/presence migrations and runs diagnostics.

**Unverified:** full automatic rollback, SQL migration compatibility across all historical configurations, update-manager archive signing, and restoration from backup. If any verification fails, do not repeat or force the update; restore the VM snapshot.

[Instructions françaises](../upgrade.md) · [Acceptance plan](TESTS.en.md)
