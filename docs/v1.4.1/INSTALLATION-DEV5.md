# TicketFlow V1.4.1 DEV5 — Debian & Ubuntu LTS / recette

> Historique DEV5 : voir le [guide d'installation natif à jour (FR/EN)](../installation.md).

## Français

L'installateur natif sélectionne les paquets PHP versionnés des dépôts de la distribution, sans PPA ni dépôt tiers ajouté automatiquement.

| Distribution ciblée | PHP natif | Statut |
|---|---|---|
| Debian 13 (Trixie) | 8.4 | Référence DEV3/DEV4 |
| Ubuntu 24.04 LTS (Noble) | 8.3 | Qualification DEV5 |
| Ubuntu 26.04 LTS (Resolute) | 8.5 | Qualification DEV5 |
| Debian 12 / Ubuntu 22.04 | — | Hors périmètre de recette |

Le minimum du diagnostic devient PHP 8.3 ; les paquets sont adaptés au système. Les versions candidates sont choisies en fonction des paquets officiels ([Ubuntu 24.04 PHP 8.3](https://packages.ubuntu.com/noble/php8.3-cli), [Ubuntu 26.04 PHP 8.5](https://packages.ubuntu.com/resolute/php)). Le serveur natif nécessite systemd. En cas d'autre version PHP déjà configurée, l'installateur s'arrête sans changer les alternatives.

Sur une **VM vierge**, dans une session root (`sudo -i` sur Ubuntu si nécessaire) :

```bash
apt update
apt install -y curl
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o install.sh
bash install.sh
```

Le choix serveur web (Apache2 ou Nginx/PHP-FPM) et base (MariaDB ou PostgreSQL) reste indépendant. Exemple : `TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh`. Pour voir les paquets avant installation, sans modification :

```bash
TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh --platform-info
```

Si la disponibilité APT échoue, vérifier les dépôts officiels de la distribution (notamment Universe sous Ubuntu). Aucun dépôt externe n'est ajouté par l'installateur. Les répertoires, permissions, journaux et la configuration du serveur web restent identiques à DEV4 ; les sockets PHP-FPM sont adaptés à la version (8.3, 8.4, 8.5). L'instance existante n'est jamais remplacée.

Les tests DEV5 utilisent les paquets réels des images Ubuntu dans des conteneurs CI : schéma SQL, diagnostic, page de connexion, Dashboard des quatre rôles, accès privés et redémarrage des services. Ils ne remplacent pas une installation complète sur VM systemd. La mise à jour des instances existantes reste DEV9 ; Docker en tant que mode de déploiement TicketFlow reste DEV6/7.

## English

The installer selects versioned packages from the distribution repositories: Debian 13/PHP 8.4, Ubuntu 24.04 LTS/PHP 8.3, Ubuntu 26.04 LTS/PHP 8.5. Earlier releases are outside this test scope. No third-party package source is added. Native installation requires systemd; the installer stops if a different PHP CLI version is already configured. On a fresh VM, run the commands above as root, then choose Apache2 or Nginx/PHP-FPM and MariaDB or PostgreSQL independently. Use `--platform-info` to print the package plan without modifying the server. CI verifies actual Ubuntu package stacks in disposable containers, not a complete systemd VM installation. Existing instance upgrades and Docker deployment remain later phases.
