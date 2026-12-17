# TicketFlow V1.4.0 — Migration depuis V1.3.2 (développement)

> **Ne pas exécuter sur une installation de production.** La migration V1.3.2 → V1.4.0 est encore en validation. `main` reste la référence stable.

## Avant toute migration

1. Créer un snapshot restaurable de la VM de recette.
2. Sauvegarder la base MariaDB, `config/config.php`, `config/mfa.key` si présent, les pièces jointes, avatars et code.
3. Vérifier que les fichiers suivis par Git ne comportent aucune modification locale non sauvegardée.
4. Vérifier les extensions PHP, la version de MariaDB et les migrations requises.
5. Contrôler que la procédure de retour arrière est opérationnelle.

## Mise à jour en environnement de test

La commande doit explicitement cibler la branche `v1.4.0` ; le script `update.sh` doit refuser tout basculement involontaire vers `main`.

```bash
cd /var/www/ticketflow
sudo TICKETFLOW_ALLOW_DEV=1 TICKETFLOW_BRANCH=v1.4.0 bash update.sh
```

La commande ne doit pas être lancée avant sauvegarde complète. Ne pas confondre le `update.sh` historique de V1.3.2, l'outil DEV10 et cette procédure de validation.

## Tests de post-migration

- Préserver comptes, rôles, tickets, pièces jointes, préférences et configuration.
- Vérifier les tables MFA/TOTP et la présence sur tickets.
- Vérifier le premier compte Administrateur, les politiques Services et l'absence de `setup.php?token`.
- Exécuter `healthcheck.php`, `route_check.php`, `security_audit.php`, `apache2ctl configtest`.
- Tester un rollback réel sur snapshot si un contrôle échoue.

## Historique

La version stable est V1.3.2. La V1.4.0 reste non publiée : ne pas l'annoncer comme compatible production sans validation de [la checklist](v1.4.0/RELEASE-GATES.fr.md).
