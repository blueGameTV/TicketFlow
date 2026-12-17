# V1.4.0 — Politique de sécurité (développement)

Le travail de sécurisation porte sur : MFA/TOTP, codes de secours, limitation des tentatives, durée d'inactivité configurable, politique des mots de passe et renouvellement périodique, interface Services, accès root TFMC, durcissement Apache/MariaDB, audit et sauvegardes.

## Politique des mots de passe

Minimum de 12 caractères. La complexité (majuscules, minuscules, chiffre et symbole) doit être **activée par défaut** et son option administrateur doit être appliquée côté serveur à **tous** les parcours de création et de réinitialisation — y compris le changement forcé et la récupération via le Support.

## MFA

Tester activé/désactivé, MFA obligatoire globale et par rôle, impossibilité de désactiver son facteur lorsqu'il est imposé, codes de secours à usage unique et interdiction de contourner `mfa-challenge.php`.

## TFMC et mises à jour

Limiter les opérations sensibles à root et aux accès interactifs prévus. La saisie `0` ne doit pas déconnecter inopinément la session système. Ne pas publier `mfa.key` ou les sauvegardes. Un hachage SHA-256 seul ne garantit pas l'authenticité éditeur.

## Déclaration responsable

Ne pas divulguer publiquement une vulnérabilité exploitable avant le correctif. Utiliser les avis de sécurité privés du dépôt si disponibles.

## Limites

La vérification de présence des composants et `php -l` ne prouvent pas la sécurité fonctionnelle. Une recette et des tests de migration sont requis.
