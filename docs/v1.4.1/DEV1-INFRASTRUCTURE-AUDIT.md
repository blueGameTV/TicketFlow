# TicketFlow V1.4.1 — DEV1 : audit d'infrastructure / Infrastructure audit

> Document de développement / Development document — DEV1 (#46).
> Référence auditée / Audited revision: `fa3a9a628a58ce844f199d0eba82e14005683dce` (`v1.4.1`, VERSION = 1.4.0).
> Audit statique du 28 décembre 2026 ; aucun résultat d'installation en VM ou conteneur n'est revendiqué.

## Français

### 1. Périmètre et état initial

124 fichiers sélectionnés ont été lus intégralement : 99 PHP, 12 SQL et 13 scripts, configurations, workflow ou documents. La sélection couvre le schéma et ses 11 migrations SQL, `src/`, les points d'entrée PHP de `public/`, les scripts système, l'installateur, les deux modes de mise à jour, les exemples de configuration et la CI. Elle ne constitue pas un audit exhaustif de sécurité ni un test fonctionnel.

| Composant | État observé à la V1.4.0 | Travail V1.4.1 |
| --- | --- | --- |
| Application | PHP, PDO, logique métier injectée dans les services via `src/bootstrap.php` | Garder le noyau PHP et les fonctionnalités existantes |
| Serveur web | Apache2 + mod_php ; racine publique `public/` | Apache2 **ou** Nginx/PHP-FPM, sans obligation de changement |
| SQL | MariaDB, PDO MySQL, port par défaut 3306 | MariaDB **ou** PostgreSQL, port par défaut 5432 |
| Distribution | `install.sh` accepte déjà les ID Debian/Ubuntu et exige APT, systemd et PHP >= 8.4 ; Debian 13 est documentée | Qualifier les versions Ubuntu et Debian, ne pas confondre détection et support réel |
| Déploiement | Natif, archive HTTPS ; update historique Git et mode archive | Natif **ou** Docker Compose avec des images versionnées |
| Tâches | Cron `scripts/cron/run.php` toutes les 5 minutes | Un seul ordonnanceur par déploiement ; service dédié en Docker |
| État persistant | DB, `config/config.php`, `config/mfa.key`, uploads/avatars, logs/cache/sessions | Préserver DB, configuration, clé MFA et fichiers persistants ; définir précisément la politique de session/log/cache |
| CI | Workflow `.github/workflows/v140-checks.yml`, syntaxe et contrôles statiques, branches main/v1.4.0 | Ajouter la branche v1.4.1, tests unitaires/intégration et matrice réelle |

### 2. Dépendances SQL à traiter (DEV2–DEV3)

Il ne suffit pas de remplacer le DSN. Le moteur actuel est codé en dur dans `src/Database/Database.php:19–23`. La configuration exemple ne comporte pas de sélection de moteur (`config/config.example.php:24–31`). Les scripts de configuration/maintenance contournent parfois la classe centrale.

| Famille | Emplacements vérifiés (exemples) | Adaptation / risque |
| --- | --- | --- |
| Connexions spécifiques | Database.php ; scripts/setup-admin.php ; setup-status.php ; mfa-migrate.php ; tfmc.php ; repair-install.sh ; update.sh | Un contrat de connexion unique. Configuration historique sans moteur = MariaDB. Aucun changement de moteur implicite. |
| DDL et migrations | database/schema.sql ; database/migrations/ ; scripts/upgrade_v110.php ; upgrade_v120.php ; mfa-migrate.php | Schémas/migrations par moteur ; 29 tables dans schema.sql plus tables/colonnes ajoutées par scripts et migrations. Contrôler contraintes, index, références et données initiales. |
| Identités et types | AUTO_INCREMENT, UNSIGNED, ENUM, TINYINT, DATETIME, ENGINE=InnoDB, COLLATE, ON UPDATE CURRENT_TIMESTAMP dans le schéma | Identités et contraintes équivalentes (bornes/signification), types de dates cohérents, définition explicite des mises à jour de timestamps et des collations. |
| INSERT/UPSERT | 8 fichiers PHP avec ON DUPLICATE KEY UPDATE : AppSettingService, NotificationPreferenceService, ReleaseNoteService, TotpService, public/settings.php, public/api/ticket-presence.php, tfmc.php, upgrade_v120.php | ON CONFLICT avec clés uniques identifiées ; pas de substitution aveugle ; tests de concurrence. |
| ID après insertion | 8 fichiers PHP : admin-group-form.php, admin-user-form.php, forgot-password.php, MaintenanceService, UserImportService, TicketService, ServiceAlertService, SavedTicketViewService | Définir une API par dialecte ; préférer INSERT ... RETURNING sur PostgreSQL. Vérifier FK et audits associés. |
| Dates | 15 fichiers PHP avec DATE_ADD, DATE_SUB, TIMESTAMPDIFF ou DATE_FORMAT ; Auth, LoginRateLimiter, TotpService, cron, AutomationService, MailQueueService, exports/statistiques, récupération | Intervalles portables avec paramètres sûrs, politique de fuseaux et précision. Vérifier expirations MFA, sessions, SLA et présence. |
| Tri, agrégats, chaînes | FIELD dans support-recovery.php et ServiceAlertService ; GROUP_CONCAT dans export-users.php ; chaînes SQL entre guillemets doubles dans ticket.php, it-tickets.php, API, exports/audits | CASE pour ordre explicite, agrégation équivalente, littéraux entre apostrophes, GROUP BY strict, comportement des NULL et recherche/collation. |
| Introspection | healthcheck.php (SHOW TABLES/COLUMNS) ; upgrade_v110.php / upgrade_v120.php (DATABASE(), information_schema.statistics) | API de métadonnées par moteur ; tests d'idempotence, validation de schéma et diagnostic. |
| Sécurité et cohérence | Auth, TotpService, LoginRateLimiter, TicketService, MailQueueService | Paramètres PDO, types et booléens, transactions concurrentes, rowCount, unicité insensible à la casse si requise ; préserver la sémantique métier. |

Ces nombres sont des inventaires de motifs textuels PHP, pas un nombre exact de requêtes distinctes. Les requêtes assemblées dynamiquement doivent être revues et testées. Ne pas convertir le SQL par remplacement global.

**Décision proposée DEV2 :** enrichir la configuration par une clé de moteur validée (p. ex. MariaDB/PostgreSQL), garder une façade PDO compatible, introduire des helpers/dialectes ciblés pour les opérations non portables et centraliser les connexions des scripts. Choisir les conventions et tester MariaDB avant d'étendre PostgreSQL. La migration des données MariaDB → PostgreSQL n'est pas automatique ni un prérequis obligatoire ; toute conversion ultérieure sera une opération explicite, sauvegardée et qualifiée.

### 3. Dépendances de déploiement (DEV4–DEV10)

| Fichier / composant | Constats et adaptations |
| --- | --- |
| install.sh | Lignes 5–26 : bootstrap non-root avec sudo interne et téléchargement d'une source V1.4.0 ; lignes 35–42, 101 : sélection/validation de branche à adapter en DEV8 pour séparer dev et stable. Lignes 103–135 : APT, systemd, ID, paquets et versions PHP, services Apache/MariaDB imposés. Lignes 176–254 : création SQL, configuration locale et migrations. Lignes 258–303 : SAPI apache2/cli, virtualhost et cron. Proposer des choix indépendants ; ne pas écraser des services ou installations déjà présents. |
| deploy/apache/ticketflow.conf.example | DocumentRoot public, Apache, contrôle d'accès. Créer une configuration Nginx avec PHP-FPM, deny des chemins privés, requêtes PHP limitées aux fichiers autorisés existants ; conserver la configuration Apache et vérifier HTTP/HTTPS, uploads, en-têtes et sessions. |
| update.sh / scripts/update-archive.sh | Dépendances mysql/mysqldump, sauvegardes DB/config/MFA/storage, migrations et reload Apache. Détecter le moteur et le mode de déploiement, vérifier les sauvegardes et prévoir la restauration. Les historiques MariaDB restent MariaDB par défaut. |
| scripts/repair-install.sh / cleanup-install.sh / prepare_installation.sh | Revoir root, chemins autorisés, www-data, permissions et services ; ne pas laisser les opérations de réparation/cleanup agir sur un autre site. |
| scripts/healthcheck.php / route_check.php / security_audit.php / release_check.php | Vérifier les extensions correspondant au moteur, chemins et invariants par environnement, protections V1.4.0 et résultats d'intégration. |
| scripts/tfmc.php | DSN MySQL direct, textes et diagnostics MariaDB/Apache, prérequis root POSIX ; rendre dépendances et affichage dynamiques et distinguer contrôle natif systemd / maintenance via conteneur. |
| Docker / Compose | Aucun fichier Docker identifié dans l'arbre audité. Construire Web/PHP, DB choisie et ordonnanceur ; volumes dédiés, secrets montés de manière sûre, réseau interne sans port SQL public par défaut, healthchecks et images versionnées. |
| src/Support/Runtime.php, src/bootstrap.php, public/about.php, ErrorCatalog.php, public/error-codes.php | Journaux, sessions et détection HTTPS ; adapter le contexte proxy/FPM uniquement avec confiance explicite, éviter les informations de stack codées en dur et préserver les protections. |

**Prérequis PHP :** l'installateur impose >= 8.4, mais le healthcheck accepte >= 8.1. Ne pas abaisser arbitrairement le minimum. PHP 8.4+ reste le seuil de référence proposé pour la qualification ; DEV5/DEV11 devront vérifier les paquets disponibles sur chaque distribution et harmoniser tous les contrôles. Extensions communes à vérifier : PDO, mbstring, sodium, fileinfo, zip, XML, curl ; pilote pdo_mysql **ou** pdo_pgsql selon la configuration. Contrôler les besoins CLI (POSIX, scripts, traitement des mails et imports/exports).

### 4. Matrice de qualification

Les 8 profils sont obligatoires pour la cible V1.4.1 ; aucun n'a été testé dans cet audit statique. Ils désignent des choix indépendants, non une migration obligatoire.

| ID | Mode | Web | SQL | Qualification |
| --- | --- | --- | --- | --- |
| N1 | Natif | Apache2 | MariaDB | À tester (régression, migration V1.4.0) |
| N2 | Natif | Apache2 | PostgreSQL | À tester |
| N3 | Natif | Nginx + PHP-FPM | MariaDB | À tester |
| N4 | Natif | Nginx + PHP-FPM | PostgreSQL | À tester |
| D1 | Docker Compose | Apache2 | MariaDB | À tester |
| D2 | Docker Compose | Apache2 | PostgreSQL | À tester |
| D3 | Docker Compose | Nginx + PHP-FPM | MariaDB | À tester |
| D4 | Docker Compose | Nginx + PHP-FPM | PostgreSQL | À tester |

| Distribution candidate | Priorité de qualification | Note |
| --- | --- | --- |
| Debian 13 (Trixie) | Référence | Installation V1.4.0 documentée ; régression V1.4.1 requise |
| Ubuntu 24.04 LTS | Principale | Vérifier PHP >= 8.4 et la provenance des paquets ; si impossible, déclarer la limite plutôt qu'introduire un dépôt tiers non validé |
| Ubuntu 26.04 LTS | Principale | Versions exactes PHP/DB/web et support à vérifier sur VM |
| Debian 12 (Bookworm), Ubuntu 22.04 LTS | Secondaire | Compatibilité conditionnelle à la disponibilité de dépendances maintenues et aux résultats ; pas de promesse de support |
| Docker sur Debian/Ubuntu retenus | Principale | Tester Docker Engine et plugin Compose compatibles ; versions exactes à verrouiller dans DEV6/DEV7 |

Pour chaque distribution native déclarée compatible, exécuter N1–N4. Pour chaque famille hôte Docker retenue, exécuter D1–D4. Distinguer système hôte et versions des images ; enregistrer les versions exactes de PHP, Apache2/Nginx, MariaDB/PostgreSQL, Docker/Compose et l'architecture dans les rapports. Sélectionner des versions maintenues avant publication ; ne jamais désigner « latest » comme seule référence reproductible.

### 5. Critères transversaux et risques

- Installation propre, installation refusée proprement si incompatible, choix indépendants et aucun service inutile imposé ; installation native root sans dépendance obligatoire à sudo ; conserver si nécessaire un parcours d'autorisation séparé et documenté.
- Mise à jour V1.4.0 → V1.4.1 sans changement d'infrastructure ; sauvegarde restaurée en environnement isolé avec comptes, groupes, tickets, messages, pièces jointes, réglages, clé MFA, journaux et intégrité des relations. Pas de migration inter-moteurs automatique.
- Authentification (mots de passe, MFA TOTP/email, récupération, sessions, CSRF, rôles) ; création, traitement et validation des tickets, recherche, notifications, statistiques, exports/imports, SLA, journaux et automatisations.
- Nginx/Apache : seules les routes publiques sont accessibles ; config, scripts, SQL, storage et secrets ne le sont pas. Contrôler TLS, cookies sécurisés et les limites de fichiers.
- Conteneurs : redémarrage/recréation, permissions, sauvegarde DB/fichiers, restauration, aucun secret dans image ou dépôt ; empêcher l'exécution simultanée de plusieurs ordonnanceurs sur une même instance.
- CI : distinguer lint/contrôles statiques, tests d'intégration SQL, tests HTTP et installation/migration en VM. Conserver les preuves pour chaque ID de matrice ; aucune mise à jour stable tant que les tests critiques échouent.

### 6. Ordre de réalisation

DEV2 (#47) couche DB → DEV3 (#48) PostgreSQL. DEV4 (#49) Nginx, DEV5 (#50) Ubuntu, DEV6 (#51) images et DEV7 (#52) Compose. DEV8 (#53) installateur et DEV9 (#54) updater, DEV10 (#55) TFMC. DEV11 (#56) CI/tests, DEV12 (#57) sécurité/non-régression, DEV13 (#58) documentation FR/EN, DEV14 (#59) validation stable.

**Résultat DEV1 :** inventaire initial et matrice définis. Aucun fichier applicatif ni version stable modifié. Les configurations nouvelles restent non validées jusqu'à exécution des tests.

---

## English

### Scope and baseline

The static review covered 124 selected files: 99 PHP, 12 SQL (schema and 11 migrations), and 13 scripts, configuration files, workflow and documentation files. It was performed against commit `fa3a9a628a58ce844f199d0eba82e14005683dce` on `v1.4.1`, still reporting VERSION 1.4.0. No VM, container or runtime integration tests have been executed.

- Application: PHP and PDO services, with connection construction in `src/Database/Database.php` and direct MySQL connections in several CLI scripts.
- Database: MariaDB-specific DDL, migrations, upserts, identifier retrieval, dates, aggregation, metadata queries and string/collation semantics. The detailed file inventory and line references are in section 2 above. Preserve constraints, seed data, transaction semantics and legacy MariaDB configurations. PostgreSQL must be optional.
- Web/runtime: Apache2/mod_php is the existing server; Nginx/PHP-FPM requires equivalent restrictions around the public document root, sessions, TLS and uploads.
- OS: the script already recognizes Debian and Ubuntu IDs, but requires APT, systemd, PHP 8.4+, and the Apache/MariaDB stack. The existing healthcheck accepts PHP 8.1: reconcile this mismatch before declaring support. No unsupported or unverified package sources should be added automatically.
- Docker: no Docker deployment files were found in the audited tree. Add optional, reproducible Compose profiles, separate internal database networking, health checks, persistent data and secure secrets. Ensure exactly one scheduler.
- Installer/updater/TFMC: replace hard-coded database and web service assumptions, preserve existing data and configuration, and detect legacy deployments. Audit the non-root bootstrap and release branch selection; native installation must work as root without requiring sudo.
- Persistent state: database, local configuration, MFA secret key, attachments and avatars; explicitly define storage/cache/log/session lifecycle.
- CI: existing V1.4.0 workflow covers static checks on main/v1.4.0 only. Add runtime database/web and installation/migration validation for v1.4.1.

### Qualification profiles (not yet tested)

| ID | Deployment | Web server | Database |
| --- | --- | --- | --- |
| N1 | Native | Apache2 | MariaDB |
| N2 | Native | Apache2 | PostgreSQL |
| N3 | Native | Nginx/PHP-FPM | MariaDB |
| N4 | Native | Nginx/PHP-FPM | PostgreSQL |
| D1 | Docker Compose | Apache2 | MariaDB |
| D2 | Docker Compose | Apache2 | PostgreSQL |
| D3 | Docker Compose | Nginx/PHP-FPM | MariaDB |
| D4 | Docker Compose | Nginx/PHP-FPM | PostgreSQL |

Candidate OS: Debian 13 (baseline), Ubuntu 24.04 LTS and 26.04 LTS (primary qualification), Debian 12 and Ubuntu 22.04 LTS (conditional). Test the maintained package and PHP compatibility before claiming support; record exact versions, architecture, Docker Engine/Compose and image versions. Execute every applicable profile on each supported distribution/host family. Maintain PHP 8.4+ as the proposed qualification baseline until tested otherwise. Common required extension checks include PDO, mbstring, sodium, fileinfo, zip, XML, curl and the selected PDO driver.

### Release gates

Fresh install, V1.4.0 upgrade on the same infrastructure, validated backup/restore (including MFA key and attachments), all core roles/tickets/approval workflows, security and recovery, SLA/notifications/automation, imports/exports, CLI diagnostics, HTTP access restrictions and Docker persistence must pass. Never force a switch of database engine or web server. Cross-engine migration is a separate, explicitly authorized and tested operation. Keep `main` and stable versions untouched until final validation.

DEV1 establishes the initial dependency inventory and qualification matrix, not a compatibility guarantee. The next implementation step is DEV2 (#47), followed by DEV3–DEV14 (#48–#59).
