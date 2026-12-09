# MiniMeter

A lightweight damage meter for World of Warcraft, in the spirit of Details! and Recount, written by hand to learn how WoW addons work. It targets **WoW Forever** (Lua 5.1).

WoW Forever runs on the same engine as Retail Midnight (12.x), where addons can no longer read the combat log. MiniMeter shows the numbers of the **game's own meter** (`C_DamageMeter`) instead: the game adds up the damage, MiniMeter displays it. The goal is a small footprint: it reads the game's meter only when it changed, at most 4 times per second.

## Status

**v0.6.** MiniMeter shows the damage done by each player in the current fight, or the last one, as the game's meter counts it. A movable window shows them as bars, live during the fight: rank, name, damage and damage per second, colored by class.

```
MiniMeter - Damage
  1. Friend    1900 (190.0)
  2. Tester    1000 (100.0)
```

Versions up to v0.5 read the combat log (`COMBAT_LOG_EVENT_UNFILTERED`). On WoW Forever, registering that event is forbidden to addons: the game blocks the addon with the message "blocked from an action only available to the Blizzard UI". That code is kept under the git tag `v0.5`.

## Install

1. Find your AddOns folder: `<WoW folder>/<game version folder>/Interface/AddOns/`. Create it if it doesn't exist.
2. Copy the `MiniMeter/` folder into it, or link it so your edits are live:

   ```sh
   ln -s "$PWD/MiniMeter" "<WoW folder>/<game version folder>/Interface/AddOns/MiniMeter"
   ```

3. Start the game. On the character screen, open **AddOns** and check that MiniMeter is enabled. If it is marked out of date, tick **Load out of date AddOns**.

Reload after editing a `.lua` file: `/reload`. Adding a file or editing the `.toc` needs a full restart of the game.

## How it works

```mermaid
flowchart LR
    Meter["Game's meter<br/>(C_DamageMeter)"] -->|"DAMAGE_METER_* events"| Core["Core.lua<br/>MarkDirty"]
    Core --> Dirty["ns.dirty = true"]
    Ticker["C_Timer ticker<br/>every 0.25 s"] --> Refresh["UI/Window.lua<br/>Refresh"]
    Dirty -.->|"read the meter only if set"| Refresh
    Refresh -->|"GetCombatSessionFromType<br/>(Current, DamageDone)"| Meter
    Refresh --> Bars["bars: rank, name,<br/>damage (per second)"]
```

| File | Role |
|---|---|
| `MiniMeter/Core.lua` | Receives game events. At login, checks that the game's meter is available (`C_DamageMeter.IsDamageMeterAvailable`) and prints the reason if it isn't. When the meter changes (`DAMAGE_METER_COMBAT_SESSION_UPDATED`, `DAMAGE_METER_CURRENT_SESSION_UPDATED`, `DAMAGE_METER_RESET`), it only sets the flag `ns.dirty`. |
| `MiniMeter/UI/Window.lua` | The window. Every 0.25 s, if `ns.dirty` is set, reads the current fight from the game (`C_DamageMeter.GetCombatSessionFromType`) and shows at most 8 players as bars, in the order the game gives them. Bars are created once and reused, and colored by class. |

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

The first argument of `GetCombatSessionFromType` chooses the fight (`1` = current or last one, `0` = everything since the last reset), the second one what is counted (`0` = damage done). Both are values of Blizzard's enums `Enum.DamageMeterSessionType` and `Enum.DamageMeterType`, stored in `ns.SESSION_CURRENT` and `ns.meterType`.

### Secret values

In combat, the game hides the names and amounts behind **secret values**. An addon can store them, pass them to a function, test them (`if x then`, `x or 0`) and give them to widgets: `FontString:SetText`, `FontString:SetFormattedText`, `StatusBar:SetMinMaxValues`, `StatusBar:SetValue`. Arithmetic, comparisons and indexing raise a Lua error at once. `classFilename` is never secret.

So MiniMeter computes nothing and sorts nothing: the game gives the damage per second, and the highest amount (`maxAmount`) fills a whole bar.

### Performance rules

- **Read only when it changed**: the meter events only set a flag. The window reads the game's meter, which builds a new table each time, only when the flag is set, and at most 4 times per second.
- **Let the widgets format**: texts go through `SetFormattedText`, which formats inside the game and accepts secret values. No Lua string is created for them.
- **Reuse**: bars are created the first time they are needed, then reused.
- **Locals over globals**: `C_DamageMeter.GetCombatSessionFromType` and `RAID_CLASS_COLORS` are copied into locals.

## Testing without the game

`sim/sim.lua` is a fake WoW written in plain Lua 5.1. It loads the addon the way the game does: it reads the `.toc` and calls each file with `(addonName, ns)`. It provides the API the addon uses, including a fake `C_DamageMeter` that adds up the damage of a scripted fight, then prints what the window shows.

- **Fake secret values**: during the scripted fight, every name and amount is a secret, a table that raises an error on arithmetic, comparison, indexing or call. Only the fake widgets reveal them. A calculation on a secret fails at the addon's line, as in game. Two differences: `type()` says `"table"`, and `string.format()` refuses a secret, where the game accepts it.
- **Strict widgets**: its fake frames remember what the addon displays (texts, bar values, shown or hidden) and ignore a list of real methods (sizes, positions, colors). Any other method name raises an error, which catches typos like `SetMinMaxValue`. A method the simulator doesn't know yet raises the same error: add it to its list. A layout mistake only shows up in game.
- **Read count**: it counts how many times the addon reads the game's meter, to check that the window reads it only when it changed.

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

Expected output: the window during the fight, then `2 reads of the game's meter (expected: 2)`, then an empty window after the meter is reset.

## Roadmap

- [x] v0.1 Addon skeleton
- [x] v0.2 Game events, combat start and end
- [x] v0.3 Combat log and dispatch table
- [x] v0.4 Whole group, combat segments and history, Damage module
- [x] v0.5 Window with bars, refreshed a few times per second
- [x] v0.6 Read the game's meter (`C_DamageMeter`) instead of the combat log, forbidden on WoW Forever
- [ ] `/mm` slash commands, saved settings, and the choice of what the window shows (damage, healing, interrupts...)
- [ ] Past fights and the overall total
- [ ] Damage per spell
- [ ] Profiling and optimization

## Known limitations

- The window always shows the damage done in the current or last fight. Its position is not saved between sessions yet.
- The numbers are the game's: what counts as damage, and when a fight starts and ends, is decided by the game's meter.
- Not checked in game yet, and covered by the [in-game test session](docs/in-game-test-session.md) checklist:
  - `## Interface: 16001` in the `.toc` is taken from ForeverMeter, an addon for WoW Forever.
  - The order of the bars: ForeverMeter's code says the game gives the players sorted, highest first.
  - The three `DAMAGE_METER_*` event names.
