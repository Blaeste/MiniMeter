# In-game test session

This is the checklist for testing MiniMeter in the real game, on WoW Forever. Follow the steps in order, fill in the [results table](#results-to-bring-back) as you go, and bring it back for the next lesson.

The repository is at **v0.7**: the window shows the damage done in a fight, read from the game's own meter (`C_DamageMeter`). The buttons `<` and `>` of its title bar browse the past fights, and `Reset` empties the meter. The first session, with v0.5, showed that WoW Forever forbids the combat log to addons: the game blocked MiniMeter with the message "blocked from an action only available to the Blizzard UI". This session checks the new version.

## 1. Get the code

If the repository is already cloned on that machine, from the first session, update it:

```sh
git pull
```

Otherwise, clone it. The repository is private, so you need to be logged in to GitHub on that machine. With the GitHub CLI:

```sh
gh auth login
gh repo clone Blaeste/MiniMeter
```

Or with plain git, which asks for your GitHub login:

```sh
git clone https://github.com/Blaeste/MiniMeter.git
```

## 2. Install the addon

Skip this step if the link from the first session is still there.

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
   - [ ] MiniMeter is listed and enabled. If you clicked **Disable** in the blocking message of the first session, enable it again.
   - [ ] MiniMeter is not marked out of date. If it is, tick **Load out of date AddOns** for now: the interface number is wrong, step 3 fixes it.
2. Enter the world. In the chat, turn on Lua error popups (keep them on for the whole session):
   ```
   /console scriptErrors 1
   ```
   - [ ] No "blocked from an action only available to the Blizzard UI" message.
   - [ ] The message `MiniMeter loaded. Hello <your name>!` shows up, with `MiniMeter` in green.
   - [ ] No message `MiniMeter: the game's meter is unavailable: <reason>`. If it shows up, write the reason down, then see [If the game's meter is unavailable](#if-the-games-meter-is-unavailable).
   - [ ] The window shows up at the center of the screen, with the title `Current fight`, and the buttons `<`, `>` and `Reset` at the top right.
3. Get the real interface number:
   ```
   /run print((select(4, GetBuildInfo())))
   ```
   Write it in the results table. The `.toc` says `16001`, the number ForeverMeter uses. If the game gives another number, put it in `MiniMeter/MiniMeter.toc` in place of `16001`, then restart the game: the game reads the `.toc` only at startup.

When a Lua error pops up, copy its first lines exactly (file, line number, message) into the results table, or take a screenshot. An error `unknown event` on `RegisterEvent` means one of the three `DAMAGE_METER_*` event names doesn't exist on WoW Forever: note which one.

### If the game's meter is unavailable

MiniMeter reads the game's meter, so the game must allow it. Look in the game options for its damage meter and turn it on. It is probably the setting `damageMeterEnabled`, but it has not been checked whether it must be on. Then `/reload`, and write down what you changed.

## 4. Damage in combat

Find a training dummy, or easy mobs if there is no dummy.

1. Hit the target with melee attacks and spells for about 20 seconds.
   - [ ] During the fight, a bar shows `1. <your name>` on the left and `<damage> (<DPS>)` on the right, and the numbers go up.
   - [ ] The bar has the color of your class.
2. **If the window stays empty during the fight**, check what the game's meter holds. Out of combat, after the fight, paste:
   ```
   /run local s=C_DamageMeter.GetCombatSessionFromType(1,0) for i,c in ipairs(s.combatSources) do print(i,c.name,c.totalAmount,c.amountPerSecond) end
   ```
   - One line per player, with numbers: the game's meter works, and the bug is in MiniMeter. Note any error.
   - Nothing: try again with `GetCombatSessionFromType(0,0)` (everything since the last reset) instead of `(1,0)`. Write down which one gives lines.
   - An error: copy it.
3. **After the fight**, watch the window for about 30 seconds without fighting:
   - Do the numbers stay frozen?
   - Does the DPS keep going down? ForeverMeter notes that the game keeps counting the duration of the current fight after it ends.
4. Start a new fight.
   - [ ] The window starts again from zero.

## 5. Past fights and reset

1. Do 3 short fights on the dummy. Between two fights, wait until you are out of combat.
2. Click `<` once.
   - Write down the title. It should be the name of a fight and its position, like `Training Dummy (3/3)`. What is the name: the target, or something else?
   - Is it the fight you just finished? If it is exactly the same as `Current fight`, the game also lists the current fight: note it.
3. Click `<` again, until the title stops changing.
   - [ ] Each click goes to an **older** fight, down to `(1/<count>)`. If `<` goes to newer fights instead, the game lists its fights from the newest: note it, it's a one-line fix.
   - [ ] At the end, more clicks change nothing.
4. Click `>` until the title is `Current fight` again.
   - [ ] More clicks on `>` change nothing.
5. Go back to a past fight with `<`, then start a new fight.
   - [ ] The window stays on the past fight during the new one.
   - [ ] Clicking `>` up to `Current fight` shows the new fight, live.
6. Type `/reload`, then click `<`.
   - Are the past fights still there? Write it down.
7. Out of combat, click `Reset`.
   - [ ] The bars disappear, and the title is `Current fight`.
   - [ ] `<` changes nothing: there is no past fight left.
8. During a fight, click `Reset`.
   - Does it empty the window? Is there a blocking message or a Lua error? Write down what happens.

After many fights, note the count shown in the title with `<`: it is the number of fights the game keeps.

## 6. The window

- [ ] The dark background covers the title and the bars.
- [ ] The bars are stacked one under the other, inside the window.
- [ ] Names and numbers fit in their bar and don't overlap.
- [ ] A long title is cut with `...` before the `<` button, and doesn't run under the buttons.
- [ ] The text of a button turns from yellow to white when the mouse is over it.
- [ ] With several bars, the longest one is the first, and the others are shorter in proportion.
- [ ] Left-click and drag moves the window, and it stops when you release the button.
- [ ] After `/reload`, the window is back at the center, on `Current fight`. That's expected in v0.7: saving its position comes with the next lesson.

Take a screenshot of the window during a fight with several bars, if you can.

## 7. Precision: compare with the game's meter

MiniMeter shows the game's numbers, so they should be exactly the same as the game's own meter window, if the game has one (look in the options). If ForeverMeter is installed, it reads the same meter and can be compared too.

Do one fight of about 30 seconds on a single target. Then compare your total damage and your DPS: MiniMeter versus the game's meter, or ForeverMeter. Write both numbers in the results table. A gap means MiniMeter reads another fight or another kind of number than the other window: note which window shows what.

## 8. Memory

Out of combat, after a few fights, paste:

```
/run UpdateAddOnMemoryUsage() for _,a in ipairs({"MiniMeter","ForeverMeter"}) do print(a, format("%.0f KB", GetAddOnMemoryUsage(a))) end
```

Write both numbers down. Do it again after 5 more fights: MiniMeter should stay about the same. An addon that is not installed shows 0.

## 9. In a group (if you can)

- [ ] The other group members get their own bar, colored by their class.
- [ ] The bars are sorted, highest damage first, during the fight and after it. MiniMeter shows the players in the order the game gives them, so this checks that the game sorts them.
- [ ] Players outside your group don't show up. Note it if they do.
- Pets: do they show up as their own bar, with a gray bar? Note what you see.
- Die while your group keeps fighting: does the window keep counting the fight? Note what you see.

## Results to bring back

| Check | Result |
|---|---|
| Name of the Forever game folder | |
| Interface number (`GetBuildInfo`) | 16001 / other: ___ |
| MiniMeter loads without the blocking message | yes / no |
| "Game's meter is unavailable" message | no / yes, reason: ___ |
| Window shows the damage during a fight | yes / no |
| Game's meter holds data (only if the window stayed empty) | `(1,0)` / `(0,0)` / no / not needed |
| After the fight: numbers frozen, or DPS going down | |
| New fight starts from zero | yes / no |
| Bar colors match the classes | yes / no |
| Name of a past fight in the title | |
| `<` goes to | older fights / newer fights |
| First `<` shows the same fight as `Current fight` | yes / no |
| A new fight keeps the window on the past fight | yes / no |
| Number of fights the game keeps | |
| Past fights still there after `/reload` | yes / no |
| `Reset` out of combat empties the window | yes / no |
| `Reset` during a fight | works / blocked / error: ___ |
| Bars sorted, highest first | yes / no / not tested |
| Window layout correct (background, bars, texts, buttons) | yes / no: what is wrong |
| Dragging works | yes / no |
| Total damage, MiniMeter versus the game's meter or ForeverMeter | ___ / ___ |
| DPS, MiniMeter versus the game's meter or ForeverMeter | ___ / ___ |
| Memory after a few fights, MiniMeter / ForeverMeter | ___ KB / ___ KB |
| Memory after 5 more fights, MiniMeter | ___ KB |
| Group test done | yes / no, and what you saw (pets, outsiders, death) |
| Lua errors (exact text) | |

## After the session

If you changed the interface number in the `.toc`, commit it from that machine:

```sh
git add MiniMeter/MiniMeter.toc
git commit -m 'fix(toc): set the WoW Forever interface number'
git push
```

Then, back on the school machine, get it with `git pull`.
