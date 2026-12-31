# TicketFlow V1.4.1 — Infrastructure & Compatibility Update

[English](#english) · [Installation native](../installation.md) · [Docker](../installation-docker.md) · [Mise à jour](../upgrade.md)

## Français

- Apache2 ou Nginx avec PHP-FPM, MariaDB ou PostgreSQL : choix indépendants.
- Installation native Debian et Ubuntu ; Docker Compose facultatif.
- Mise à jour avec sauvegarde vérifiée et conservation des données et de l’infrastructure.
- TFMC adapté au déploiement, aux services et au moteur SQL, avec déconnexion.
- Tests automatisés de compatibilité, de mise à jour et de persistance.

**Compatibilité :** Debian 13, Ubuntu 24.04 LTS / 26.04 LTS ; Apache2 ou Nginx ; MariaDB ou PostgreSQL. Docker Compose v2 est facultatif et indépendant de l'installateur natif.

La mise à jour depuis une installation complète V1.4.0 ou une version de développement V1.4.1 conserve la configuration, le stockage et le moteur SQL. Aucune conversion MariaDB/PostgreSQL n'est effectuée. Prévoir une sauvegarde indépendante, un test préalable et une interruption temporaire. TLS doit être configuré avant exposition à Internet.

## English

- Apache2 or Nginx with PHP-FPM, MariaDB or PostgreSQL: independent choices.
- Native installation on Debian and Ubuntu; optional Docker Compose.
- Upgrade with verified backup and preservation of data and infrastructure.
- TFMC adapts to the deployment, services and SQL engine, with sign-out.
- Automated compatibility, upgrade and persistence tests.

**Supported platforms:** Debian 13, Ubuntu 24.04 LTS / 26.04 LTS; Apache2 or Nginx; MariaDB or PostgreSQL. Docker Compose v2 is optional and independent of the native installer.

Upgrades from a complete V1.4.0 or a V1.4.1 development installation preserve configuration, storage and the SQL engine. No cross-engine conversion is performed. Take an independent backup, test first and plan for downtime. Configure TLS before Internet exposure.
