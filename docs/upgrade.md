# Mettre TicketFlow à jour vers 1.4.0

Ce guide concerne un serveur **sur lequel TicketFlow est déjà installé**. Si vous installez TicketFlow pour la première fois, consultez plutôt le [guide d'installation](installation.md).

## Avant de lancer la mise à jour

Une mise à jour ne doit pas faire disparaître les comptes, les tickets, les groupes, les pièces jointes ou la configuration. Avant de commencer, préparez une **sauvegarde restaurable**, de préférence accompagnée d'un instantané de la machine virtuelle.

Si TicketFlow est utilisé en entreprise, testez la mise à jour sur une copie de votre installation avant de la réaliser sur le serveur utilisé par les collaborateurs.

## Lancer la mise à jour

Depuis une **session administrateur du serveur** :

```bash
bash /var/www/ticketflow/update.sh
```

Le gestionnaire reconnaît le mode d'installation existant :

- Installation récente par archive : téléchargement des nouveaux fichiers sans Git.
- Installation historique avec Git : synchronisation de la branche prévue par la version.

Il effectue une sauvegarde dans `/var/backups/ticketflow/` (ou dans le chemin configuré), puis applique les migrations nécessaires.

**Attention :** la mise à jour vers la branche stable `main` doit avoir lieu seulement après la publication de la version 1.4.0 sur cette branche. Tant que la release n'est pas fusionnée, la branche `v1.4.0` sert aux essais et à la validation.

## Vérifier que tout fonctionne

Depuis le navigateur, contrôlez la connexion, la création de tickets, les listes selon les rôles, les validations Manager, les fichiers joints et les paramètres de sécurité. Testez également un compte utilisant MFA/TOTP.

Pour une personne administrant techniquement le serveur :

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
```

Vérifiez aussi l'accès à TFMC et la présence de la clé MFA restaurable.

## Si une étape échoue

Ne supprimez pas la base de données et ne relancez pas les migrations de façon répétée sans diagnostic. Conservez le journal et les sauvegardes. Restaurez votre snapshot ou sollicitez l'administrateur du serveur pour une restauration contrôlée.

Consultez [SECURITY.md](../SECURITY.md) pour les précautions de sécurité.
