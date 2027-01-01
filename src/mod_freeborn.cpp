/*
 * mod-freeborn: a character's way through the world, chosen at creation - Alliance, Horde, Freeborn (with every people
 * neutral) or Freeborn cast out (with every people hostile). Any race may take any way. How the peoples treat a
 * character then follows its standing with them, as the game already does for a Horde player in Stormwind.
 * Needs the core patch in patches/; see README.md.
 */

#include "Chat.h"
#include "CommandScript.h"
#include "Config.h"
#include "DBCStores.h"
#include "DatabaseEnv.h"
#include "GameGraveyard.h"
#include "Group.h"
#include "Log.h"
#include "MapMgr.h"
#include "ObjectAccessor.h"
#include "ObjectMgr.h"
#include "Player.h"
#include "ReputationMgr.h"
#include "ScriptMgr.h"
#include "WorldPacket.h"
#include "WorldSession.h"
#include <algorithm>
#include <map>
#include <mutex>
#include <optional>
#include <string>
#include <unordered_set>
#include <vector>

using namespace Acore::ChatCommands;

#ifdef MOD_PLAYERBOTS
namespace CoaWorld { bool IsBorrowedBot(ObjectGuid guid); }     // mod-playerbots: lent to one of its events
#endif

namespace
{
    enum Way : uint8
    {
        WAY_RACE = 0,       // no row: the race's own side, as without the module
        WAY_ALLIANCE = 1,
        WAY_HORDE = 2,
        WAY_FREEBORN = 3,
        WAY_OUTCAST = 4,
    };

    struct Config
    {
        bool enable = true;
        bool racesForAll = true;
        uint32 freebornTemplate = 9910;
        uint32 outcastTemplate = 9911;
        uint32 friendTemplate = 9912;   // never worn: what a friend looks like to the client, see FreebornSight
        uint32 allianceTemplate = 1;    // the Human player's: friendly to the Alliance
        uint32 hordeTemplate = 2;       // the Orc player's
        int32 homeStanding = 3000;      // Friendly
        int32 othersStanding = 3000;    // Friendly
        int32 outcastStanding = -3500;  // Hostile
        uint32 claimMinutes = 30;
    } g_cfg;

    char const* WayName(uint8 way)
    {
        switch (way)
        {
            case WAY_ALLIANCE: return "Alliance";
            case WAY_HORDE: return "Horde";
            case WAY_FREEBORN: return "Freeborn";
            case WAY_OUTCAST: return "Freeborn, cast out";
            default: return "of its race's side";
        }
    }

    uint8 WayFromWord(std::string const& word)
    {
        if (word == "alliance") return WAY_ALLIANCE;
        if (word == "horde") return WAY_HORDE;
        if (word == "free" || word == "freeborn") return WAY_FREEBORN;
        if (word == "outcast" || word == "hardcore") return WAY_OUTCAST;
        return WAY_RACE;
    }

    uint8 LoadWay(ObjectGuid::LowType guid)
    {
        if (QueryResult r = CharacterDatabase.Query("SELECT `way` FROM `character_freeborn` WHERE `guid` = {}", guid))
            return r->Fetch()[0].Get<uint8>();
        return WAY_RACE;
    }

    // Side, Freeborn state and faction template onto the player; the core keeps them through every faction reset.
    void Apply(Player* p, uint8 way)
    {
        TeamId const raceTeam = Player::TeamIdForRace(p->getRace(true));
        switch (way)
        {
            case WAY_ALLIANCE:
            case WAY_HORDE:
            {
                TeamId const side = way == WAY_ALLIANCE ? TEAM_ALLIANCE : TEAM_HORDE;
                p->SetSideTeam(side);
                p->SetFreeborn(0);
                p->SetFactionOverride(side == raceTeam ? 0 : (side == TEAM_ALLIANCE ? g_cfg.allianceTemplate : g_cfg.hordeTemplate));
                break;
            }
            case WAY_FREEBORN:
            case WAY_OUTCAST:
                p->SetSideTeam(TEAM_NEUTRAL);   // two-sided systems keep the race's side
                p->SetFreeborn(way == WAY_FREEBORN ? 1 : 2);
                p->SetFactionOverride(way == WAY_FREEBORN ? g_cfg.freebornTemplate : g_cfg.outcastTemplate);
                break;
            default:
                p->SetSideTeam(TEAM_NEUTRAL);
                p->SetFreeborn(0);
                p->SetFactionOverride(0);
                break;
        }
        if (!p->InBattleground())   // a battleground's side is the cross-faction module's
            p->SetFactionForRace(p->getRace(true));
    }

    // The factions of the peoples and their cities: everything under the Alliance and the Horde, their war fronts and
    // their Northrend vanguards.
    bool IsPeoples(FactionEntry const* f)
    {
        static std::unordered_set<uint32> const heads = { 469, 67, 891, 892, 1037, 1052 };
        // these hang under no side in the DBC, yet start at Hated with the other side's races
        static std::unordered_set<uint32> const armies = { 729, 730, 509, 510, 889, 890,
                                                           946, 947, 941, 978,     // the Outland holds
                                                           471, 922, 1600 };       // Wildhammer, Tranquillien, Stromgarde
        if (f && armies.count(f->ID))
            return true;
        for (int depth = 0; f && depth < 3; ++depth)
        {
            if (heads.count(f->team))
                return true;
            f = f->team ? sFactionStore.LookupEntry(f->team) : nullptr;
        }
        return false;
    }

    // Factions that favour certain races without being a people (Aldor and Scryers, Kirin Tor, Wintersaber
    // Trainers): one who walks another way starts neutral with them, not with the race's head start or grudge.
    bool IsRaceLeaning(FactionEntry const* f)
    {
        static std::unordered_set<uint32> const leaning = { 932, 934, 1090, 589 };
        return f && leaning.count(f->ID);
    }

    // The people a race starts best with is its home (Stormwind for a human, Thunder Bluff for a tauren); this finds
    // the custom races' homes too.
    FactionEntry const* Home(Player* p)
    {
        FactionEntry const* best = nullptr;
        int32 bestRep = 0;
        for (FactionEntry const* f : sFactionStore)
        {
            if (!f->CanHaveReputation() || !IsPeoples(f))
                continue;
            int32 rep = ReputationMgr::GetBaseReputation(f, p->getRaceMask(), p->getClassMask());
            if (rep > bestRep)
                best = f, bestRep = rep;
        }
        return best;
    }

    // A race that stands on the other side: the standing a native of the chosen side starts with.
    uint32 RaceMaskOfSide(TeamId side)
    {
        for (ChrRacesEntry const* race : sChrRacesStore)
            if (race->RaceID >= 1 && race->RaceID <= 32 && race->alliance < 2 && Player::TeamIdForRace(race->RaceID) == side)
                return 1u << (race->RaceID - 1);
        return 1;
    }

    // Starting standing with the peoples for a way.
    // The game hides the other side's peoples from a race for good (FACTION_FLAG_INVISIBLE_FORCED, again at every
    // login); one who walks another way must see them, or the standings meant to guide them never show.
    // The whole list with its war flags: a change of standing alone (SendStates) does not carry them, and a client that
    // believes it is at war shows the sword over a friendly auctioneer and attacks instead of talking.
    void TellStandings(Player* p)
    {
        if (!p->GetSession()->IsBot())
            p->GetReputationMgr().SendInitialReputations();
    }

    void ShowPeoples(Player* p)
    {
        ReputationMgr& rm = p->GetReputationMgr();
        for (FactionEntry const* f : sFactionStore)
        {
            if (!f->CanHaveReputation() || !IsPeoples(f))
                continue;
            FactionState* state = const_cast<FactionState*>(rm.GetState(f));
            if (!state)
                continue;
            if (state->Flags & (FACTION_FLAG_INVISIBLE_FORCED | FACTION_FLAG_HIDDEN))
            {
                state->Flags &= ~(FACTION_FLAG_INVISIBLE_FORCED | FACTION_FLAG_HIDDEN);
                state->needSend = true;
                state->needSave = true;
            }
            rm.SetVisible(f);
            // at war only with those who hate you: the game's race-based war flags would close every other door
            rm.SetAtWar(f->reputationListID, rm.GetReputation(f) < -3000);
        }
        TellStandings(p);
    }

    // The game's own factions first: where a later one (CoA's) shares a reputation row, theirs is the standing shown.
    std::vector<FactionEntry const*> OwnFactionsFirst()
    {
        std::vector<FactionEntry const*> order(sFactionStore.begin(), sFactionStore.end());
        std::stable_partition(order.begin(), order.end(), [](FactionEntry const* f) { return f->ID < 1300; });
        return order;
    }

    // No spillover onto the neighbours. mod-cfbg refuses one AV army per race and pours the amount into the other
    // (Frostwolf stayed Hated): those two, and anything refused, are written straight into the row.
    void SetStanding(Player* p, FactionEntry const* f, int32 standing)
    {
        ReputationMgr& rm = p->GetReputationMgr();
        bool const army = f->ID == 729 || f->ID == 730;
        if (army || !rm.SetOneFactionReputation(f, float(standing), false))
            if (FactionState* st = const_cast<FactionState*>(rm.GetState(f)))
            {
                st->Standing = standing - ReputationMgr::GetBaseReputation(f, p->getRaceMask(), p->getClassMask());
                st->needSend = true;
                st->needSave = true;
            }
        rm.SetAtWar(f->reputationListID, standing < -3000);
    }

    // Who walks with a side is at least Friendly with all its peoples and hated by all of the other's, whatever its race:
    // a dwarf of the Horde is an enemy in Ironforge as every orc is. What belongs to neither side stays as a native has it.
    struct SideStart { int32 standing; bool own; bool enemy; };

    SideStart StartWith(FactionEntry const* f, TeamId side, uint32 classMask)
    {
        int32 const native = ReputationMgr::GetBaseReputation(f, RaceMaskOfSide(side), classMask);
        int32 const other = ReputationMgr::GetBaseReputation(f, RaceMaskOfSide(side == TEAM_ALLIANCE ? TEAM_HORDE : TEAM_ALLIANCE), classMask);
        bool const enemy = native < -3000;
        bool const own = !enemy && other < -3000 && !IsRaceLeaning(f);
        return { own ? std::max(native, g_cfg.homeStanding) : native, own, enemy };
    }

    void SeedStanding(Player* p, uint8 way)
    {
        if (way == WAY_RACE)
            return;
        ReputationMgr& rm = p->GetReputationMgr();
        TeamId const side = way == WAY_ALLIANCE ? TEAM_ALLIANCE : TEAM_HORDE;
        bool const native = side == Player::TeamIdForRace(p->getRace(true));
        uint32 set = 0;
        std::unordered_set<uint32> done;
        ShowPeoples(p);   // first: the game refuses to make peace with a faction it keeps hidden
        std::vector<FactionEntry const*> const order = OwnFactionsFirst();
        for (FactionEntry const* f : order)
        {
            bool const leaning = IsRaceLeaning(f);
            if (!f->CanHaveReputation() || !(IsPeoples(f) || leaning) || !rm.GetState(f))
                continue;
            // a later entry on the same reputation row (CoA's own factions) would overwrite the first: Frostwolf kept 0
            if (!done.insert(f->reputationListID).second)
            {
                LOG_DEBUG("module", "Freeborn: faction {} ({}) shares reputation row {} with an earlier one; left alone.",
                         f->ID, f->name[0], f->reputationListID);
                continue;
            }
            int32 standing;
            switch (way)
            {
                case WAY_FREEBORN:
                    // a Freeborn belongs to no people, its own race's included
                    standing = leaning ? 0 : g_cfg.othersStanding;
                    break;
                case WAY_OUTCAST:
                    standing = g_cfg.outcastStanding;
                    break;
                default:
                {
                    SideStart const start = StartWith(f, side, p->getClassMask());
                    standing = start.standing;
                    if (native)     // its race's own start, where that is the better one
                    {
                        if (!start.own)
                            continue;
                        standing = std::max(standing, ReputationMgr::GetBaseReputation(f, p->getRaceMask(), p->getClassMask()));
                    }
                    break;
                }
            }
            SetStanding(p, f, standing);
            ++set;
        }
        TellStandings(p);
        if (p->GetSession()->IsBot())
            LOG_DEBUG("module", "Freeborn: bot {} - standing set with {} peoples for the way {}.", p->GetName(), set, WayName(way));
        else
            LOG_INFO("module", "Freeborn: {} - standing set with {} peoples for the way {}.", p->GetName(), set, WayName(way));
    }

    // The place of a starting area (named by the race whose area it is), for a class: the class's own place if it has one,
    // else that of any class of the race. CoA starts Blood Elves in Deathknell and Draenei in Shadowglen (its
    // playercreateinfo), so Sunstrider Isle and Ammen Vale are not their race's start any more: those two are written here.
    // Death Knights begin at Ebon Hold everywhere.
    struct StartPlace { uint32 map; uint32 area; float x, y, z, o; };

    bool OwnAreaMoved(uint8 race) { return race == RACE_BLOODELF || race == RACE_DRAENEI; }

    std::optional<StartPlace> PlaceOf(uint8 zoneRace, uint8 cls)
    {
        if (cls != CLASS_DEATH_KNIGHT)
        {
            if (zoneRace == RACE_BLOODELF)
                return StartPlace{ 530, 3431, 10349.6f, -6357.29f, 33.4026f, 5.31605f };
            if (zoneRace == RACE_DRAENEI)
                return StartPlace{ 530, 3526, -3961.64f, -13931.2f, 100.615f, 2.08364f };
        }
        PlayerInfo const* info = sObjectMgr->GetPlayerInfo(zoneRace, cls);
        for (uint8 c = 1; (!info || !info->displayId_m) && c < MAX_CLASSES; ++c)
            info = sObjectMgr->GetPlayerInfo(zoneRace, c);
        if (!info || !info->displayId_m)
            return std::nullopt;
        return StartPlace{ info->mapId, info->areaId, info->positionX, info->positionY, info->positionZ, info->orientation };
    }

    // The area a choice leads to, 0 for the race's start as the realm has it. "Their own" comes as 0 from the client; for
    // the two peoples CoA moved, the screens still name their old area, so that is where they go.
    uint8 ChosenArea(uint8 race, uint8 zoneRace)
    {
        if (!zoneRace && OwnAreaMoved(race))
            return race;
        return zoneRace != race || OwnAreaMoved(race) ? zoneRace : 0;
    }

    // A fresh character's first start in the starting area it chose.
    bool SendToStart(Player* p, uint8 zoneRace)
    {
        std::optional<StartPlace> const at = PlaceOf(zoneRace, p->getClass());
        if (!at)
            return false;
        p->SetHomebind(WorldLocation(at->map, at->x, at->y, at->z, at->o), at->area);
        p->TeleportTo(at->map, at->x, at->y, at->z, at->o);
        return true;
    }

    bool OnOtherSide(Player* p)
    {
        return !p->IsFreeborn() && p->GetTeamId(true) != Player::TeamIdForRace(p->getRace(true));
    }

    // CoA made the first valleys zones of their own (Coldridge Valley, Deathknell...) that belong to nobody: everything that
    // keeps a side's bots out of the other's land, here and in mod-playerbots, let them into those, where the guards
    // killed them again and again. They belong to the side of the land around them.
    bool IsStartValley(uint32 zone) { return zone >= 10138 && zone <= 10146 && zone != 10145; }   // 10145: Caverns of Time

    void GiveValleysTheirSide()
    {
        static std::pair<uint32, uint32> const valleys[] = { { 10138, 2 }, { 10139, 2 }, { 10142, 2 }, { 10143, 2 },     // Alliance
                                                             { 10140, 4 }, { 10141, 4 }, { 10144, 4 }, { 10146, 4 } };   // Horde
        for (auto const& [id, team] : valleys)
            if (AreaTableEntry const* zone = sAreaTableStore.LookupEntry(id))
                if (!zone->team)
                    const_cast<AreaTableEntry*>(zone)->team = team;
    }

    // Land of the side a character fights: its zone says whose it is (AreaTable: 2 = Alliance, 4 = Horde).
    bool IsEnemyLand(Player* p, uint32 map, float x, float y, float z)
    {
        AreaTableEntry const* zone = sAreaTableStore.LookupEntry(sMapMgr->GetZoneId(PHASEMASK_NORMAL, map, x, y, z));
        return zone && zone->team == (p->GetTeamId(true) == TEAM_ALLIANCE ? 4u : 2u);
    }

    // The standings that do not fit the side one walks with, put right. A standing is kept as a distance from the race's
    // start and the war flag as it was last saved, so a bot made while a race's row was wrong (the added races, for a
    // while) stayed at war with its own city for good. A bot gets what its side has; a player only what it never touched:
    // a standing it earned or lost stays its own.
    uint32 MendStanding(Player* p)
    {
        static std::vector<FactionEntry const*> const peoples = []
        {
            std::vector<FactionEntry const*> list;
            std::unordered_set<int32> rows;
            for (FactionEntry const* f : OwnFactionsFirst())
                if (f->CanHaveReputation() && IsPeoples(f) && rows.insert(f->reputationListID).second)
                    list.push_back(f);
            return list;
        }();
        ReputationMgr& rm = p->GetReputationMgr();
        TeamId const side = p->GetTeamId(true);
        bool const bot = p->GetSession()->IsBot();
        FactionEntry const* home = bot ? nullptr : Home(p);
        std::vector<std::pair<FactionEntry const*, int32>> wrong;
        for (FactionEntry const* f : peoples)
        {
            if (!rm.GetState(f))
                continue;
            SideStart const start = StartWith(f, side, p->getClassMask());
            int32 const now = rm.GetReputation(f);
            if (start.own)
            {
                bool const untouched = !rm.GetState(f)->Standing ||
                                       now == ReputationMgr::GetBaseReputation(f, RaceMaskOfSide(side), p->getClassMask());
                if (now < start.standing && (bot || untouched))
                    wrong.push_back({ f, start.standing });
                else if (now >= 0 && rm.IsAtWar(f) && bot)
                    wrong.push_back({ f, now });
            }
            // welcome among its race's old people, as this module once had it: exactly what it was given, nothing earned
            else if (start.enemy && now >= -3000 && (bot || (f == home && now == g_cfg.homeStanding)))
                wrong.push_back({ f, start.standing });
        }
        if (wrong.empty())
            return 0;
        ShowPeoples(p);   // first: the game refuses to make peace with a faction it keeps hidden
        for (auto const& [f, standing] : wrong)
            SetStanding(p, f, standing);
        TellStandings(p);
        LOG_DEBUG("module", "Freeborn: {} (race {}) - standing with {} peoples put right, the first {}.", p->GetName(),
                  p->getRace(true), wrong.size(), wrong.front().first->name[0]);
        return uint32(wrong.size());
    }

    // A hearth among the enemy is moved to one of its own side's old starts: the same place as SideStart in the
    // mod-playerbots patch; none on map 530, which mod-playerbots keeps bots off.
    void MendHearth(Player* p)
    {
        static uint8 const starts[2][3] = { { RACE_HUMAN, RACE_DWARF, RACE_NIGHTELF }, { RACE_ORC, RACE_UNDEAD_PLAYER, RACE_TAUREN } };
        if (!IsEnemyLand(p, p->m_homebindMapId, p->m_homebindX, p->m_homebindY, p->m_homebindZ))
            return;
        if (std::optional<StartPlace> const at =
                PlaceOf(starts[p->GetTeamId(true) == TEAM_ALLIANCE ? 0 : 1][p->GetGUID().GetCounter() % 3], CLASS_WARRIOR))
            p->SetHomebind(WorldLocation(at->map, at->x, at->y, at->z, at->o), at->area);
    }

    // Bots a player leads, and those an event sent (a raid on a capital), are where they should be.
    bool IsSentThere(Player* bot)
    {
#ifdef MOD_PLAYERBOTS
        if (CoaWorld::IsBorrowedBot(bot->GetGUID()))
            return true;
#endif
        if (Group* group = bot->GetGroup())
            for (GroupReference* ref = group->GetFirstMember(); ref; ref = ref->next())
                if (Player* member = ref->GetSource())
                    if (!member->GetSession()->IsBot())
                        return true;
        return false;
    }

    // Out of the enemy's land, to its hearth. In a capital or a first valley the guards are on it at once, so there it
    // leaves from the fight too, and risen if they were faster; looked at again until it is gone.
    void LeaveEnemyLand(Player* p, Milliseconds in)
    {
        ObjectGuid const guid = p->GetGUID();
        p->m_Events.AddEventAtOffset([guid]()
        {
            Player* bot = ObjectAccessor::FindPlayer(guid);
            if (!bot || !bot->IsInWorld() || bot->IsBeingTeleported() || bot->GetMap()->Instanceable() ||
                !IsEnemyLand(bot, bot->GetMapId(), bot->GetPositionX(), bot->GetPositionY(), bot->GetPositionZ()))
                return;
            AreaTableEntry const* zone = sAreaTableStore.LookupEntry(bot->GetZoneId());
            bool const guarded = zone && ((zone->flags & AREA_FLAG_CAPITAL) || IsStartValley(zone->ID));
            if (IsSentThere(bot) || bot->IsInFlight() || bot->GetTransport())
            {
                if (guarded)
                    LeaveEnemyLand(bot, 20s);
                return;
            }
            if (!guarded && (!bot->IsAlive() || bot->IsInCombat()))
                return;
            if (!bot->IsAlive())
            {
                bot->ResurrectPlayer(0.5f);
                bot->SpawnCorpseBones();
            }
            MendHearth(bot);
            LOG_INFO("module", "Freeborn: bot {} (race {}, level {}, {}) was in {}, its enemies' land: sent home.", bot->GetName(),
                     bot->getRace(true), bot->GetLevel(), bot->GetTeamId(true) == TEAM_ALLIANCE ? "Alliance" : "Horde",
                     zone ? zone->area_name[0] : "?");
            bot->CombatStop(true);
            bot->TeleportTo(bot->m_homebindMapId, bot->m_homebindX, bot->m_homebindY, bot->m_homebindZ, bot->GetOrientation());
        }, in);
    }

    // A random bot is made by mod-playerbots, not on the creation screen: one of the other side's people had its race's
    // standing (the guards of its own side's cities hated it, it fought them and the city was "under attack") and its
    // race's start for a hearth (it lived among its enemies). Both are put right at login, for bots made long ago too.
    void SettleBot(Player* p)
    {
        MendStanding(p);
        MendHearth(p);
        LeaveEnemyLand(p, 1s);
    }

    // The cross-faction battlegrounds put everyone who plays for its own side, and everyone who leaves, back into its
    // race's faction: a Freeborn, or one who walks with the other side, came out as an enemy of its own.
    void KeepFaction(Player* p)
    {
        // in a battleground only one who plays there for the side it chose; anyone else's faction is that module's
        if (p->InBattleground() && !(OnOtherSide(p) && p->GetTeamId() == p->GetTeamId(true)))
            return;
        if (p->IsGameMaster() || p->IsCharmed() || p->HasAuraType(SPELL_AURA_MOD_FACTION))
            return;
        // a dungeon run by a mixed group has everyone wear its leader's side
        if (!p->InBattleground() && p->GetMap()->Instanceable())
            return;
        uint32 worn = 0;
        if (p->IsFreeborn())
            worn = p->GetFreeborn() == 1 ? g_cfg.freebornTemplate : g_cfg.outcastTemplate;
        else if (OnOtherSide(p))
            worn = p->GetTeamId(true) == TEAM_ALLIANCE ? g_cfg.allianceTemplate : g_cfg.hordeTemplate;
        // a bot of its race's own side too: left in the other's colours by a battleground or a mixed dungeon, it was fair
        // game in its own city
        else if (p->GetSession()->IsBot())
            if (ChrRacesEntry const* race = sChrRacesStore.LookupEntry(p->getRace(true)))
                worn = race->FactionID;
        if (worn && p->GetFaction() != worn)
            p->SetFactionForRace(p->getRace(true));
    }

    bool CanStillChoose(Player* p)
    {
        return g_cfg.enable && p->GetLevel() == 1 && p->GetTotalPlayedTime() <= g_cfg.claimMinutes * MINUTE &&
               LoadWay(p->GetGUID().GetCounter()) == WAY_RACE;
    }

    void Whisper(Player* p, std::string const& msg)
    {
        WorldPacket data;
        ChatHandler::BuildChatPacket(data, CHAT_MSG_WHISPER, LANG_ADDON, p, p, msg);
        p->SendDirectMessage(&data);
    }

    // The realm's rules for a way and a starting area; fills in the start of a side's member from the other side's people.
    std::string CheckChoice(uint8 race, uint8 way, uint8& zoneRace)
    {
        TeamId const raceTeam = Player::TeamIdForRace(race);
        if ((way == WAY_ALLIANCE || way == WAY_HORDE) && (way == WAY_ALLIANCE ? TEAM_ALLIANCE : TEAM_HORDE) != raceTeam &&
            !g_cfg.racesForAll)
            return "On this realm your people can only follow its own side, or be Freeborn.";
        // a side's member from the other side's people starts in that side's first area, not among its enemies
        if (!zoneRace && (way == WAY_ALLIANCE || way == WAY_HORDE) && (way == WAY_ALLIANCE ? TEAM_ALLIANCE : TEAM_HORDE) != raceTeam)
            zoneRace = way == WAY_ALLIANCE ? RACE_HUMAN : RACE_ORC;
        if (zoneRace)
        {
            TeamId const zoneTeam = Player::TeamIdForRace(zoneRace);
            bool const ok = way == WAY_FREEBORN || way == WAY_OUTCAST || (way == WAY_ALLIANCE ? TEAM_ALLIANCE : TEAM_HORDE) == zoneTeam;
            if (!ok)
                return "That starting area belongs to the other side.";
        }
        return std::string();
    }

    // The choice the creation screen sent before the character existed (CoA64's glue packets), by account and name.
    // Filled on the socket thread, read on the world thread.
    struct Chosen { uint8 way; uint8 zoneRace; time_t at; };
    std::mutex g_chosenLock;
    std::map<std::pair<uint32, std::string>, Chosen> g_chosen;

    constexpr uint16 GLUE_CMSG = 0x002;     // CMSG_DBLOOKUP: never handled, below CoA's extension range
    constexpr uint16 GLUE_SMSG = 0x6E0;     // free in CoA's table (0x6E8 is its Aura137); the glue handler reads it

    std::string Lower(std::string s)
    {
        std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return char(std::tolower(c)); });
        return s;
    }

    void GlueReply(WorldSession* session, std::string const& tag, std::string const& state, std::string const& text)
    {
        WorldPacket data(Opcodes(GLUE_SMSG), 64);
        data << tag << state << text;
        session->SendPacket(&data);
    }

    // The new character starts where its way leads, saved before its first login: no teleport after it.
    void PlaceAtStart(Player* p, uint8 zoneRace)
    {
        std::optional<StartPlace> const at = PlaceOf(zoneRace, p->getClass());
        if (!at)
            return;
        uint32 const guid = p->GetGUID().GetCounter();
        CharacterDatabase.DirectExecute("UPDATE `characters` SET `map` = {}, `zone` = {}, `position_x` = {}, `position_y` = {}, "
            "`position_z` = {}, `orientation` = {} WHERE `guid` = {}", at->map, at->area, at->x, at->y, at->z, at->o, guid);
        CharacterDatabase.DirectExecute("REPLACE INTO `character_homebind` (`guid`, `mapId`, `zoneId`, `posX`, `posY`, `posZ`) "
            "VALUES ({}, {}, {}, {}, {}, {})", guid, at->map, at->area, at->x, at->y, at->z);
    }

    // The way a player may still take: only a fresh character, once.
    std::string Claim(Player* p, uint8 way, uint8 zoneRace)
    {
        if (!g_cfg.enable)
            return "The world knows no other ways on this realm.";
        if (way == WAY_RACE)
            return "Choose alliance, horde, free or outcast.";
        if (LoadWay(p->GetGUID().GetCounter()) != WAY_RACE)
            return "Your way is already chosen.";
        if (!CanStillChoose(p))
            return "Only a new character can still choose its way.";
        if (std::string const no = CheckChoice(p->getRace(true), way, zoneRace); !no.empty())
            return no;

        CharacterDatabase.DirectExecute("REPLACE INTO `character_freeborn` (`guid`, `way`, `chosen_at`) VALUES ({}, {}, UNIX_TIMESTAMP())",
                                        p->GetGUID().GetCounter(), way);
        Apply(p, way);
        SeedStanding(p, way);
        if (uint8 const area = ChosenArea(p->getRace(true), zoneRace))
            SendToStart(p, area);
        if (way == WAY_OUTCAST)
            p->UpdatePvP(true, true);
        LOG_INFO("module", "Freeborn: {} takes the way: {}.", p->GetName(), WayName(way));
        Whisper(p, "FB\tCHOSEN");
        return std::string("Your way: ") + WayName(way) + ".";
    }
}

class FreebornPlayer : public PlayerScript
{
public:
    FreebornPlayer() : PlayerScript("FreebornPlayer", {
        PLAYERHOOK_ON_LOAD_FROM_DB, PLAYERHOOK_ON_LOGIN, PLAYERHOOK_ON_UPDATE_ZONE, PLAYERHOOK_ON_BEFORE_CHOOSE_GRAVEYARD,
        PLAYERHOOK_ON_SEND_INITIAL_PACKETS_BEFORE_ADD_TO_MAP, PLAYERHOOK_ON_CREATE, PLAYERHOOK_ON_FIRST_LOGIN, PLAYERHOOK_ON_DELETE }) { }

    // a deleted character takes its way with it
    void OnPlayerDelete(ObjectGuid guid, uint32 /*accountId*/) override
    {
        CharacterDatabase.Execute("DELETE FROM `character_freeborn` WHERE `guid` = {}", guid.GetCounter());
    }

    // the way chosen on the creation screen, if it came: kept for the new character and its start placed there
    void OnPlayerCreate(Player* p) override
    {
        if (!g_cfg.enable || !p->GetSession())
            return;
        Chosen chosen{};
        {
            std::lock_guard<std::mutex> lock(g_chosenLock);
            // the creation screen's name box holds the first name; CoA adds the surname to the character's name
            std::string const full = Lower(p->GetName());
            auto it = g_chosen.find({ p->GetSession()->GetAccountId(), full });
            if (it == g_chosen.end())
                it = g_chosen.find({ p->GetSession()->GetAccountId(), full.substr(0, full.find(' ')) });
            if (it == g_chosen.end())
                return;
            chosen = it->second;
            g_chosen.erase(it);
        }
        CharacterDatabase.DirectExecute("REPLACE INTO `character_freeborn` (`guid`, `way`, `chosen_at`) VALUES ({}, {}, UNIX_TIMESTAMP())",
                                        p->GetGUID().GetCounter(), chosen.way);
        // no race intro for anyone who chose a way: the client's loading screen never ended under it
        CharacterDatabase.DirectExecute("UPDATE `characters` SET `cinematic` = 1 WHERE `guid` = {}", p->GetGUID().GetCounter());
        if (uint8 const area = ChosenArea(p->getRace(true), chosen.zoneRace))
            PlaceAtStart(p, area);
        LOG_INFO("module", "Freeborn: {} is created on the way: {} (race {}, starting area of race {}).", p->GetName(), WayName(chosen.way),
                 p->getRace(true), chosen.zoneRace);
    }

    // a way chosen before the first login: the standing it brings, and the add-on takes the creation screen's sheet
    void OnPlayerFirstLogin(Player* p) override
    {
        if (!g_cfg.enable)
            return;
        uint8 const way = LoadWay(p->GetGUID().GetCounter());
        if (way == WAY_RACE)
            return;
        SeedStanding(p, way);
        if (way == WAY_OUTCAST)
            p->UpdatePvP(true, true);
        if (!p->GetSession()->IsBot())
            Whisper(p, "FB\tWELCOME");
    }

    // a fresh character is asked for its way (the Freeborn add-on opens its window); "1" = any race may join either side
    // The game reads the saved war flags only for peoples its race may see, so at every login a Freeborn was at war again
    // with the other side's, and told its client so before OnPlayerLogin could mend it. Here it is still before anyone
    // is in sight.
    void OnPlayerSendInitialPacketsBeforeAddToMap(Player* p, WorldPacket& /*data*/) override
    {
        if (g_cfg.enable && p->GetSession()->PlayerLoading() &&
            (p->IsFreeborn() || p->GetTeamId(true) != Player::TeamIdForRace(p->getRace(true))))
            ShowPeoples(p);
    }

    void OnPlayerLogin(Player* p) override
    {
        if (g_cfg.enable && (p->IsFreeborn() || p->GetTeamId(true) != Player::TeamIdForRace(p->getRace(true))))
            ShowPeoples(p);
        if (g_cfg.enable && p->GetSession()->IsBot() && !p->IsFreeborn())
            SettleBot(p);
        else if (g_cfg.enable && !p->GetSession()->IsBot())
            if (uint8 const way = LoadWay(p->GetGUID().GetCounter()); way == WAY_ALLIANCE || way == WAY_HORDE)
                MendStanding(p);
        // a Freeborn just begun that a people still hates never got its standing (a realm half built when it was made):
        // nobody gives it a quest. So early it cannot have earned that itself.
        if (g_cfg.enable && p->GetFreeborn() == 1 && p->GetLevel() <= 5)
            for (uint32 id : { 72u, 47u, 69u, 76u, 81u, 68u, 530u, 911u, 930u })
                if (FactionEntry const* f = sFactionStore.LookupEntry(id))
                    if (p->GetReputationMgr().GetRank(f) <= REP_UNFRIENDLY)
                    {
                        SeedStanding(p, WAY_FREEBORN);
                        break;
                    }
        if (!p->GetSession()->IsBot() && CanStillChoose(p))
            Whisper(p, std::string("FB\tCHOOSE\t") + (g_cfg.racesForAll ? "1" : "0") + "\t" +
                       (Player::TeamIdForRace(p->getRace(true)) == TEAM_HORDE ? "H" : "A"));
    }

    void OnPlayerLoadFromDB(Player* p) override
    {
        if (g_cfg.enable)
            if (uint8 way = LoadWay(p->GetGUID().GetCounter()))
                Apply(p, way);
    }

    // the cast out are always open to a fight, outside sanctuaries
    void OnPlayerUpdateZone(Player* p, uint32 newZone, uint32 newArea) override
    {
        if (g_cfg.enable)
            KeepFaction(p);
        // a bot that came into the other side's capital or first valley, whatever brought it there
        if (g_cfg.enable && p->GetSession()->IsBot() && !p->IsFreeborn())
            if (AreaTableEntry const* zone = sAreaTableStore.LookupEntry(newZone))
                if (((zone->flags & AREA_FLAG_CAPITAL) || IsStartValley(newZone)) &&
                    zone->team == (p->GetTeamId(true) == TEAM_ALLIANCE ? 4u : 2u))
                    LeaveEnemyLand(p, 2s);
        if (p->GetFreeborn() != 2)
            return;
        AreaTableEntry const* area = sAreaTableStore.LookupEntry(newArea);
        if (area && (area->flags & AREA_FLAG_SANCTUARY))
            return;
        if (!p->IsPvP())
            p->UpdatePvP(true, true);
    }

    // a Freeborn rises at the nearest graveyard of any people
    void OnPlayerBeforeChooseGraveyard(Player* p, TeamId /*teamId*/, bool nearCorpse, uint32& graveyardOverride) override
    {
        if (!p->IsFreeborn() || graveyardOverride)
            return;
        WorldLocation loc = nearCorpse ? p->GetCorpseLocation() : p->GetWorldLocation();
        uint32 zone = 0, area = 0;
        if (!nearCorpse)
            p->GetZoneAndAreaId(zone, area);
        else if (Map const* m = p->GetMapId() == loc.GetMapId() ? p->GetMap() : nullptr)
            m->GetZoneAndAreaId(p->GetPhaseMask(), zone, area, loc.GetPositionX(), loc.GetPositionY(), loc.GetPositionZ());
        if (!zone)
            return;
        if (GraveyardStruct const* gy = sGraveyard->GetClosestGraveyard(loc.GetMapId(), loc.GetPositionX(), loc.GetPositionY(),
                                                                         loc.GetPositionZ(), TEAM_NEUTRAL, area, zone, false))
            graveyardOverride = gy->ID;
    }
};

class FreebornCommand : public CommandScript
{
public:
    FreebornCommand() : CommandScript("FreebornCommand") { }

    ChatCommandTable GetCommands() const override
    {
        static ChatCommandTable sub =
        {
            { "claim", HandleClaim, SEC_PLAYER, Console::No },
            { "ask", HandleAsk, SEC_PLAYER, Console::No },
            { "status", HandleStatus, SEC_PLAYER, Console::No },
            { "set", HandleSet, SEC_GAMEMASTER, Console::No },
            { "bots", HandleBots, SEC_GAMEMASTER, Console::Yes },
        };
        static ChatCommandTable root = { { "freeborn", sub } };
        return root;
    }

    // .freeborn claim <alliance|horde|free|outcast> [race of the starting area]: sent by the creation screen's choice
    static bool HandleClaim(ChatHandler* handler, std::string way, Optional<uint8> zoneRace)
    {
        if (Player* p = handler->GetSession() ? handler->GetSession()->GetPlayer() : nullptr)
            handler->SendSysMessage(Claim(p, WayFromWord(way), zoneRace.value_or(0)));
        return true;
    }

    // .freeborn ask: the add-on, once the interface is up, asks whether this character still chooses its way
    static bool HandleAsk(ChatHandler* handler)
    {
        Player* p = handler->GetSession() ? handler->GetSession()->GetPlayer() : nullptr;
        if (p && CanStillChoose(p))
            Whisper(p, std::string("FB\tCHOOSE\t") + (g_cfg.racesForAll ? "1" : "0") + "\t" +
                       (Player::TeamIdForRace(p->getRace(true)) == TEAM_HORDE ? "H" : "A"));
        // chosen on the creation screen: the add-on, up by now, takes the sheet (once; it remembers)
        else if (p && g_cfg.enable && p->GetLevel() == 1 && p->GetTotalPlayedTime() <= g_cfg.claimMinutes * MINUTE &&
                 LoadWay(p->GetGUID().GetCounter()) != WAY_RACE)
            Whisper(p, "FB\tWELCOME");
        return true;
    }

    static bool HandleStatus(ChatHandler* handler)
    {
        Player* p = handler->GetSession() ? handler->GetSession()->GetPlayer() : nullptr;
        if (!p)
            return true;
        handler->PSendSysMessage("Your way: {} (side {}, faction template {}).", WayName(LoadWay(p->GetGUID().GetCounter())),
                                 p->GetTeamId(true) == TEAM_ALLIANCE ? "Alliance" : p->GetTeamId(true) == TEAM_HORDE ? "Horde" : "none",
                                 p->GetFaction());
        // what the server itself holds: the reaction of NPCs follows these numbers, not the client's list
        ReputationMgr const& rm = p->GetReputationMgr();
        for (uint32 id : { 72u, 47u, 69u, 76u, 81u, 68u, 530u, 911u, 729u, 730u })
            if (FactionEntry const* f = sFactionStore.LookupEntry(id))
                if (FactionState const* st = rm.GetState(f))
                    handler->PSendSysMessage("{}: {} (base {}, own {}), flags {}, at war {}.", f->name[0], rm.GetReputation(f),
                                             ReputationMgr::GetBaseReputation(f, p->getRaceMask(), p->getClassMask()), st->Standing,
                                             uint32(st->Flags), rm.IsAtWar(f) ? "yes" : "no");
        return true;
    }

    // .freeborn bots: random bots per race and side, to see that every people turns up on both
    static bool HandleBots(ChatHandler* handler)
    {
        std::unordered_set<uint32> botAccounts;
        if (QueryResult r = LoginDatabase.Query("SELECT `id` FROM `account` WHERE `username` LIKE 'RNDBOT%'"))
            do botAccounts.insert(r->Fetch()[0].Get<uint32>()); while (r->NextRow());
        std::map<uint8, std::pair<uint32, uint32>> sides;   // race -> Alliance, Horde
        if (QueryResult r = CharacterDatabase.Query("SELECT c.`account`, c.`race`, f.`way` FROM `characters` c "
                                                    "LEFT JOIN `character_freeborn` f ON f.`guid` = c.`guid`"))
            do
            {
                Field* f = r->Fetch();
                if (!botAccounts.count(f[0].Get<uint32>()))
                    continue;
                uint8 race = f[1].Get<uint8>();
                uint8 way = f[2].IsNull() ? 0 : f[2].Get<uint8>();
                bool alliance = way == 1 || (way != 2 && Player::TeamIdForRace(race) == TEAM_ALLIANCE);
                (alliance ? sides[race].first : sides[race].second)++;
            } while (r->NextRow());
        if (sides.empty())
        {
            handler->SendSysMessage("No random bots found.");
            return true;
        }
        uint32 lopsided = 0;
        for (auto const& [race, n] : sides)
        {
            ChrRacesEntry const* e = sChrRacesStore.LookupEntry(race);
            bool one = !n.first || !n.second;
            lopsided += one;
            handler->PSendSysMessage("{} ({}): Alliance {}, Horde {}{}", e ? e->name[0] : "?", race, n.first, n.second,
                                     one ? "  <- only one side" : "");
        }
        handler->PSendSysMessage("{} races, {} of them on one side only. Bots made before BotsAnySide keep their side.",
                                 sides.size(), lopsided);
        return true;
    }

    // .freeborn set <alliance|horde|free|outcast|race> on the selected player: for tests; standing is seeded anew
    static bool HandleSet(ChatHandler* handler, std::string word)
    {
        Player* target = handler->getSelectedPlayerOrSelf();
        if (!target)
            return false;
        uint8 way = WayFromWord(word);
        if (way == WAY_RACE)
            CharacterDatabase.DirectExecute("DELETE FROM `character_freeborn` WHERE `guid` = {}", target->GetGUID().GetCounter());
        else
            CharacterDatabase.DirectExecute("REPLACE INTO `character_freeborn` (`guid`, `way`, `chosen_at`) VALUES ({}, {}, UNIX_TIMESTAMP())",
                                            target->GetGUID().GetCounter(), way);
        Apply(target, way);
        SeedStanding(target, way);
        handler->PSendSysMessage("{} now: {}.", target->GetName(), WayName(way));
        return true;
    }
};

// The creation screen's messages (CoA64 glue packets), before the character exists: "FB", name, way word, race,
// zone race.
class FreebornGlue : public ServerScript
{
public:
    FreebornGlue() : ServerScript("FreebornGlue", { SERVERHOOK_CAN_PACKET_RECEIVE_EARLY }) { }

    bool CanPacketReceiveEarly(WorldSession* session, WorldPacket const& packet) override
    {
        if (packet.GetOpcode() != GLUE_CMSG || !session || session->GetPlayer())
            return true;
        WorldPacket in(packet);
        std::string tag, name, word;
        uint8 race = 0, zoneRace = 0;
        in >> tag;
        if (tag != "FB")
            return true;    // another module's message
        in >> name >> word >> race >> zoneRace;
        if (!g_cfg.enable)
        {
            GlueReply(session, "FB", "off", "");
            return false;
        }
        uint8 const way = WayFromWord(word);
        if (way == WAY_RACE)
        {
            GlueReply(session, "FB", "ok", "");
            return false;
        }
        if (std::string const no = CheckChoice(race, way, zoneRace); !no.empty())
        {
            GlueReply(session, "FB", "refused", no);
            return false;
        }
        time_t const now = time(nullptr);
        {
            std::lock_guard<std::mutex> lock(g_chosenLock);
            for (auto it = g_chosen.begin(); it != g_chosen.end();)
                it = now - it->second.at > 3600 ? g_chosen.erase(it) : std::next(it);
            g_chosen[{ session->GetAccountId(), Lower(name) }] = Chosen{ way, zoneRace, now };
        }
        GlueReply(session, "FB", "ok", "");
        return false;
    }
};

// The client decides by itself whom a spell may help, by the faction templates of both, and only a friendly one will do:
// a Freeborn is neutral to everyone, so nobody could heal it and it could heal nobody, not even in its own group (the core
// shows members of a mixed group each other's faction, but a Freeborn's is not even friendly to itself). The realm itself
// allows all of it. So a player, or a player's pet, is shown to the other as a friend where one of them is Freeborn: always
// to a Freeborn, who is at war with no one, and among the cast out within their group. Nothing changes on the realm.
class FreebornSight : public UnitScript
{
public:
    FreebornSight() : UnitScript("FreebornSight", true, { UNITHOOK_ON_PATCH_VALUES_UPDATE }) { }

    void OnPatchValuesUpdate(Unit const* unit, ByteBuffer& data, BuildValuesCachePosPointers& pos, Player* viewer) override
    {
        if (pos.UnitFieldFactionTemplatePos < 0 || !g_cfg.enable || !viewer || unit == viewer)
            return;
        uint32 const theirs = unit->GetFaction(), mine = viewer->GetFaction();
        bool const outcast = theirs == g_cfg.outcastTemplate || mine == g_cfg.outcastTemplate;
        if (!outcast && theirs != g_cfg.freebornTemplate && mine != g_cfg.freebornTemplate)
            return;
        Player const* owner = unit->GetCharmerOrOwnerPlayerOrPlayerItself();
        if (!owner || owner == viewer)
            return;
        if (!owner->IsInSameRaidWith(viewer) && (outcast || viewer->InBattleground()))
            return;
        data.put(pos.UnitFieldFactionTemplatePos, g_cfg.friendTemplate);
    }
};

class FreebornWorld : public WorldScript
{
public:
    FreebornWorld() : WorldScript("FreebornWorld", { WORLDHOOK_ON_AFTER_CONFIG_LOAD, WORLDHOOK_ON_STARTUP }) { }

    void OnAfterConfigLoad(bool /*reload*/) override
    {
        g_cfg.enable = sConfigMgr->GetOption<bool>("Freeborn.Enable", true);
        g_cfg.racesForAll = sConfigMgr->GetOption<bool>("Freeborn.RacesForAll", true);
        g_cfg.freebornTemplate = sConfigMgr->GetOption<uint32>("Freeborn.FactionTemplate", 9910);
        g_cfg.outcastTemplate = sConfigMgr->GetOption<uint32>("Freeborn.OutcastFactionTemplate", 9911);
        g_cfg.homeStanding = sConfigMgr->GetOption<int32>("Freeborn.HomeStanding", 3000);
        g_cfg.othersStanding = sConfigMgr->GetOption<int32>("Freeborn.FreebornStanding", 3000);
        g_cfg.outcastStanding = sConfigMgr->GetOption<int32>("Freeborn.OutcastStanding", -3500);
        g_cfg.claimMinutes = sConfigMgr->GetOption<uint32>("Freeborn.ClaimMinutes", 30);
    }

    void OnStartup() override
    {
        if (g_cfg.enable)
            GiveValleysTheirSide();
        // bots deleted in bulk leave their way behind, and the next character with their number would take it
        CharacterDatabase.Execute("DELETE f FROM `character_freeborn` f LEFT JOIN `characters` c ON c.`guid` = f.`guid` WHERE c.`guid` IS NULL");
        if (g_cfg.enable && (!sFactionTemplateStore.LookupEntry(g_cfg.freebornTemplate) || !sFactionTemplateStore.LookupEntry(g_cfg.outcastTemplate)))
            LOG_ERROR("module", "Freeborn: faction templates {} and {} are missing; is the module's world SQL applied?",
                      g_cfg.freebornTemplate, g_cfg.outcastTemplate);
    }
};

void Addmod_freebornScripts()
{
    new FreebornPlayer();
    new FreebornCommand();
    new FreebornWorld();
    new FreebornGlue();
    new FreebornSight();
}
