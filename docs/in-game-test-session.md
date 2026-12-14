# In-game test session

This is the checklist for testing MiniMeter in the real game, on WoW Forever. Follow the steps in order, fill in the [results table](#results-to-bring-back) as you go, and bring it back for the next lesson.

The repository is at **v0.21.1**. The window shows what each player did in a fight, read from the game's own meter (`C_DamageMeter`): the damage done by default, or the healing, absorbs, interrupts, dispels or damage taken, chosen with `/mm`. The buttons `<` and `>` of its title bar, or the mouse wheel, browse the past fights, the current fight and the overall total since the last reset. `Reset` empties the meter. Out of combat, a right-click on a player's bar shows their spells. Since v0.11 the window is flat: each bar starts with the icon of the player's spec or class, and out of combat ends with its share of the total, in %. Since v0.12, entering a new instance shows a popup that offers to reset the meter. v0.12.1 fixes the bars of v0.12, which stayed white in combat, with no readable number: the game hides the spec and the class of the players too, and the window compared them. Since then came a minimap button, a `Mode` button, thousands separators, an adjustable text glow and window size, and a new logo (see [8b](#8b-logo-and-minimap-button-v013-v021) and [8c](#8c-mode-button-separators-glow-and-size-v016-to-v0211)). The window remembers what it shows, whether it is hidden, where it was dragged, its size and its glow. The first session, with v0.5, showed that WoW Forever forbids the combat log to addons: the game blocked MiniMeter with the message "blocked from an action only available to the Blizzard UI". This session checks the new version.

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

If the game is running while you update, quit it completely and start it again. Since v0.8, the addon has one more file (`Commands.lua`) and a changed `.toc`, which the game reads only at startup: a `/reload` is not enough.

## 2. Install the addon

Skip this step if the link to `MiniMeterForever` is already there. The addon's folder changed its name in v0.15: if `Interface/AddOns/` still has a `MiniMeter` link or folder, remove it first.

1. Find the game folder of WoW Forever. In the World of Warcraft folder, it sits next to `_retail_` and `_classic_era_`. Write its name in the results table.
2. Inside it, open `Interface/AddOns/`, and create it if it doesn't exist.
3. Link the `MiniMeterForever` folder of the repository into it. Your edits are then live in the game, and `git pull` updates the addon.
   - **Windows**, in `cmd` (a junction needs no admin rights):
     ```bat
     mklink /J "<WoW folder>\<Forever folder>\Interface\AddOns\MiniMeterForever" "<clone folder>\MiniMeter\MiniMeterForever"
     ```
   - **macOS or Linux**:
     ```sh
     ln -s "<clone folder>/MiniMeter/MiniMeterForever" "<WoW folder>/<Forever folder>/Interface/AddOns/MiniMeterForever"
     ```

   The repository folder holds `README.md`, `sim/` and the addon folder `MiniMeterForever/`. Link the addon folder `MiniMeter/MiniMeterForever`, not the repository itself: WoW only loads a folder that contains `MiniMeterForever.toc` directly.

## 3. First launch

1. Start the game. On the character screen, click **AddOns** (bottom left).
   - [ ] MiniMeter is listed and enabled. If you clicked **Disable** in the blocking message of the first session, enable it again.
   - [ ] MiniMeter is not marked out of date. If it is, tick **Load out of date AddOns** for now: the interface number is wrong, step 3 fixes it.
2. Enter the world. In the chat, turn on Lua error popups (keep them on for the whole session):
   ```
   /console scriptErrors 1
   ```
   - [ ] No "blocked from an action only available to the Blizzard UI" message.
   - [ ] The message `MiniMeterForever loaded. Hello <your name>!` shows up, with `MiniMeterForever` in green.
   - [ ] No message `MiniMeterForever: the game's meter is unavailable: <reason>`. If it shows up, write the reason down, then see [If the game's meter is unavailable](#if-the-games-meter-is-unavailable).
   - [ ] The window shows up at the center of the screen, with the title `Damage: Current` on a dark title bar, and the buttons `Mode`, `<`, `>` and `Reset` at the top right.
3. Get the real interface number:
   ```
   /run print((select(4, GetBuildInfo())))
   ```
   Write it in the results table. The `.toc` says `16001`, the number ForeverMeter uses. If the game gives another number, put it in `MiniMeterForever/MiniMeterForever.toc` in place of `16001`, then restart the game: the game reads the `.toc` only at startup.

The game also writes every Lua error, with its stack, to `_forever_\Logs\General.log` (lines with `[E][Lua] Lua Error:`), even when `scriptErrors` is off: that is how the v0.12 bug was found. When a Lua error pops up, copy its first lines exactly (file, line number, message) into the results table, or take a screenshot. An error `unknown event` on `RegisterEvent` means one of the three `DAMAGE_METER_*` event names doesn't exist on WoW Forever: note which one.

### If the game's meter is unavailable

MiniMeter reads the game's meter, so the game must allow it. Look in the game options for its damage meter and turn it on. It is probably the setting `damageMeterEnabled`, but it has not been checked whether it must be on. Then `/reload`, and write down what you changed.

## 4. Damage in combat

Find a training dummy, or easy mobs if there is no dummy.

1. Hit the target with melee attacks and spells for about 20 seconds.
   - [ ] During the fight, a bar shows `1. <your name>` on the left and `<damage> (<DPS>)` on the right, and the numbers go up.
   - [ ] The bar has the color of your class, without a gradient.
   - [ ] No Lua error `attempt to compare local 'specIconID' (a secret number value)` in `General.log`: v0.12.1 fixed it. If it comes back, copy it.
   - [ ] An icon sits at the left of the bar, as high as the bar. Write down what it shows: the icon of your spec, the icon of your class, a grey square, or nothing.
   - [ ] During the fight, there is no % on the right of the bar.
2. **If the window stays empty during the fight**, check what the game's meter holds. Out of combat, after the fight, paste:
   ```
   /run local s=C_DamageMeter.GetCombatSessionFromType(1,0) for i,c in ipairs(s.combatSources) do print(i,c.name,c.totalAmount,c.amountPerSecond) end
   ```
   - One line per player, with numbers: the game's meter works, and the bug is in MiniMeter. Note any error.
   - Nothing: try again with `GetCombatSessionFromType(0,0)` (everything since the last reset) instead of `(1,0)`. Write down which one gives lines.
   - An error: copy it.
3. **After the fight**, watch the window for about 30 seconds without fighting:
   - [ ] A % shows up on the right of the bar, and the numbers move left to make room for it, within a second of the end of the fight. Write down how long it takes. If it shows up only after you click `<` and `>`, note it: the amounts were still secret when the fight ended.
   - Do the numbers stay frozen?
   - Does the DPS keep going down? ForeverMeter notes that the game keeps counting the duration of the current fight after it ends.
4. Start a new fight.
   - [ ] The window starts again from zero.

## 5. Past fights, overall total and reset

1. Do 3 short fights on the dummy. Between two fights, wait until you are out of combat.
2. Click `<` once.
   - Write down the title. It should be the name of a fight and its position, like `Damage: Training Dummy (3/3)`. What is the name: the target, or something else?
   - Is it the fight you just finished? If it is exactly the same as `Damage: Current`, the game also lists the current fight: note it.
3. Click `<` again, until the title stops changing.
   - [ ] Each click goes to an **older** fight, down to `(1/<count>)`. If `<` goes to newer fights instead, the game lists its fights from the newest: note it, it's a one-line fix.
   - [ ] At the end, more clicks change nothing.
4. Click `>` until the title is `Damage: Current` again.
5. Click `>` once more.
   - [ ] The title is `Damage: Overall`, and your bar adds up all your fights since the last reset.
   - [ ] More clicks on `>` change nothing.
6. With the mouse over the window, turn the mouse wheel.
   - [ ] Up goes to older fights, like `<`. Down goes to newer ones, like `>`, up to `Damage: Overall`.
   - [ ] It works over the title, the bars and the buttons. Note where it doesn't.
   - [ ] The camera doesn't zoom while the mouse is over the window.
7. Go back to a past fight with `<`, then start a new fight.
   - [ ] The window stays on the past fight during the new one.
   - [ ] Clicking `>` up to `Damage: Current` shows the new fight, live.
   - [ ] One more `>`: `Damage: Overall` adds the new fight, live.
8. Type `/reload`, then click `<`.
   - Are the past fights still there? Write it down.
   - Type `/mm overall`: is the overall total still there? Write it down, then type `/mm current`.
9. Out of combat, click `Reset`.
   - [ ] The bars disappear, and the title is `Damage: Current`.
   - [ ] `<` changes nothing: there is no past fight left.
   - [ ] `/mm overall` shows an empty window too. Type `/mm current` to go back.
10. During a fight, click `Reset`.
    - Does it empty the window? Is there a blocking message or a Lua error? Write down what happens.

After many fights, note the count shown in the title with `<`: it is the number of fights the game keeps. Once that count stops growing, the game drops its oldest fight at each new one. Does the overall total still count the dropped fights? To find out:
1. Write down your damage in `Damage: Overall`.
2. Do one more fight, and write down your damage in `Damage: Current`.
3. Look at `Damage: Overall` again.

If it went up by exactly the damage of that fight, the overall total keeps every fight since the last reset.

## 6. Commands and saved settings

1. Type `/mm help`.
   - [ ] The list of commands shows up, with `MiniMeterForever` in green.
   - If another addon answers instead, `/mm` is already taken: note it, and type `/minimeter` instead of `/mm` for the rest of the session.
2. Type `/mm` twice.
   - [ ] The first one hides the window, the second one shows it again.
3. Type `/mm overall`, then `/mm current`.
   - [ ] The title becomes `Damage: Overall`, then `Damage: Current`.
4. Try each mode during a fight: type the command, then do what it counts.

   | Command | Title | What to do |
   |---|---|---|
   | `/mm healing` | `Healing: Current` | heal yourself or someone else |
   | `/mm absorbs` | `Absorbs: Current` | put a shield on yourself, if your class has one |
   | `/mm interrupts` | `Interrupts: Current` | interrupt a mob that casts a spell |
   | `/mm dispels` | `Dispels: Current` | dispel a buff or a debuff |
   | `/mm taken` | `Taken: Current` | let a mob hit you |
   | `/mm damage` | `Damage: Current` | back to damage |

   - [ ] The title changes at once, even during a fight.
   - [ ] For interrupts and dispels, the right of the bar shows a count, without a number in parentheses.
   - Write down which modes show bars. For a mode that stays empty, or gives a Lua error, note which one: the game may not count it on WoW Forever.
5. Type `/mm what`.
   - [ ] The list of commands shows up, and the title doesn't change.
6. Type `/mm healing`, drag the window to another place, then type `/mm hide` and `/reload`.
   - [ ] After the reload, the window stays hidden.
   - [ ] `/mm show` shows it where you left it, with the title `Healing: Current`.
7. Quit the game completely, start it again, and enter the world.
   - [ ] The window is still where you left it, with the title `Healing: Current`.
   - [ ] In the Forever game folder, the file `WTF/Account/<your account>/SavedVariables/MiniMeterForever.lua` exists and holds `MiniMeterDB`, with `mode = "healing"`.
   - Type `/mm damage` to go back to damage for the rest of the session.

## 7. Spells of a player

1. Out of combat, after a fight on the dummy, right-click your bar.
   - [ ] The title becomes `<your name>: Current`, with one bar per spell in your class color: the spell's icon, its name on the left, its damage and its % on the right.
   - [ ] The % of your spells add up to about 100%.
   - [ ] The spells are sorted, highest first. Note it if they are not.
   - [ ] Every spell has its name. Note the spells shown as `?`.
2. Click `<`, then `>`, then type `/mm overall`.
   - [ ] The window stays on your spells, in the fight chosen: `<your name>: Training Dummy (2/3)`, then `<your name>: Overall`.
   - Type `/mm current`.
3. If you healed yourself, type `/mm healing`, then `/mm damage`.
   - [ ] The spells follow the mode: your healing spells, then your damage spells.
4. Right-click anywhere in the window.
   - [ ] The window goes back to the players, with the title `Damage: Current`.
5. Right-click your bar again, then start a fight.
   - [ ] When the fight starts, the window goes back to the players by itself.
6. During the fight, right-click your bar.
   - [ ] Nothing happens, and there is no Lua error. If your spells open, note it: the game doesn't hide the GUID in combat.
7. Still during the fight, paste this line in the chat:
   ```
   /run for i,c in ipairs(C_DamageMeter.GetCombatSessionFromType(1,0).combatSources) do print(i, issecretvalue(c.sourceGUID), issecretvalue(c.classFilename), issecretvalue(c.specIconID), issecretvalue(c.isLocalPlayer)) end
   ```
   It prints one line per player: the position, then four `true` or `false`, for the GUID, the class, the spec icon and `isLocalPlayer`: `true` if the game hides it, `false` if it is readable. Write them down. The GUID decides how the planned graph can follow each player. In v0.12 the game logged a secret `specIconID`. Your own bar keeps your class color in combat only if `isLocalPlayer` is readable (`false`). An error is worth writing down too.
8. In a group, if you can, out of combat: right-click another player's bar, then a pet's bar if there is one.
   - [ ] The other player's spells show up, in their class color.
   - Pet: write down what happens.

## 8. The window

Compare the window with the drawing of the simulator: run `lua sim/sim.lua` on the school machine, and open `sim/window.html`.

- [ ] The dark background covers the title and the bars, and the title bar is darker.
- [ ] The bars are flat, in the class color, and let a bit of the background through.
- [ ] The bars are stacked one under the other, with a 1-pixel gap, inside the window. Each icon is a square just left of its bar, and doesn't stick out of the window.
- [ ] The texts are white, in a narrow font, with a dark glow. If they don't show up at all, the font file `Fonts\ARIALN.TTF` is missing: note it.
- [ ] Names and numbers fit in their bar and don't overlap. A long name, like a player from another realm, is cut with `...` before the numbers.
- [ ] Out of combat, the % of the bars are aligned on the right, and the numbers are aligned just left of them.
- [ ] A long title, like `Interrupts: <a past fight> (1/3)`, is cut with `...` before the `Mode` button, and doesn't run under the buttons.
- [ ] The buttons are dark squares, and turn lighter while the mouse is over them.
- [ ] With several bars, the longest one is the first, and the others are shorter in proportion.
- [ ] Left-click and drag moves the window, and it stops when you release the button. It works from a bar too.
- [ ] A right-click doesn't move the window.

Take a screenshot of the window during a fight with several bars, if you can.

## 8b. Logo and minimap button (v0.13, v0.21)

- [ ] On the character screen, the AddOns list shows MiniMeter's logo (a grumpy training dummy with a sword in its head) next to its name.
- [ ] A round button with the logo sits on the edge of the minimap. Its tooltip shows `Showing: Damage` and the clicks.
- [ ] Left-click on it hides the window, a second one shows it again.
- [ ] Right-click on it goes to Healing, then Absorbs... and back to Damage after Taken. The title of the window follows.
- [ ] Dragging it moves it around the minimap, and it stays there after `/reload`.
- [ ] `/mm minimap` hides it, a second time shows it again, and that is kept after `/reload`.
- [ ] The addon compartment under the minimap lists MiniMeter, and a click shows or hides the window.

## 8c. Mode button, separators, glow and size (v0.16 to v0.21.1)

- [ ] `Mode` goes to Healing, then Absorbs... and back to Damage after Taken. Its tooltip names the mode shown and the next one, and follows each click.
- [ ] The totals have thousands separators, during a fight too. Plain digits in combat mean the game refuses secret values in `BreakUpLargeNumbers`: note it.
- [ ] `/mm glow 0` to `/mm glow 4` change the edge around the letters. The text of each button stays on one line.
- [ ] `Ctrl` + mouse wheel over the window changes its size, and doesn't change the fight shown. The window stays in place.
- [ ] (v0.21.1) The texts don't disappear while the size changes.
- [ ] `/mm scale 130` sets the size, `/mm scale` alone prints it.
- [ ] The size and the glow are kept after `/reload`.
- [ ] (v0.21.1) The title of a past fight like `Damage: Training Dummy (1/3)` shows its position. Only a longer name is cut.

## 9. Precision: compare with the game's meter

MiniMeter shows the game's numbers, so they should be exactly the same as the game's own meter window, if the game has one (look in the options). If ForeverMeter is installed, it reads the same meter and can be compared too.

Do one fight of about 30 seconds on a single target. Then compare your total damage and your DPS: MiniMeter versus the game's meter, or ForeverMeter. Write both numbers in the results table. A gap means MiniMeter reads another fight or another kind of number than the other window: note which window shows what.

## 10. Memory

Out of combat, after a few fights, paste:

```
/run UpdateAddOnMemoryUsage() for _,a in ipairs({"MiniMeterForever","ForeverMeter"}) do print(a, format("%.0f KB", GetAddOnMemoryUsage(a))) end
```

Write both numbers down. Do it again after 5 more fights: MiniMeter should stay about the same. An addon that is not installed shows 0.

## 11. In a group (if you can)

- [ ] The other group members get their own bar, colored by their class. In combat their bars can be grey with a grey icon, when the game hides their class: note whether they get their color back after the fight.
- [ ] The bars are sorted, highest damage first, during the fight and after it. MiniMeter shows the players in the order the game gives them, so this checks that the game sorts them.
- [ ] Players outside your group don't show up. Note it if they do.
- [ ] The other players have the icon of their spec, or of their class.
- Pets: do they show up as their own bar, with a gray bar and a grey square for the icon? Note what you see.
- Die while your group keeps fighting: does the window keep counting the fight? Note what you see.

## 12. A new instance (in a dungeon)

Do it on your next dungeon run, or with any instance you can enter.

1. Before you enter, make sure the game's meter holds at least one fight: fight a mob outside, then check that `<` shows a past fight.
2. Enter the dungeon.
   - [ ] After the loading screen, a popup asks `MiniMeter: you entered <dungeon name>.` then `Reset the meter?`. Write down the name it shows.
   - [ ] Its buttons are in the language of the game: `Yes` and `No`, or `Oui` and `Non` on a French client.
3. Click `No`.
   - [ ] The window keeps its fights: `<` still shows the past fights.
4. Type `/reload`.
   - [ ] No popup after the reload.
5. Leave the dungeon, then enter it again within 5 minutes. If you die and run back from the graveyard, it's the same test.
   - [ ] No popup: it's the same run.
5b. (v0.14) Finish the dungeon, leave it, and reset it (right-click your portrait, Reset all instances, as the group leader).
   - [ ] The chat says `<dungeon> has been reset.` Enter it again: the popup asks again.
   - [ ] Without a reset: leave, wait more than 5 minutes outside, enter again: the popup asks again.
6. Enter another instance, after fighting at least once.
   - [ ] The popup shows up again. Click `Yes`.
   - [ ] The bars disappear, the title is `Damage: Current`, and `<` changes nothing.
   - [ ] No message "blocked from an action only available to the Blizzard UI", and no Lua error, after the click.
7. Paste:
   ```
   /run print(MiniMeterDB.lastInstance)
   ```
   - [ ] It prints a number, the ID of the instance. Write it down.
8. If you can, enter a battleground or an arena: does the popup show up there too? Write it down.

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
| Icon at the left of the bars | spec icon / class icon / grey square / nothing |
| % hidden during a fight, shown after it | yes / no / shown only after a click |
| Time for the % to show up after a fight | ___ s |
| Name of a past fight in the title | |
| `<` goes to | older fights / newer fights |
| First `<` shows the same fight as `Damage: Current` | yes / no |
| A new fight keeps the window on the past fight | yes / no |
| Number of fights the game keeps | |
| Past fights still there after `/reload` | yes / no |
| `>` after `Damage: Current` shows `Damage: Overall` | yes / no |
| Mouse wheel browses the fights | yes / no / not over: ___ |
| Overall total still there after `/reload` | yes / no |
| Overall total keeps the fights the list dropped | yes / no / not tested |
| `Reset` out of combat empties the window | yes / no |
| `Reset` during a fight | works / blocked / error: ___ |
| Command that answers | `/mm` / only `/minimeter` |
| Modes that show bars | healing / absorbs / interrupts / dispels / taken |
| Modes empty or with an error (which error) | |
| Hidden window stays hidden after `/reload` | yes / no |
| Position and mode kept after a full restart | yes / no |
| `MiniMeterForever.lua` in `WTF/Account/<account>/SavedVariables/` | yes / no |
| Spells shown with a right-click, out of combat | yes / no |
| Spells sorted, highest first | yes / no |
| Spell icons, and their % add up to about 100% | yes / no |
| Spells shown as `?` | none / which: ___ |
| Window goes back to the players when a fight starts | yes / no |
| Right-click on a bar in combat | nothing / spells open / error: ___ |
| Secret in combat, step 7.7 (GUID, class, spec, `isLocalPlayer`) | ___ / ___ / ___ / ___ / error: ___ |
| Another player's spells, a pet's spells | yes / no / not tested |
| Bars sorted, highest first | yes / no / not tested |
| Window layout correct (background, flat bars, icons, texts, %, buttons) | yes / no: what is wrong |
| Dragging works | yes / no |
| `Mode` button, glow and size work, and are kept after `/reload` | yes / no: what is wrong |
| Thousands separators in combat | yes / no |
| Total damage, MiniMeter versus the game's meter or ForeverMeter | ___ / ___ |
| DPS, MiniMeter versus the game's meter or ForeverMeter | ___ / ___ |
| Memory after a few fights, MiniMeter / ForeverMeter | ___ KB / ___ KB |
| Memory after 5 more fights, MiniMeter | ___ KB |
| Group test done | yes / no, and what you saw (pets, outsiders, death) |
| Popup in a new instance | yes / no / error: ___ |
| Name shown in the popup | |
| Popup buttons in the language of the game | yes / no |
| `No` keeps the fights, `Yes` empties the meter | yes / no |
| No popup after `/reload`, or back in the same instance | yes / no |
| Blocked message or Lua error after a click on the popup | no / yes: ___ |
| `MiniMeterDB.lastInstance` | ___ |
| Popup in a battleground or an arena | yes / no / not tested |
| Lua errors (exact text) | |

## After the session

If you changed the interface number in the `.toc`, commit it from that machine:

```sh
git add MiniMeterForever/MiniMeterForever.toc
git commit -m 'fix(toc): set the WoW Forever interface number'
git push
```

Then, back on the school machine, get it with `git pull`.
