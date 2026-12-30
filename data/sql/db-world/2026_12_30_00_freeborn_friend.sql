-- 9912: worn by no one. The realm shows it to a client in place of a Freeborn's or a group member's own template, so
-- that heals, buffs and resurrections find a friend there. Belongs to no group, a friend of every player.
DELETE FROM `factiontemplate_dbc` WHERE `ID` = 9912;
INSERT INTO `factiontemplate_dbc` (`ID`, `Faction`, `Flags`, `FactionGroup`, `FriendGroup`, `EnemyGroup`,
  `Enemies_1`, `Enemies_2`, `Enemies_3`, `Enemies_4`, `Friend_1`, `Friend_2`, `Friend_3`, `Friend_4`) VALUES
(9912, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0);
