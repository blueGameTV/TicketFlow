# Sécurité de TicketFlow

La sécurité concerne tout le monde : les personnes qui utilisent TicketFlow, les responsables informatiques, les administrateurs de serveur et les personnes qui contribuent au projet.

Ce document est **public** afin que chacun comprenne les protections disponibles, les précautions à prendre et la marche à suivre pour signaler un problème. En revanche, les **secrets d'une installation doivent rester privés**.

## Versions et politique de mise à jour

| Version | Recommandation |
| --- | --- |
| **1.4.1** | Version stable recommandée dès sa publication — Infrastructure & Compatibility Update |
| **1.4.0** | Version stable précédente — mise à jour vers 1.4.1 recommandée après sauvegarde et validation |
| 1.3.x | Versions anciennes : migration à préparer et à tester |
| 1.2.x / 1.1.x / 1.0.x | Versions anciennes : migration à préparer et à tester |
| Versions de test / développement | À éviter en production |

La distribution officielle est publiée via les [releases GitHub](https://github.com/blueGameTV/TicketFlow/releases). Une branche de préparation ne constitue pas à elle seule une release publiée.

Avant toute mise à jour, effectuez une sauvegarde et vérifiez que vous êtes en mesure de la restaurer.

## J'ai découvert un problème de sécurité

Une faille peut permettre à quelqu'un de consulter un ticket sans autorisation, de contourner un contrôle d'accès ou d'accéder à une information sensible.

**Ne partagez pas publiquement les étapes permettant d'exploiter une faille.** Une Issue publique peut être lue par n'importe qui, y compris par des personnes malveillantes.

Pour signaler une vulnérabilité :

1. Utilisez de préférence le [signalement privé de vulnérabilité GitHub](https://github.com/blueGameTV/TicketFlow/security/advisories/new), si cette fonction est activée.
2. Sinon, contactez le mainteneur par un moyen privé via les informations disponibles sur le dépôt.
3. Décrivez la version, la fonction concernée, les conditions nécessaires et le risque constaté, **sans transmettre de vrais secrets ni de données personnelles**.

Vous pouvez signaler publiquement un **bug fonctionnel non sensible** dans les [Issues](https://github.com/blueGameTV/TicketFlow/issues).

Aucun délai de réponse ou de correction n'est garanti par ce document. Les informations de sécurité seront communiquées de manière adaptée à la gravité et à la correction disponible.

## Règles simples pour tout utilisateur

- Choisissez un mot de passe unique et suffisamment long, et ne le partagez pas.
- Activez la **MFA** lorsqu'elle est proposée : c'est une seconde vérification lors de la connexion.
- Gardez vos codes de récupération MFA dans un endroit privé.
- Vérifiez que vous utilisez la bonne adresse TicketFlow, surtout avant de saisir votre mot de passe.
- Déconnectez-vous d'un ordinateur partagé.
- Signalez à votre support informatique toute activité ou demande inhabituelle.

**Une personne du Support IT n'a pas besoin de connaître votre mot de passe ou votre code MFA** pour vous aider.

## Mesures de protection de la version 1.4.1

TicketFlow utilise des mécanismes de sécurité tels que :

- Mots de passe stockés sous forme de hachages plutôt qu'en clair et règle de **12 caractères minimum**.
- Règles de complexité et de renouvellement administrables dans **Services**.
- MFA **TOTP** (codes générés par une application d'authentification), récupération et obligations définies pour tous, par rôle ou pour un compte.
- Limitation des tentatives de connexion et gestion de l'expiration des sessions.
- Vérification des rôles et des permissions côté serveur ; protection des actions sensibles contre les requêtes non autorisées.
- Contrôles sur l'accès aux tickets et aux pièces jointes ; journaux d'audit.
- Création du premier Administrateur depuis une console locale, sans lien de configuration à usage public.
- Console d'administration locale **TFMC**.

La MFA par **e-mail** n'est pas présentée comme une méthode stable de la version 1.4.1 ; le système de messagerie reste en évolution.

**Ces mécanismes réduisent les risques mais ne constituent pas une garantie d'absence de vulnérabilité ni une certification de conformité.** Leur efficacité dépend également de la configuration du serveur et des mises à jour.

## Protéger l'installation — pour les responsables informatiques

### Serveur et réseau

TicketFlow utilise PHP avec Apache2 ou Nginx et MariaDB ou PostgreSQL, sur Debian/Ubuntu compatible ou Docker Compose. Le serveur doit être à jour, les accès administrateurs limités et les journaux surveillés.

**HTTPS** doit être configuré avant une exposition sur Internet. Une adresse commençant par `http://` ne fournit pas le chiffrement des échanges offert par HTTPS. L'installateur peut configurer le serveur web sans déployer automatiquement un certificat TLS public.

Pour une installation sur un serveur dédié, l'assistant prépare les composants nécessaires. Une commande d'installation facile d'accès n'annule jamais l'obligation de disposer des **droits administrateur** pour installer des services et des paquets système.

### Configuration et secrets

Ne publiez jamais les fichiers ni informations suivants :

| Information | Pourquoi la protéger |
| --- | --- |
| `config/config.php` | Peut contenir les paramètres et identifiants de connexion de l'application |
| `.ticketflow-secrets/` (Docker) | Identifiants SQL et clé MFA, à protéger hors des accès web |
| `config/mfa.key` | Secret nécessaire à certaines opérations MFA |
| Mots de passe et codes de récupération | Permettent potentiellement d'accéder à des comptes |
| Cookies de session, jetons, clés API | Peuvent accorder un accès à des systèmes |
| Sauvegardes SQL et fichiers de `storage/` | Peuvent contenir des tickets, pièces jointes et données personnelles |
| Journaux techniques | Peuvent contenir des adresses, identifiants ou données sensibles |

Les fichiers secrets doivent être lisibles uniquement par les comptes système nécessaires. Ne placez pas les répertoires de sauvegarde ou de stockage privé sous une adresse web accessible à tous.

### Sauvegardes et mises à jour

Conservez des sauvegardes **chiffrées ou protégées** de la base MariaDB ou PostgreSQL, des pièces jointes et des clés indispensables à la restauration. Testez régulièrement une restauration sur une machine isolée.

Le système de mise à jour prévoit une sauvegarde avant modification. Elle **ne remplace pas** un plan de sauvegarde indépendant, et une mise à jour doit être validée sur une copie de test avant d'être lancée en production.

Pour une mise à jour, téléchargez le gestionnaire de la version cible et suivez le guide correspondant au mode natif ou Docker. Ne changez ni moteur SQL ni secrets pendant la mise à jour.

Ne relancez pas l'installateur complet sur une instance existante. Consultez le [guide de mise à jour](docs/upgrade.md).

### Vérifications techniques

Sur un serveur de recette, les commandes suivantes aident à contrôler l'installation :

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/security_audit.php
php scripts/route_check.php
php scripts/release_check.php
```

Certains contrôles peuvent nécessiter les droits du compte système approprié. Un résultat positif ne constitue pas un audit de sécurité complet ; vérifiez également les permissions, la connexion, la MFA, les sauvegardes et la restauration.

## Contribuer de façon sécurisée

Les contributions sont publiques, sauf les signalements privés de vulnérabilités. Avant d'ouvrir une Pull Request, assurez-vous que les contrôles d'accès fonctionnent côté serveur, que les formulaires sensibles utilisent une protection CSRF et que les requêtes SQL acceptant des données utilisateur sont préparées correctement.

Ne publiez pas une installation réelle d'entreprise ni des pièces jointes ou bases de données de production. Consultez [CONTRIBUTING.md](CONTRIBUTING.md).

## Transparence et limites

TicketFlow est un logiciel de support informatique, **pas** un remplacement automatique des politiques de sécurité, de sauvegarde et de conformité d'une organisation. Les fonctions de sécurité, les dépendances, les limites connues et les changements de version sont documentés publiquement. Les secrets, accès et rapports d'incidents non corrigés doivent rester privés afin de protéger les utilisateurs.

Pour découvrir l'application, consultez le [README](README.md) et le [journal des modifications](CHANGELOG.md).
