# Synchroniser l'instance Debian DEV avec GitHub

La branche de destination est **`v1.4.0`**. Ne pas modifier `main` pendant la recette.

## À exporter depuis la VM

Sauvegarder le code final depuis `/var/www/ticketflow` (ou le dossier réellement utilisé). Retirer **avant tout partage** : `config/config.php`, `config/mfa.key`, `.env`, sauvegardes, dumps SQL, téléversements, logs, caches et fichiers de session.

Exemple de commande à adapter sur la VM :

```bash
cd /var/www
sudo tar --exclude='ticketflow/config/config.php' --exclude='ticketflow/config/mfa.key' --exclude='ticketflow/storage' --exclude='ticketflow/.env' --exclude='ticketflow/.git' --exclude='ticketflow/vendor' -czf /root/ticketflow-v140-code-sanitized.tar.gz ticketflow
```

**Vérifier manuellement l'archive** avant de la transmettre : les autres fichiers de configuration et secrets ne sont pas forcément couverts par cette liste. Inclure les sources vendor uniquement si leur licence et leur provenance ont été vérifiées.

## Intégration

1. Comparer les fichiers extraits aux sources de `v1.4.0`.
2. Importer les fichiers PHP, CSS, JS, scripts, migrations SQL et templates finaux — pas les seules archives de patch.
3. Vérifier la syntaxe et les migrations SQL sur clone restaurable.
4. Effectuer un commit uniquement sur `v1.4.0`.
5. Tester une installation vierge et une migration depuis V1.3.2 avant toute fusion dans `main`.

Ne jamais déclarer une synchronisation complète sur la seule base des ZIP de développement : plusieurs installateurs réalisent des modifications **sur la machine cible** qui ne figurent pas dans un fichier ZIP final autonome.
