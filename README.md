# mod-freeborn

A way of one's own for every character on a Conquest of Azeroth server (AzerothCore). When a new character first
steps into the world it chooses:

| Way | Who | Standing at the start | Other players |
| --- | --- | --- | --- |
| Alliance | any race | as an Alliance native, home people at least Friendly | at war with the Horde |
| Horde | any race | as a Horde native, home people at least Friendly | at war with the Alliance |
| Freeborn | any race | home people Friendly, every other people Neutral | at war with no one |
| Freeborn, cast out (hardcore) | any race | every people Hostile: guards attack on sight | open to a fight outside sanctuaries |

How the peoples treat a character follows its standing with them, the way the game already keeps a Horde player out
of Stormwind. A Freeborn earns both sides' standing and may take both sides' quests; an Alliance tauren takes the
Alliance's quests and items. Any starting area of the chosen side can be picked (every one for a Freeborn).

Part of the Hearthbound sandbox (concept: Freeborn, standing instead of sides). Credit for the idea of a third player
faction and its careful specification goes to Kalibros (Esteria, `docs/design/Freeborn_Third_TeamId_Implementation_Specification.md`).

## What it needs

- `patches/core-freeborn.patch` on the core: keeps the chosen side and the Freeborn state per character, makes
  side-wide race masks (quests, items) follow the side, lets a Freeborn take both sides' content and standing, and keeps
  the faction a character wears through every reset.
- The world SQL (two faction templates, 9910 and 9911) and the character SQL (`character_freeborn`).
- The client: the two rows in `DBFilesClient\FactionTemplate.dbc` and the `Freeborn` add-on (the choice window).
- Cross-faction interaction in `worldserver.conf` (chat, channels, groups, guilds, auction house, calendar, arena).

AFK Realm does all of this from `afk-realm.json`.

## Commands

- `.freeborn status` - your way.
- `.freeborn claim <alliance|horde|free|outcast> [race of the starting area]` - what the window sends; only a new
  character, once, within `Freeborn.ClaimMinutes` of play.
- `.freeborn set <alliance|horde|free|outcast|race>` (GM) - set the selected player's way and seed its standing anew.

## Not yet

- The choice in the character creation screen itself (with the roleplay sheet and SmartGen): needs a change to the
  CoA64 client. Until then the window opens at the first login.
- Playerbots taking ways of their own, the wilderness camp start, learning languages, prices and greetings by standing.
