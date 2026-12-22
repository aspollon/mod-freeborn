-- mod-freeborn: the faction templates a Freeborn wears. Group 1 = players, 8 = monsters.
-- 9910 Freeborn: belongs to no side, a friend to no one by default and an enemy only of monsters;
--      how the peoples treat it comes from its standing with them.
-- 9911 Freeborn cast out: an enemy of every player and of the monsters.
-- The client needs the same rows (AFK Realm writes them into its FactionTemplate.dbc, see afk-realm.json).
DELETE FROM `factiontemplate_dbc` WHERE `ID` IN (9910, 9911);
INSERT INTO `factiontemplate_dbc` (`ID`, `Faction`, `Flags`, `FactionGroup`, `FriendGroup`, `EnemyGroup`,
  `Enemies_1`, `Enemies_2`, `Enemies_3`, `Enemies_4`, `Friend_1`, `Friend_2`, `Friend_3`, `Friend_4`) VALUES
(9910, 1, 0, 1, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0),
(9911, 1, 0, 1, 0, 9, 0, 0, 0, 0, 0, 0, 0, 0);
