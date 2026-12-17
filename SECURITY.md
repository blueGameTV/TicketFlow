# Politique de sécurité — TicketFlow

## Versions prises en charge

| Version | Statut | Recommandation |
| --- | --- | --- |
| **1.4.0-dev** (`v1.4.0`) | Préversion de développement | **Tests isolés seulement — pas de production** |
| **1.3.2** (`main`) | Dernière version stable | **Stable recommandée** |
| 1.3.1 / 1.3.0 | Versions stables antérieures | Migration vers 1.3.2 conseillée |
| 1.2.x et antérieures | Anciennes versions | Migration recommandée |
| Builds expérimentales | Non prises en charge en production | Ne pas déployer |

## Signaler une vulnérabilité

**N'ouvrez pas d'Issue publique contenant une preuve d'exploitation ou un secret.** Privilégiez le [signalement privé GitHub](https://github.com/blueGameTV/TicketFlow/security/advisories/new) si activé ; sinon contactez le mainteneur par un canal privé. Indiquez la version, le contexte, les étapes de reproduction et l'impact, en masquant les données personnelles.

## Protections prévues en V1.4.0

- Hachage des mots de passe PHP et règles configurables (12 caractères minimum ; complexité active par défaut).
- Durée d'inactivité administrable, validation des sessions, protections contre les tentatives de connexion excessives.
- MFA/TOTP avec second facteur et codes de récupération ; possibilité d'imposition par rôle ou globalement via Services.
- Contrôles de droits côté serveur, CSRF, audit, stockage des pièces jointes hors de `public/`.
- Premier administrateur via **CLI locale** ; l'ancien setup HTTP est désactivé.
- TFMC réservé à root ; mises à jour et sauvegardes avec contrôles de version et de contenu.

**Attention :** ces mécanismes exigent encore une validation d'ensemble avant d'être considérés comme supportés en production. La MFA e-mail (DEV8) est reportée.

## Secrets à ne jamais publier

`config/config.php`, `config/mfa.key`, `.env`, identifiants SQL/SMTP, jetons, sessions, dumps de base, `storage/uploads/`, journaux de production et sauvegardes.

Permissions recommandées, à adapter à la configuration réelle :

```bash
chown root:www-data /var/www/ticketflow/config/config.php
chmod 640 /var/www/ticketflow/config/config.php
```

Ne pas copier en Git les fichiers de configuration secrets ni commiter un fichier généré contenant une clé TOTP.

## Recommandations de déploiement

HTTPS obligatoire pour un déploiement réel ; maintenir PHP, Apache, MariaDB et le système à jour. Effectuer et **tester la restauration** des sauvegardes. Déployer uniquement la racine web `public/`. Désactiver l'indexation des répertoires et limiter les privilèges SQL.

## Mise à jour V1.4.0

Les scripts de la branche DEV ne doivent pas être considérés comme une procédure de mise à jour stable. Une sauvegarde SQL/fichiers et un scénario de restauration sur snapshot sont requis avant toute migration V1.3.2 → V1.4.0.

Voir [guide de sécurité V1.4.0](docs/v1.4.0/SECURITE.fr.md), [plan de test](docs/v1.4.0/TESTS.fr.md) et [critères de publication](docs/v1.4.0/RELEASE-GATES.fr.md).
