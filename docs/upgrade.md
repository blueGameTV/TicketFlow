# Mise à jour TicketFlow V1.4.1

[English](#english) · [Installation native](installation.md) · [Docker](installation-docker.md)

## Français

Avant toute intervention, réaliser une sauvegarde indépendante ou un instantané de la VM et valider sur une copie de test. Ne jamais effectuer une réinstallation pour mettre à jour. Le serveur web, le moteur SQL, l'OS et le mode de déploiement ne sont pas changés automatiquement. La V1.4.1 ne convertit pas MariaDB en PostgreSQL et ne remplace pas Apache2 par Nginx.

### 1. Installation native (V1.4.0 complète ou V1.4.1 DEV antérieure)

Le script livré avec la V1.4.0 cible son ancienne branche. Télécharger le **nouveau** gestionnaire, le relire, puis l'exécuter dans une session root. Ne pas copier par-dessus le script actuellement installé.

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/update.sh -o /tmp/ticketflow-update-v141.sh
bash /tmp/ticketflow-update-v141.sh --status
bash /tmp/ticketflow-update-v141.sh
```

Le gestionnaire vérifie l'OS (Debian 13, Ubuntu 24.04/26.04), le moteur SQL réel et le serveur web choisi ; il refuse une version non prise en charge, une rétrogradation, ou un dépôt Git historique modifié/divergent. Le téléchargement est limité à la branche de version. Pour Git historique, l'historique doit permettre une avance rapide ; les personnalisations non suivies ne sont pas migrées automatiquement. Sur une installation par archive, seules la configuration locale, la clé MFA et les données de storage sont reprises dans le nouveau code ; le code antérieur complet reste dans la sauvegarde. Examiner les personnalisations avant mise à jour.

L'opération arrête temporairement le serveur web sélectionné (et PHP-FPM si utilisé) et suspend la tâche cron TicketFlow ; la base reste disponible pour la sauvegarde. Le dump SQL et l'archive applicative sont contrôlés par SHA-256. Le schéma complet de V1.4.0/V1.4.1 est compatible : aucune destruction de tables ni migration inter-moteurs. Le diagnostic prévient si le schéma est incomplet. Le retour arrière du code et du stockage d'origine est tenté si le contrôle final échoue. La base n'est pas réimportée automatiquement car la mise à jour ne modifie pas son schéma ni ses données métier. En cas d'échec de redémarrage, ne pas réinstaller : consulter la sauvegarde et les journaux.

```bash
php /var/www/ticketflow/scripts/healthcheck.php
tfmc status
tfmc doctor
```

Sauvegarde seule : `bash /tmp/ticketflow-update-v141.sh --backup-only`. Sauvegardes privées dans `/var/backups/ticketflow/` (configuration, clé MFA, stockage, code, SQL et sommes SHA-256). Vérifier `sha256sum -c SHA256SUMS` dans le dossier. Pour une restauration d'urgence, utiliser un environnement vierge du même moteur SQL et de la même version, avec le dump et l'archive, ou restaurer l'instantané VM. Ne jamais importer un dump sur une base en production sans avoir validé le plan de récupération.

Si V1.4.1 est déjà installée, l'option explicite `--refresh` permet de réappliquer la version courante avec les mêmes garanties de sauvegarde et de retour arrière. Les installations par archive ne conservent pas les fichiers CI ; les clones Git gardent leurs sources suivies.

### 2. Docker Compose (version de développement → 1.4.1 stable)

Dans le clone existant, **ne pas lancer git pull ni setup.sh avant la sauvegarde**. Exécuter le nouveau gestionnaire sur l'hôte :

```bash
cd ~/TicketFlow
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/deploy/docker/update.sh -o /tmp/ticketflow-docker-update.sh
bash /tmp/ticketflow-docker-update.sh
docker compose ps
docker compose exec -u 0:33 app tfmc status
```

Le gestionnaire refuse les modifications Git locales, vérifie la version active et le moteur, arrête les conteneurs, sauvegarde SQL, stockage et clé MFA, puis avance Git vers la cible et reconstruit les images. Il conserve les secrets, les volumes et le nom de projet. Pour les anciennes configurations, une migration limitée à la ligne `COMPOSE_FILE` de `.env` pointe vers `deploy/docker/` ; une copie de la configuration originale est conservée dans la sauvegarde. Le code est contrôlé avant le démarrage final ; en cas d'échec, il tente de relancer l'ancien commit avec les anciennes images. La sauvegarde dans `.ticketflow-backups/` reste disponible. Ne jamais exécuter `docker compose down -v` ni régénérer les secrets. La [restauration](installation-docker.md) vers une instance vide nécessite toujours la même version et le même moteur SQL que la sauvegarde.

### 3. TFMC

| Action | Natif (root) | Docker (depuis l'hôte) |
|---|---|---|
| Menu | `tfmc` | `docker compose exec -u 0:33 app tfmc` |
| Infrastructure | `tfmc status` | Ajouter `status` à la commande Docker |
| Diagnostic | `tfmc doctor` | Ajouter `doctor` |
| Services | `tfmc services` | `docker compose ps` |
| Journaux | `tfmc logs` | `docker compose logs -f` |

Pour fermer la session root native avec l’option 0, utiliser `tfmc` dans un shell Bash root de connexion (fonction installée dans `/etc/profile.d/ticketflow-tfmc.sh`). Dans une session déjà ouverte, exécuter `source /etc/profile.d/ticketflow-tfmc.sh` avant `tfmc`. Autre possibilité : `exec /usr/local/bin/tfmc` remplace directement le shell courant. L’option 8 reste le terminal administrateur. Dans Docker, l’option 0 ferme uniquement la session `docker compose exec`, sans arrêter le conteneur.

TFMC affiche le système, le mode de déploiement, le serveur web, PHP, le moteur SQL, les compteurs et la maintenance. Les opérations existantes utilisateurs/sessions/configuration sont préservées. Dans Docker, les commandes d'administration du moteur Docker restent sur l'hôte : aucun montage du socket Docker dans le conteneur. Les journaux peuvent contenir des informations sensibles ; ne pas les publier sans les vérifier.

## English

Validate on a test copy and take an independent VM snapshot or backup first; never reinstall to upgrade. Web server, database engine, OS and deployment method are preserved. No cross-engine migration or destructive schema change is performed.

### Native

For a complete V1.4.0 or earlier V1.4.1 development installation, download the new updater rather than executing the old V1.4.0 updater:

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/update.sh -o /tmp/ticketflow-update-v141.sh
bash /tmp/ticketflow-update-v141.sh --status
bash /tmp/ticketflow-update-v141.sh
```

Run as root, review the script, and confirm downtime. The updater stops the selected web server/PHP-FPM and pauses TicketFlow cron, backs up application files, configuration, MFA key and SQL, verifies checksums, and qualifies the new code against the existing complete schema. An incomplete schema, unsupported OS/version, local Git changes or divergent history are refused. Archive installations retain config and storage; review any local code customizations first. If the final checks fail, the original code/storage is restored and the web server restarted when possible. The database is not automatically reimported because this upgrade does not write business data or change the complete schema. Backups are private under /var/backups/ticketflow; use --backup-only for backups. Use a matching empty recovery system or a VM snapshot to recover from serious failures.

### Docker Compose

In the existing clone, do not run git pull or setup.sh before the backup:

```bash
cd ~/TicketFlow
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/deploy/docker/update.sh -o /tmp/ticketflow-docker-update.sh
bash /tmp/ticketflow-docker-update.sh
docker compose ps
```

The updater validates the current deployment and clean Git state, stops writers, backs up SQL/storage/MFA key, advances Git, builds versioned images, validates the schema and restarts the stack. It retains secrets and persistent volumes; older deployments migrate only the COMPOSE_FILE line in .env to deploy/docker/ and preserve a private copy of the original configuration; failure attempts to restart the previous commit and images. Backups are sensitive and stored in .ticketflow-backups. Never use down -v or regenerate secrets. The existing restore procedure requires a fresh project with the same version/engine as the backup.

### TFMC

Option 0 closes the invoking native root login shell when using the installed Bash profile function (source `/etc/profile.d/ticketflow-tfmc.sh` in an existing root session); alternatively use `exec /usr/local/bin/tfmc`. In Docker it closes only the exec session. Option 8 remains the administrator shell.

Run tfmc, tfmc status, tfmc doctor, tfmc services or tfmc logs as root on native systems. In Docker use docker compose exec -u 0:33 app tfmc followed by the command. Manage containers and view Compose logs from the host, not from inside the container. SQL engine and web server are detected independently. No passwords or MFA keys are displayed.
