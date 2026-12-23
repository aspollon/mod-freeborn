# First full run: from the creation screen to the first saga quest (23 Dec 2026)

Tonight a new character went the whole way for the first time: picked a people, a class and a way on the
creation screen, got an AI-written roleplay sheet before it even existed, and stepped into the world on its
own path, with its personal saga waiting for it. No teleport, no chat commands, no second step after login.

What you see is a Dwarf Necromancer (a CoA class) walking the Freeborn way.

## 1. Every people, every class, one screen

![Races and classes](screenshots/01-races-and-classes.jpg)

Every playable people, stock and CoA Custom alike, sits in one icon grid on the left. CoA's classes and the
classic ones stand side by side on the right. There is no Alliance or Horde column any more, because the side
is not decided by the race.

## 2. Your way: whom you follow and where you begin

![Your way](screenshots/02-your-way.jpg)

A new step after the appearance. **Alliance**, **Horde** or **Freeborn**: any people can walk any of the three.
A Freeborn can also start **cast out**, hunted by everyone (the hardcore start). Below that you pick the
starting area. Your own people's area is preselected, and any area your way allows can be chosen instead.

## 3. A roleplay sheet before the character exists

![SmartGen roleplay sheet](screenshots/03-smartgen-sheet.jpg)

Click **SmartGen** and the server's AI (mod-ollama-chat-coa) writes a sheet right there on the creation screen.
It knows the people, the class, the gender and the way you picked: an exiled Dwarf necromancer who refused the
Lich King. Every field can be edited. The sheet is saved with the character, and NPCs and bots know it once you
are in the world.

## 4. Character select names the side

![Character select](screenshots/04-character-select.jpg)

Instead of a crest, the side is written on the card in its colour: blue Alliance, red Horde, gold Freeborn,
grey Outcast.

## 5. The saga begins

![A new saga begins](screenshots/05-saga-begins.jpg)
![Act 1](screenshots/06-act-one.jpg)

On the first steps in Coldridge Valley, mod-personal-journey starts the character's own saga, *Shadows over
Kharanos*. Act 1, *The Frostbitten Path*, opens, and a nearby NPC has something to ask.

![The first saga quest](screenshots/07-first-saga-quest.jpg)

The quest is written for this character, here, now: a real quest in the log, with objectives on the map,
rewards and experience.

## What changed under the hood today

- **The creation screen talks to the server.** The CoA64 exe can now send and receive packets on the creation
  screen (glue). The way and the starting area reach the server *before* the character is created. The
  character is saved at its starting point and starts there, with no teleport after login. SmartGen asks the
  server for the sheet the same way.
- **Equal standing for a Freeborn.** A Freeborn starts **Friendly** with every people and their armies: the
  cities, the Alliance and Horde forces, the Outland holds (Honor Hold, Thrallmar, Kurenai, Mag'har),
  Wildhammer, Tranquillien, Stromgarde and the Northrend vanguards. Factions that favour certain races (Aldor,
  Scryers, Kirin Tor, Wintersaber Trainers) start neutral. An Outcast starts Hostile with all of them.
- **Fixes found while testing:** the first login could hang under the loading screen (a race intro and a
  teleport during loading), CoA's race list position was read as the race id (SmartGen thought a Dwarf was an
  Orc), mod-cfbg kept Frostwolf at Hated for Alliance races, and the side text missed the rows CoA builds early.
- **Bots of any people on either side**, custom races included (`Freeborn.BotsAnySide`, plus
  `CoACustomRaces.BotsEnable`). Female Mechagnome bots froze the client in our test and are on the crash list
  for now.

## Not yet

Freeborn is still in testing and not listed among AFK Realm's modules. The AFK Realm settings page and the
official release come after more play.
