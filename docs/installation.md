# Installer TicketFlow V1.4.0

L'installation de TicketFlow est conçue pour être effectuée **sans connaître Git, PHP, Apache ou MariaDB**. L'assistant se charge de configurer les composants nécessaires sur une machine compatible.

## Avant de commencer

Il vous faut uniquement :

- un serveur ou une machine virtuelle **Debian 13 (Trixie)**, avec accès Internet ;
- un compte autorisé à exécuter `sudo` ;
- un serveur dédié à TicketFlow (l'assistant refuse d'écraser un autre site ou une installation existante).

> **PHP 8.4 est requis.** Sur une distribution qui ne fournit pas cette version, l'assistant affiche une explication et s'arrête. Debian 13 est donc le choix recommandé pour les premiers tests.

## 1. Télécharger l'installateur

Depuis la branche GitHub V1.4.0, ouvrez le fichier [install.sh](https://github.com/blueGameTV/TicketFlow/blob/v1.4.0/install.sh), puis cliquez sur **Raw** pour l'enregistrer sous le nom `install.sh` sur votre machine Debian.

L'utilisateur n'a **pas besoin d'installer Git ou de cloner le dépôt**. TicketFlow sera téléchargé directement comme une archive HTTPS pendant l'installation.

## 2. Lancer l'installation

Dans le terminal, ouvrez le dossier où se trouve le fichier téléchargé et lancez :

```bash
sudo bash install.sh
```

L'assistant va vérifier le serveur, installer les dépendances disponibles via `apt`, récupérer les fichiers TicketFlow, configurer la base de données et Apache, appliquer les migrations puis contrôler le fonctionnement.

Les commandes techniques ne sont pas affichées en continu : elles sont conservées dans un journal réservé à l'administrateur dans `/var/log/ticketflow/`.

## 3. Créer le premier Administrateur

À la fin de l'installation interactive, l'assistant demande directement votre prénom, votre nom, un identifiant, une adresse e-mail et un mot de passe.

Le mot de passe est masqué et doit respecter les exigences de sécurité de V1.4.0. Vous n'avez **aucune autre commande à taper**.

Si cette dernière étape a été interrompue, reprenez-la localement avec :

```bash
sudo php /var/www/ticketflow/scripts/setup-admin.php
```

Le parcours `setup.php?token` n'est plus utilisé.

## 4. Accéder à TicketFlow

Une fois l'installation réussie, l'assistant affiche l'adresse d'accès à TicketFlow :

```text
http://ADRESSE_IP_DU_SERVEUR/login.php
```

Configurez **HTTPS** avant de rendre l'application accessible sur Internet.

## Mise à jour

Sur les installations par archive, Git n'est pas nécessaire. Le gestionnaire de mise à jour crée une sauvegarde avant de récupérer la nouvelle archive.

```bash
sudo bash /var/www/ticketflow/update.sh
```

Le dossier des sauvegardes est `/var/backups/ticketflow/`. Pour une installation plus ancienne utilisant Git, `update.sh` conserve le comportement adapté à cette installation.

La mise à jour par archive ne doit être utilisée en production qu'après validation de la migration et de la restauration sur une copie de test.

## En cas d'erreur

L'assistant explique l'étape qui a échoué et affiche le chemin du fichier de diagnostic. Vous pouvez lire ce journal localement avec :

```bash
sudo tail -n 80 /var/log/ticketflow/install-*.log
```

Ne partagez pas publiquement des journaux pouvant contenir des informations sensibles ; masquez les secrets éventuels avant tout signalement.

[Politique de sécurité](../SECURITY.md) · [Plan de validation V1.4.0](v1.4.0/TESTS.fr.md)

## Réparer une installation V1.4.0 déjà effectuée

Si l'installation a affiché « Terminal interactif absent », si `sudo tfmc` est indisponible ou si Apache renvoie **403 Forbidden**, **ne relancez pas `install.sh`** et ne supprimez pas la base.

Le correctif prépare les permissions du serveur web, configure la commande TFMC et vous propose de créer le premier Administrateur sans écraser les données existantes :

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.0/scripts/repair-install.sh | sudo bash
```

Il ouvrira ensuite TFMC. L'application doit être accessible via `http://IP_DU_SERVEUR/login.php` ; configurez HTTPS avant l'exposition sur Internet.
