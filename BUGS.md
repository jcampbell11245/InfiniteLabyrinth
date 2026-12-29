# Bugs

## Open

## Fixed

- Leaving a room while a Simon says tile was lit left it glowing in the void beside the next
  room. A lit tile's glow is drawn above the cave's darkness, and the tiles stop updating once
  the player leaves, so nothing put it out. Leaving now does (`SpecialTiles._hide_simon_glows`).
- Falling after walking along the top of an inner wall or stalagmite put the player back
  inside it. Pressed against it their feet are a pixel or two inside its square, so that
  square was remembered as the last safe floor. The square is now picked by the middle of
  their collision box, and is never one with a wall or rock on it (`Room.is_safe_ground`).
- Servers could be hit through walls. A server is tall enough that its top reaches nearly to
  the far side of a wall above it, so a sword, spin or shot on the other side touched it, and
  blasts didn't look for walls at all. A hit now needs a clear way along the floor to the
  server's base (`Server._reached_by`).
- The player could walk past a pit by hugging the wall above or below it. A pit's collision
  stops short of its edges so the ledge drawn there can be stood on, but it did so against
  walls too, leaving a strip as deep as the player's feet. The same strip ran above and below
  inner walls, stalagmites and metal bars. Only sides facing floor or an open doorway keep
  their ledge now (`Room._has_ledge`).
- Jon12, Gavin13 and Gavin17 had switches but never locked: nothing was set to clear them. They
  now stay locked until every switch is hit.
- Two tests (the cannon missile's and the ram stick's parry windows) failed when the
  developer's save was past floor 1. Tests started on the save's floor, and the parry window
  narrows floor by floor. The test runner now starts every test on floor 1.
- Wizards' staff swipes twinkled at the end of the swing instead of before it. The swipe
  borrows the cast animation, whose swing starts a frame before the fireball comes out, so
  the windup hold froze it mid-swing. It now holds and twinkles with the staff raised, the
  twinkle on the staff's tip, and swings as the parry window closes
  (`RangedEnemy.SWIPE_FRAMES`).
- Falling (or sinking in quicksand) in a room before standing on any safe floor there put the
  player back in the room before, on the wrong side of a door that may have locked. A room
  whose floor is all quicksand, cracked floor or other traps did it every time. They now come
  back up in the room they fell in, on the nearest floor to where they came in that will hold
  them (`Player._respawn_position`, `Room.landing_near`).
- Walking along a wall below (or beside) a slow or speed tile didn't slow or speed the player
  up: their feet sit about 2 px below their collision box, so pressed against the wall they
  were inside the wall's square, off the tile. The tile they're over the edge of now counts
  for every tile lookup (`SpecialTiles.frame_under`, through `_edge_cell`, which belts already
  used), so poison and ice along a wall reach them too, and enemies the same way.
- Coins (and other loot) flying to the player sometimes circled them for seconds before
  drifting in. Homing had no top speed and turned a fixed share of the angle each frame while
  keeping its speed, so a fast coin that stepped past the 6 px collect radius in one frame
  swung round at full speed and missed again. Homing now caps speed (`pickup_max_speed`),
  bleeds off sideways speed as it turns (`pickup_turn_rate`, per second, so it no longer
  depends on frame rate) and collects anything whose movement that frame passes the player
  (`Homing`). Troll-stolen coins and chest pickups use the same steering.
- A teleporter could pull the player in when their feet weren't quite on it: it took feet
  up to 5 px outside its square on every side, and feet are only a pixel or two deep, so
  walking past just above or below one went through. It now takes feet only once their
  middle is on the square, or up to 2 px to either side (where the feet stick out).
- Conveyor belts that turned beside an inner wall pinned the player on the wall's corner:
  their feet reached the turning square while their 21 px collision box still hung over the
  wall, so the new way pushed them straight into it. Carried onto a turn, whoever's on the belt
  now goes on across the turning square to its middle line before going the new way: one
  clean right angle, clear of the walls (`SpecialTiles._centre_on_belt`). Only a belt carrying
  them there does that: walking onto a belt leaves them where they stepped.
- Pressed against a wall (the room's or an inner one), the player could stand and walk on a
  belt running along it without being carried: their feet sat a pixel or two inside the
  wall's square, off every belt. The belt square they're over the edge of now carries them
  (`SpecialTiles._belt_cell`). Holding a direction into a wall beside a belt no longer stops
  the belt either: it slides them along the wall.
- The room creator's play-test only started the player on plain floor, so a room whose left
  side was all belts (or ice) put them somewhere walled off, such as inside a cage in the
  middle. It can now start them on conveyors, slick, slow or speed tiles too
  (`RoomDesign.SPAWN_GROUND`), never on tiles that hurt, trap or teleport.
- Parrying the fireball of a wyrm or wyvern with a goblin pilot logged "Can't change this
  state while flushing queries" (Wyrm.gd `_end_attack`). Handing the last hit to the pilot
  ends the attack from inside the sword's physics callback, where Godot refuses to switch
  the bite's hitbox off. It is now switched off deferred.
- Held items vanished from the item bar the moment the player died, while the Game Over card
  was still showing. They're still lost on death, but now only once the card has been shown
  (`GameOver` calls `Game.discard_items`).

- A goblin pilot riding a wyrm or wyvern was still treated as standing on the floor: a
  conveyor belt under it carried it off its seat (it snapped back each frame), and spikes,
  shocks, quicksand or crumbling floor under the dragon could hurt or drop it. A pilot now
  counts as flying while its mount does, so floor tiles leave it alone like the dragon.
- An arrow shot left or right while standing right under a wall (the top wall, or the
  underside of an inner wall) broke the moment it appeared: it spawned at the player's
  origin, above their feet and inside the wall's art, and any wall its hitbox touched broke
  it. Every shot, the enemies' included, now breaks only on a wall its front runs into, so
  shots fly along walls; one fired from inside a wall's art runs along it from where it was
  fired, checking for walls at floor level, and still breaks on the next wall in its way.
- A goblin, knight or centaur given a small detection radius in the room creator still saw
  the player from much further away: each also had a fixed detection area in its scene, and
  either one was enough. The goblin's reached about 128 px ahead, and orcs scale it to about
  190 px. Those areas are gone, so the radius drawn in the room creator is now the only
  thing that decides how far they see (still never behind them).
- A staff shot did less damage to one enemy than an arrow: the first blast started the enemy's
  flicker, so the other two were swallowed. Blasts from one volley now share an id and add
  their damage without restarting the flicker, while still running each enemy's own
  `take_damage` rules; later shots still respect the flicker.
- A catapult rock that landed straight on an enemy damaged it twice: its arrow hitbox dealt
  contact damage and its blast dealt the same again. The rock now leaves damage to the blast.
- Throwing the axe arm downwards broke it on the player's own feet: it spawned overlapping
  the thrower, and its hitbox treated the player's body like a wall. The axe now recognises
  the player itself as its owner, so it flies in all four directions.
- The Secondaries tab showed **Equip** on the weapon already equipped. That row now reads
  **Equipped**.
- The bow's icon was larger than the other icons on the Secondaries tab: it reuses the HUD's
  20 px arrow while the three bought weapons use 16 px art. Only the shop's secondary rows
  now fit that icon into the same 16 px box, so the HUD and other tabs are unchanged.
- Tests that pressed ranged_attack fired the weapon equipped in the developer's save, so a
  save with the staff or catapult selected made arrow tests fail. The test runner now starts
  every test with the bow before each test sets the weapon it needs.
- The shop's E button sat just past the panel's right border once the Secondaries tab was
  added. The tab row now gives back a little padding and gap until its glyphs, tabs and
  titles fit inside the panel, keeping the same layout on keyboard and pads.
- The catapult's blast did nothing in play. Player shots are parented to Overworld, but the
  rock looked for enemies among its parent's children, so it never found any; it also used a
  28 px radius, too small to reach the next square. It now finds enemies through their group
  in the player's current room and hits the impact square and all eight neighbours.
- The Secondaries tab overlapped the coin total drawn in the shop's top right. That total is
  redundant with the HUD counter, so the shop no longer draws it; row prices and the HUD
  counter stay.
- Only the bow spent arrows: the staff, catapult and axe cost none. All four now take one
  arrow from the same supply when they fire, with a three-blast staff fan costing one arrow.
- Two secondary icons showed in the HUD, one of them stuck on the bow. The extra node is
  gone; the single icon beside the arrow counter now follows the equipped weapon.
- Wizard staff blasts were red because they were recoloured fireball frames. They now use a
  purple orb sprite.
- Player projectiles broke on the invisible door blockers that keep enemies under the arch,
  so shots stopped in hallways. Player shots now pass those blocks; enemy shots still break
  on them.
- Knights could turn round and hit the player who rolled through their red attack. A hit
  from behind only dazed the knight before its strike or once it froze in end lag. Hit in
  the follow-through between the two, it took an ordinary hit, and its counter-attack turned
  it to face the player and swing. The follow-through now counts as recovery
  (`MeleeEnemy._in_rollable_recovery`), so a hit from behind there dazes it too.
- Knights' slashes hit the player from further off than the slash showed. Their hitbox was
  one box for every facing, grown at load time until it reached wherever the player's sword
  could reach the knight from. That put it about 3 px past the slash art to the sides, about
  15 px past it facing up and about 10 px past it facing down, and wider than the art too.
  Each facing now gets its own box, traced round the slash art (`MeleeEnemy.slash_boxes`),
  and `Tuning.slash_art_inset` (2 px) is taken off its far edge and sides.
- Rooms with more than one wizard log "The object does not have any 'meta' values with the
  key 'last_wizard_caster'" until one of them casts. The turn-taking check read the room's
  last caster with `get_meta(key, null)`, and Godot treats a null default as no default. It
  now checks `has_meta` first.
- Pressing F1 after dying in a room creator play-test logs "Invalid access to property or key
  'process_frame' on a base object of type 'null instance'". The level timer's fatal
  countdown waited a frame at a time with `get_tree()`, and leaving the game took the timer
  out of the tree mid-wait. It now stops if it's no longer in the tree.
- Running the tests (`tools/check.sh`) wipes the developer's save file. One test cleared
  progress in memory with saving switched off, then switched it back on without restoring
  anything, and a later test that saves (a game over) wrote the cleared progress and full
  volumes to `user://save.cfg`. The test runner now never writes the save file and puts
  SaveData back to what it loaded after every test, and the test restores what it changes.
  It also reloads `Bindings` and reapplies the InputMap, so a test that fails before its own
  cleanup cannot leak bindings into later tests.
- Leaving the Controls page with the mouse or Android go-back, or pressing Reset during a
  capture, left the capture running: the next keypress rebound the action with no visible
  feedback, and the menus ignored keys until then. Captures now stop whenever the page hides,
  on Reset and through the host's Back path.
- A Controls capture accepted input from the other column: a pad press during a key capture
  rebound the pad button, and a key press during a pad capture rebound the key. Each capture
  now ignores the other device, apart from the shared Escape and B cancels.
- A conflict with a fixed alternate said the key was `USED BY` an action whose row does not
  show that key, which made the message confusing. Fixed alternates are now described as
  `RESERVED FOR` the action holding them. The check follows the action that actually owns the
  key, so J says `USED BY SWORD` while Sword's row shows J, and `RESERVED FOR SELECT` once
  Sword moves away.
- F1 and F2 could be bound to a game action even though the room creator and debug menu read
  them directly, so rolling could also open the debug menu in a debug build. The Controls page
  now refuses them with a reserved-key message, and saved values using them fall back to the
  default key.
- Rebuilding the InputMap kept an unused `used_buttons` map whose duplicate guard never ran.
  Actions have no fixed pad buttons, so the dead guard is gone.
- A controller-only player could get stuck capturing a bind: B was treated as a new button
  press instead of cancel. Escape and B now cancel a capture in both the title and pause
  menus without closing the options screen.
- Once Pause was moved off Escape, Escape always cancelled a capture, so it could only be
  restored through RESET TO DEFAULTS. A Pause key capture now treats a quick tap of Escape as
  the binding, with a hold cancelling like B; other captures still cancel on Escape at once.
- Rebinding rebuilt joypad events with device 0, so gameplay ignored a second controller or
  one that reconnected with a new id. Rebuilt button and axis events now use device -1, like
  the defaults in project.godot.
- A new key could collide with another action's fixed alternate - for example, binding Sword
  to X would also fire Bow - because duplicate checks only looked at replaceable keys. Fixed
  alternates are now reserved. J stays shared, but only by Sword and Select, which already
  use it together; after Sword moved away it was wrongly free for every action.
- The Controls page's key and pad labels used a colon, and its caption used a hyphen. Neither
  glyph is in 8-BIT WONDER, so Godot drew them - and everything after them - with a fallback
  font at half-pixel offsets, leaving grey antialiased edges. The prefixes and hyphen are
  gone, so the labels stay pixel-perfect.
- The Controls page's status caption overlapped the last bind row. The row container grew
  past its authored height to fit the buttons, so the caption is now lower in a taller
  dialog with clear gaps above and below it.
- The Controls page opened off-screen in the bottom-right corner. Its instanced root was
  anchored to the options panel's bottom-right while keeping its own 704x396 size, so the
  dialog started outside the window. It now fills the options panel from its top-left.
- The boss can move through walls and clip out of bounds. The boss only collided with
  physics layer 1, but the wall tiles on the Top and TopWalls layers are on layer 9; it now
  collides with walls and pits like the other enemies.
- The knight's sprite can render underneath the top wall sprite. The side walls are drawn
  over everything next to them, and the knight's sprite is about three times wider than its
  feet, so it could stand half inside the wall art. Knights now keep 22 px from the side walls
  (`side_wall_margin` on Enemy).
- Blood splatters can appear on pit tiles and wall tiles. Splat pieces that would land off the
  9x9 floor or over a pitfall are now dropped (`Room.is_floor_at`).
- The player can get stuck while walking through a side door. Brushing the door frame zeroed
  the auto-walk's velocity and nothing reset it. The auto-walk now sets its velocity every
  frame and steers the player onto the middle of the doorway; the door is also picked from
  which side of the room the player is on rather than which way they were moving.
- The player can walk through the lower side walls of the boss room. Most of its side-wall
  cells held plain floor tiles, so only enemies (which also collide with the wall overlays)
  were stopped; they now use the same solid wall tiles as the start room.
- Knights can walk into an open top doorway and disappear under its arch. Doors open while
  knights are still alive in switch rooms, and nothing but the lock tiles kept enemies out of
  doorways. Every doorway now has a blocker on the top-tiles layer, which enemies collide
  with and the player doesn't.
- Knights' horns clip under the top wall. The top wall's cells were on the Top layer, which
  draws over every character so they can pass behind the side and bottom walls. They now
  sit on layers below everything on the floor (TopBack, plus TopArch for the top door's
  column); the arch is raised over the player only while they walk through a top door.
- The music resumes for a split second after the game over card. The music only paused with
  the game, so it played again when the card unpaused the tree to open the upgrade menu. It
  is now stopped on death (`Music.stop_all`) and the next floor starts it again.
