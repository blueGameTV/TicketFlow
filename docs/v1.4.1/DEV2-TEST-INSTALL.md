# TicketFlow V1.4.1 — Installation de recette / DEV2 test setup

## Français

La branche `v1.4.1` utilise désormais `VERSION=1.4.1-dev.2`, uniquement pour la recette. `main` et les releases stables restent inchangés. L'installateur de cette branche ne télécharge que l'archive `v1.4.1` et ne bascule jamais automatiquement sur main. Il nécessite root, ne dépend pas de sudo, conserve les fichiers de recette hors de public/, et refuse une installation existante. Il bloque PostgreSQL avant modification du système jusqu'à la disponibilité du schéma DEV3.

### VM 1 — MariaDB et Apache2 (application complète)

Sur Debian 13 vierge, dans une session root:

```bash
apt update && apt upgrade -y
apt install -y curl ca-certificates
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o /tmp/ticketflow-v1.4.1-install.sh
bash /tmp/ticketflow-v1.4.1-install.sh --source-info
bash /tmp/ticketflow-v1.4.1-install.sh
```

Relire le script téléchargé avant son exécution root. Le diagnostic source-info n'effectue aucune installation. L'installateur prépare et démarre Apache2, MariaDB et cron, installe PHP et les extensions, initialise une base dédiée avec identifiants générés, puis demande le premier administrateur. Ne pas utiliser sur une instance existante. Garder la VM isolée et ne pas l'exposer sur Internet. Après installation:

```bash
cat /var/www/ticketflow/VERSION
cat /var/www/ticketflow/.ticketflow-source
php /var/www/ticketflow/scripts/healthcheck.php
systemctl is-active apache2 mariadb cron
tfmc
```

### VM 2 — PostgreSQL (tests ciblés DEV2, pas l'application complète)

```bash
apt update && apt upgrade -y
apt install -y git php-cli php-pgsql postgresql postgresql-client
systemctl enable --now postgresql
runuser -u postgres -- createuser --pwprompt ticketflow_test
runuser -u postgres -- createdb --owner=ticketflow_test ticketflow_dev2_test
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git /opt/ticketflow-dev2
cd /opt/ticketflow-dev2
read -rsp 'Mot de passe PostgreSQL de test : ' TF_DEV2_DB_PASSWORD; echo
export TF_DEV2_DB_PASSWORD
TF_DEV2_INTEGRATION=1 TF_DEV2_ENGINE=postgresql TF_DEV2_HOST=127.0.0.1 TF_DEV2_DB_NAME=ticketflow_dev2_test TF_DEV2_DB_USER=ticketflow_test php tests/dev2/database-compatibility.php
unset TF_DEV2_DB_PASSWORD
```

Le mot de passe demandé par createuser doit être celui saisi pour le test. La base de recette est jetable et distincte de toute future base applicative. L'installation PostgreSQL complète sera ajoutée après DEV3 ; ne pas charger le schéma MariaDB sous PostgreSQL.

## English

DEV2 test installations use the explicit `v1.4.1` branch and development version `1.4.1-dev.2`; no automatic stable-branch fallback. The root-only test installer provisions Apache2/MariaDB on a clean Debian 13 VM. It refuses PostgreSQL before system changes until DEV3 defines its schema and migrations. Retain the source files and test fixtures outside the public directory for diagnostics. The second VM runs the PostgreSQL DEV2 integration fixture using the commands above. Full installation and migration against PostgreSQL are not yet supported; do not run the MariaDB installer on that VM. Keep both VMs isolated from production.
