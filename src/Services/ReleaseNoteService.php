<?php

declare(strict_types=1);

namespace App\Services;

use PDO;

final class ReleaseNoteService
{
    public function __construct(private PDO $pdo, private string $root)
    {
    }

    public function currentVersion(): string
    {
        $file = $this->root . '/VERSION';
        return is_file($file) ? trim((string)file_get_contents($file)) : 'inconnue';
    }

    public function hasSeen(int $userId, ?string $version = null): bool
    {
        $version ??= $this->currentVersion();
        $stmt = $this->pdo->prepare('SELECT 1 FROM user_release_views WHERE user_id=:uid AND version=:version LIMIT 1');
        $stmt->execute(['uid' => $userId, 'version' => $version]);
        return (bool)$stmt->fetchColumn();
    }

    public function markSeen(int $userId, ?string $version = null): void
    {
        $version ??= $this->currentVersion();
        $stmt = $this->pdo->prepare(
            'INSERT INTO user_release_views (user_id,version,seen_at) VALUES (:uid,:version,NOW())
             ' . \App\Database\SqlDialect::forPdo($this->pdo)->upsert(['user_id', 'version'], ['seen_at'])
        );
        $stmt->execute(['uid' => $userId, 'version' => $version]);
    }

    public function releases(): array
    {
        // Historique des versions, dont la version actuellement installée.
        return [
            [
                'version' => '1.4.1',
                'date' => 'Stable',
                'title' => 'TicketFlow v1.4.1 — Infrastructure & Compatibility Update',
                'items' => [
                    'Apache2 ou Nginx avec PHP-FPM, MariaDB ou PostgreSQL : choix indépendants.',
                    'Installation native Debian et Ubuntu ; Docker Compose facultatif.',
                    'Mise à jour avec sauvegarde vérifiée et conservation des données et de l’infrastructure.',
                    'TFMC adapté au déploiement, aux services et au moteur SQL, avec déconnexion.',
                    'Tests automatisés de compatibilité, de mise à jour et de persistance.',
                ],
            ],
            [
                'version' => '1.4.0',
                'date' => 'Stable',
                'title' => 'TicketFlow v1.4.0 — Security Update',
                'items' => [
                    'MFA TOTP, codes de récupération et contrôles de connexion renforcés.',
                    'Assistant d’installation simplifié, console TFMC et configuration de sécurité.',
                    'Dashboard par rôle avec graphiques, tickets suivis et validations en attente.',
                    'Améliorations de l’interface, du mode sombre et des traductions.',
                    'Maintenance des sessions et politiques de mots de passe configurables.',
                ],
            ],
            [
                'version' => '1.3.2',
                'date' => 'Stable',
                'title' => 'TicketFlow v1.3.2 — Corrections et responsive',
                'items' => [
                    'Corrections de la barre latérale et des problèmes d’affichage.',
                    'Amélioration des résolutions 1920 × 1080 et 2560 × 1290.',
                    'Ajustements des pages de connexion et d’installation.',
                    'Corrections visuelles de l’assistance aux mots de passe.',
                ],
            ],
            [
                'version' => '1.3.1',
                'date' => 'Stable',
                'title' => 'TicketFlow v1.3.1 — Corrections de l’interface',
                'items' => [
                    'Correction de l’alignement du badge BETA dans la configuration e-mail.',
                    'Suppression de l’indicateur « Compte actif » dans les paramètres.',
                    'Réorganisation et harmonisation des cartes de la page Paramètres.',
                    'Amélioration des espacements et de l’affichage sur les petits écrans.',
                    'Aucune migration de base de données nécessaire.',
                ],
            ],
            [
                'version' => '1.3.0',
                'date' => 'Stable',
                'title' => 'TicketFlow v1.3.0 — Interface, sécurité et assistance',
                'items' => [
                    'Nouvelle interface de connexion, adaptée aux thèmes clair et sombre.',
                    'Harmonisation des styles et amélioration des pages, formulaires et menus.',
                    'Récupération de mot de passe par e-mail ou avec un code validé par le Support IT.',
                    'Catalogue des codes d’erreur techniques accessible aux Administrateurs et au Support IT.',
                    'Amélioration de la gestion et de l’affichage des maintenances.',
                    'Améliorations des traductions françaises et anglaises.',
                ],
            ],
            [
                'version' => '1.2.0',
                'date' => 'Stable',
                'title' => 'Thèmes, import, validation Manager et langues',
                'items' => [
                    'Thème clair, sombre ou système mémorisé par utilisateur.',
                    'Interface Français / English avec langue enregistrée par compte.',
                    'Validation Manager à deux niveaux : N+1 puis Manager sélectionné.',
                    'Import utilisateurs CSV / Excel avec prévisualisation et contrôles.',
                    'Changement forcé du mot de passe et assistant d’installation modernisés.',
                    'Calendriers, conversations, pièces jointes et alertes de service améliorés.',
                ],
            ],
            [
                'version' => '1.1.0',
                'date' => 'Stable',
                'title' => 'Alertes, maintenance et nouveautés',
                'items' => [
                    'Alertes de service et suivi des incidents.',
                    'Mode maintenance immédiat et maintenances planifiées.',
                    'Historique des nouveautés et suivi de lecture par utilisateur.',
                    'Export des alertes et maintenances.',
                    'Améliorations de la navigation et des formulaires.',
                ],
            ],
            [
                'version' => '1.0.0',
                'date' => 'Stable',
                'title' => 'Première version stable',
                'items' => [
                    'Workflows Administrateur, IT, Manager et Collaborateur.',
                    'Recherche globale, filtres avancés, vues enregistrées et actions multiples.',
                    'SLA, notifications, exports, statistiques, audit, e-mails et automatisations.',
                    'Installation automatique Debian/Ubuntu.',
                ],
            ],
        ];
    }
}
