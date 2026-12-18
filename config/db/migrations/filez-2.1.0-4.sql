-- FileZ 2.1.0-4 : migration MySQL 5.5 / MariaDB < 11 -> MariaDB 11.8
-- 1. InnoDB partout (MyISAM ne supporte pas les cles etrangeres utilisees par fz_file)
-- 2. utf8 (3 octets) -> utf8mb4 (4 octets)
-- 3. Colonne password elargie pour accueillir password_hash() (bcrypt/argon2)

SET NAMES 'utf8mb4';

ALTER TABLE `fz_user` ENGINE=InnoDB;
ALTER TABLE `fz_file` ENGINE=InnoDB;
ALTER TABLE `fz_info` ENGINE=InnoDB;

ALTER TABLE `fz_user` MODIFY `password` VARCHAR(255) NOT NULL;

-- fz_file.created_by (INTEGER signe) doit correspondre au type de fz_user.id
-- (SERIAL = BIGINT UNSIGNED) pour que la cle etrangere soit acceptee en InnoDB
ALTER TABLE `fz_file` MODIFY `created_by` BIGINT UNSIGNED NOT NULL;

ALTER TABLE `fz_user` CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
ALTER TABLE `fz_file` CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
ALTER TABLE `fz_info` CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
