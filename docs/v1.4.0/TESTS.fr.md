# V1.4.0 — Recette technique

## Diagnostic initial

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php -l public/login.php
php -l public/mfa-challenge.php
php -l public/admin-services.php
php -l scripts/tfmc.php
```

## Scénarios obligatoires

1. Installation vierge Debian avec MariaDB et Apache ; premier administrateur par CLI sans `setup.php?token`.
2. Migration V1.3.2 vers V1.4.0 depuis une copie restaurable ; conserver utilisateurs, tickets, pièces jointes, sessions selon politique.
3. Mot de passe fort obligatoire par défaut, option de complexité désactivable, maintien du minimum 12 caractères ; vérifier **chaque** parcours.
4. Connexion normale, verrouillage après échecs, MFA activé/désactivé, MFA imposé, TOTP et secours.
5. Services : inactivité, renouvellement obligatoire, options de sécurité et droits Administrateur.
6. TFMC : démarrage root interactif, console, RAM/disque/IP, option 0 sans déconnexion imprévue, maintenance, restauration.
7. Tickets : présence et autorisations, consultation multi-onglet, droits rôles.
8. Interface : 1920×1080, 2560×1290, petits écrans, menus Statut/Importance défilants, sidebar, login et MFA, thèmes clair/sombre.
9. Audit : filtres, export, pagination, purge protégée CSRF.
10. Sauvegarde/restauration intégrales, permissions, absence de secrets publics.

## Historique de DEV12

Un audit sur la VM a rendu **PASS 36, WARN 7, FAIL 1, INFO 1** ; le dernier FAIL concernait `route_check.php` et les anciennes feuilles CSS, puis un correctif a été préparé. **Aucun nouvel audit PASS intégral n'est confirmé par ce rapport.**
