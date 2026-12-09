# Pending assets

Every asset in the finished game is either **hand made** or taken from an **open-source
library** whose licence allows it (see [AGENTS.md → Assets](AGENTS.md#assets)). Sometimes a
change needs an asset before the real one exists. In that case it uses a temporary
placeholder, and the placeholder is listed here until the real asset replaces it.

This rule doesn't cover work done in code or simple edits of existing assets: particle
effects, tints and flashes from shaders, slices, flips and crops of sprites, or sounds that
are pitched, reversed or filtered versions of other sounds.

**Adding a placeholder:** add a row to the right table, with:

- **Name**: the file, plus the frame or cell if it only takes up part of a sheet.
- **Used for**: where it shows up in the game, or the code that uses it.
- **Preview**: a PNG for still art, a GIF for an animation (scaled up, with nearest-neighbour
  filtering), or a link to the sound file. Put previews in [docs/pending_assets/](docs/pending_assets/).
  That folder has a `.gdignore`, so Godot doesn't import them.

**Replacing a placeholder:** drop the real asset in, delete its row and its preview image,
and note where the new asset came from (its licence, or that it's hand made). Sounds get a
line in `assets/sfx/SOURCE.txt`.

## Sprites and animations

| Name | Used for | Preview |
| --- | --- | --- |
| `assets/sprites/tiles/special_tiles.png` frame 8 (`SLICK`) | Slick (icy) floor | ![slick](docs/pending_assets/tile_slick.png) |
| `special_tiles.png` frame 13 (`PASTE`) | Thermal paste that holds whoever steps in | ![paste](docs/pending_assets/tile_paste.png) |
| `assets/sprites/traps/laser_spinner.png` | The laser spinner's post ([LaserSpinner.tscn](src/objects/LaserSpinner.tscn)), drawn by script. The bar itself is drawn in code | ![spinner](docs/pending_assets/trap_laser_spinner.png) |
| `special_tiles.png` frames 102-105 (`POISON`, `POISON_2` on) | Poison, drawn by script: a green puddle whose four frames spread a ripple from its middle (each held three animation frames). The bubbles over it are drawn in code (`SpecialTilesFx`) | ![poison](docs/pending_assets/tile_poison.gif) |
| `assets/sprites/hud/status_icons.png` cell 16 (`StatusBars.Icon.POISON`) | The status icon over the player while they stand on poison, drawn by script: a green drop | ![poison icon](docs/pending_assets/status_poison.png) |
| `special_tiles.png` frames 118-125 (`QUICKSAND`, `QUICKSAND_2`...) | Quicksand, drawn by script: an 8-frame loop of ripples spreading from a sunken middle (columns 126-129 are reserved for it and empty) | ![quicksand](docs/pending_assets/tile_quicksand.gif) |
| `assets/sprites/hud/status_icons.png` cell 17 (`StatusBars.Icon.QUICKSAND`) | Status icon for the bar counting down to going under in quicksand, drawn by script: a head and hands poking out of sand | ![quicksand icon](docs/pending_assets/icon_quicksand.png) |
| `assets/sprites/hud/status_icons.png` cell 18 (`StatusBars.Icon.SKULL`) | The skull over each enemy that has to die to clear its room (`Enemy.show_clear_mark`), and over those enemies in the room creator, drawn by script | ![skull](docs/pending_assets/icon_skull.png) |
| `special_tiles.png` frames 110-111 (`BUMPER`, `BUMPER_LIT`) | Bumper, drawn by script: resting, and lit for a moment after something bounces off it | ![bumper](docs/pending_assets/tile_bumper.png) |
| `assets/sprites/traps/spike_slider.png` | The spike slider's spiked block ([SpikeSlider.tscn](src/objects/SpikeSlider.tscn)), drawn by script. One sprite, never flipped or turned as it changes direction | ![spike slider](docs/pending_assets/trap_spike_slider.png) |
| `special_tiles.png` frames 82-85 (`LAUNCHER_*`) | Arrow launchers, drawn by script: the slot in the wall behind the cell, shooting up, down, left, right. Their arrows reuse the player's arrow sprite (`TrapArrow.tscn`) | ![launcher](docs/pending_assets/tile_arrow_launcher.png) |
| `special_tiles.png` frames 86-101 (`BARS` + side mask) | Metal bars, drawn by script: one piece for each set of sides with bars next door (1 up, 2 right, 4 down, 8 left), with bars along the other sides, so a group shows bars round its outside. Preview: a lone cell, a 2x2 block, an L and a ring | ![metal bars](docs/pending_assets/tile_metal_bars.png) |
| `special_tiles.png` frames 78-81 (`SIMON`, `SIMON_LIT`, `SIMON_WRONG`, `SIMON_DONE`) | Simon says tiles, drawn by script: resting, lit (shown in order, and once stepped on right), stepped on wrongly, all done | ![simon](docs/pending_assets/tile_simon.png) |
| `special_tiles.png` frames 62-77 (`CONVEYOR_*`) | Conveyor belts, drawn by script: up, down, left, right (62-65), then three more scroll frames for each (66-77). The chevrons move 3 px a frame | ![conveyor](docs/pending_assets/tile_conveyor.gif) |
| Troll (no art of its own) | [Troll.tscn](src/enemies/Troll.tscn) uses the goblin's sprites with a gold `self_modulate`. Needs its own sprite set (stand, walk, slash, all four facings) | ![troll](docs/pending_assets/enemy_troll.gif) |
| Orc (no art of its own) | [Orc.tscn](src/enemies/Orc.tscn) uses the goblin's sprites scaled 1.5x (shown on the right, with a goblin on the left). Needs its own sprite set | ![orc](docs/pending_assets/enemy_orc.gif) |
| Warlock (no art of its own) | [Warlock.tscn](src/enemies/Warlock.tscn) uses the wizard's sprites with a green `self_modulate` (see [Caster.gd](src/enemies/Caster.gd)). Needs its own sprite set (stand, walk, shoot) | ![warlock](docs/pending_assets/enemy_warlock.gif) |
| Necromancer (no art of its own) | [Necromancer.tscn](src/enemies/Necromancer.tscn) uses the wizard's sprites with a purple `self_modulate`. Needs its own sprite set | ![necromancer](docs/pending_assets/enemy_necromancer.gif) |
| `assets/sprites/wyrm/wyvern_*.png` (all 16 sheets) | Wyvern ([Wyvern.tscn](src/enemies/Wyvern.tscn)): a red, winged, two-legged dragon drawn as a placeholder, same actions and facings | ![wyvern](docs/pending_assets/enemy_wyvern.png) |
| `assets/sprites/centaur/centaur_*.png` (all 16 sheets) | Cyber Centaur ([Centaur.tscn](src/enemies/Centaur.tscn)): a horse body with an armoured rider holding a halberd, drawn by script as a placeholder. Idle, walk, slash (the clash hit) and slash_kick (turned away, kicking with its hind legs) in all four facings. The preview rows are those actions; the columns face right, left, up and down. | ![centaur](docs/pending_assets/enemy_centaur.png) |
| `assets/sprites/centaur/bucentaur_*.png` (all 20 sheets) | Cyber Bucentaur ([Bucentaur.tscn](src/enemies/Bucentaur.tscn)): a bull body with a horned rider. The centaur's actions plus slash_charge, the lance levelled for its charge | ![bucentaur](docs/pending_assets/enemy_bucentaur.png) |
| `assets/sprites/centaur/taurtaur_*.png` (all 24 sheets) | Cyber Taurtaur ([Taurtaur.tscn](src/enemies/Taurtaur.tscn)): two horse bottoms joined by a shared neck, the top one upside down and facing the other way. Slash is its front-hoof stomp (the group-rush clash), slash_charge is its lunge, slash_kick is the bottom half's hind-leg kick and slash_kick_top the top half's. Its sheets are named by the way the bottom half faces, and it never turns to kick. | ![taurtaur](docs/pending_assets/enemy_taurtaur.png) |
| Spin attack (no art of its own) | The player's charged spin ([Player.gd](src/player/Player.gd) `_start_spin`) holds frame 6 of `jason_*_slash.png` and rotates the whole sprite once. Needs a real spin animation, all four facings | ![spin](docs/pending_assets/player_spin.gif) |
| `assets/sprites/goblin/goblin_*_slash.png` | The goblin's attack ([Goblin.tscn](src/enemies/Goblin.tscn) `slash_*`; Troll and Orc borrow it too). Needs redoing | ![goblin slash](docs/pending_assets/enemy_goblin_slash.gif) |
| `assets/sprites/wizard/wizard_*.png` (stand, walk, shoot) | Every wizard sprite ([Wizard.tscn](src/enemies/Wizard.tscn); Warlock and Necromancer borrow them too). Need redoing | ![wizard](docs/pending_assets/enemy_wizard.gif) |
| `assets/sprites/skelly/skeleton_knight_*.png` (idle, walking, shooting, slashing) | Every boss sprite ([Boss.tscn](src/enemies/Boss.tscn)). Need redoing | ![boss](docs/pending_assets/enemy_boss.gif) |
| `assets/sprites/hud/arrow_count.png` | Icon next to the arrow count on the HUD ([GameCamera.tscn](src/world/GameCamera.tscn) `Hud/Arrows/Icon`) | ![arrow count](docs/pending_assets/hud_arrow_count.png) |
| `assets/sprites/title/stats.png` and `stats_selected.png` | The title screen's **Stats** button ([TitleScreen.tscn](src/ui/menus/TitleScreen.tscn)), made by cutting the S, T and A letters out of `start.png` and recolouring them for the selected state. Needs hand-made art in the same style as the other title buttons | ![stats button](docs/pending_assets/title_stats.png) |
| `assets/sprites/server/server.png` and `server_silver.png` | Server ([Server.tscn](src/enemies/Server.tscn)): a server tower with blinking drive lights, drawn by script as a placeholder (four idle frames). The silver sheet is a premium (floor) server, bright so it stands apart from the dark normal one (top row normal, bottom row silver). The light on its cap is drawn in code in the boost's colour | ![server](docs/pending_assets/enemy_server.png) |
| `status_icons.png` cell 14 (`Icon.ATTACK_UP`) | Status-bar icon over an enemy under a server's attack boost: the attack-down sword with a green up arrow, edited by script | ![attack up icon](docs/pending_assets/icon_attack_up.png) |
| `status_icons.png` cell 15 (`Icon.DEFENSE_UP`) | Status-bar icon over an enemy under a server's defense boost: the defense-down shield with its arrows flipped up and turned green, edited by script | ![defense up icon](docs/pending_assets/icon_defense_up.png) |
| `assets/sprites/hud/item_lucky_cat.png` | Lucky cat shop item and item-bar icon ([Items.gd](src/items/Items.gd)): a beckoning cat with a gold bell, drawn by script | ![lucky cat](docs/pending_assets/item_lucky_cat.png) |
| `assets/sprites/hud/item_ram_stick.png` | Ram stick shop item and item-bar icon: a green memory module with gold contacts, drawn by script | ![ram stick](docs/pending_assets/item_ram_stick.png) |
| `assets/sprites/hud/item_preowned_mace.png` | Preowned mace shop item and item-bar icon: a rusty spiked mace, drawn by script | ![preowned mace](docs/pending_assets/item_preowned_mace.png) |
| `assets/sprites/hud/item_broken_watch.png` | Broken watch shop item and item-bar icon: a gold pocket watch with a cracked face, drawn by script | ![broken watch](docs/pending_assets/item_broken_watch.png) |
| `assets/sprites/secondary/wizard_staff.png` | Wizard staff's shop icon and HUD indicator ([Secondaries.gd](src/items/Secondaries.gd)): a purple-tipped staff, drawn by script | ![wizard staff](docs/pending_assets/secondary_wizard_staff.png) |
| `assets/sprites/secondary/rock_catapult.png` | Catapult's shop icon, HUD indicator and rock sprite ([Rock.tscn](src/projectiles/Rock.tscn)): a tiny wooden catapult, drawn by script | ![rock catapult](docs/pending_assets/secondary_rock_catapult.png) |
| `assets/sprites/secondary/axe_arm.png` | Axe arm's shop icon, HUD indicator and boomerang sprite ([Axe.tscn](src/projectiles/Axe.tscn)): a small double-headed axe, drawn by script | ![axe arm](docs/pending_assets/secondary_axe_arm.png) |
| `assets/sprites/secondary/magic_blast.png` | Wizard staff's purple projectile ([MagicBlast.tscn](src/projectiles/MagicBlast.tscn)): a violet orb with a bright centre, drawn by script | ![magic blast](docs/pending_assets/magic_blast.png) |
| `assets/sprites/slime/rocket_slime.png` | Rocket slime ([RocketSlime.tscn](src/enemies/RocketSlime.tscn), frames in [RocketSlimeFrames.tres](src/enemies/RocketSlimeFrames.tres)): an orange slime with a grey and red missile launcher strapped to its back, drawn by script. Idle (2), walk (4) and shoot (5: squash down, launch with a flash, settle) facing right; the bottom row is the same flipped for left. Up and down reuse them | ![rocket slime](docs/pending_assets/enemy_rocket_slime.gif) |
| `assets/sprites/slime/tank_slime.png` | Tank slime ([TankSlime.tscn](src/enemies/TankSlime.tscn), frames in [TankSlimeFrames.tres](src/enemies/TankSlimeFrames.tres)): the slime under a glass canopy on a futuristic hover tank with a cannon, a missile rack and a lever, drawn by script. Idle (2), walk (2) and shoot (5: cannon glows, charge frame, fire with recoil and flash, settle); bottom row flipped for left | ![tank slime](docs/pending_assets/enemy_tank_slime.gif) |
| `assets/sprites/projectiles/rocket_missile.png` | A rocket slime's missile ([RocketMissile.tscn](src/enemies/RocketMissile.tscn)), pointing down with a flickering flame (2 frames), drawn by script. The reticle under it is drawn in code | ![rocket missile](docs/pending_assets/rocket_missile.gif) |
| `assets/sprites/projectiles/tank_missile.png` | A tank slime's missile ([TankMissile.tscn](src/projectiles/TankMissile.tscn)), pointing right with a flickering flame (2 frames), drawn by script | ![tank missile](docs/pending_assets/tank_missile.gif) |
| `assets/sprites/projectiles/explosion.png` | Where either slime's missile goes off ([Explosion.gd](src/effects/Explosion.gd), frames in [ExplosionFrames.tres](src/effects/ExplosionFrames.tres)): 4 frames, drawn by script | ![explosion](docs/pending_assets/explosion.gif) |

## Sound effects

All of these were synthesized by script for this project, so none of them is hand made or
from a library.

| Name | Used for | Preview |
| --- | --- | --- |
| `rocket_launch.wav` | A rocket slime launching a missile ([RocketSlime.tscn](src/enemies/RocketSlime.tscn)) | [assets/sfx/rocket_launch.wav](assets/sfx/rocket_launch.wav) |
| `missile_whistle.wav` | A rocket slime's missile starting to fall onto its reticle ([RocketMissile.gd](src/enemies/RocketMissile.gd)) | [assets/sfx/missile_whistle.wav](assets/sfx/missile_whistle.wav) |
| `missile_blast.wav` | Either slime's missile going off (RocketMissile.gd, [TankMissile.gd](src/projectiles/TankMissile.gd)) | [assets/sfx/missile_blast.wav](assets/sfx/missile_blast.wav) |
| `tank_charge.wav` | A tank slime's cannon charging ([TankSlime.tscn](src/enemies/TankSlime.tscn)) | [assets/sfx/tank_charge.wav](assets/sfx/tank_charge.wav) |
| `tank_fire.wav` | A tank slime firing | [assets/sfx/tank_fire.wav](assets/sfx/tank_fire.wav) |
| `slime_hit.wav` | A slime being hit ([Slime.gd](src/enemies/Slime.gd)) | [assets/sfx/slime_hit.wav](assets/sfx/slime_hit.wav) |
| `slime_death.wav` | A slime dying | [assets/sfx/slime_death.wav](assets/sfx/slime_death.wav) |
| `twinkle.wav` | An enemy's "about to strike" twinkle, and traps going live ([Juice.gd](src/autoload/Juice.gd)); also the metal detector finding a key room ([ItemBar.gd](src/ui/hud/ItemBar.gd)) | [assets/sfx/twinkle.wav](assets/sfx/twinkle.wav) |
| `tile_speed_up.wav` | Stepping onto a speed tile ([Player.gd](src/player/Player.gd)) | [assets/sfx/tile_speed_up.wav](assets/sfx/tile_speed_up.wav) |
| `tile_slow_down.wav` | Stepping onto a slow tile | [assets/sfx/tile_slow_down.wav](assets/sfx/tile_slow_down.wav) |
| `paste_stick.wav` | Thermal paste first catching someone ([SpecialTiles.gd](src/world/SpecialTiles.gd)) | [assets/sfx/paste_stick.wav](assets/sfx/paste_stick.wav) |
| `paste_stretch.wav` | Someone pulling against paste | [assets/sfx/paste_stretch.wav](assets/sfx/paste_stretch.wav) |
| `paste_snap.wav` | Paste snapping someone back | [assets/sfx/paste_snap.wav](assets/sfx/paste_snap.wav) |
| `server_hit.wav` | A server being hit ([Server.gd](src/enemies/Server.gd)) | [assets/sfx/server_hit.wav](assets/sfx/server_hit.wav) |
| `server_break.wav` | A server breaking | [assets/sfx/server_break.wav](assets/sfx/server_break.wav) |
| `server_alert.wav` | The floor server banner as a floor starts ([FloorBanner.gd](src/ui/hud/FloorBanner.gd)) | [assets/sfx/server_alert.wav](assets/sfx/server_alert.wav) |
| `dialogue_blip.wav` | The blip as a dialogue box types its text out, every few letters ([DialogueBox.gd](src/ui/DialogueBox.gd)); first used for the merchant's greeting | [assets/sfx/dialogue_blip.wav](assets/sfx/dialogue_blip.wav) |
| `clank_bad.wav`, reused for the item bar | Pressing use on an item that would do nothing, or on an empty box ([ItemBar.gd](src/ui/hud/ItemBar.gd) `REFUSED_SOUND`, pitched up 1.6x like the jammed bow's click), and a purchase the shop refuses ([ShopMenu.gd](src/ui/menus/ShopMenu.gd)). The sound itself is final for blocked swings; the item bar needs a sound of its own | [assets/sfx/clank_bad.wav](assets/sfx/clank_bad.wav) |
| `coin_bad.wav`, reused for the shop | Buying something from the merchant ([ShopMenu.gd](src/ui/menus/ShopMenu.gd) via `Juice.coin_stolen_sound`). It's the final sound for a troll stealing coins; the shop needs a purchase sound of its own | [assets/sfx/coin_bad.wav](assets/sfx/coin_bad.wav) |

## Music

None at the moment.

## Fonts

None at the moment.

## Source not verified

These aren't known to be placeholders, but nobody has recorded where they came from or
under what licence. Confirm the source and licence (and record them next to the asset), or
replace the asset.

| Name | Used for | Preview |
| --- | --- | --- |
| `assets/fonts/8-BIT WONDER.TTF` | Every menu and HUD label (Boot, PauseMenu, OptionsPanel and GameCamera scenes; ShopMenu and the button prompts draw with it too) | [assets/fonts/8-BIT WONDER.TTF](<assets/fonts/8-BIT WONDER.TTF>) |
