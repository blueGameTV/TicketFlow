# Mettre TicketFlow à jour vers V1.4.0

Cette procédure concerne une installation existante sous Git. Elle ne remplace pas l'installation sur un serveur vierge.

## Avant de commencer

1. Créez un snapshot de VM restaurable.
2. Sauvegardez la base MariaDB, les pièces jointes, `config/config.php` et `config/mfa.key` si existant.
3. Vérifiez PHP 8.4+ et les extensions requises.
4. Vérifiez `git status` : la mise à jour refusera les modifications locales de fichiers suivis susceptibles d'être écrasées.
5. Testez d'abord la procédure sur une machine de recette.

## Mise à jour

Une seule commande suffit à lancer la procédure :

```bash
sudo bash /var/www/ticketflow/update.sh
```

TicketFlow choisit automatiquement la méthode correspondant à l'installation :
- **Installation depuis une archive (V1.4.0)** : récupération d'une nouvelle archive HTTPS, sans Git.
- **Installation historique utilisant Git** : synchronisation de la branche `v1.4.0` avec des références explicites.

Il n'est pas nécessaire de connaître Git pour mettre à jour une installation par archive.

Le script crée une sauvegarde dans `/var/backups/ticketflow/` (ou dans le chemin configuré), récupère explicitement la **branche** `v1.4.0`, applique les changements en fast-forward et exécute les migrations nécessaires à la MFA et à Ticket Presence.

Ne forcez jamais une mise à jour lorsque l'assistant affiche une erreur. Consultez le journal et conservez la sauvegarde créée avant toute nouvelle tentative.

## Vérification après mise à jour

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
php scripts/release_check.php
apache2ctl configtest
```

Confirmez la présence des comptes, tickets, pièces jointes, rôles, paramètres, secrets MFA et données précédentes. Testez l'authentification, les politiques Services, TFMC et le journal d'audit.

## Si la migration échoue

Conservez le rapport d'erreur et le chemin de sauvegarde. Ne supprimez aucune table et ne rejouez pas aveuglément les migrations. Restaurez le snapshot ou effectuez une restauration contrôlée de la base et des fichiers avec le commit d'origine.

[Politique de sécurité](../SECURITY.md) · [Plan de tests](v1.4.0/TESTS.fr.md)
