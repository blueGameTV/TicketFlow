# TicketFlow v1.4.1 DEV3 — Installation de recette / Test installation

Sur un Debian 13 vierge, dans une session root, télécharger l'installateur de la branche de recette. Une installation existante est refusée. La branche main reste stable.

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o /tmp/ticketflow-install.sh
bash /tmp/ticketflow-install.sh
```

Choisir 1 (MariaDB) ou 2 (PostgreSQL). Pour sélectionner directement PostgreSQL :

```bash
TICKETFLOW_DB_ENGINE=postgresql bash /tmp/ticketflow-install.sh
```

L'installateur crée la base, configure PHP et Apache2, déploie les fichiers dans /var/www/ticketflow, et demande la création du premier Administrateur. Le site utilise seulement /var/www/ticketflow/public comme DocumentRoot. Accès : http://IP-DU-SERVEUR/ (ou /login.php). L'ancienne adresse /ticketflow redirige vers la racine. HTTPS doit être configuré avant une exposition publique.

Les tests DEV2 dans /opt/ticketflow-dev2 ne constituent pas une installation. Il n'est pas nécessaire de supprimer leurs bases de test. Nginx, Docker et la migration d'une installation existante restent hors du périmètre DEV3.

## English

On a fresh Debian 13 system, run the commands above as root, then choose MariaDB (1) or PostgreSQL (2). Installation creates the database, PHP configuration, Apache virtual host, and initial local administrator. The site uses the public directory only, with the login page at http://SERVER-IP/login.php. DEV2 fixtures are not a deployed application. This is a test release; existing instances are not replaced. Nginx, Docker and migration are not included in DEV3.
