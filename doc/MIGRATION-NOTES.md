# Migration FileZ 2.1.0-3 → PHP 8.4 / MariaDB 11.8

Ce document décrit la migration de FileZ depuis PHP 5.6 / MySQL 5.5 vers
PHP 8.4 / MariaDB 11.8, telle qu'implémentée dans la branche `php84-mariadb`.

## 1. Prérequis serveur

- PHP **8.4** avec les extensions : `pdo_mysql`, `gettext` (i18n), `ldap`
  (authentification LDAP), `curl` (authentification CAS), `mbstring`
- MariaDB **11.8** (validé en test sur 11.8.9)
- Répertoires inscriptibles par le serveur web : `log_dir` et `upload_dir`
  définis dans `config/filez.ini`

## 2. Mise à jour du code

```bash
git fetch origin
git checkout php84-mariadb
```

Ou en appliquant le diff de la PR #1 sur votre copie de l'ancien code :
`git apply filez-php84-mariadb.diff` (diff complet disponible sur
`https://github.com/CedricCorazza/FileZ/pull/1.diff`).

## 3. Migration de la base de données

### Cas 1 : base existante à conserver (recommandé)

La migration est **automatique** et pilotée par `db_version` dans la table
`fz_info` : au premier chargement d'une page, l'application exécute les
scripts manquants de `config/db/migrations/` puis met à jour `db_version`.

1. Importer l'ancienne base (dump MySQL 5.5). Si l'import échoue avec
   `errno 150` (clés étrangères sur tables MyISAM), importer avec :

   ```bash
   (echo "SET default_storage_engine=MyISAM;"; cat ancienne_base.sql) \
       | mariadb -u filez -p filez
   ```

2. Ouvrir une page de l'application : la conversion s'exécute
   (MyISAM → InnoDB, utf8 → utf8mb4, `password` varchar(255),
   `created_by` bigint unsigned).

3. Vérifier :

   ```sql
   SELECT TABLE_NAME, ENGINE FROM information_schema.TABLES
    WHERE TABLE_SCHEMA='filez';            -- InnoDB partout
   SELECT `key`, `value` FROM fz_info;     -- db_version = 2.1.0-5
   SHOW COLUMNS FROM fz_user LIKE 'password';  -- varchar(255)
   ```

Migration manuelle possible (déconseillé : penser alors à mettre à jour
`db_version` à la main, sinon l'application tentera de relancer les
migrations) :

```bash
mariadb -u filez -p filez filez < config/db/migrations/filez-2.1.0-5.sql
mariadb -u filez -p filez filez \
  -e "UPDATE fz_info SET value='2.1.0-5' WHERE \`key\`='db_version';"
```

La migration `filez-2.1.0-4.sql` d'origine (colonne `quota` NOT NULL
DEFAULT '2G') doit être passée avant la 2.1.0-5 ; sur une base en
`db_version` 2.1.0-4, seule la 2.1.0-5 s'exécute.

### Cas 2 : installation fraîche (sans données)

```bash
mariadb -u filez -p filez filez < config/db/schema.sql
```

`schema.sql` crée directement la structure finale (InnoDB, utf8mb4,
tables ordonnées pour satisfaire les clés étrangères) et positionne
`db_version` à 2.1.0-5. Ne pas utiliser `filez-2.1.0-5.sql` sur une base
vide : ce script ne contient que des `ALTER TABLE`.

## 4. Mots de passe

Les mots de passe sont désormais hachés avec `password_hash()`
(bcrypt). Les anciens hash SHA-1 salés (FileZ ≤ 2.1.0) restent acceptés :
lors de la première connexion réussie d'un utilisateur, son hash est
**re-haché automatiquement** en bcrypt et la colonne `password` mise à
jour. Aucune action n'est nécessaire, aucun utilisateur n'est bloqué.

La colonne `salt` est conservée pour la transition mais n'est plus
utilisée pour les nouveaux mots de passe.

## 5. Incompatibilités MariaDB 11.8 corrigées

| Problème | Correction |
|---|---|
| `fz_user` en MyISAM alors que `fz_file` porte une FK dessus (errno 150 en InnoDB) | Toutes les tables en InnoDB |
| `fz_file.created_by` INT signé vs `fz_user.id` BIGINT UNSIGNED | `created_by` passé en BIGINT UNSIGNED |
| Charset `utf8` (3 octets) | `utf8mb4` + collation `utf8mb4_unicode_ci` |
| Mode SQL strict : dates ISO 8601 localisées (`18 déc. 2026…`) rejetées en INSERT | Format explicite `yyyy-MM-dd HH:mm:ss` dans `App_Model_File` |
| Mode SQL strict : booléens liés comme `''` par PDO | Bind en entier dans `Fz_Db_Table_Row_Abstract` |

## 6. Cron

Aucun changement : `scripts/cron.sh` (appel de `/admin/checkFiles`)
reste valable tel quel.

## 7. Problèmes connus non traités (code mort préexistant)

- La route `/admin/invitations` pointe vers `Admin::invitationsAction`
  qui n'existe pas dans le code d'origine (erreur fatale, déjà en PHP 5.6).
- La route `/:file_hash` par défaut appelle `File::invitedAction`,
  également inexistante ; les routes fonctionnelles sont
  `/:file_hash/view` et `/:file_hash/download`.
- À supprimer ou implémenter dans une évolution ultérieure.

## 8. Recette effectuée en environnement de test

- Lint `php -l` PHP 8.4.29 sur les 542 fichiers PHP : 0 erreur
- Démarrage de l'application (PHP 8.4.29) : installation, login, accueil,
  pages admin (users/files/config), help — 200 OK, 0 dépréciation
- Migration automatique sur MariaDB 11.8.9 depuis une base legacy
  2.1.0-3 : OK
- Installation fraîche sur MariaDB 11.8.9 : OK
- Login SHA-1 legacy : re-hachage bcrypt constaté en base ; mauvais mot
  de passe rejeté ; login bcrypt : OK
- Création d'utilisateur et cycle upload/téléchargement : OK
