# Critères de passage en version stable V1.4.0

- [ ] Fichiers finaux de la VM synchronisés sur la branche `v1.4.0`.
- [ ] Aucun secret ni donnée client dans Git.
- [ ] PHP lint, healthcheck, route_check et audit sans FAIL.
- [ ] Régression MFA, sessions, politiques de mot de passe, présence des tickets, audit et TFMC réussie.
- [ ] Installation vierge Debian réussie.
- [ ] Migration V1.3.2 → V1.4.0 avec backup et rollback testée.
- [ ] Authentification des archives de mise à jour validée, ou téléchargement automatique désactivé explicitement.
- [ ] Fonctionnalité MFA e-mail (DEV8) marquée reportée dans la release.
- [ ] Versions `VERSION`, changelog et présentation harmonisées avant release.
- [ ] Relecture documentation FR/EN et licences des dépendances.
- [ ] Accord explicite sur la fusion vers `main`.

**Ne pas fusionner prématurément.**
