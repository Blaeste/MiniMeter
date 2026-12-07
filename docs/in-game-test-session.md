# In-game test session

This is the checklist for the first test of MiniMeter in the real game, on WoW Forever. Until now it has only run in the simulator. Follow the steps in order, fill in the [results table](#results-to-bring-back) as you go, and bring it back for the next lesson.

The repository is at **v0.5**: damage of the whole group, a bar window, and the last 5 combats. The [last section](#if-v06-is-done) covers v0.6, if lesson 6 is typed by then.

## 1. Get the code

The repository is private, so you need to be logged in to GitHub on that machine. With the GitHub CLI:

```sh
gh auth login
gh repo clone Blaeste/MiniMeter
```

Or with plain git, which asks for your GitHub login:

```sh
git clone https://github.com/Blaeste/MiniMeter.git
```

## 2. Install the addon

1. Find the game folder of WoW Forever. In the World of Warcraft folder, it sits next to `_retail_` and `_classic_era_`. Write its name in the results table.
2. Inside it, open `Interface/AddOns/`, and create it if it doesn't exist.
3. Link the `MiniMeter` folder of the repository into it. Your edits are then live in the game, and `git pull` updates the addon.
   - **Windows**, in `cmd` (a junction needs no admin rights):
     ```bat
     mklink /J "<WoW folder>\<Forever folder>\Interface\AddOns\MiniMeter" "<clone folder>\MiniMeter\MiniMeter"
     ```
   - **macOS or Linux**:
     ```sh
     ln -s "<clone folder>/MiniMeter/MiniMeter" "<WoW folder>/<Forever folder>/Interface/AddOns/MiniMeter"
     ```

   The repository folder holds `README.md`, `sim/` and the addon folder `MiniMeter/`. Link the addon folder `MiniMeter/MiniMeter`, not the repository itself: WoW only loads a folder that contains `MiniMeter.toc` directly.

## 3. First launch

1. Start the game. On the character screen, click **AddOns** (bottom left).
   - [ ] MiniMeter is listed.
   - If it is marked out of date, tick **Load out of date AddOns**. That's expected: the interface number is a placeholder.
2. Enter the world. In the chat, turn on Lua error popups (keep them on for the whole session):
   ```
   /console scriptErrors 1
   ```
   - [ ] The message `MiniMeter loaded. Hello <your name>!` shows up, with `MiniMeter` in green.
   - [ ] The window shows up at the center of the screen, with the title `MiniMeter`.
3. Get the real interface number:
   ```
   /run print((select(4, GetBuildInfo())))
   ```
   Write it in the results table. Put it in `MiniMeter/MiniMeter.toc`, in place of `11507`, then restart the game: the game reads the `.toc` only at startup. The addon must no longer be marked out of date.

When a Lua error pops up, copy its first lines exactly (file, line number, message) into the results table, or take a screenshot.

## 4. Combat log and damage

Find a training dummy, or easy mobs if there is no dummy.

1. Hit the target with melee attacks and spells for about 20 seconds.
   - [ ] During the fight, the title becomes `MiniMeter - Combat #1 (<seconds> s)` and goes up.
   - [ ] A bar shows `1. <your name>` on the left and `<damage> (<DPS>)` on the right.
   - [ ] When you leave combat, the chat shows `Combat #1 ended: <seconds> s`.
2. **If the window stays empty during the fight**, check that addons can read the combat log on Forever. Paste this line, hit the target, and type `/reload` to stop it:
   ```
   /run local f=CreateFrame("Frame") f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") f:SetScript("OnEvent",function() print(CombatLogGetCurrentEventInfo()) end)
   ```
   - Lines with `SWING_DAMAGE`, `SPELL_DAMAGE`… scroll in the chat: the combat log works, and the bug is in MiniMeter. Note any error.
   - Nothing, or an error: the combat log is closed to addons on Forever. Copy the error: it changes the whole plan.
3. **Does the combat log give spell IDs?** On some Classic versions, `spellId` is always `0`. The answer decides how the per-spell breakdown will store spells, by ID or by name. Paste this line, cast 2 or 3 different spells on the target, then `/reload`:
   ```
   /run local f=CreateFrame("Frame") f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") f:SetScript("OnEvent",function() local _,e,_,s,_,_,_,_,_,_,_,id,n=CombatLogGetCurrentEventInfo() if e=="SPELL_DAMAGE" and s==UnitGUID("player") then print(e,id,n) end end)
   ```
   Each line reads `SPELL_DAMAGE <spellId> <spell name>`. Write down whether the IDs are real numbers or `0`.

## 5. The window

- [ ] The dark background covers the title and the bars.
- [ ] The bars are stacked one under the other, inside the window.
- [ ] Names and numbers fit in their bar and don't overlap.
- [ ] Left-click and drag moves the window, and it stops when you release the button.
- [ ] After the fight, the window still shows the last combat.
- [ ] After `/reload`, the window is back at the center. That's expected in v0.5: saving its position is lesson 7.

Take a screenshot of the window during a fight with several bars, if you can.

## 6. Precision: compare with Details!

If Details! is installed, keep both addons on, and do one fight of about 30 seconds on a single target. Then compare:

- your total damage: MiniMeter versus Details!;
- your DPS, and the duration of the fight.

Write both numbers in the results table. A gap can come from what each meter counts: overkill, damage absorbed by shields, pets, or how the fight duration is defined. MiniMeter counts the time from the first hit to the last one. Note the size of the gap: it tells where to look.

## 7. Memory

Out of combat, after a few fights, paste:

```
/run UpdateAddOnMemoryUsage() for _,a in ipairs({"MiniMeter","Details"}) do print(a, format("%.0f KB", GetAddOnMemoryUsage(a))) end
```

Write both numbers down. Do it again after 5 more fights: MiniMeter should stay about the same. An addon that is not installed shows 0.

## 8. In a group (if you can)

- [ ] The other group members get their own bar.
- [ ] Players outside your group don't show up.
- [ ] Pets show up as their own bar (for example "Wolf"). That's a known limitation: merging pets with their owner comes later.
- [ ] Die while your group keeps fighting. In v0.5, the combat ends when **you** leave combat, and the rest of the fight starts a new combat. That's the bug lesson 6 fixes: note what you see.

## If v0.6 is done

Only if lesson 6 is typed and works in the simulator.

- [ ] `/mm` hides the window, and `/mm` again shows it.
- [ ] `/mm hide`, `/mm show`, and `/mm help` work. An unknown word, such as `/mm what`, prints the help.
- [ ] `/mm reset` clears the window, back to the title `MiniMeter`.
- [ ] In a group: die while the group keeps fighting. The combat must go on until nobody in the group is in combat anymore, then end within 1 or 2 seconds.

## Results to bring back

| Check | Result |
|---|---|
| Name of the Forever game folder | |
| Interface number (`GetBuildInfo`) | |
| MiniMeter loads without error | yes / no |
| Window shows the damage during a fight | yes / no |
| Combat log open to addons (only if the window stayed empty) | yes / no / not needed |
| Spell IDs in the combat log | real numbers / always `0` |
| Window layout correct (background, bars, texts) | yes / no: what is wrong |
| Dragging works | yes / no |
| Total damage, MiniMeter versus Details! | ___ / ___ |
| DPS, MiniMeter versus Details! | ___ / ___ |
| Fight duration, MiniMeter versus Details! | ___ s / ___ s |
| Memory after a few fights, MiniMeter / Details! | ___ KB / ___ KB |
| Memory after 5 more fights, MiniMeter | ___ KB |
| Group test done | yes / no, and what you saw |
| Lua errors (exact text) | |

## After the session

Commit the interface number fix in the `.toc` from that machine:

```sh
git add MiniMeter/MiniMeter.toc
git commit -m "fix(toc): set the WoW Forever interface number"
git push
```

Then, back on the school machine, get it with `git pull`.
