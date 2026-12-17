# TicketFlow V1.4.0 — Documentation de développement

> **Security Update — Préversion non stable.** Dernière version stable : V1.3.2 (`main`).

La branche `v1.4.0` accueille le code importé depuis la machine Debian DEV et les adaptations de documentation/installation en cours de recette. **La présence des fichiers dans GitHub ne prouve pas qu'une installation vierge ou une migration soit validée.**

## Évolutions

- DEV1–DEV3 : durcissement, prérequis, création Administrateur en CLI.
- DEV4–DEV6 : complexité des mots de passe, limitation des tentatives, sessions configurables.
- DEV7 : MFA TOTP et codes de récupération ; DEV8 : MFA par e-mail reportée.
- DEV9–DEV9.4 : TFMC ; DEV10 : gestionnaire de mises à jour en développement.
- DEV11 : présence sur les tickets ; DEV12 : audit de prévalidation.
- FIX1–FIX8 : Services et politiques entreprise, interfaces, sidebar, menus, audit, codes d'erreur, assistance.

## Guides FR / EN

- [Notes de développement](RELEASE-NOTES.fr.md) · [English release notes](RELEASE-NOTES.en.md)
- [Installation Debian](../installation.md) · [Installation (EN)](INSTALLATION.en.md)
- [Migration V1.3.2 → V1.4.0](../upgrade.md) · [Upgrade (EN)](MIGRATION.en.md)
- [Sécurité](SECURITE.fr.md) · [Security (EN)](SECURITE.en.md)
- [Tests de recette](TESTS.fr.md) · [Tests (EN)](TESTS.en.md)
- [Synchronisation](SYNCHRONISATION.fr.md) · [Sync (EN)](SYNCHRONISATION.en.md)
- [Conditions de publication](RELEASE-GATES.fr.md)

## Validation

Ne pas publier de tag stable ni fusionner dans `main` avant installation vierge, migration sauvegardée/restaurée, audit sans FAIL, tests des rôles et du MFA, validation du design responsive et vérification des données sensibles.
