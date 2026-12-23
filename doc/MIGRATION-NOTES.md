# Migration FileZ 2.1.0-3 → PHP 8.4 / MariaDB 11.8

Ce document décrit la migration de FileZ depuis PHP 5.6 / MySQL 5.5 vers
PHP 8.4 / MariaDB 11.8, telle qu'implémentée dans la branche
`php84-mariadb-21` (basée sur le sommet de la branche `2.1` upstream).

## 1. Prérequis serveur

- PHP **8.4** avec les extensions : `pdo_mysql`, `gettext` (i18n), `ldap`
  (authentification LDAP), `curl` (authentification CAS), `mbstring`,
  `dom` (validation des tickets CAS, paquet `php8.4-xml`)
- MariaDB **11.8** (validé en test sur 11.8.9)
- Répertoires inscriptibles par le serveur web : `log_dir` et `upload_dir`
  définis dans `config/filez.ini`

## 2. Mise à jour du code

### Avec git

```bash
git remote add fork https://github.com/CedricCorazza/FileZ.git
git fetch fork
git checkout -b php84-mariadb-21 fork/php84-mariadb-21
```

### Sans git (copie de production issue d'une archive tar.gz)

Le patch à utiliser dépend de la version affichée par votre copie :

```bash
grep FZ_VERSION index.php
```

- **`2.1.0-3`** (dernier commit upstream avec cette version : `66b15b7`) :
  utiliser le patch recalé sur cette base exacte, qui apporte à la fois les
  évolutions upstream de la branche `2.1` postérieures à votre version
  (traceur antivirus, fonction live, affichage de l'espace disque, envoi du
  fichier par mail, taille max d'upload) **et** la migration PHP 8.4 :
  `https://github.com/CedricCorazza/FileZ/raw/php84-mariadb-21-patchfile-2103/filez-php84-mariadb-from-2.1.0-3.patch`
- **`2.1.0-4`** (code déjà au sommet de la branche `2.1`) : utiliser le
  patch basé sur le sommet de `2.1` :
  `https://github.com/CedricCorazza/FileZ/raw/php84-mariadb-21-patchfile/filez-php84-mariadb-21.patch`

Application (les deux patchs sont au format `diff -ruN`, compatibles avec
`patch` même ancien ; le fichier `doc/MIGRATION-NOTES.md` est créé par le
patch) :

```bash
cd /chemin/vers/filez
patch --dry-run -p1 < filez-php84-mariadb-from-2.1.0-3.patch
patch -p1 < filez-php84-mariadb-from-2.1.0-3.patch
```

Le patch ne touche pas à `config/filez.ini` : conserver votre configuration
existante.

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

2. Ouvrir une page de l'application : les migrations s'exécutent dans
   l'ordre (MyISAM → InnoDB, utf8 → utf8mb4, `password` varchar(255),
   `created_by` bigint unsigned, puis `fz_file.id` en DECIMAL(39,0)).

3. Vérifier :

   ```sql
   SELECT TABLE_NAME, ENGINE FROM information_schema.TABLES
    WHERE TABLE_SCHEMA='filez';            -- InnoDB partout
   SELECT `key`, `value` FROM fz_info;     -- db_version = 2.1.0-6
   SHOW COLUMNS FROM fz_user LIKE 'password';  -- varchar(255)
   SHOW COLUMNS FROM fz_file LIKE 'id';        -- decimal(39,0) unsigned
   ```

La migration `filez-2.1.0-6.sql` (prise en charge des hash jusqu'à
25 caractères, plafond configurable via `min_hash_size` / `max_hash_size`
de `config/filez.ini`) passe `fz_file.id` de BIGINT à DECIMAL(39,0) :
un BIGINT ne peut représenter que 12 caractères de hash base 36,
DECIMAL(39,0) en couvre 25. Les identifiants existants sont conservés.
Elle s'exécute après la 2.1.0-5 ; sur une base déjà en `db_version`
2.1.0-5, seule la 2.1.0-6 s'exécute.

Migration manuelle possible (déconseillé : penser alors à mettre à jour
`db_version` à la main, sinon l'application tentera de relancer les
migrations) :

```bash
mariadb -u filez -p filez filez < config/db/migrations/filez-2.1.0-5.sql
mariadb -u filez -p filez filez < config/db/migrations/filez-2.1.0-6.sql
mariadb -u filez -p filez filez \
  -e "UPDATE fz_info SET value='2.1.0-6' WHERE \`key\`='db_version';"
```

La migration `filez-2.1.0-4.sql` d'origine (colonne `quota` NOT NULL
DEFAULT '2G') doit être passée avant la 2.1.0-5.

### Cas 2 : installation fraîche (sans données)

```bash
mariadb -u filez -p filez filez < config/db/schema.sql
```

`schema.sql` crée directement la structure finale (InnoDB, utf8mb4,
`fz_file.id` DECIMAL(39,0), tables ordonnées pour satisfaire les clés
étrangères) et positionne `db_version` à 2.1.0-6. Ne pas utiliser les
scripts `filez-2.1.0-*.sql` sur une base vide : ils ne contiennent que
des `ALTER TABLE`.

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

## 7. Barre de progression des gros fichiers (extension `uploadprogress`)

La barre de progression d'upload repose sur l'extension PECL
`uploadprogress` (paquet Debian `php8.4-uploadprogress`), sélectionnée
dans `config/filez.ini` par :

    progress_monitor = "Fz_UploadMonitor_ProgressUpload"

Bogue de la version 2.0.2 au-delà de 2 Gio : cette version déclare le
compteur d'octets reçus en « int 32 bits signé ». Dès que le corps de la
requête dépasse 2 Gio (2^31), la valeur devient négative, puis est étendue
en un nombre gigantesque (ex. 18446744071566422796) dans le fichier
d'état /tmp/upt_<id>.txt. FileZ renvoie cette valeur telle quelle et la
barre affiche un pourcentage aberrant (barre qui repart à l'envers)
pendant les dernières secondes du transfert, puis tout se termine
normalement : en fin de versement l'extension supprime son fichier d'état,
les sondages passent en 404 et le code JavaScript cesse de les suivre.
Les fichiers de moins de 2 Gio ne sont pas concernés. La branche « master »
de l'extension corrige ce bogue (« size_t » au lieu de « int ») mais aucune
version publiée sur PECL ne l'intègre à ce jour.

Deux parades, à appliquer ensemble :

1. Correctif de fond (serveur) — recompiler l'extension avec la
   correction amont :

       cd /tmp
       wget https://pecl.php.net/get/uploadprogress-2.0.2.tgz
       tar xzf uploadprogress-2.0.2.tgz
       sed -i 's/^    int read_bytes;/    size_t read_bytes;/' \
           uploadprogress-2.0.2/uploadprogress.c
       cd uploadprogress-2.0.2
       phpize && ./configure && make && sudo make install
       sudo systemctl reload apache2

   Une future mise à jour du paquet Debian réinstallera la version
   boguée : à revérifier après `apt upgrade`.

2. Parade (code FileZ) — Fz_UploadMonitor_ProgressUpload::getProgress()
   borne désormais « current » à « total » : dès que le compteur déborde,
   la valeur clampée atteint « total » et le champ « done » passe à 1,
   ce qui arrête le sondage. La barre se fige alors à la dernière valeur
   exacte affichée — environ 2 Gio rapportés à la taille totale du
   versement (≈ 73 % pour un fichier de 2,8 Go) — au lieu d'afficher un
   pourcentage aberrant, puis l'aire de progression disparaît à la fin
   normale du versement. Avec le correctif serveur en place, le clamp ne
   se déclenche plus et la barre reste exacte de bout en bout.

## 8. Problèmes connus non traités (code mort préexistant)

- La route `/admin/invitations` pointe vers `Admin::invitationsAction`
  qui n'existe pas dans le code d'origine (erreur fatale, déjà en PHP 5.6).
- La route `/:file_hash/invite` appelle `File::inviteAction`, inexistante ;
  la route attrape-tout `/:file_hash/:invitation_hash` appelle
  `File::invitedAction`, également inexistante (fonctionnalité
  d'invitations jamais terminée upstream).
- Le bouton « Partager » (href `…/share`, normalement intercepté par
  jQuery pour ouvrir une modale) dispose désormais de deux routes de
  repli : `/:file_hash/share` en GET → `File::emailForm` (formulaire
  de partage par mail si le JavaScript ne s'exécute pas) et en POST
  → `File::email`, car le formulaire `_mailForm.php` n'a pas
  d'attribut `action` et POSTe vers l'URL courante.
- `check_cron()` (pied de page) ne touche plus la base quand la
  connexion est absente : auparavant, toute erreur de connexion PDO
  en amont (`before()`) était masquée par l'erreur fatale « Unexisting
  database connection » provoquée par le rendu de la page d'erreur
  elle-même. Le vrai message (« Can't connect to the database »)
  s'affiche désormais.
- À supprimer ou implémenter dans une évolution ultérieure.

## 9. Recette effectuée en environnement de test

- Lint `php -l` PHP 8.4.29 sur les 542 fichiers PHP : 0 erreur
- Démarrage de l'application (PHP 8.4.29) : installation, login, accueil,
  pages admin (users/files/config), help — 200 OK, 0 dépréciation
- Migration automatique sur MariaDB 11.8.9 depuis une base legacy
  2.1.0-3 : OK
- Installation fraîche sur MariaDB 11.8.9 : OK
- Login SHA-1 legacy : re-hachage bcrypt constaté en base ; mauvais mot
  de passe rejeté ; login bcrypt : OK
- Création d'utilisateur et cycle upload/téléchargement : OK
