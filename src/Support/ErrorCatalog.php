<?php
declare(strict_types=1);

namespace App\Support;

use Throwable;

final class ErrorCatalog
{
    private const ERRORS = [
        'TE-001' => ['area'=>'Système','title'=>'Configuration TicketFlow manquante','public'=>'TicketFlow ne peut pas charger sa configuration.','admin'=>'Vérifier config/config.php et ses permissions.'],
        'TE-002' => ['area'=>'Base de données','title'=>'Connexion à la base de données impossible','public'=>'TicketFlow ne peut pas accéder à sa base de données.','admin'=>'Vérifier MariaDB/MySQL, hôte, port, base et identifiants SQL.'],
        'TE-003' => ['area'=>'Base de données','title'=>'Erreur de requête SQL','public'=>'Une opération de base de données a échoué.','admin'=>'Consulter technical-errors.log et vérifier le schéma SQL.'],
        'TE-004' => ['area'=>'Base de données','title'=>'Migration ou schéma incompatible','public'=>'La structure de la base TicketFlow doit être vérifiée.','admin'=>'Vérifier les migrations et la version du schéma.'],
        'TE-005' => ['area'=>'Système','title'=>'Écriture sur le stockage impossible','public'=>'TicketFlow ne peut pas écrire un fichier nécessaire.','admin'=>'Vérifier storage/, logs/, cache/, sessions/ et uploads/.'],
        'TE-101' => ['area'=>'Sécurité','title'=>'Session ou CSRF invalide','public'=>'Votre session ou le formulaire n’est plus valide.','admin'=>'Vérifier les sessions PHP et la validation CSRF.'],
        'TE-102' => ['area'=>'Authentification','title'=>'Authentification impossible','public'=>'La connexion n’a pas pu être vérifiée.','admin'=>'Vérifier le compte et les journaux d’authentification.'],
        'TE-103' => ['area'=>'Authentification','title'=>'État de compte incompatible','public'=>'Le compte ne permet pas cette opération.','admin'=>'Vérifier activation, verrouillage et changement forcé du mot de passe.'],
        'TE-104' => ['area'=>'Sécurité','title'=>'Permission insuffisante','public'=>'Vous n’êtes pas autorisé à effectuer cette opération.','admin'=>'Vérifier le rôle et le périmètre utilisateur.'],
        'TE-105' => ['area'=>'Authentification','title'=>'Réinitialisation du mot de passe impossible','public'=>'La procédure de mot de passe n’a pas pu être terminée.','admin'=>'Vérifier jeton, expiration et état du compte.'],
        'TE-106' => ['area'=>'Sécurité','title'=>'Second facteur requis','public'=>'Votre organisation impose l’authentification multifacteur.','admin'=>'Vérifier l’inscription TOTP et la politique Services.'],
        'TE-107' => ['area'=>'Sécurité','title'=>'Politique de mot de passe non respectée','public'=>'Le nouveau mot de passe ne respecte pas les règles définies.','admin'=>'Vérifier la politique de complexité dans Services et les validations serveur.'],
        'TE-108' => ['area'=>'Sécurité','title'=>'Session expirée pour inactivité','public'=>'Votre session a expiré. Reconnectez-vous.','admin'=>'Contrôler la durée d’inactivité définie dans Services.'],
        'TE-109' => ['area'=>'Sécurité','title'=>'Code MFA ou de récupération invalide','public'=>'Le code de sécurité fourni est invalide ou expiré.','admin'=>'Contrôler la validation TOTP, la dérive horaire et les limitations de tentatives.'],
        'TE-207' => ['area'=>'Tickets','title'=>'Présence temps réel indisponible','public'=>'La liste des personnes présentes sur le ticket est temporairement indisponible.','admin'=>'Vérifier ticket_view_presence, API ticket-presence et politiques Services.'],
        'TE-703' => ['area'=>'API','title'=>'Liste déroulante incompatible','public'=>'Un menu de sélection n’a pas pu être affiché correctement.','admin'=>'Vérifier custom-selects.js et les règles de menu dans app.css.'],
        'TE-803' => ['area'=>'Mise à jour','title'=>'Archive de mise à jour non vérifiée','public'=>'L’archive de mise à jour a été refusée.','admin'=>'Vérifier l’origine, la somme SHA-256 et la signature éditrice lorsque disponible.'],
        'TE-804' => ['area'=>'Mise à jour','title'=>'Sauvegarde ou restauration incomplète','public'=>'L’opération de sauvegarde ou de restauration nécessite une vérification.','admin'=>'Contrôler les sauvegardes MariaDB, les fichiers et les journaux TFMC.'],
        'TE-201' => ['area'=>'Tickets','title'=>'Création de ticket impossible','public'=>'Le ticket n’a pas pu être créé.','admin'=>'Vérifier TicketService, type, catégorie, priorité et base de données.'],
        'TE-202' => ['area'=>'Tickets','title'=>'Modification de ticket impossible','public'=>'Le ticket n’a pas pu être modifié.','admin'=>'Vérifier workflow, statut et permissions.'],
        'TE-203' => ['area'=>'Tickets','title'=>'Affectation ou transfert impossible','public'=>'Le ticket n’a pas pu être affecté ou transféré.','admin'=>'Vérifier le Support IT cible et les règles d’affectation.'],
        'TE-204' => ['area'=>'Tickets','title'=>'Message de ticket impossible','public'=>'Le message n’a pas pu être ajouté.','admin'=>'Vérifier ticket_messages et les permissions.'],
        'TE-205' => ['area'=>'Workflow','title'=>'Validation Manager impossible','public'=>'La validation Manager n’a pas pu être traitée.','admin'=>'Vérifier N+1, Manager final, étape et manager_approvals.'],
        'TE-206' => ['area'=>'Workflow','title'=>'Résolution impossible','public'=>'La résolution n’a pas pu être enregistrée.','admin'=>'Vérifier le statut et la confirmation utilisateur.'],
        'TE-301' => ['area'=>'Administration','title'=>'Opération utilisateur impossible','public'=>'L’opération sur le compte utilisateur a échoué.','admin'=>'Vérifier les dépendances du compte et les contraintes SQL.'],
        'TE-302' => ['area'=>'Administration','title'=>'Opération groupe impossible','public'=>'L’opération sur le groupe a échoué.','admin'=>'Vérifier le Manager, les membres et les contraintes.'],
        'TE-303' => ['area'=>'Administration','title'=>'Import utilisateurs impossible','public'=>'Le fichier utilisateurs n’a pas pu être importé.','admin'=>'Vérifier CSV/XLSX, colonnes et données.'],
        'TE-401' => ['area'=>'Fichiers','title'=>'Upload impossible','public'=>'Le fichier n’a pas pu être envoyé.','admin'=>'Vérifier taille, MIME et storage/uploads/.'],
        'TE-402' => ['area'=>'Fichiers','title'=>'Pièce jointe indisponible','public'=>'La pièce jointe ne peut pas être ouverte.','admin'=>'Vérifier le fichier, son enregistrement et les permissions.'],
        'TE-403' => ['area'=>'Exports','title'=>'Export Excel impossible','public'=>'Le fichier Excel n’a pas pu être généré.','admin'=>'Vérifier ExcelExportService et les sorties PHP parasites.'],
        'TE-501' => ['area'=>'E-mail','title'=>'Envoi e-mail impossible','public'=>'L’e-mail TicketFlow n’a pas pu être envoyé.','admin'=>'Vérifier SMTP, file e-mail et mail.log.'],
        'TE-502' => ['area'=>'Notifications','title'=>'Notification impossible','public'=>'La notification n’a pas pu être créée.','admin'=>'Vérifier NotificationService et les préférences.'],
        'TE-601' => ['area'=>'Service','title'=>'Alerte de service impossible','public'=>'L’alerte n’a pas pu être traitée.','admin'=>'Vérifier ServiceAlertService et les dates.'],
        'TE-602' => ['area'=>'Service','title'=>'Maintenance impossible','public'=>'La maintenance n’a pas pu être traitée.','admin'=>'Vérifier MaintenanceService et les dates.'],
        'TE-701' => ['area'=>'API','title'=>'Erreur API TicketFlow','public'=>'La requête TicketFlow n’a pas pu être traitée.','admin'=>'Vérifier endpoint API, session et technical-errors.log.'],
        'TE-702' => ['area'=>'Temps réel','title'=>'Synchronisation temps réel impossible','public'=>'La synchronisation en direct a rencontré un problème.','admin'=>'Vérifier les endpoints live-* et les réponses HTTP.'],
        'TE-801' => ['area'=>'Installation','title'=>'Installation ou setup impossible','public'=>'L’installation TicketFlow n’a pas pu être terminée.','admin'=>'Vérifier setup.php, prérequis, base et permissions.'],
        'TE-802' => ['area'=>'Mise à jour','title'=>'Mise à jour impossible','public'=>'La mise à jour TicketFlow n’a pas pu être terminée.','admin'=>'Vérifier update.sh, migrations et sauvegarde.'],
        'TE-006' => ['area'=>"Système",'title'=>"Module PHP manquant",'public'=>"Un composant du serveur est indisponible.",'admin'=>"Vérifier php -m et les extensions requises."],
        'TE-007' => ['area'=>"Système",'title'=>"Permissions web incorrectes",'public'=>"Le serveur ne peut pas accéder à TicketFlow.",'admin'=>"Vérifier les permissions de public/, src/, templates/ et config/."],
        'TE-008' => ['area'=>"Système",'title'=>"Service Apache indisponible",'public'=>"Le serveur web ne répond pas.",'admin'=>"Vérifier systemctl status apache2 et les journaux Apache."],
        'TE-009' => ['area'=>"Base de données",'title'=>"Service MariaDB indisponible",'public'=>"La base de données ne répond pas.",'admin'=>"Vérifier systemctl status mariadb et la connectivité SQL."],
        'TE-010' => ['area'=>"Système",'title'=>"Configuration HTTPS incorrecte",'public'=>"La connexion sécurisée doit être vérifiée.",'admin'=>"Vérifier le VirtualHost TLS et le certificat."],
        'TE-110' => ['area'=>"Sécurité",'title'=>"Compte temporairement verrouillé",'public'=>"Réessayez plus tard.",'admin'=>"Vérifier les limites de connexion et le délai de blocage."],
        'TE-111' => ['area'=>"Sécurité",'title'=>"Inscription MFA incomplète",'public'=>"L’authentification multifacteur doit être configurée.",'admin'=>"Vérifier l’inscription TOTP et la politique Services."],
        'TE-112' => ['area'=>"Sécurité",'title'=>"Code de récupération épuisé",'public'=>"Aucun code de récupération n’est disponible.",'admin'=>"Vérifier les codes de secours et la régénération sécurisée."],
        'TE-113' => ['area'=>"Authentification",'title'=>"Lien de récupération expiré",'public'=>"Ce lien de récupération n’est plus valide.",'admin'=>"Vérifier expiration et consommation du jeton."],
        'TE-114' => ['area'=>"Sécurité",'title'=>"Accès API refusé",'public'=>"Cette opération n’est pas autorisée.",'admin'=>"Vérifier session, rôle, CSRF et périmètre du ticket."],
        'TE-208' => ['area'=>"Tickets",'title'=>"Actualisation de présence en échec",'public'=>"La liste des visiteurs ne peut pas être actualisée.",'admin'=>"Vérifier API ticket-presence, session et requêtes réseau."],
        'TE-209' => ['area'=>"Tickets",'title'=>"Ticket introuvable",'public'=>"Ce ticket n’est plus disponible.",'admin'=>"Vérifier son numéro, archivage et suppression logique."],
        'TE-210' => ['area'=>"Tickets",'title'=>"Pièce jointe refusée",'public'=>"Cette pièce jointe n’est pas autorisée.",'admin'=>"Vérifier les limites MIME, taille et permissions du ticket."],
        'TE-211' => ['area'=>"Workflow",'title'=>"Transition de statut refusée",'public'=>"Ce changement de statut est impossible.",'admin'=>"Vérifier les transitions et droits par rôle."],
        'TE-212' => ['area'=>"Workflow",'title'=>"Validation non disponible",'public'=>"Cette validation ne peut pas être effectuée.",'admin'=>"Vérifier l’étape, le responsable et l’état de la demande."],
        'TE-304' => ['area'=>"Administration",'title'=>"Politique Services non sauvegardée",'public'=>"Les paramètres de sécurité n’ont pas été enregistrés.",'admin'=>"Vérifier app_settings, CSRF et les contrôles côté serveur."],
        'TE-305' => ['area'=>"Administration",'title'=>"Journal d’audit indisponible",'public'=>"Les événements d’audit ne peuvent pas être consultés.",'admin'=>"Vérifier permissions et tables du journal d’audit."],
        'TE-306' => ['area'=>"Administration",'title'=>"Paramètres utilisateur non enregistrés",'public'=>"Les préférences ne peuvent pas être sauvegardées.",'admin'=>"Vérifier user_preferences et les permissions SQL."],
        'TE-404' => ['area'=>"Fichiers",'title'=>"Espace disque insuffisant",'public'=>"L’espace disponible est insuffisant.",'admin'=>"Vérifier df -h, quotas et rétention des sauvegardes."],
        'TE-405' => ['area'=>"Fichiers",'title'=>"Dossier de stockage indisponible",'public'=>"Le stockage du logiciel est inaccessible.",'admin'=>"Vérifier les droits et le volume de storage/."],
        'TE-503' => ['area'=>"Notifications",'title'=>"Envoi différé",'public'=>"La notification n’a pas encore été distribuée.",'admin'=>"Vérifier la file de notifications et le cron."],
        'TE-603' => ['area'=>"Service",'title'=>"Configuration de service invalide",'public'=>"Les paramètres de service doivent être vérifiés.",'admin'=>"Vérifier les bornes, la politique MFA et le formulaire."],
        'TE-704' => ['area'=>"API",'title'=>"Réponse JSON invalide",'public'=>"L’actualisation de la page a échoué.",'admin'=>"Vérifier les réponses API, Content-Type et journaux PHP."],
        'TE-705' => ['area'=>"API",'title'=>"Session expirée pendant la synchronisation",'public'=>"La session a expiré pendant l’actualisation.",'admin'=>"Vérifier le renouvellement de session et la réponse HTTP 401."],
        'TE-706' => ['area'=>"Interface",'title'=>"Ressource CSS ou JavaScript indisponible",'public'=>"Un composant de l’interface n’a pas été chargé.",'admin'=>"Vérifier app.css, scripts, cache et HTTP 404."],
        'TE-805' => ['area'=>"Installation",'title'=>"Version PHP non compatible",'public'=>"Cette version de PHP n’est pas prise en charge.",'admin'=>"Vérifier PHP 8.4+ et les modules obligatoires."],
        'TE-806' => ['area'=>"Installation",'title'=>"Création du compte initial interrompue",'public'=>"Le compte Administrateur n’a pas pu être créé.",'admin'=>"Reprendre setup-admin.php localement sans réinstaller."],
        'TE-807' => ['area'=>"Mise à jour",'title'=>"Migration SQL non terminée",'public'=>"La mise à jour des données n’a pas abouti.",'admin'=>"Vérifier les sauvegardes et migrations avant toute nouvelle tentative."],
        'TE-808' => ['area'=>"Mise à jour",'title'=>"Restauration à vérifier",'public'=>"La restauration de TicketFlow nécessite un contrôle.",'admin'=>"Tester les fichiers, la base et la clé MFA restaurés."],
        'TE-999' => ['area'=>'Système','title'=>'Erreur technique inattendue','public'=>'Une erreur technique inattendue est survenue.','admin'=>'Rechercher TE-999 et sa référence dans technical-errors.log.'],
    ];

    public static function all(): array { return self::ERRORS; }
    public static function get(string $code): array { return self::ERRORS[$code] ?? self::ERRORS['TE-999']; }

    public static function log(string $code, Throwable|string|null $error = null, array $context = []): string
    {
        if (!isset(self::ERRORS[$code])) $code = 'TE-999';
        try { $reference = strtoupper(bin2hex(random_bytes(4))); }
        catch (Throwable) { $reference = strtoupper(substr(sha1(uniqid('', true)), 0, 8)); }

        $dir = dirname(__DIR__, 2) . '/storage/logs';
        if (!is_dir($dir)) @mkdir($dir, 0770, true);
        $message = '';
        if ($error instanceof Throwable) {
            $message = $error->getMessage();
            $context['exception'] = $error::class;
            $context['file'] = $error->getFile();
            $context['line'] = $error->getLine();
            $context['trace'] = $error->getTraceAsString();
        } elseif (is_string($error)) $message = $error;

        @file_put_contents($dir . '/technical-errors.log', json_encode([
            'timestamp'=>date('c'),'code'=>$code,'reference'=>$reference,'message'=>$message,'context'=>$context
        ], JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES) . PHP_EOL, FILE_APPEND|LOCK_EX);
        return $reference;
    }

    public static function publicText(string $code, string $reference): string
    {
        return self::get($code)['public'] . ' Code : ' . $code . ' · Référence : ' . $reference;
    }
}
