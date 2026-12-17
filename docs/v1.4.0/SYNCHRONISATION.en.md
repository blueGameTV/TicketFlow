# Synchronizing the Debian development instance

Target branch: **`v1.4.0`**. Do not write to `main` during validation.

The authoritative application state is the fully patched VM directory, typically `/var/www/ticketflow`. Export final source files only after removing secrets, `config/config.php`, `config/mfa.key`, database dumps, personal data, uploaded attachments, caches, sessions, and logs.

Review the exported archive manually. A suggested exclusion list cannot guarantee it is free of credentials. Compare exported code with the branch, import the actual final PHP/CSS/JS/SQL/scripts/templates, then run PHP lint, database migration tests, fresh installation and restoration tests.

**Patch ZIPs do not equal a fully synchronized repository** because many patches modify files directly on the VM. Never overwrite the VM's DEV changes using unchanged V1.3.2 sources.

[Guide français](SYNCHRONISATION.fr.md)
