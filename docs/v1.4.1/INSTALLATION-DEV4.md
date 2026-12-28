# TicketFlow 1.4.1 DEV4 — Nginx / Apache2

## Français

Sur un Debian 13 vierge, dans une session root :

```bash
apt update && apt install -y curl
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o install.sh
bash install.sh
```

Deux choix indépendants : Apache2 (1) ou Nginx/PHP-FPM (2), puis MariaDB (1) ou PostgreSQL (2). Exemple sans menu : `TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh`. Le serveur et le moteur alternatifs ne sont pas installés : un serveur web existant différent est détecté et l'installation est arrêtée, jamais désactivé automatiquement. Utiliser une nouvelle VM pour comparer les moteurs. Aucun remplacement de l'instance actuelle, ni migration de données.

- Site Nginx : `/etc/nginx/sites-available/ticketflow.conf` et lien dans `sites-enabled`.
- Racine publique : `/var/www/ticketflow/public` ; configuration, stockage, pièces jointes et scripts CLI restent privés. Les téléchargements passent par les contrôles d'accès de TicketFlow.
- Socket PHP-FPM : `/run/php/php8.4-fpm.sock` (adapté à la version PHP détectée).
- Corps HTTP maximal : 64 Mo ; fichier PHP maximal : 10 Mo.
- Journaux : `/var/log/nginx/ticketflow-{access,error}.log`, journal d'installation dans `/var/log/ticketflow/`.
- Accès : http://IP-DU-SERVEUR/ ; `/ticketflow` redirige vers la racine.
- Pour un nom DNS, définir `TICKETFLOW_SERVER_NAME=ticket.example.org` avant l'installation et créer l'enregistrement DNS correspondant.
- Avant exposition publique, configurer un certificat TLS valide et un bloc HTTPS sur 443. Rediriger HTTP vers HTTPS après validation, sans exposer de port SQL. Adapter `app.base_url` dans `config/config.php` à `https://ticket.example.org`. Vérifier `nginx -t`, recharger Nginx et vérifier que les cookies de session sont Secure. Ne pas réutiliser de certificat de test en production.

DEV4 est une recette : Ubuntu (DEV5), Docker (DEV6/7), mise à jour des instances existantes (DEV9) et diagnostics TFMC complets (DEV10) restent à traiter. Les tests CI ciblent notamment les routes et Dashboard authentifiés ; ils ne constituent pas une validation complète de production.

## English

On fresh Debian 13, run the three commands above as root. Choose Apache2 (1) or Nginx / PHP-FPM (2), then MariaDB (1) or PostgreSQL (2), independently. Example: `TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh`. The installer refuses an existing different web server or TicketFlow deployment; it never automatically disables it.

Nginx site: `/etc/nginx/sites-available/ticketflow.conf`, only `/var/www/ticketflow/public` is exposed; PHP-FPM uses its versioned Unix socket. File limit 10 MB, request limit 64 MB. Logs are in `/var/log/nginx/`. Set `TICKETFLOW_SERVER_NAME` for DNS. For production, provision valid TLS, configure HTTPS and the app base URL, then test and reload Nginx; do not expose SQL ports. Ubuntu, Docker, existing instance upgrades and full TFMC diagnostics are later phases.
