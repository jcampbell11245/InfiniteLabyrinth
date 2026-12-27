# Infinite Labyrinth

A top-down pixel-art dungeon crawler made with **Godot 4.7.2** (Compatibility renderer).
Fight through a generated floor of rooms against the clock, collect three keys to open the
end room, and spend your coins on upgrades and items at the merchant in the start room.

- [Playing](#playing) · [Setup](#setup) · [Running](#running) · [Checks](#checks) ·
  [Contributing](#contributing) · [Tools](#tools) · [Exporting builds](#exporting-builds) ·
  [Layout](#layout)
- Working on the code? Read [AGENTS.md](AGENTS.md) too: it's the guide for AI agents and
  people alike.

## Playing

Each floor is a 5×6 grid of rooms between a start room and an end room. Three key rooms
hold keys that open the end room, and a chest also releases an hourglass that adds 30
seconds to the level timer; a boss waits behind a door in the start room.

Many rooms lock their doors until you clear them. The door you came in by stays unlocked for
good, so you can always go back that way, and coming in by another side unlocks that door too.
(The tutorial's rooms lock every door until the lesson is done.)

**There's no health: you have time.** Each floor starts with a time limit (longer with the
Time upgrade). Getting hit takes time off it, more for harder hits, and the run ends when
it reaches 0:00. The clock stands still in the start and end rooms. The merchant's
**Upgrades** tab sells lasting upgrades, nine levels each: **Time** (more seconds on the
clock) and **Looting** (more coins per kill).

**Parrying gets tighter as you go down.** An enemy twinkles just before it strikes, and a sword
hit in that moment parries it. The window is 0.3 seconds on floor 1 and shrinks by 0.025 each
floor to 0.2 on floor 5, where it stays (`Tuning.floor_parry_window`). Pressure plates follow
it too; dragons' breath and rocket barrages keep their own, tighter windows.

The merchant's **Secondaries** tab is also the weapon menu. The bow is owned from the start;
the **wizard staff** (a spread of three purple blasts), **catapult** (slow to arm, a blast over
the impact square and its neighbours) and **axe arm** (a boomerang through several enemies)
cost 50 coins each and stay
owned. Choosing one you already own is free, so you can switch back to the bow at any shop.
All four use the same arrow supply: every shot spends one arrow, whichever weapon is
equipped. The icon beside the counter changes to show the equipped weapon. Swing the sword
at your own thrown axe to parry it: it flashes, clangs and flies out again with double
damage.

Combat is built on reading enemy attacks: a glint on an enemy's weapon means it's about to
strike. Swing as it glints to **parry** and stun it; swing too early and you're the one
staggered. A red glint can't be parried: roll through it and hit the enemy from behind to
stun it the same way. Hold the sword button to charge
a **spin attack**, which also breaks up group rushes.

Hobgoblins sprint at you the moment they notice you, glint as they reach you and blow up.
Parry the glint and one is flung the way you swung, going off when it hits another enemy or
a wall (it flies over pits), and its blast then hurts only enemies. Goblin pilots ride orcs, dragons and
centaurs: hits take the pilot down first, and its slash is the last hit of each of the
mount's combos, so only parrying that slash stuns a ridden mount.

Slimes fight from range. A rocket slime fires volleys of three missiles: a red reticle
chases you, locks and the missile drops on it. Roll out of the circle, or swing as the
missile sparks just before it lands (the timing is tight) to send it back onto the slime,
which kills it outright. When several slimes fire at once, only the first aims at you: the
others' reticles ring you round, leaving one open lane (towards the middle of the room) to
step into. A tank slime is slow and very tough. Each time it attacks it either
fires a rocket slime's volley from its back, or its cannon glows, then sparks and a missile
shoots out at once, fast. Swing as it sparks and the missile turns round and flies back at
the tank.

**Items** sit in the bar in the bottom-left corner: choose one and use it. Buy them from
the **merchant** at the top of the start room: walk up to him and press Interact, and he
offers his wares; press Select (J or Enter, A / Cross) to skip his words typing out, then
again to open his shop. A **skeleton key** opens the locked doors of the room you're in; a **metal
detector** shows one key room you haven't found on the minimap. A **lucky cat** makes enemies
drop three times the coins, and arrows every time, for 15 seconds; a **ram stick** doubles the
parry window for 10 seconds; a **preowned mace** makes your next swing daze every enemy it
hits; a **broken watch** stops the clock for 10 seconds, and hits in that time take none off.
Every item costs 50 coins. While an item is working, its icon shows just above the item bar,
with a line under it that shrinks as its time runs out. An item that would do nothing (no
locked door, every key room already showing, a mace already charged, a watch in the start
or end room where the clock is already still) isn't used up. Using a timed item again while
it's on adds its time.
Items you haven't used come with you to the next floor, but are lost when you die. Buying
with every box full lets you choose a box on the item bar to throw away for the new item.

Choose **Options** on the title screen or in the pause menu to set persistent Music and SFX
volume separately, or open **Controls** to change keys and controller buttons. In Controls,
select a KEY or PAD button and press the new input; Escape cancels. A quick tap of B binds it
like any other pad button, while holding B briefly still cancels the capture. Status messages
clear after three seconds, except the capture hint, which stays until the rebind finishes. A key
or button can only belong to one action (Select and Interact share A on purpose), and **RESET TO
DEFAULTS** restores the starting layout. The list scrolls to show the item and Interact rows. Roll
and Use Item have no controller button of their own by default: they use RT and LT, which stay
active if you give them one.
Bindings are saved with the volumes and survive a run reset. The arrow keys, left stick and the
extra attack keys stay active alongside your chosen inputs. In the pause menu, the pause key or
**Back** returns to the previous page, then to the pause buttons.

**Stats** on the title screen shows your lifetime records: runs started, deepest floor reached,
floors cleared, rooms entered, enemies killed, coins picked up, deaths, bosses defeated and
time played (time spent paused doesn't count). **Reset** clears them all, after asking to
confirm; your coins, upgrades and progress are kept. They are saved with the rest of your
progress. When a run ends, its own records (floor reached, floors cleared, rooms, kills,
coins and time) appear once the game-over card has played, over the frozen game; **Continue**
starts the next run.

| Action | Keyboard | Controller |
|---|---|---|
| Move | WASD or arrow keys | D-pad or left stick |
| Sword (hold to charge a spin) | J or Z | X / Square |
| Bow (hold to charge) | K or X | Y / Triangle |
| Roll | Space | RT / R2 |
| Choose item (bar, bottom left) | Q / E | LB / RB (L1 / R1) |
| Use item | L | LT / L2 |
| Interact (talk to the merchant) | R | A / Cross |
| Advance dialogue (Select) | J or Enter | A / Cross |
| Pause | Esc | Start |
| Room creator (title screen) | F1 | |
| Debug menu (debug builds) | F2 | |
| Tutorial (title screen) | F3 | |

The ranged row is labelled BOW in Controls: that one button now uses whichever secondary is
equipped, so its label stays the same when you switch weapons.

Every action in the table except F1, F2 and F3 can be rebound in Options → Controls. Escape can be
rebound off Pause and bound back: while capturing Pause's key, a tap of Escape restores it and
holding Escape (or B) cancels instead.

The pause menu's **Return to Title** button returns to the title screen, so a run can be
left without closing the game. **Quit to Desktop** closes the game, as does the title
screen's Quit.

## Setup

Everything here can be run as written by a person or an agent. You need **Godot 4.7.2**
exactly (a different version re-saves the scene files differently), **git**, and the
**GitHub CLI** (`gh`) for issues and pull requests.

### 1. Install Godot 4.7.2 and set `GODOT`

The project's scripts and docs call Godot through the `GODOT` environment variable. On
Windows point it at the **console** executable, so command-line runs print their output.

**Windows** (PowerShell):

```powershell
$v = "4.7.2"
Invoke-WebRequest "https://github.com/godotengine/godot-builds/releases/download/$v-stable/Godot_v$v-stable_win64.exe.zip" -OutFile "$env:TEMP\godot.zip"
Expand-Archive "$env:TEMP\godot.zip" -DestinationPath "$env:LOCALAPPDATA\Godot" -Force
[Environment]::SetEnvironmentVariable("GODOT", "$env:LOCALAPPDATA\Godot\Godot_v$v-stable_win64_console.exe", "User")
```

Open a new terminal afterwards so it sees `GODOT`. Use `Godot_v4.7.2-stable_win64.exe`
(without `_console`) from the same folder to open the editor.

**macOS**:

```bash
curl -fL -o /tmp/godot.zip https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_macos.universal.zip
unzip -q /tmp/godot.zip -d /Applications
echo 'export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"' >> ~/.zshrc && source ~/.zshrc
```

**Linux** (x86-64):

```bash
mkdir -p ~/.local/godot && cd ~/.local/godot
curl -fL -o godot.zip https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
unzip -q godot.zip && rm godot.zip && chmod +x Godot_v4.7.2-stable_linux.x86_64
echo 'export GODOT="$HOME/.local/godot/Godot_v4.7.2-stable_linux.x86_64"' >> ~/.bashrc && source ~/.bashrc
```

Check it: `"$GODOT" --version` should print `4.7.2.stable.official...`. (In PowerShell:
`& $env:GODOT --version`.)

### 2. Install git and the GitHub CLI, and log in

- Windows: `winget install --id Git.Git` and `winget install --id GitHub.cli`
- macOS: `brew install git gh`
- Linux: your package manager's `git`, and `gh` from <https://cli.github.com>

Then log in (a person has to do this step; it opens a browser):

```bash
gh auth login
```

### 3. Clone and import

```bash
git clone https://github.com/jcampbell11245/InfiniteLabyrinth.git
cd InfiniteLabyrinth
"$GODOT" --headless --path . --import
tools/check.sh
```

The import builds Godot's `.godot/` cache (it isn't committed); `tools/check.sh` should end
with **All checks passed.** On Windows run `tools/check.sh` from Git Bash.

To export builds you also need the export templates: in the editor, **Editor → Manage
Export Templates → Download and Install** (they're also at
`https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz`).

## Running

Open the project in the editor (`"$GODOT" --editor --path .`, or open `project.godot`
from the Godot project manager) and press **Run** (F5). Or run it straight from a terminal:
`"$GODOT" --path .`

The main scene is the title screen (`src/ui/menus/TitleScreen.tscn`). **Start** goes through
`Boot`, which starts a run on floor 1, to the generated floor (`src/world/Overworld.tscn`).
While the title screen is up, the room scenes load in the background so the run starts
quickly. **F3** on the title screen starts the tutorial instead: the start room, the seven
rooms in `src/world/tutorial/` in a line, then the end room, with no timer, no boss door and
no shop. The start room's door is lever-locked until the merchant has welcomed the player;
he then talks them through the first room's minimap and chest, and the second room's
parry lesson against a goblin that can't hurt the player (`TutorialGoblin`): it blocks
their first attacks, then the game freezes with a spotlight on its parry star until they
strike. The third room's goblin only throws double attacks, and its swings land if they
aren't parried (taking no time off): after the first parry he explains that some enemies
take more than one, and the second parry dazes it. In the fourth room he warns of group
attacks and says how to charge a spin, then its three goblins rush the player together. The
fifth room has a line of pitfalls across it, one tile wide, and he tells the player which
button rolls over gaps. The sixth room's knight (`TutorialKnight`) only uses its red heavy
attack: the game freezes with a spotlight on its first red star while he says to roll through
it and strike from behind. The seventh room's wizard waits while he says to hit its fireballs
back, then casts; it never bats one back, and only a returned fireball hurts it
(`src/world/Tutorial.gd` holds his lines). Reaching the end room without the chest's key, he
says they missed a chest. One key opens the tutorial's end room (`Tuning.tutorial_keys_to_finish`),
and its exit goes back to the title screen.

Progress (floor, coins, upgrade levels, which secondaries you own and have equipped, and your
lifetime stats) is saved in `user://save.cfg` through the `SaveData` autoload. Delete it to
start over.

## Checks

Pull requests can only merge into `master` when four checks pass (see
`.github/workflows/`), the branch is up to date with `master`, and another developer has
approved it. Run the first two checks yourself before pushing:

```bash
tools/check.sh
```

- **Smoke test**: `tools/smoke_test.gd` loads every script and scene under `src/`, boots
  the game headless and runs 240 physics frames. It fails if anything logs an error.
- **Tests**: `tools/run_tests.gd` runs every `tools/tests/test_*.gd` (floor generation,
  damage and the timer, the tuning table, room scenes). Run some with
  `tools/check.sh tests <part of a file name>`. New tests extend `tools/tests/test_case.gd`.
- **Linked issue**: the pull request's description must close an open issue its author is
  assigned to (`Closes #12`). The owner's pull requests are exempt.

Headless runs draw nothing, so check visual changes with `tools/screenshot.gd` (see
[Tools](#tools)) and playtest.

**Claude approval** is also required: when a pull request is opened, marked ready for
review or pushed to, Claude Code reviews that commit with the review-pr skill, posts its
findings as review comments, and passes the **Claude approval** status only when nothing it
found is blocking or a bug to fix. Fix what it raised and push to get a new review; comment
`@claude review` to re-run it without pushing (after a failed run, say). It doesn't replace
the person's approval: a pull request needs both. Pull requests from forks aren't reviewed.

## Contributing

1. **Claim the work.** Find the GitHub issue for what you want to do. If someone else is
   assigned, it's theirs: pick something else or talk to them. If it's unassigned, assign
   yourself; if there's no issue, create one and assign yourself.
2. **Branch** from the latest `master`: `git fetch origin && git switch -c <branch> origin/master`.
3. **Change, then check**: `tools/check.sh`, screenshots for visual changes, a playtest.
4. **Open a pull request** into `master` that says `Closes #<issue>`, get the checks green,
   and ask a teammate for the one approving review it needs.

Assets in the finished game are hand made or from open-source libraries. Until a real asset
exists, use a placeholder and list it in [PENDING_ASSETS.md](PENDING_ASSETS.md) (rules in
[AGENTS.md → Assets](AGENTS.md#assets)).

Only the project owner commits to `master` directly. AI agents do all of this through the
`make-change` skill ([.claude/skills/make-change/SKILL.md](.claude/skills/make-change/SKILL.md));
the conventions are in [AGENTS.md](AGENTS.md). Report bugs as issues, or in
[BUGS.md](BUGS.md) alongside a fix.

## Tools

### Room creator

Press **F1** on the title screen to open the room creator. It starts with a blank 13x13 room.
Pick a tool from the panel on the left (Eraser and Select on top, then the **Tiles**,
**Traps** and **Enemies** tabs of icons), then left-click or drag on the floor to paint
pitfalls, inner walls, stalagmites and special tiles, or click to place enemies (goblins, trolls, orcs,
hobgoblins, pilots, knights, dual knights, wizards, warlocks, necromancers, wyrms, wyverns, centaurs, bucentaurs,
taurtaurs, servers, rocket slimes, tank slimes) and switches;
right-click erases (an enemy first, then the tile under it).
Enemies can stand on slick, slow, speed and paste tiles, and wyrms and wyverns (which fly)
can also be placed over a pit or on any special tile or trap (none of them affect a flyer);
anything else under an enemy, and any tile under a switch,
is cleared to plain floor.
Hover a tile's button to see what it does (see [Special tiles](#special-tiles)). A goblin, knight, dragon or centaur you place, or click with the **Select** tool, shows its detection
radius as a circle (default 64 px); drag the circle's edge to resize it. The shaded half is
the side it watches, since enemies can't see behind themselves, nor through inner walls or
stalagmites; goblins, knights and centaurs also ignore a player on floor that pits cut off
from theirs (dragons fly, so pits don't hide you from them). Wizards have no radius: they
react to the player anywhere in the room. In room scenes the value is each enemy's
`detection_radius`.

**Facing** sets which way the selected goblin, knight, dragon or centaur faces when the room starts: **Up**,
**Down**, **Left**, **Right** (the default) or **Auto**, which turns it to face the player as
they come into the room, so it looks at the door they used (unless it has already noticed
them). The editor sprite turns to match, an Auto enemy is marked "auto", and the shaded half
of its detection circle follows the facing. In room scenes this is each enemy's
`starting_direction` (`"auto"` for Auto).

**Roaming** sets what the selected goblin, knight or centaur does before it notices the player:
**None** (stands still, the default and what every existing room uses), **Path** or **Area**.
Picking Path or Area switches to the Select tool. For a path, click or drag on the floor to
draw it from the enemy outwards (dragging back over the last point takes it off), and
right-click a point to remove it; the enemy walks it there and back, pausing at each end.
Click the enemy itself to finish the path back where it started: a closed path is a loop
the enemy walks round the same way, pausing each time it's back at the start.
For an area, drag the box's edges or corners to resize it; the enemy wanders between random
spots inside it. Seeing the player, being hit (arrows included) or being alerted by another
enemy ends roaming and it fights as usual. Wizards can't roam, since they react to the
player anywhere in the room, and nor can dragons, which hover where they start. In room
scenes these are each enemy's `roam_mode`, `roam_path` and `roam_area`;
roaming speed and pauses are in `Tuning.gd`.

**Pilot**, at the end of the Roaming row while an orc, dragon or centaur is selected, puts a
goblin pilot on it from the start; the editor
draws it riding. Without it, each of them still has a small chance (`pilot_spawn_chance` in
`Tuning.gd`) of getting one in the game, and a pilot placed on foot may run to the nearest free mount and
climbs on (once it has noticed you, 40% of its decisions). A pilot takes hits before its
mount, and its slash ends each of the mount's combos. In room scenes this is the mount's `spawn_with_pilot`; pilots made this way
aren't in the room's `enemy_count` (the room counts them as they appear).

**Servers** are standing towers that boost the other enemies round them. They don't move or
attack, break after three sword hits (sooner to charged arrows) and don't count towards
clearing the room. An enemy under a boost shows its status bar, which
stays full until the server breaks; then the boost goes at once. Selecting a server swaps
Facing and Roaming for its own rows. **Boost** is what it gives: **Attack** (enemies hit
harder), **Defense** (they take less damage), **Speed** (they walk and attack faster),
**Invincible** (enemies in its area can't be hurt until it breaks), **Random** (one boost
from the Pool, picked when the room is built) or **Swap** (keeps switching between the
Pool's boosts). Invincibility is not in the random pool and it can't become a floor-wide
(silver) server. **Pool** ticks which boosts Random and Swap pick from. **Area** is a
**Circle** round it (default 120 px; drag its edge to resize it) or the **Whole room**.
**Floor-wide** controls whether this server can roll as a premium floor-wide server. Its
area is tinted with the boost's colour in the editor and the game, edged with a ring of
chunky pixels for a circle; a Swap server's is always pink, so the tint never flashes
between colours. As each floor is built, each non-invincibility server that allows it rolls
its own chance (5% on floor 1, 5% more each floor, up to 40%) of turning silver, into a
premium server: it also gives half its boost to every enemy anywhere on the floor until it
breaks, its room shows silver on the minimap from the start, and a "Premium servers online"
banner announces it as the floor begins. In room scenes these are each server's `buff`,
`buff_pool`, `whole_room`, `radius` and `floor_wide_eligible`; the strengths, swap time and
premium chances are in `Tuning.gd`.

**Tileset** switches the preview (and the play-test) between each floor's art, so a room can
be checked on floor 2's tiles. **Floors** is a dropdown checklist of floors 1-10 that the room
can appear on (floors after 10 follow Floor 10), with Every floor and No floors to set them
all at once. In room scenes this is the room's `floors` flags; all existing rooms are ticked for
every floor, and their difficulty decides which they turn up on (see
[Room difficulty](#room-difficulty)). If too few rooms are allowed on a floor to fill it,
some appear twice.
**Brightness** sets how lit the room is, as a percentage of the cave's usual light (the
debug menu's Cave brightness): lower is darker, and about 120% is fully lit. The editor
always draws the room fully lit; play the room to see it. In room scenes this is the
room's `brightness` (1 = 100%). Ctrl+Z undoes and Ctrl+Y redoes, or use the Undo and Redo buttons. Clear opens a menu to
wipe everything, just the enemies, or just the tiles (pitfalls, inner walls and stalagmites). Choose what clears the room: None (the default; the doors never lock), beating its enemies, beating just its marked enemies, or hitting its switches (or, instead of switches, stepping on its Simon says tiles in order; a room can't have both). For **Marked**, pick the **Mark** tool (beside Eraser and Select) and click an enemy to mark it (click again, or right-click, to unmark): the doors open once every marked enemy is dead, whatever the others are doing. In the game every enemy that has to die to open the doors wears a skull over its head: all of them in a room cleared by enemies, the marked ones in a room cleared by marked enemies. The room creator draws the skulls too (faintly over marked enemies while the room clears some other way). In room scenes this is `completion_criteria = "marked"` and each marked enemy's `must_kill`; an enemy a necromancer raises comes back marked if it was, and if the room had been cleared its doors lock again until that enemy is dead. **Play** (F5) builds the room on its own to try it out, with every door shut; F1 (or
dying) goes back to the editor with the design intact. **Export** asks for the room's name
and writes the design as a plain-text grid to `<name>.txt` in a `room_designs` folder (left
empty, the name is the date and time), and copies it to the clipboard, ready to be turned
into a scene in `src/world/rooms/`. The prompt offers the last name exported or imported, and
says when the name would replace a file already there. Run from source, the folder is in the project; in an
exported build it sits beside the game's executable (or in the user data folder if that one
can't be written to). **Open folder** opens it. **Import** opens an exported file again
(or drop one onto the window) so a room can be changed after it's been exported; it
replaces the current design, and Ctrl+Z brings the old one back. Exports from older
versions of the room creator load too, with anything they didn't have left at its default.

### Room difficulty

Every room scene has a `difficulty` from 1 (gentle) to 5 (hardest), and floors get harder by
picking rooms near their own number: floor 1 has 1s and 2s, floor 2 has 1s to 3s, floor 3 has
2s to 4s, floor 4 has 3s to 5s, and floor 5 on has 4s and 5s. How far either side a floor
reaches is `room_difficulty_spread` in the debug menu. A room left at 0 is unrated and can
appear on any floor. A floor has 27 rooms to fill besides its key rooms.

To turn exported designs into room scenes, list each one's name and difficulty in a text file
(`Jon33 4`, one a line) and run:

```bash
"$GODOT" --headless --path . -s res://tools/build_rooms.gd -- <designs folder> <that file>
"$GODOT" --headless --path . --import
```

To change a room's difficulty later, edit `difficulty` on the scene's root node.

### Special tiles

The room creator's **Tiles** tab has slick floor, slow and speed tiles, conveyor belts
(one for each way), Simon says tiles, metal bars and four pairs of teleporters; the **Traps** tab has exposed wires, spikes, cracked floor, pressure plates,
thermal paste, poison, quicksand, arrow launchers, laser spinners, bumpers and spike sliders. They affect the player and enemies alike. Enemies walk round a trap when the
way round is short, but cut across rather than go far out of their way. A roll protects the
player from spikes and shocks.

| Tile | What it does |
|---|---|
| Exposed wires | Rest, spark as a warning, then go live (with an enemy-style twinkle) and shock whoever is on them. Swing the sword into them while live to break them for good. |
| Pressure plate | Clicks down when stepped on (and pops back up as soon as it's left), then goes live like wires and re-arms. It twinkles a parry window before it goes live, as an enemy does before it strikes: swing in that window (the sword reaches the plate you're standing on) to break it before it shocks you. A live plate can be broken like wires too. |
| Spikes | Lie flat until stepped on, then show their tips for half a second and stab up. Up, they hurt on stepping on and again every second while stood on, and stay up until a second after everyone's off. Rolling right over them in one roll doesn't set them off; a roll that ends on them does. |
| Cracked floor | Cracks when stood on, gives way into a pit, then mends. Enemies on it fall. Leaving the room mends all of it at once. |
| Slick floor | Keeps momentum: speeding up, slowing down and turning all slide. Enemies slide further than the player and keep drifting after they stop. |
| Thermal paste | Holds whoever steps in to within half a tile of it, pulling them back when they stop. Enemies caught in it walk as usual inside that area, run on the spot at its edge, and after a couple of seconds there are slowly hauled back to the middle; the third time they reach the edge they tear free. It never wears off: three rolls break free, counted down by a bar over the player's head. |
| Slow / speed tile | Slower or faster walking, rolling and attacking while on it, with a sound on stepping on and a status icon while there. |
| Conveyor belt | Carries whoever stands on it the way its chevrons point (up, down, left or right), on top of their own walking, so walking against it is slow and walking with it fast. Walls stop it; carried onto a pit, you fall in (unless you're rolling). Paste holds you against it. |
| Simon says | White tiles that open a room cleared by switches, in place of switches (the room creator won't put both in one room). Shortly after you come in they light up one at a time in a random order, each with its own note; step on them in that order and each stays lit, and the room opens once all are. Stepping on the wrong one hurts, flashes it red and shows the order again from the start. Stepping back on one you've already done doesn't count (nor hurt). If you wait a few seconds without stepping on one, the order is shown again; stepping on one while it's being shown cuts the show short and counts. Rolling over one doesn't press it, and enemies don't press them. Leaving and coming back shows the order again. |
| Quicksand | Slows walking, rolling and attacking (to half speed) and slowly draws you under: you sink into it, with a bar over your head counting down, and after two and a half seconds in it you go under and fall as down a pitfall (the same damage, back on the last solid floor you stood on). A stretch of quicksand counts as one, so moving from cell to cell doesn't help. Step out and you pop straight back up; rolling neither sinks you further nor lifts you out. Enemies are only slowed, never sink, and walk round it when they can. |
| Arrow launcher | A hole in the wall that shoots an arrow straight out across the room every two seconds, starting a second after you come in; every launcher in a room shoots together. The arrows hurt you (not enemies) and break on walls and rocks. It only goes against the room's wall or an inner wall, facing out of the wall, never where a doorway opens (it can sit in the two upper cells of a side door, above the doorway itself); in a corner, click it again to turn it to the other wall. Taking away the inner wall it's in takes it away too. The floor in front of it is ordinary floor. |
| Poison | Drains your time while your feet are on it: the level timer runs down an extra two seconds every second (Tuning.poison_drain), rolling or not, with no flinch or knockback. A green bar over your head, motes rising from your feet, faster bubbling and a quiet repeating bubble sound show it's working. Enemies don't mind it (it's your time it drains), so they walk over it and can be placed on it. You're never put back on it after a fall. |
| Metal bars | A barred fence that stops you and every enemy (dragons too) like a wall, but every shot flies through it, yours and the enemies'. Enemies see you through bars, but only come for you if they could get to you: one shut in by bars and walls ignores you. A group of bar cells shows bars only round its outside, so a 2x2 block is one cage. An enemy placed on bars stands inside the cage (in the middle of its cell), free to move about in it but never out, and walled off from you; shots still go both ways through the bars. |
| Laser spinner | A post with a laser bar sweeping round it, clockwise or counterclockwise (about one turn every four seconds), that hurts the player and walking enemies whose feet it crosses. A hit knocks you back the way the bar is sweeping and gives you the usual moment of invincibility, as an enemy's hit does. Roll through it to take no damage. The post is solid. In the room creator it's placed like an enemy (one per cell, on plain floor or a pitfall, not counted as an enemy): select it and drag its circle to set how long the bar is (48 px, two cells, to start), use the Facing buttons (Up, Down, Left or Right; not Auto) to set which way the bar points when the room starts, and CW or CCW (at the end of the Roaming row) for which way it turns. Right and clockwise to start; the bar's start and a curved arrow the way it turns are drawn on it. A bar long enough to reach a wall stops there. Clearing enemies leaves it; clearing tiles takes it away. |
| Bumper | A round pinball bumper standing in its cell, solid like a rock: enemies path round it and arrows, fireballs and lasers break on it. Run (or roll) into it and it knocks you back the opposite way to the one you were going (run in diagonally and you go back out diagonally), with no damage, flinch or invincibility, and it can bounce you into a pit (an enemy's hit never knocks you into one); it squashes, lights up and boings. Every touch bounces you, so pressing on into it bounces you again and again. Walking enemies that run into it bounce off too (flying ones pass over). |
| Spike slider | A spiked block that slides back and forth in a straight line (about two and a half cells a second), turning straight round when it runs into a wall, an inner wall, a rock, a laser spinner's post or anything else solid. Pits don't stop it: it slides straight over them as if they were floor. Touching it hurts, knocks you away from it and gives you the usual moment of invincibility, as an enemy's hit does; roll through it to take no damage. It hurts walking enemies it touches too. It isn't solid. In the room creator it's placed like an enemy (one per cell, on plain floor or a pitfall, not counted as an enemy): select it and use the Facing buttons (Up, Down, Left or Right; not Auto) to set which way it sets off, shown by an arrow on it. Right to start. Clearing enemies leaves it; clearing tiles takes it away. |
| Teleporter | Sends whoever steps on it, and any arrow, fireball or laser flying over it, to the other square of the same colour and symbol (the next one in reading order, if there are more than two). Step off before using it again. Standing right by one lights up the square it sends to. Going through squashes the square the way it was entered and stretches the far one out. |

Their timings, damage and strengths are in `Tuning.gd`. In a
room scene they're a `SpecialTiles` layer (`src/world/tiles/SpecialTiles.tscn`), painted with
the frames of `assets/sprites/tiles/special_tiles.png` (placeholder art, see
[PENDING_ASSETS.md](PENDING_ASSETS.md)); the room creator's
export lists them in its grid.

### Debug menu

In debug builds (running from the editor or a debug export), **F2** opens the debug menu over
the game and pauses it; F2 or **Close** shuts it again. A strip under the title shows the room
you're in: what kind it is (normal, key, start, end or boss), its name (its scene's file name) and
its [difficulty](#room-difficulty). The **Progress** tab edits the running
floor (coins, keys, arrows, time left, floor, upgrade levels) and has Refill time, Kill
enemies in this room and Next floor buttons. The other tabs hold the settings worth
changing while playing: **Cheats** (god mode, freeze enemies), **Player**, **Enemies**, **Floors**
(time, starting items, room difficulty) and **Display** (FPS, lighting, game speed, screen shake).
They apply live. Every other gameplay number is changed in `src/autoload/Tuning.gd`. **Display → Show FPS** puts a
frames-per-second readout in the bottom-right corner, above the minimap. Each row has a **Reset**: Tuning rows go back
to their shipped value, Progress rows to what they were when the menu opened. **Reset all**
resets every row. **Export** writes the menu's Tuning values, changed ones first and marked `*`, to a
`tuning_exports` folder (same locations as the room creator's export) and copies it to the
clipboard. Hover a row's name to see where its value lives in the code. Changed values last
until the game closes; copy the ones you want to keep into the defaults in `Tuning.gd`.

### Inner wall art

The hand-drawn inner wall sheet, `assets/sprites/tileset/inner_walls/inner_walls.png`, has a
piece for each set of side neighbours. The game draws from `inner_walls_joined.png`, which
adds the inside-corner pieces (where two walls meet round a floor cell) cut and pasted from
those. After changing the hand-drawn sheet, remake it and import:

```bash
"$GODOT" --headless --path . -s res://tools/build_inner_walls.gd
"$GODOT" --headless --path . --import
```

A test fails if the joined sheet is out of date.

### Screenshots

`tools/screenshot.gd` boots a floor in a window and saves what it shows, for checking HUD,
menu and art changes without playing:

```bash
"$GODOT" --path . -s res://tools/screenshot.gd -- /tmp/shot            # /tmp/shot.png
"$GODOT" --path . -s res://tools/screenshot.gd -- /tmp/shot hurt       # plus two frames after a hit
"$GODOT" --path . -s res://tools/screenshot.gd -- /tmp/shot shop       # plus the merchant's shop
"$GODOT" --path . -s res://tools/screenshot.gd -- /tmp/shot secondary  # plus its secondaries tab
"$GODOT" --path . -s res://tools/screenshot.gd -- /tmp/shot dialogue   # plus his greeting, typing and done
```

### Exploratory playtests

`tools/playtest/` has a bot that plays a floor through the normal controls (fighting,
parrying, rolling, shooting, using items, walking room to room) while watching for things
that should never happen: errors, softlocks, the player or enemies outside their room or
inside walls, slow motion or pauses that never end. It records notable moments (hits,
parries, kills, rooms unlocking, deaths) with screenshots when run in a window, and never
writes your save file. Options are listed at the top of `playtest.gd`.

```bash
"$GODOT" --headless --path . -s res://tools/playtest/playtest.gd -- out=/tmp/pt seconds=120 floor=3
tools/playtest/batch.sh /tmp/pt 1 120   # one round: four headless runs and one windowed, in parallel
```

Each run writes `summary.md`, `report.json` and `events.log` to its folder. The
**playtest** skill (`.claude/skills/playtest/`) has an agent run rounds of these, judge
the moments and screenshots against how the game should behave, and list what it found.

## Exporting builds

`export_presets.cfg` has presets for Windows (64 and 32 bit), Linux (64 and 32 bit) and
macOS, each writing to its own folder in `builds/` (ignored by git; publish builds as GitHub
releases). In the editor use **Project → Export → Export All**, or from a terminal, for
example:

```bash
"$GODOT" --headless --path . --export-release "Windows Desktop 64 bit"
```

The other preset names are `Windows Desktop 32 bit`, `Linux 64 bit`, `Linux 32 bit` and
`macOS`. Export templates must be installed first (see Setup).

`tools/export_builds.sh` does what a release needs in one go. It exports every preset as a
debug build (so the F2 menu works), after emptying each output folder. Then it zips each
folder on its own into `builds/InfiniteLabyrinth-<folder>.zip`.

### Releases

Releases are GitHub releases tagged `v<major>.<moderate>.<minor>` and titled
`Version <x.y.z>`. Each has a bulleted list of changes and every build zip attached. AI agents
make them with the `make-release` skill ([.claude/skills/make-release/SKILL.md](.claude/skills/make-release/SKILL.md)),
which also has the [guide to writing release notes](.claude/skills/make-release/release-notes-style.md).

## Code style

Scripts follow the [GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)
and are statically typed. The `untyped_declaration` warning is on, so the editor flags any
variable, parameter or return type left untyped. More conventions are in
[AGENTS.md](AGENTS.md#conventions).

## Known bugs

See [BUGS.md](BUGS.md) and the open issues.

## Layout

```
assets/        sprites, sfx (sources in assets/sfx/SOURCE.txt), music, fonts; placeholders
               are listed in PENDING_ASSETS.md, with previews in docs/pending_assets/
src/autoload/  Tuning (every gameplay number; the debug menu edits the main ones live), SaveData (save
               file), Bindings (keyboard/controller bindings applied to InputMap), Game (coins,
               keys, game-wide signals and references to the player, camera and rooms), Music,
               Juice (hit-stop, slow motion, screen shake, sound pitch variation and keeping
               the same sound from stacking, flashes and particle bursts), DebugMenu
src/core/      Constants (room ids, grid size, physics layers) and Direction helpers
src/player/    player scene and script, the level timer, curses
src/enemies/   Enemy is the base for MeleeEnemy (goblin and knight families; Centaur,
               the centaur family, Hobgoblin and Pilot build on it), RangedEnemy
               (wizard), Caster (warlock, necromancer), Wyrm (wyrm and wyvern, flying
               dragons) and Boss; AttackCoordinator takes turns and group rushes
               between a room's enemies; FireballReturner bats fireballs back;
               Server (standing towers) boosts enemies through ServerBuff;
               Slime (RocketSlime with its RocketMissile volleys, TankSlime) fights
               from range
src/projectiles/  arrows, fireballs, the boss laser and tank missiles, on one Projectile script
src/objects/   chests, switches, room detection and the fade-out void
src/items/     the consumable items and what using each one does
src/npcs/      the merchant in the start room, who greets the player in a dialogue box
               (src/ui/DialogueBox) and then opens the shop (src/ui/menus/ShopMenu)
src/effects/   flash shader, twinkle, status bars, floor stains and coin pickups
src/world/     floor layout (WorldGenerator), building it (Overworld), room script (Room),
               special tiles (SpecialTiles), camera and HUD (GameCamera)
  rooms/       random rooms (every .tscn here is picked up automatically)
  keyrooms/    rooms holding the three keys
  special/     start, end and boss rooms
  tutorial/    the tutorial's rooms, Tutorial1..7, in order from the start room
  tiles/       TileMap scenes used by rooms (SpecialTiles.tscn: traps and teleporters)
src/editor/    room creator (RoomEditor), its design model and export (RoomDesign) and the
               blank room it paints on
src/ui/        HUD widgets (timer, counters, minimap, item bar) and menus (title, boot,
               pause, shop, game over); OptionsPanel holds the audio and controls pages,
               StatsPanel the lifetime and run stats pages
src/audio/     enemy death sound players
tools/         smoke test, test runner and tests, check script, screenshot tool, playtest bot
.github/       pull request checks (workflows) and the Godot setup they share
.claude/       the skills agents follow (make-change, make-release, review-pr, playtest)
room_designs/  room creator exports waiting to become room scenes
```
