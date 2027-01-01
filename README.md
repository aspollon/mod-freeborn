# mod-freeborn

A way of one's own for every character on a Conquest of Azeroth server (AzerothCore). A new character is made in
this order: its people (every people in one alphabetical list, no side headings) and class, its looks, then its way, its starting area and, where AFK Roleplay
(mod-ollama-chat-coa) runs, a roleplay sheet. Every people stands before the same scene, so no side's banner
suggests a side. The
ways:

| Way | Who | Standing at the start | Other players |
| --- | --- | --- | --- |
| Alliance | any race | at least Friendly with every Alliance people, hated by every Horde one | at war with the Horde |
| Horde | any race | at least Friendly with every Horde people, hated by every Alliance one | at war with the Alliance |
| Freeborn | any race | every people Friendly, its own race's included | at war with no one |
| Freeborn, cast out (hardcore) | any race | every people Hostile: guards attack on sight | open to a fight outside sanctuaries |

![Your way on the creation screen](docs/screenshots/02-your-way.jpg)

Screenshots of a full run, from the creation screen to the first saga quest: [docs/2026-12-23-first-full-run.md](docs/2026-12-23-first-full-run.md).

How the peoples treat a character follows its standing with them, the way the game already keeps a Horde player out
of Stormwind. A Freeborn earns both sides' standing and may take both sides' quests; an Alliance tauren takes the
Alliance's quests and items. Any starting area of the chosen side can be picked (every one for a Freeborn).

Part of the Hearthbound sandbox (concept: Freeborn, standing instead of sides). Credit for the idea of a third player
faction and its careful specification goes to Kalibros (Esteria, `docs/design/Freeborn_Third_TeamId_Implementation_Specification.md`).

## What it needs

- `patches/core-freeborn.patch` on the core: keeps the chosen side and the Freeborn state per character, makes
  side-wide race masks (quests, items) follow the side, lets a Freeborn take both sides' content and standing, and keeps
  the faction a character wears through every reset.
- `patches/playerbots-side-of-character.patch` (mod-playerbots): guilds, arena teams and logins count a bot by the side it
  walks with, not by its race.
- `patches/playerbots-any-side.patch` (mod-playerbots): with `Freeborn.BotsAnySide`, new random bots of any race on
  either side; bots judge enemies by the faction one wears, not by race.
  A bot on the other side starts, lives and comes home on that side, and has that side's standing; bots made before
  are put right at their next login.
- The world SQL (three faction templates, 9910 to 9912) and the character SQL (`character_freeborn`).
- The client: the three rows in `DBFilesClient\FactionTemplate.dbc`, `client/glue/FreebornCreate.lua` in the login
  screen (listed in `GlueXML.toc` after `CharacterCreate.xml`) and the `Freeborn` add-on.
- Cross-faction interaction in `worldserver.conf` (chat, channels, groups, guilds, auction house, calendar, arena).

AFK Realm does all of this from `afk-realm.json`.

## How the choice reaches the world

The login screen cannot speak to the server. `FreebornCreate.lua` therefore hands the choice (name, way, starting
area, the sheet) to CoA's own `NewCharacterSetupUtil`, which keeps it in the WTF folder once the creation succeeded
(older clients: the cvar `freebornChoice`), and the `Freeborn` add-on claims it with `.freeborn claim` when that
character first enters the world. Where neither works, the way step says so and the add-on's window asks again. The sheet goes to AFK Roleplay (mod-ollama-chat-coa);
with SmartGen on, its language model fills what was left empty and the sheet window opens with the draft.

A later CoA64 client will send the choice with the creation itself, so the character is made at its starting area.

## Commands

- `.freeborn status` - your way.
- `.freeborn claim <alliance|horde|free|outcast> [race of the starting area]` - what the window sends; only a new
  character, once, within `Freeborn.ClaimMinutes` of play.
- `.freeborn set <alliance|horde|free|outcast|race>` (GM) - set the selected player's way and seed its standing anew.

## Not yet

- Sending the choice with the creation itself (needs the CoA64 client); until then the character enters the world at
  its race's place and is moved to the chosen start at once.
- Freeborn bots, the wilderness camp start, learning languages, prices and greetings by standing.

## With the CoA64 exe's glue packets

A CoA64 exe that lets the character creation screen send packets (CreatePacket in glue) sends the way and the
starting area to the server before the character exists. The new character is then saved where its way starts: no
teleport and no second loading screen after the first login. Older exes keep working the old way (the add-on claims the
way at the first login). The messages go as CMSG 0x002 (`CMSG_DBLOOKUP`, never handled by the core) with the tag "FB";
answers come back as 0x6E8.
