---
name: playtest
description: Use when a developer asks Claude to playtest Infinite Labyrinth, do exploratory testing, hunt for bugs or weird behaviour by playing, or "see if anything's broken". Runs rounds of bot-driven playtests (headless and in a real window), triages the automated anomalies, judges recorded moments and screenshots against how the game is meant to behave, investigates the leads in the code, and ends with a list of issues and potential issues. Stops when a Claude usage limit reaches 90%, offering to keep going.
---

# Exploratory playtest of Infinite Labyrinth

You play the game through a bot, look hard at what happened, and report what's wrong or
suspicious. Two kinds of checking, and both matter:

- **Automated checks** the bot runs every frame: errors logged, softlocks, things outside
  their room or inside walls, stuck slow motion or pauses, bad counters, leaks.
- **Subjective checks that only you can do**: reading the event timeline, the state the
  bot recorded at each *moment* (hurt, parry, kill, room unlocking, death, item use...) and
  the screenshots, and asking *is this what the game is meant to do?* A number that's
  plausible but wrong, a HUD that reads oddly, an enemy that hits through a roll, a death
  screen that never shows: no script catches these. You do.

This skill doesn't change game code. It finds and explains; fixing is a separate change
(the make-change skill) the developer asks for.

## The tools

- `tools/playtest/playtest.gd` + `tools/playtest/bot.gd`: one run. Options are listed at
  the top of `playtest.gd` (floor, god mode, timer, coins for items, weapon, chaos,
  teleporting between rooms, boss chance, screenshots). Never writes the save file.
- `tools/playtest/batch.sh <out root> <round> [seconds]`: one **round**: four headless runs
  with different setups plus one windowed run with screenshots, all in parallel. Rounds
  rotate floors and weapons, so each new round covers new ground.

Each run's folder holds `summary.md` (read this first), `report.json` (full detail: every
anomaly's and moment's context, coverage, node-count samples), `events.log` (timeline,
including what the bot was trying to do), and for the windowed run PNGs:
`moment_NN_<kind>_0..2.png` (a burst: at the moment, +0.15 s, +0.45 s), `anomaly_N.png`,
`periodic_*.png`. The run's raw Godot output is `<round>/<name>.log`.

## 0. Set up and budget

- `GODOT` must point at Godot 4.7.2's console executable (README → Setup). If it isn't set,
  look for it before asking; set it per command.
- Output goes **outside the repo**: `OUT="$TEMP/il-playtest/$(date +%Y%m%d-%H%M)"`
  (Git Bash). Keep a running `$OUT/FINDINGS.md` (format in step 5).
- Never kill Godot processes by image name (`taskkill /IM`): the developer's editor may be
  open. `batch.sh` already kills only its own hung runs.
- **Usage limit.** Before each round, call `mcp__ccd_session_mgmt__get_usage` (load it
  with ToolSearch if deferred). If **any** window under `plan.windows` is at
  `percentUsed >= 90`, stop: write up what you have (step 6) and ask whether to keep
  going, with buttons *Keep going* / *Stop here*. If they keep going, ask how many more
  rounds (default 2), do those, then report without asking again. If usage can't be read
  (status not `ok`, or the tool doesn't exist outside the desktop app), say so once and
  use the default plan below as the cap.
- **Default plan (the happy medium):** 3 rounds of 120 s, each followed by triage, then up
  to 4 targeted probes on the best leads, then the report. That's roughly 15-25 minutes.
  The developer can ask for more or less, or for a focus ("just the boss", "floor 4",
  "items"); then shape the runs with the options instead of the default rotation.

## 1. Know what "correct" looks like (once, briefly)

You can only judge behaviour against intent. Before the first round, read:

- `README.md`: controls and how the game plays.
- `AGENTS.md` → *How the code is organised*, especially the two combat rules every enemy
  follows (a hit that lands ends the combo; rolling through a red attack and hitting from
  behind dazes like a parry).
- `BUGS.md`: open bugs (don't re-report; note if you see them) and fixed ones (watch for
  regressions).
- `src/autoload/Tuning.gd` for the numbers you'll be checking (damage, invincibility, roll
  times, keys to finish, time limit), skimmed, not studied.

Don't read the whole codebase up front; read code when a lead needs it (step 4).

## 2. Run a round

```bash
tools/playtest/batch.sh "$OUT" <round> 120
```

Run it with `run_in_background` (it takes about 2-3 minutes) and wait for the notification;
don't poll. While it runs, you can review the previous round. A run listed as
`NO REPORT` crashed or hung: read its `.log`, which is a finding in itself.

## 3. Triage the round

### Automated anomalies

Read every run's `summary.md`. Merge duplicates across runs (same kind, same cause).
For each, decide using its message, its `context` in `report.json` (room, player state,
enemies and their animations, room state, time scale, the bot's recent actions) and the
timeline in `events.log` around `first_t`:

- `[bug]` kinds (errors, softlocks, out of room, transition stuck, time scale stuck,
  negative counters) are bugs unless you can show the bot caused something a player can't
  (it teleports; it can force a room's doors when it can't solve a puzzle; both are logged).
- `[potential]` kinds (warnings, in a wall, idle enemy, can't act, paused too long, pause
  ignored, orphan growth) need a look: a screenshot, the context, maybe the code.
- **Bot limits** are the bot's failings, not the game's. Use them to steer the next round,
  but don't report them as bugs.

### Subjective review (the part only you can do)

For each run, read `events.log` top to bottom, with the moments list beside it. Look for
anything a player would find wrong, odd or unfair, for example:

- **Numbers**: time lost per hit against Tuning's damage values; a hit landing during a
  roll's invincibility or the hurt invincibility window (two `hurt` lines closer together
  than `Tuning.hurt_invincibility`); coins, keys or arrows changing when nothing explains it.
- **Rules**: a combo continuing after a hit landed; a red attack parried; a daze from
  behind that did damage; a room unlocking before it's cleared, or not after.
- **Flow**: death → game over → a fresh floor 1 (`floor_start` after `death`); finishing
  a floor → the next floor; the boss door cutscene ending in the boss room; menus opening
  and closing.
- **Odd timelines**: the bot trying the same thing over and over, falling into the same pit
  repeatedly, being hit by something it can't see, enemies never attacking or never noticing.

Then **look at the screenshots** from the windowed run with the Read tool. Budget about a
dozen images a round: one burst per moment kind you haven't judged yet, every
`anomaly_*.png`, and a few `periodic_*.png`. Check for: HUD values that read wrong or
overflow (timer, coins, keys, arrows, item bar, minimap matching the room), sprites in or
behind walls, wrong draw order, missing or misplaced effects (hit flash, stun stars, status
bars, twinkles), the camera framing the wrong room, text cut off, a game-over or menu
screen that looks broken, and anything that just looks off. Compare the three frames of a
burst to see that something actually happens (a flash fading, knockback, a number
counting down).

Write down what you saw even when you're not sure; mark it as a question for the
developer rather than dropping it.

### Steer the next round

Look at the coverage (rooms, enemies met and killed, inputs, counts, moments by kind).
If something hasn't been touched (no items used, no boss, no deaths, a weapon never
fired, floor 1 only, few rooms), run the next round's batch anyway and add one extra
targeted run for the gap, e.g.:

```bash
"$GODOT" --headless --path . -s res://tools/playtest/playtest.gd -- \
  out="$OUT/extra_items" seconds=120 coins=500 god=1 teleport=15 chaos=0.3 perf=0
```

## 4. Investigate the leads

After the rounds, pick the strongest leads (likely bugs first, then the oddest
observations) and spend a bounded effort on each, about 10 tool calls:

1. Read the code that should have handled it (the anomaly's `where`, the enemy's or
   tile's script, the Tuning value), and say whether the behaviour contradicts it.
2. Where cheap, reproduce it: a focused run (`floor=`, `god=1`, `teleport=` to a room
   layout, `seconds=60`) or a throwaway script in the scratchpad that boots a floor and
   sets up the situation (see `tools/tests/test_case.gd` for how tests do it). Don't add
   tests to the repo.
3. Conclude: **confirmed** (reproduced or plainly wrong in the code), **likely**
   (evidence, not reproduced), **question** (could be intended; the developer decides), or
   **not a bug** (say why, briefly, so it isn't chased again).

For a long frame or leak lead, confirm with one solo run (`perf=1`, nothing else running):
batch runs share the CPU, so their frame times mean nothing.

## 5. Keep FINDINGS.md current

Update `$OUT/FINDINGS.md` after every round and every lead, so nothing's lost if the
session stops:

```markdown
# Playtest findings, <date>
Rounds: N (floors ..., weapons ...). Usage at stop: <5-hour %, weekly %>.

## Confirmed
1. **<short title>**: what happens, and what should. Evidence: run/round, time, screenshot,
   `file.gd:line`. Repro: <how>.
## Likely
## Questions for the developer
## Not bugs (checked)
## Coverage and gaps
```

## 6. Report

End with the list in chat: confirmed, then likely, then questions, each one or two lines
with its evidence (run, screenshot path, `file:line`), plus what was covered and what
wasn't (rooms, enemies, floors, weapons, items, boss, menus), and the limits: sounds and
game feel weren't checked, one machine, the bot isn't a skilled player. Give the full
path to FINDINGS.md and the screenshots folder.

Then ask what to do with them: add the confirmed ones to `BUGS.md` → Open, open GitHub
issues, or start fixing one (make-change). Don't do any of those without the answer.
