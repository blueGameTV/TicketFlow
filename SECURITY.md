# Politique de sécurité — TicketFlow

TicketFlow traite des informations internes à l'entreprise : la protection des comptes, tickets, pièces jointes et données de configuration est essentielle.

## Versions prises en charge

| Version | Situation | Recommandation |
| --- | --- | --- |
| **1.4.0** (`v1.4.0`) | Security Update — branche de version | Vérifier installation, migration et sauvegardes avant tout déploiement réel |
| **1.3.2** (`main`) | Version stable précédente | Référence stable tant que V1.4.0 n'est pas officiellement publiée |
| 1.3.1 / 1.3.0 | Versions antérieures | Mise à jour recommandée |
| 1.2.x et antérieures | Anciennes versions | Migration recommandée |
| Builds expérimentales | Non prises en charge | Ne pas déployer en production |

La présence du code sur une branche GitHub ne signifie pas automatiquement qu'une release de production a été validée.

## Signaler une vulnérabilité

**N'ouvrez pas d'Issue publique contenant une preuve d'exploitation ou des secrets.** Privilégiez le [signalement privé GitHub](https://github.com/blueGameTV/TicketFlow/security/advisories/new) si activé, ou contactez le mainteneur par un canal privé. Indiquez la version, l'impact, les conditions de reproduction et les composants concernés sans partager de données personnelles.

## Protections dans TicketFlow V1.4.0

- Hachage des mots de passe avec les fonctions sécurisées de PHP.
- Mot de passe de 12 caractères minimum, complexité activée par défaut et politique configurable.
- Durée d'inactivité administrable, contrôle des sessions et protection contre les tentatives répétées.
- **MFA/TOTP** avec codes de récupération et contrôles globaux ou par rôle dans Services.
- Contrôles d'autorisation côté serveur, protection CSRF et journal d'audit.
- Premier Administrateur configuré par CLI locale ; l'ancien `setup.php?token` est abandonné.
- Console TFMC pour les opérations locales privilégiées.
- Sauvegardes et migrations nécessitant des tests réels de restauration.

La MFA par e-mail ne fait pas partie de cette version (système e-mail BETA).

## Informations à ne jamais publier

- `config/config.php` et `config/mfa.key`.
- Fichiers `.env`, mots de passe SQL et SMTP, clés privées, jetons et cookies de session.
- Sauvegardes, dumps de production, journaux sensibles et pièces jointes des utilisateurs.

Permissions locales recommandées (à adapter au serveur) :

```bash
sudo chown root:www-data /var/www/ticketflow/config/config.php
sudo chmod 640 /var/www/ticketflow/config/config.php
sudo chown root:www-data /var/www/ticketflow/config/mfa.key
sudo chmod 640 /var/www/ticketflow/config/mfa.key
```

## Déploiement sécurisé

- Maintenir Debian/Ubuntu, Apache, PHP et MariaDB à jour.
- Exposer uniquement `public/` dans le VirtualHost et conserver les données hors de la racine web.
- Utiliser HTTPS et une politique de cookies de session adaptée.
- Sauvegarder la base, la configuration, les clés MFA et les fichiers avant les mises à jour.
- Tester la restauration sur une instance isolée et vérifier les droits d'accès.

## Contrôles

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/security_audit.php
php scripts/route_check.php
php scripts/release_check.php
```

Complétez ces contrôles par les tests du MFA, des rôles, de Services, de TFMC et de la migration depuis V1.3.2.

Guides : [Sécurité V1.4.0](docs/v1.4.0/SECURITE.fr.md) · [Plan de tests](docs/v1.4.0/TESTS.fr.md).
