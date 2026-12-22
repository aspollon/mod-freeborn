-- mod-freeborn: the way each character took at creation (no row = its race's own side)
CREATE TABLE IF NOT EXISTS `character_freeborn` (
  `guid` INT UNSIGNED NOT NULL,
  `way` TINYINT UNSIGNED NOT NULL COMMENT '1 Alliance, 2 Horde, 3 Freeborn, 4 Freeborn cast out',
  `chosen_at` INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (`guid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
