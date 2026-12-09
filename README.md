# MiniMeter

A lightweight damage meter for World of Warcraft, in the spirit of Details! and Recount, written by hand to learn how WoW addons work. It targets **WoW Forever** (Lua 5.1).

WoW Forever runs on the same engine as Retail Midnight (12.x), where addons can no longer read the combat log. MiniMeter shows the numbers of the **game's own meter** (`C_DamageMeter`) instead: the game adds up the damage, MiniMeter displays it. The goal is a small footprint: it reads the game's meter only when it changed, at most 4 times per second.

## Status

**v0.10.** MiniMeter shows what each player did in a fight, as the game's meter counts it: the damage done by default, or the healing, absorbs, interrupts, dispels or damage taken. A movable window shows them as bars, live during the fight: rank, name, amount and amount per second, colored by class.

The buttons of the title bar browse the fights: `<` goes to the fight before, `>` to the fight after, up to the current one, then to the overall total of every fight since the last reset. The mouse wheel over the window does the same: up goes to older fights. The title shows what is counted and which fight: `Damage: Current`, `Damage: Overall`, or the name of a past fight with its position, like `Damage: Hogger (2/3)`. `Reset` empties the game's meter.

A right-click on a player's bar shows their spells, like `Tester: Current` with one bar per spell. Another right-click goes back to the players. The spells are shown out of combat: when a fight starts, the window goes back to the players.

The `/mm` command shows or hides the window and chooses what it shows (see [Commands](#commands)). These choices, and where the window was dragged, are saved between sessions.

```
Damage: Current        < > Reset
  1. Friend    1900 (190.0)
  2. Tester    1000 (100.0)
```

Versions up to v0.5 read the combat log (`COMBAT_LOG_EVENT_UNFILTERED`). On WoW Forever, registering that event is forbidden to addons: the game blocks the addon with the message "blocked from an action only available to the Blizzard UI". That code is kept under the git tag `v0.5`.

## Install

1. Find your AddOns folder: `<WoW folder>/<game version folder>/Interface/AddOns/`. Create it if it doesn't exist.
2. Download `MiniMeter-<version>.zip` from the [Releases](https://github.com/Blaeste/MiniMeter/releases) page and extract it into that folder. You get `Interface/AddOns/MiniMeter/MiniMeter.toc`. Or, from a clone of this repository, copy the `MiniMeter/` folder into it, or link it so your edits are live:

   ```sh
   ln -s "$PWD/MiniMeter" "<WoW folder>/<game version folder>/Interface/AddOns/MiniMeter"
   ```

3. Start the game. On the character screen, open **AddOns** and check that MiniMeter is enabled. If it is marked out of date, tick **Load out of date AddOns**.

Reload after editing a `.lua` file: `/reload`. Adding a file or editing the `.toc` needs a full restart of the game.

## Commands

| Command | What it does |
|---|---|
| `/mm` | Shows or hides the window |
| `/mm show`, `/mm hide` | Shows the window, hides it |
| `/mm reset` | Empties the game's meter, like the `Reset` button |
| `/mm current`, `/mm overall` | Shows the current fight, or the overall total since the last reset |
| `/mm damage`, `healing`, `absorbs`, `interrupts`, `dispels`, `taken` | Chooses what the window shows |
| `/mm help` | Lists the commands. Any unknown word does the same. |

`/minimeter` works too, in case another addon already uses `/mm`. Capitals don't matter. Interrupts and dispels are shown as a count, without the amount per second.

With the mouse:
- the left button drags the window;
- the wheel browses the fights;
- a right-click on a player's bar shows their spells, and another right-click goes back to the players.

## How it works

```mermaid
flowchart LR
    Meter["Game's meter<br/>(C_DamageMeter)"] -->|"DAMAGE_METER_* events"| Core["Core.lua<br/>MarkDirty"]
    Core --> Dirty["ns.dirty = true"]
    Ticker["C_Timer ticker<br/>every 0.25 s"] --> Refresh["UI/Window.lua<br/>Refresh"]
    Dirty -.->|"read the meter only if set<br/>and the window is shown"| Refresh
    Refresh -->|"ns.mode.type, the fight,<br/>ns.sourceGUID"| Meter
    Refresh --> Bars["title and bars: rank, player<br/>or spell, amount (per second)"]
    Right["right-click on a bar"] -->|"SetSource"| Source["ns.sourceGUID<br/>(nil = the players)"]
    Regen["PLAYER_REGEN_DISABLED,<br/>DAMAGE_METER_RESET"] -->|"SetSource(nil)"| Source
    Source --> Dirty
    Buttons["&lt; &gt; buttons,<br/>mouse wheel"] -->|"Step"| View["ns.view = sessionID<br/>(nil = current fight,<br/>ns.OVERALL = overall total)"]
    View --> Dirty
    Reset["Reset button, /mm reset"] -->|"ResetAllCombatSessions"| Meter
    Slash["Commands.lua<br/>/mm"] -->|"SetView"| View
    Slash -->|"SetMode"| Mode["ns.mode"]
    Mode --> Dirty
    Slash -->|"SetMode, SetShown"| DB["MiniMeterDB<br/>saved settings"]
    Drag["dragging the window"] -->|"position"| DB
```

| File | Role |
|---|---|
| `MiniMeter/Core.lua` | Receives game events. Holds the list of modes (`ns.MODES`): what the window can show, and the type of the game's meter for each. At login (`PLAYER_LOGIN`), fills in the missing settings of `MiniMeterDB`, restores the mode (`ns.SetMode`) and the window (`ns.RestoreWindow`), then checks that the game's meter is available (`C_DamageMeter.IsDamageMeterAvailable`) and prints the reason if it isn't. When the meter changes (`DAMAGE_METER_COMBAT_SESSION_UPDATED`, `DAMAGE_METER_CURRENT_SESSION_UPDATED`), it only sets the flag `ns.dirty`. When the meter is emptied (`DAMAGE_METER_RESET`), it also goes back to the players of the current fight. `ns.SetView` changes the fight shown (`ns.view`), and `ns.SetSource` the player whose spells are shown (`ns.sourceGUID`, `nil` for the players). Both set the flag. When a fight starts (`PLAYER_REGEN_DISABLED`), it goes back to the players. |
| `MiniMeter/UI/Window.lua` | The window. Every 0.25 s, if `ns.dirty` is set and the window is shown, finds the fight shown and writes it in the title (`FindFight`), then reads what the window shows (`ReadEntries`) for the mode shown. For the players, it reads the past fight `ns.view` with `C_DamageMeter.GetCombatSessionFromID`, or the current one or the overall total with `C_DamageMeter.GetCombatSessionFromType`. For the spells of `ns.sourceGUID`, it uses `GetCombatSessionSourceFromID` or `GetCombatSessionSourceFromType`, and names them with `C_Spell.GetSpellName`. It shows at most 8 players or spells as bars, in the order the game gives them. Bars are created once and reused, and colored by class. The `<` and `>` buttons and the mouse wheel change the fight shown (`Step`), and `Reset` calls `C_DamageMeter.ResetAllCombatSessions`. A right-click on a player's bar shows their spells, if the game doesn't hide their GUID. Dragging the window saves its position. `ns.RestoreWindow` puts it back at login, and `ns.SetShown` shows or hides it. |
| `MiniMeter/Commands.lua` | The `/mm` and `/minimeter` slash commands. The first word typed is looked up in a table of commands (`show`, `hide`, `reset`, `current`, `overall`, `help`), then in the modes (`ns.SetMode`). Any other word prints the help. |

The game's meter returns a new table at each read:

```lua
session = {
	maxAmount = 1900,		-- the highest total
	combatSources = {		-- one entry per player
		{ name = "Friend", classFilename = "WARRIOR", totalAmount = 1900, amountPerSecond = 190 },
		{ name = "Tester", classFilename = "MAGE",    totalAmount = 1000, amountPerSecond = 100 },
	},
}
```

The first argument of `GetCombatSessionFromType` chooses the fight (`1` = current or last one, `0` = everything since the last reset), the second one what is counted. Both are values of Blizzard's enums `Enum.DamageMeterSessionType` and `Enum.DamageMeterType`. The first one is stored in `ns.SESSION_CURRENT` and `ns.SESSION_OVERALL`. The second one comes from the mode shown (`ns.mode.type`):

| Mode | `Enum.DamageMeterType` | Amount per second |
|---|---|---|
| `damage` | `0` DamageDone | yes |
| `healing` | `2` HealingDone | yes |
| `absorbs` | `4` Absorbs | yes |
| `interrupts` | `5` Interrupts | no |
| `dispels` | `6` Dispels | no |
| `taken` | `7` DamageTaken | yes |

### Past fights and overall total

The game keeps the finished fights. `C_DamageMeter.GetAvailableCombatSessions()` lists them, `C_DamageMeter.GetCombatSessionFromID(sessionID, type)` reads one of them, and returns the same table as above:

```lua
list = { { sessionID = 12, name = "Hogger", durationSeconds = 10 }, ... }
```

`ns.view` holds the fight shown:
- the `sessionID` of a past fight. The ID always points to the same fight, even when the list grows. When the game no longer keeps that fight, the window goes back to the current fight;
- `nil` for the current fight, which follows the new fights;
- `ns.OVERALL` for the overall total, read with `GetCombatSessionFromType(0, type)`. It's the string `"overall"`, which can't be mistaken for a `sessionID`, a number.

The arrows and the mouse wheel walk through the positions `1` to `#list` for the past fights, then `#list + 1` for the current fight and `#list + 2` for the overall total.

### Spells of a player

Each player of `combatSources` has a `sourceGUID`, a unique ID like `Player-1234-0ABCDEF`. `C_DamageMeter.GetCombatSessionSourceFromType(sessionType, type, sourceGUID)` and `GetCombatSessionSourceFromID(sessionID, type, sourceGUID)` read the spells of that player in a fight:

```lua
source = {
	maxAmount = 500,		-- the highest spell
	combatSpells = {
		{ spellID = 133, totalAmount = 500, amountPerSecond = 50 },	-- Fireball
		{ spellID = 116, totalAmount = 300, amountPerSecond = 30 },	-- Frostbolt
	},
}
```

At each refresh, the bar of a player remembers their GUID, name and class. A right-click passes them to `ns.SetSource`. The window then shows the spells of that player, named with `C_Spell.GetSpellName(spellID)` (`?` for an unknown spell), in the player's class color. The arrows, the mouse wheel, `/mm overall` and the modes keep the same player.

In combat, the GUID can be secret, and the documentation says these functions take secrets only from Blizzard's own code. So the right-click opens the spells only when `issecretvalue` says the GUID is readable, which in practice means out of combat. When a fight starts, the window goes back to the players.

### Saved settings

The `.toc` line `## SavedVariables: MiniMeterDB` asks the game to keep the global `MiniMeterDB` between sessions. The game writes it to the disk at logout and at `/reload`, in `WTF/Account/<account>/SavedVariables/MiniMeter.lua`. At the next session, it gives it back after running the addon's files, before `PLAYER_LOGIN`: so MiniMeter reads it only at login.

```lua
MiniMeterDB = {
	mode = "healing",	-- key of the mode shown ("damage" by default)
	shown = false,		-- the window is shown (true by default)
	point = "TOPLEFT", relativePoint = "TOPLEFT", x = 100, y = -50,	-- once the window has been dragged
}
```

At login, each missing setting gets its default value from `DEFAULTS`. The test is `== nil`, so a saved `false` is kept. A saved mode that no longer exists goes back to `damage`. The fight shown is not saved: after a `/reload`, the window is back on the current fight.

### Secret values

In combat, the game hides the names and amounts behind **secret values**, and sometimes the name of a fight too. An addon can store them, pass them to a function, test them (`if x then`, `x or 0`) and give them to widgets: `FontString:SetText`, `FontString:SetFormattedText`, `StatusBar:SetMinMaxValues`, `StatusBar:SetValue`. Arithmetic, comparisons and indexing raise a Lua error at once. `issecretvalue(x)` tells whether a value is secret. `classFilename`, `specIconID`, `isLocalPlayer` and `sessionID` are never secret.

So MiniMeter computes nothing and sorts nothing: the game gives the damage per second, and the highest amount (`maxAmount`) fills a whole bar. The title goes through `SetFormattedText` too, for the name of a fight.

### Performance rules

- **Read only when it changed**: the meter events, the arrows and the modes only set a flag. The window reads the game's meter, which builds a new table each time, only when the flag is set, and at most 4 times per second. The list of past fights is read only when the window shows a past fight, or when an arrow is clicked or the mouse wheel turns.
- **Nothing while hidden**: a hidden window doesn't read the game's meter. The flag stays set, and the window redraws as soon as it is shown again.
- **Store nothing the game keeps**: the game keeps every spell of every player. MiniMeter keeps only the GUID, name and class of the player shown. In combat the spells are closed, so the window does the same work as with the players only.
- **Let the widgets format**: texts go through `SetFormattedText`, which formats inside the game and accepts secret values. No Lua string is created for them.
- **Reuse**: bars are created the first time they are needed, then reused.
- **Locals over globals**: `C_DamageMeter.GetCombatSessionFromType` and `RAID_CLASS_COLORS` are copied into locals.

## Testing without the game

`sim/sim.lua` is a fake WoW written in plain Lua 5.1. It loads the addon the way the game does: it reads the `.toc` and calls each file with `(addonName, ns)`. It provides the API the addon uses, including a fake `C_DamageMeter` that adds up the damage, healing and interrupts of scripted fights, spell by spell, and keeps the finished fights and the overall total. It sends `PLAYER_REGEN_DISABLED` when a fight starts. It clicks the window's buttons, turns the mouse wheel, right-clicks its bars, types `/mm` commands, prints what the window shows, and checks it.

- **Fake secret values**: during the scripted fight, every name and amount is a secret, a table that raises an error on arithmetic, comparison, indexing or call. Only the fake widgets reveal them. A calculation on a secret fails at the addon's line, as in game. Two differences: `type()` says `"table"`, and `string.format()` refuses a secret, where the game accepts it.
- **Strict widgets**: its fake frames remember what the addon displays (texts, bar values, shown or hidden) and ignore a list of real methods (sizes, positions, colors, fonts). Any other method name raises an error, which catches typos like `SetMinMaxValue`. A method the simulator doesn't know yet raises the same error: add it to its list. Script names are checked too: `SetScript("Onclick", ...)` raises an error, like in game. A layout mistake only shows up in game.
- **Strict meter**: like the game, the fake `C_DamageMeter` refuses an argument that is not a number, such as `nil` after a typo in a constant's name. It also refuses a secret passed to `GetCombatSessionSource*` or `C_Spell.GetSpellName`. The error starts with the addon's line, and so do the errors of `SetFormattedText`. When the call is the `return` of a function (a tail call), Lua no longer has that function in its stack, so the line is the one that called it.
- **Read count**: it counts how many times the addon reads the game's meter, to check that the window reads it only when it changed, and never while it's hidden.
- **Slash commands and `/reload`**: a command like `/mm healing` is found in the `SLASH_*` globals and sent to `SlashCmdList`, as in game. The fake `/reload` keeps only the variables listed after `## SavedVariables` in the `.toc`, and erases every other global the addon created. Then it loads the addon again and gives them back before `PLAYER_LOGIN`.
- **Checks**: the scenario plays two fights, goes back to the oldest one with `<`, comes back with `>` up to the overall total, and moves with the mouse wheel, `/mm current` and `/mm overall`. It opens Tester's spells with a right-click, and follows them through the past fights and the overall total. It switches to healing and interrupts with `/mm`. It starts a third fight while Tester's spells are shown, and checks that the window goes back to the players and that a right-click in combat does nothing. Then it checks that the overall total adds that fight live, and clicks `Reset`. Then it drags the window, hides it, and checks that everything comes back after a fake `/reload`: the window hidden, its position and the mode. After each step, it compares the title and the first bar, or the settings, with what it expects, and prints a `FAIL` line for each difference.

It needs **Lua 5.1**, the version WoW uses. Newer versions behave differently. To build it without root:

```sh
curl -LO https://www.lua.org/ftp/lua-5.1.5.tar.gz
tar xzf lua-5.1.5.tar.gz && cd lua-5.1.5 && make posix
mkdir -p ~/.local/bin && cp src/lua src/luac ~/.local/bin/
```

Then, from the repository root:

```sh
luac -p MiniMeter/*.lua MiniMeter/UI/*.lua   # syntax check only
lua sim/sim.lua                              # scenario
```

The last line must be `All checks passed`. Otherwise, it gives the number of failed checks, under their `FAIL` lines.

## Roadmap

- [x] v0.1 Addon skeleton
- [x] v0.2 Game events, combat start and end
- [x] v0.3 Combat log and dispatch table
- [x] v0.4 Whole group, combat segments and history, Damage module
- [x] v0.5 Window with bars, refreshed a few times per second
- [x] v0.6 Read the game's meter (`C_DamageMeter`) instead of the combat log, forbidden on WoW Forever
- [x] v0.7 Browse the past fights, reset button
- [x] v0.8 `/mm` slash commands, saved settings, and the choice of what the window shows (damage, healing, interrupts...)
- [x] v0.9 The overall total, mouse wheel to browse the fights
- [x] v0.10 The spells of a player, with a right-click
- [ ] Combat timer, and a live graph of your damage over time
- [ ] One curve per player on the graph
- [ ] Profiling and optimization

## Known limitations

- The fight shown is not saved: after a `/reload`, the window is back on the current fight.
- The spells of a player are shown out of combat only.
- The size of the window and the number of bars (8) are fixed.
- `Reset` and `/mm reset` empty the game's meter at once, without asking for confirmation.
- The numbers are the game's: what counts as damage, and when a fight starts and ends, is decided by the game's meter.
- Not checked in game yet, and covered by the [in-game test session](docs/in-game-test-session.md) checklist:
  - `## Interface: 16001` in the `.toc` is taken from ForeverMeter, an addon for WoW Forever.
  - The order of the bars: ForeverMeter's code says the game gives the players sorted, highest first.
  - The three `DAMAGE_METER_*` event names.
  - The direction of the arrows: `<` assumes the game lists its fights from the oldest to the newest. The order is not documented.
  - Whether the game's list also holds the current fight. If it does, the last position before the current fight shows the same fight.
  - Whether `Reset` works during a fight.
  - The modes other than damage: whether the game's meter counts healing, absorbs, interrupts, dispels and damage taken on WoW Forever. Retail's types `8` (avoidable damage taken) and `10` (damage taken by enemies) are left out, because they may not exist there.
  - Whether `/mm` is free, or already used by another addon.
  - The saved settings after a full restart of the game, and their file in `WTF/`.
  - What the overall total holds on WoW Forever: whether it still counts the fights the list no longer keeps, and whether it survives a `/reload`.
  - Whether the mouse wheel also works over the buttons.
  - The spells: whether they come sorted, whether their names show up, and what a right-click on a pet does.
  - Whether the players' GUID is secret in combat. It decides how the planned graph can follow each player.
