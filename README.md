# MiniMeter

A lightweight damage meter for World of Warcraft, in the spirit of Details! and Recount, written by hand to learn how WoW addons work. It targets **WoW Forever** (Classic client, Lua 5.1).

The goals are **exact numbers**, **zero memory allocated per combat log event**, and a small footprint: about 1 MB in a 25-player raid, where popular meters use hundreds.

## Status

**v0.5.** MiniMeter records the damage done by every member of your group (you, party, raid) and keeps the last 5 combats. A movable window shows the combat in progress, or the last one, as bars: rank, name, damage and damage per second. It refreshes 4 times per second, and only when the numbers changed.

```
MiniMeter - Combat #1 (10 s)
  1. Tester    2750 (275.0)
  2. Friend    1200 (120.0)
```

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
    CLEU["COMBAT_LOG_EVENT_UNFILTERED"] --> Dispatch["Core.lua<br/>Dispatch"]
    Dispatch -->|"no handler for this subevent"| Drop["ignored"]
    Dispatch -->|"nobody from the group involved"| Drop
    Dispatch -->|"first event of a combat"| Start["Segments.lua<br/>StartSegment"]
    Dispatch --> Handlers["module handlers<br/>(Modules/Damage.lua)"]
    Handlers --> Data["seg.damage[guid] = total"]
    Regen["PLAYER_REGEN_ENABLED"] --> End["Segments.lua<br/>EndSegment"]
    End --> History["history (last 5)"]
    Ticker["C_Timer ticker<br/>every 0.25 s"] --> Window["UI/Window.lua<br/>Refresh"]
    Data -.->|"read if changed"| Window
```

| File | Role |
|---|---|
| `MiniMeter/Core.lua` | Receives game events. Routes each combat log subevent to the module handlers through a dispatch table (`handlers[subevent]` → list of functions). Drops events where nobody from the group is involved (affiliation bits of the flags: mine, party, raid). |
| `MiniMeter/Segments.lua` | The combat in progress (`ns.current`) and the last 5 finished combats (`ns.history`, newest first). A combat starts at its first group event and ends when the player leaves combat. Its duration runs from the first to the last event, using the combat log timestamps. |
| `MiniMeter/Modules/Damage.lua` | Damage done by each group member: `SWING_DAMAGE`, `SPELL_DAMAGE`, `SPELL_PERIODIC_DAMAGE`, `RANGE_DAMAGE`. |
| `MiniMeter/UI/Window.lua` | The window. Shows the module's data as bars, sorted by value, at most 8. Redraws only when the combat's last event changed. Bars are created once and reused. |

### Writing a module

```lua
local _, ns = ...
local MyModule = ns.NewModule("mymodule")   -- its data lives in seg.mymodule

-- Called for every SPELL_HEAL that involves the group
MyModule.handlers.SPELL_HEAL = function(seg, timestamp, subevent, hideCaster,
        srcGUID, srcName, srcFlags, srcRaidFlags,
        dstGUID, dstName, dstFlags, dstRaidFlags, ...)
    -- update seg.mymodule here
end

MyModule.perSecond = true   -- optional: the window also shows the value per second

-- Optional: called when a combat ends
function MyModule.Report(seg) end
```

To be shown by the window, a module stores **one number per actor**: `seg.mymodule[guid] = value`. Add the file to `MiniMeter.toc`, after `Segments.lua` and before `UI\Window.lua`. The core and the other modules stay untouched.

### Performance rules

- **No allocation in the combat log path**: no table, string or closure created per event.
- **Filter early**: one table lookup drops the subevents no module listens to.
- **Lean data**: one number per actor per combat (`seg.damage[guid] = total`). Names are stored once, in `ns.names`, shared by all combats and modules.
- **Locals over globals**: the API functions used in the hot path are copied into locals.
- **Cheap display**: the window refreshes at most 4 times per second, skips the refresh when nothing changed, and reuses its sort table and its bars. It allocates nothing when idle, and only the texts that change in combat.

## Testing without the game

`sim/sim.lua` is a fake WoW written in plain Lua 5.1. It loads the addon the way the game does: it reads the `.toc` and calls each file with `(addonName, ns)`. It provides the API the addon uses, fires a scripted combat, prints what the window shows, then measures the cost of one combat log event.

Its fake frames remember what the addon displays (texts, bar values, shown or hidden) and ignore sizes, positions and fonts. A layout mistake only shows up in game.

It needs **Lua 5.1**, the version WoW uses. Newer versions behave differently. To build it without root:

```sh
curl -LO https://www.lua.org/ftp/lua-5.1.5.tar.gz
tar xzf lua-5.1.5.tar.gz && cd lua-5.1.5 && make posix
mkdir -p ~/.local/bin && cp src/lua src/luac ~/.local/bin/
```

Then, from the repository root:

```sh
luac -p MiniMeter/*.lua MiniMeter/Modules/*.lua   # syntax check only
lua sim/sim.lua                                   # scenario + benchmark
```

The last line is the benchmark: time per event and memory allocated over 1,000,000 events. Expect about 0.6 to 1 µs per event, depending on the machine, and **0 KB allocated**.

## Roadmap

- [x] v0.1 Addon skeleton
- [x] v0.2 Game events, combat start and end
- [x] v0.3 Combat log and dispatch table
- [x] v0.4 Whole group, combat segments and history, Damage module
- [x] v0.5 Window with bars, refreshed a few times per second
- [ ] Combat end based on the whole group, not only the player
- [ ] Saved settings and `/mm` slash commands
- [ ] Healing module (with overhealing)
- [ ] Dispels, interrupts and deaths modules
- [ ] Profiling and optimization

## Known limitations

- A combat ends only when **you** leave combat. If you die while the group keeps fighting, or the group fights without you, the combat runs into the next one.
- Pets are counted as separate actors, not merged with their owner.
- The window always shows the Damage module, and its position is not saved between sessions yet.
- `## Interface: 11507` in the `.toc` is a placeholder. The real interface number of WoW Forever, and whether its combat log is open to addons, have not been checked in game yet. The [in-game test session](docs/in-game-test-session.md) checklist covers them.
