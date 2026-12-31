# Contribuer à TicketFlow

Bienvenue ! **Toutes les contributions utiles sont les bienvenues**, même si vous n'avez jamais écrit une ligne de code.

TicketFlow est un projet public de gestion des demandes informatiques. Ce document explique comment **signaler un problème**, **proposer une amélioration**, **améliorer la documentation** ou **envoyer du code**.

## Je ne suis pas informaticien : comment aider ?

Vous pouvez participer directement sur GitHub, sans installer d'outil :

- **Signaler un bug** : [ouvrir une Issue](https://github.com/blueGameTV/TicketFlow/issues/new).
- **Proposer une fonctionnalité** : expliquer ce qui manque et pourquoi ce serait utile.
- **Corriger une explication** : ouvrir un fichier Markdown sur GitHub, cliquer sur le crayon de modification et proposer votre changement.
- **Aider à traduire** : vérifier les textes français et anglais et signaler ceux qui ne correspondent pas.

Avant de créer un signalement, consultez les [Issues existantes](https://github.com/blueGameTV/TicketFlow/issues) pour éviter les doublons.

### Exemple de signalement

```text
Version de TicketFlow : 1.4.1
Mon rôle : Collaborateur
Page : Nouveau ticket

Ce que je fais : je clique sur Envoyer après avoir rempli le formulaire.
Ce qui devrait se passer : mon ticket est enregistré.
Ce qui se passe : un message d'erreur apparaît.

Message d'erreur : [copier le code, sans informations sensibles]
```

Une capture d'écran peut être utile, mais **masquez** les noms, e-mails, identifiants, contenus de tickets et toutes les données d'entreprise.

## J'ai une idée

Décrivez simplement le besoin, à qui cela servirait et le résultat souhaité. Vous n'avez pas besoin de proposer une technologie particulière. Par exemple : « En tant que Manager, je souhaite voir toutes les validations en attente sur une seule page ».

## Je souhaite modifier le code

La branche **`main` est la branche de distribution stable**. Les modifications doivent passer par une **Pull Request (PR)** : c'est une proposition de changement vérifiable avant son intégration.

Une contribution classique suit ce parcours :

1. Ouvrir le dépôt [TicketFlow](https://github.com/blueGameTV/TicketFlow).
2. Créer une copie du dépôt (*Fork*) ou une branche de travail.
3. Modifier les fichiers nécessaires.
4. Tester les modifications sur une machine ou un environnement de développement.
5. Ouvrir une Pull Request vers **`main`**, sauf si le mainteneur demande une autre branche pour un futur développement.

Exemples de noms de branches : `fix/affichage-tickets`, `feature/export-groupes`, `docs/guide-debutant`, `security/controle-sessions`.

**Important :** une version peut aussi posséder un tag Git portant le même nom qu'une branche. Lorsque vous utilisez Git dans le terminal, indiquez explicitement la branche ou le tag voulu afin d'éviter les références ambiguës.

### Pour les développeurs : démarrage

Une méthode possible depuis une copie du dépôt :

```bash
git switch main
git pull --ff-only origin main
git switch -c fix/ma-correction
```

Envoyez ensuite votre branche sur votre copie du dépôt et ouvrez une PR. Git est nécessaire pour contribuer ou déployer avec Docker Compose, mais pas pour une installation native par archive.

## Règles à respecter

### Une PR = un sujet identifiable

Une bonne contribution décrit le problème, le changement proposé, les tests effectués et, si nécessaire, les captures avant/après. Évitez de mélanger une modification de sécurité, un changement de base de données et une refonte complète de l'interface sans lien fonctionnel.

### Respecter les rôles et les données

TicketFlow utilise quatre rôles : Administrateur, Support IT (`IT` dans le code), Manager et Collaborateur. Les autorisations doivent être vérifiées **côté serveur**, pas uniquement en cachant un bouton.

Pour les actions sensibles :

- Vérifier l'authentification, les permissions et la protection CSRF.
- Valider les champs envoyés par le navigateur et utiliser des requêtes SQL préparées.
- Ne pas afficher les données d'un autre utilisateur sans autorisation.
- Ne jamais stocker de mot de passe, code MFA ou secret en clair.
- Conserver les pièces jointes dans un espace protégé et contrôler les téléchargements.

### Conserver la compatibilité des installations

Une modification ne doit pas obliger les utilisateurs à réinstaller TicketFlow et perdre leurs tickets. Toute nouvelle table ou colonne doit être accompagnée d'une **migration additive** et testée sur une base déjà remplie.

Les migrations SQL du projet sont conservées dans `database/migrations/`. Les fichiers sensibles d'une installation réelle ne doivent jamais être ajoutés au dépôt.

### Conventions PHP et interface

TicketFlow 1.4.1 nécessite **PHP 8.3+** (version fournie par la distribution prise en charge), Apache2 ou Nginx et MariaDB ou PostgreSQL. Docker Compose est facultatif. Pour un nouveau fichier PHP, utilisez généralement :

```php
<?php
declare(strict_types=1);
```

Tous les nouveaux styles applicatifs doivent être intégrés dans **`public/assets/css/app.css`** : ne réintroduisez pas des fichiers CSS séparés pour chaque correction.

Vérifiez les deux langues (`lang/fr.php` et `lang/en.php`), le thème clair/sombre et la lisibilité à **1920 × 1080**, **1366 × 768** et sur mobile. Les interfaces dynamiques ne doivent pas exiger une actualisation complète pour afficher des notifications, des statuts ou la présence sur les tickets lorsque ces fonctionnalités sont prévues pour s'actualiser automatiquement.

## Tester avant une Pull Request

Les commandes suivantes s'adressent aux personnes ayant un environnement de développement :

```bash
find public src templates scripts -name '*.php' -print0 | xargs -0 -r -n1 php -l
bash -n install.sh
bash -n update.sh
php scripts/healthcheck.php
php scripts/route_check.php
```

Ces contrôles ne remplacent pas des tests fonctionnels. Selon votre modification, vérifiez l'installation vierge, la mise à jour, les quatre rôles, la MFA, les imports/exports et les droits sur les tickets. Les vérifications GitHub Actions sont utiles, mais **un contrôle de syntaxe réussi ne garantit pas qu'une fonctionnalité marche en production**.

Indiquez dans votre PR comment vous avez testé le changement. Si vous ne pouvez pas le tester, précisez-le explicitement.

## Proposer une correction de sécurité

**Ne publiez jamais de détails permettant d'exploiter une vulnérabilité dans une Issue ou une PR publique.**

Utilisez le [signalement privé de vulnérabilité GitHub](https://github.com/blueGameTV/TicketFlow/security/advisories/new) si l'option est disponible ; sinon, contactez le mainteneur en privé avant toute divulgation. Consultez [SECURITY.md](SECURITY.md).

## Ce qu'il ne faut jamais partager

Le dépôt et les Issues sont publics. Ne téléversez jamais de vrais mots de passe, clés MFA, jetons, fichiers `config/config.php`, pièces jointes d'entreprise, sauvegardes SQL ou journaux contenant des informations personnelles.

## Questions et suivi

Expliquez ce que vous voulez faire et ce qui vous bloque dans une Issue non sensible. Une petite correction de documentation ou une explication plus claire peut être aussi utile qu'une nouvelle fonctionnalité.

Merci de participer à TicketFlow.
