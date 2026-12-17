# Inventaire des travaux V1.4.0 / Development inventory

Ce document distingue **travaux réalisés sur la VM Debian** et **fichiers réellement intégrés à GitHub**.

| Phase | Objet | Source de travail |
| --- | --- | --- |
| DEV1–DEV3 | Durcissement, setup CLI, installation autonome | ZIP correctifs et VM |
| DEV4–DEV6 | PasswordPolicy, protection login, sessions | ZIP correctifs et VM |
| DEV7 | MFA/TOTP | ZIP DEV7 et VM |
| DEV8 | MFA e-mail | Reporté (système e-mail BETA) |
| DEV9–DEV9.4 | TFMC et console root | ZIP DEV9.x et VM |
| DEV10 | Update Manager | ZIP DEV10 et VM ; migrations non validées |
| DEV11 | Ticket Presence | ZIP DEV11 et VM |
| DEV12 | Audit de prévalidation | ZIP DEV12 et VM |
| FIX1–FIX8 | Services, UI et sécurité, dropdowns, audit | ZIP correctifs et VM |

**Attention** : la présence d'un correctif dans l'historique ne prouve pas sa présence dans le dépôt. La branche peut contenir uniquement une partie du code tant que l'export complet de la VM n'est pas réconcilié.

Pour produire un export de code depuis la VM :

```bash
sudo python3 scripts/export-v140-source.py --app /var/www/ticketflow --output /root/ticketflow-v140-source-only.zip
```

Le script exclut volontairement secrets usuels, `config/config.php`, `config/mfa.key`, données utilisateur, dumps SQL, téléchargements et logs. Il **ne garantit pas** l'absence de secrets : **examiner manuellement** l'archive avant tout partage.

The development VM remains the source of truth until all final application files are imported and validated. Never promote `v1.4.0` to stable solely because documentation was committed.
