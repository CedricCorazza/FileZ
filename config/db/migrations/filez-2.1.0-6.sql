-- FileZ 2.1.0-6 : hash de fichier jusqu'a 25 caracteres
-- fz_file.id est l'identifiant du fichier en base 36. Un BIGINT ne peut
-- representer que 12 caracteres. DECIMAL(39,0) couvre jusqu'a 25 caracteres.

ALTER TABLE `fz_file` MODIFY `id` DECIMAL(39,0) UNSIGNED NOT NULL;
