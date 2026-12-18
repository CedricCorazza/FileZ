-- Correction : la syntaxe d'origine "ALTER COLUMN quota VARCHAR(60) ..."
-- est invalide en MySQL/MariaDB (ALTER COLUMN ne permet que SET/DROP DEFAULT)
ALTER TABLE fz_user MODIFY quota VARCHAR(60) NOT NULL DEFAULT '2G';