# TicketFlow V1.4.1 — DEV2 / Database compatibility

## FR — contrat de la couche SQL

- `src/Database/Database.php` centralise PDO. La clé `database.engine` vaut `mariadb` par défaut, y compris si elle est absente dans une configuration existante. Les alias `mysql` et `pgsql` sont acceptés ; le choix explicite `postgresql` sélectionne PDO PostgreSQL. Un moteur inconnu est refusé. Ports par défaut : 3306 / 5432. Aucun secret n'est inclus dans le DSN ni dans le message d'erreur de connexion.
- `SqlDialect.php` génère les fragments non portables : UPSERT sur des clés explicites, dates et intervalles paramétrables, minutes, précision microseconde, recherche selon dialecte, introspection et récupération d'identifiant via RETURNING sur PostgreSQL. Les valeurs d'entrée restent liées aux requêtes préparées ; aucune réécriture SQL globale.
- Requêtes de sécurité (Auth, MFA, récupération, sessions, présence), services (paramètres, alertes, notifications, automatisation, imports/exports), tâches planifiées et recherches adaptées. Les comptes/flags gardent le contrat numérique 0/1 ; DEV3 doit créer des colonnes SMALLINT avec contraintes équivalentes. Les transactions existantes sont conservées.
- Les connexions directes des scripts CLI et outils sont centralisées. Les anciens scripts de migration et de mise à jour MariaDB refusent explicitement PostgreSQL : les migrations et le schéma PostgreSQL complets relèvent de DEV3 et le mécanisme de mise à jour de DEV9.
- Les comparaisons de casse/accents, types SQL, sémantique NULL, contraintes, timestamps automatiques, performances et tous les parcours métiers doivent encore être qualifiés avec le vrai schéma pendant DEV3/DEV11/DEV12.

### Tests

`php tests/dev2/database-compatibility.php` exécute les tests de configuration et fragments sans connexion. Le workflow `v141-dev2-database.yml` exécute le lint PHP/Bash et les tests sur deux bases jetables MariaDB 11.4 / PostgreSQL 16, avec PHP 8.4. Il teste la couche, le service AppSettingService et des opérations sur des tables temporaires, pas le schéma complet de TicketFlow. Les identifiants du workflow sont des valeurs de test jetables, jamais des secrets de production.

La version stable, le fichier VERSION et les scripts d'installation V1.4.0 restent inchangés à ce stade. Ne pas sélectionner PostgreSQL pour une installation réelle avant DEV3 et validation des tests. Aucune conversion MariaDB vers PostgreSQL n'est effectuée automatiquement.

## EN — SQL layer contract

The central PDO factory defaults to MariaDB for legacy configurations, supports explicit PostgreSQL selection, and validates driver/DSN components. The dialect helpers isolate engine-dependent prepared SQL for upserts, intervals, generated IDs, search and metadata. Application call sites use these helpers while preserving current transactions and numeric 0/1 flags. MariaDB-only legacy migration/update paths reject PostgreSQL until DEV3/DEV9. Full PostgreSQL schema, data types, collations, NULL semantics, timestamp behavior and functional coverage are deferred to the appropriate subsequent phases.

Run `php tests/dev2/database-compatibility.php` for unit checks. The DEV2 workflow adds PHP/Bash lint and disposable database integration against MariaDB 11.4 and PostgreSQL 16 on PHP 8.4. It does not certify full application compatibility. Existing MariaDB remains the default; no automatic data conversion or stable release is performed.
