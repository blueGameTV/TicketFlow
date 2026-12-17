# TicketFlow V1.4.0 — Installation de développement (Debian / Ubuntu)

**Préversion exclusivement destinée aux tests**, pas à la production. Pour installer la version stable V1.3.2, utiliser `main`.

## Pré-requis

Instance Debian/Ubuntu de test dédiée, accès root/sudo, Apache 2.4+, MariaDB/MySQL, PHP 8.4+ et extensions `pdo_mysql`, `mbstring`, `xml`, `zip`, `curl`, plus `git`, `openssl` et `mysql`. Préparer les paquets avec le gestionnaire système avant l'installation ; **l'installateur V1.4.0 n'ajoute pas les paquets automatiquement**.

## Installation DEV

Le script `install.sh` de la branche V1.4.0 nécessite une confirmation explicite de développement, vérifie que le répertoire cible est vierge et initialise la base de données. Lire le script avant utilisation.

```bash
git clone --branch v1.4.0 --single-branch https://github.com/blueGameTV/TicketFlow.git /root/ticketflow-v140-src
cd /root/ticketflow-v140-src
sudo TICKETFLOW_ALLOW_DEV=1 bash install.sh
```

Ce script prépare l'application, les permissions, le schéma et la configuration serveur dans **une VM dédiée**. Il ne faut pas l'exécuter sur un serveur disposant déjà de TicketFlow ou d'un autre site Apache non sauvegardé.

## Premier Administrateur

```bash
cd /var/www/ticketflow
sudo php scripts/setup-status.php
sudo php scripts/setup-admin.php
```

L'ancien lien `setup.php?token=...` est supprimé. Après création du premier compte, ouvrir `login.php`.

## Vérification

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
```

MFA/TOTP, TFMC et Ticket Presence nécessitent des tests supplémentaires. Voir [plan de recette](v1.4.0/TESTS.fr.md) et [sécurité](../SECURITY.md).
