# Installer TicketFlow 1.4.0

Ce guide s'adresse aussi bien à une personne qui découvre Linux qu'à un administrateur système.

## Avant de commencer

TicketFlow s'installe sur une machine ou une **VM dédiée**, de préférence sous **Debian 13 (Trixie)**, avec une connexion Internet, le programme `curl` et un compte disposant de droits administrateur.

Il n'est pas nécessaire de connaître Git, PHP ou MariaDB : l'assistant installe et configure automatiquement les composants compatibles.

> **Droits administrateur :** l'installation modifie le serveur et doit être autorisée par le système. La commande ci-dessous ne contient pas de préfixe d'élévation des droits ; si nécessaire, le programme demande automatiquement les autorisations du compte administrateur. Si votre système n'autorise pas cette opération, connectez-vous d'abord en tant qu'administrateur du serveur.

## 1. Préparer Debian : commandes APT à copier-coller

Dans le terminal **Administrateur / root** de Debian 13, copiez exactement :

```bash
apt update
apt install -y apache2 mariadb-server mariadb-client curl tar openssl ca-certificates php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
```

Si vous n'êtes pas connecté en root et que vous connaissez son mot de passe, `su -` permet d'ouvrir une session administrateur. Si votre compte n'y est pas autorisé, contactez l'administrateur du serveur. Ces commandes ne contiennent pas `sudo`, mais requièrent bien des **droits administrateur**.

APT est le programme de Debian qui installe les logiciels : Apache sert à afficher TicketFlow, MariaDB à enregistrer les tickets, PHP à faire fonctionner l'application et curl à télécharger les fichiers.

## 2. Installation simple — une commande

Toujours dans ce terminal, après la publication de la version 1.4.0 sur la branche stable `main` :

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/main/install.sh | bash
```

**Cette commande installe la version présente sur `main` au moment de son exécution.** Tant que la mise en production de 1.4.0 n'est pas terminée, `main` peut encore contenir 1.3.2.

Le script vérifie la distribution, installe Apache/MariaDB/PHP, récupère TicketFlow par archive HTTPS sans Git, prépare la base de données, applique les migrations et configure le serveur. Il demande ensuite le premier compte Administrateur dans le terminal, puis ouvre la console **TFMC**.

L'assistant refuse d'écraser une installation existante ou un autre site qu'il ne peut pas gérer sans risque.

### Installer depuis la branche de test 1.4.0 avant sa publication

Sur une VM de test dédiée uniquement :

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.0/install.sh | bash
```

Pour une installation d'entreprise, relisez le script avant de l'exécuter : toute commande qui télécharge un script et l'exécute doit provenir d'une source de confiance.

## 3. Après l'installation

L'adresse affichée ressemble à :

```text
http://ADRESSE_IP_DU_SERVEUR/login.php
```

Vous pouvez vous connecter avec l'Administrateur créé. **Configurez HTTPS avant de donner un accès à TicketFlow depuis Internet.** L'installation Apache ne garantit pas la présence d'un certificat TLS valide.

Le journal technique est enregistré sous `/var/log/ticketflow/`.

## Pour comprendre les dépendances

L'installateur utilise automatiquement APT pour installer les paquets adaptés :

| Service | Paquets Debian |
| --- | --- |
| Site web | `apache2` |
| Base de données | `mariadb-server`, `mariadb-client` |
| Interpréteur | `php`, `php-cli`, `libapache2-mod-php` |
| Extensions | `php-mysql`, `php-mbstring`, `php-xml`, `php-zip`, `php-curl` |
| Téléchargement et sécurité | `curl`, `tar`, `openssl`, `ca-certificates` |

PHP **8.4+** et les modules requis (dont PDO MySQL, mbstring et Sodium) doivent être disponibles via la distribution ou son dépôt de paquets compatible.

## Problèmes courants

**La commande curl est introuvable :** un administrateur doit installer l'utilitaire `curl` sur la machine. Sans outil de téléchargement, la commande de lancement ne peut pas fonctionner.

**L'autorisation administrateur est refusée :** le compte ne peut pas installer Apache et MariaDB. Utilisez un compte administrateur ou contactez le responsable de votre serveur.

**Une installation existe déjà :** ne relancez pas l'installateur ; utilisez le système de mise à jour.

**Vous ne pouvez pas accéder à TicketFlow :** vérifiez l'adresse, Apache, le pare-feu, les permissions et le journal d'installation. Ne partagez aucun mot de passe, clé MFA ou fichier de configuration dans une Issue publique.

## Mise à jour d'une installation existante

Depuis une session administrateur du serveur :

```bash
bash /var/www/ticketflow/update.sh
```

Ne relancez jamais l'installation complète pour mettre à jour. L'outil effectue une sauvegarde avant les migrations ; conservez également une copie indépendante.

Consultez [le guide de mise à jour](upgrade.md), [la sécurité](../SECURITY.md) et [le README](../README.md).
