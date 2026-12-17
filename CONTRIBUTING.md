# Contribuer à TicketFlow

Merci de vouloir participer à TicketFlow ! Vous pouvez contribuer en signalant des bugs, en améliorant l'interface, le code, la documentation, les traductions ou les tests.

## Branches et contributions

- `main` : branche des versions stables publiées.
- `v1.4.0` : branche de la **Security Update**.

Pour proposer une modification sur V1.4.0 :

```bash
git clone https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
git switch v1.4.0
git pull --ff-only origin v1.4.0
git switch -c fix/description-courte
```

Créez une Pull Request vers **`v1.4.0`**. Une fusion vers `main` requiert une validation de release.

## Signaler un problème

Avant de créer une Issue, recherchez les signalements similaires. Fournissez la version, le rôle concerné, les étapes de reproduction, le résultat observé, le résultat attendu et une capture anonymisée si nécessaire.

Ne publiez jamais de mot de passe, de jeton, de vraie pièce jointe ni de données personnelles.

## Développement

TicketFlow utilise PHP 8.4+, MariaDB/MySQL, Apache, JavaScript et CSS. Les corrections doivent :

- Vérifier les permissions côté serveur et protéger les actions sensibles contre les attaques CSRF.
- Employer des requêtes PDO préparées et échapper les sorties HTML.
- Préserver les données existantes et fournir des migrations SQL non destructives dans `database/migrations/`.
- Respecter les rôles Administrateur, IT (Support IT), Manager et Collaborateur.
- Ne pas contourner les règles de MFA, de session, de mot de passe ou les droits d'accès aux tickets.
- Maintenir les mises à jour en direct, les thèmes, les traductions et le responsive.

## Vérification avant Pull Request

```bash
find public src templates scripts -name '*.php' -print0 | xargs -0 -n1 php -l
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
php scripts/release_check.php
```

Certaines commandes nécessitent une installation configurée. Testez le comportement selon les rôles et les tailles d'écran : 1920×1080, 2560×1290 et mobile.

Les changements d'authentification doivent être testés avec et sans MFA. Toute migration doit préciser les sauvegardes et le retour arrière, sans promettre une validation qui n'a pas été exécutée.

## Présenter une Pull Request

Décrivez la motivation, les fichiers concernés, les éventuelles migrations SQL, les tests réellement effectués et les limites connues. Ajoutez des captures si l'interface change.

Exemples de préfixes de commit : `feat:`, `fix:`, `ui:`, `security:`, `docs:`, `test:`, `chore:`.

## Secrets et divulgation responsable

Ne committez pas `config/config.php`, `config/mfa.key`, `.env`, logs, sauvegardes, dumps SQL, sessions ou pièces jointes. Signalez toute vulnérabilité exploitable par un canal privé conformément à [SECURITY.md](SECURITY.md).

## Documentation

Les évolutions publiques doivent être mentionnées dans [CHANGELOG.md](CHANGELOG.md). Conservez une documentation française et anglaise lorsque c'est possible.

Merci de contribuer au projet TicketFlow.
