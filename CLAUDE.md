# Sabot Simulator

A standalone Windows game (.exe) for driving Sabot, a four-legged walking howitzer robot that Tejwant designed in Fusion. Walk it around a sandbox, shoot gel pellets at targets, or swap the cannon for a gripper arm.

Tejwant does the hardware and the direction. You write the code. Explain what changed in plain words, and give him something to run after every milestone.

## Priorities, in this order

1. **The simulation:** Sabot walking, aiming and moving believably.
2. **Decent physics:** things fall, roll, stack, swing and break the way you expect.
3. **A very expansive sandbox with lots to do.** This is the heart of the game, not a test room.
4. Looks, HUD options and extras.

**Android is last. Do not start the port, or spend time preparing for it, until Tejwant says he is ready and asks for it.** Do not suggest it either. If a choice helps the PC sandbox but hurts Android, pick the PC sandbox.

## Already here and tested

| Path | What it is |
|---|---|
| `models/sabot_camo.glb`, `sabot_redwhite.glb` | Both skins, same node names. Each holds the cannon AND the arm |
| `data/rig.json` | Leg geometry, joint limits, arm limits, from the CAD |
| `scripts/leg_ik.gd` | Leg IK. Scene-free on purpose: it will be ported to C++ for the real robot. Keep it that way |
| `scripts/sabot_rig.gd` | Loads a skin, sets feet, gun, arm, attachment |
| `scripts/gait.gd` | Live walking for any stick direction, turning included. Scene-free, like the IK |
| `scenes/walk_test.tscn` | Bare scene to try the walk. Already exported as `build/SabotWalkTest.exe` |
| `tests/test_gait.gd` | Checks the walking rules in 24 directions plus random reversals. Run after touching the gait |
| `scenes/sandbox.tscn`, `scripts/sandbox.gd` | **The game.** `Sandbox.ZONES` is the list of zones: one line adds one to the map, fast travel and resets |
| `scripts/zone.gd`, `scripts/zones/` | Base for zones (building blocks, objects, reset, status line, A button) and the zones themselves |
| `scripts/game_menu.gd`, `scores.gd` | Pause menu with its own controller handling (Godot does not link A to "press"), sound page; best results in `user://scores.json` |
| `scenes/yard_test.tscn` | The older test yard. Several tests still drive it |
| `scripts/sabot_body.gd` | His colliders, plus ground heights and wall distances for the gait |
| `scripts/sabot_player.gd` | Driver input, walk and fire modes, chase and Sense cameras |
| `scripts/sabot_gun.gd`, `ballistics.gd`, `data/tuning.json` | Wheels, gels, marks, landing prediction, and all their numbers |
| `scripts/hud.gd` | The approved HUD, each part drawn in its own rectangle. The feet and twist picture is the real model from above: he found a drawn diagram too basic |
| `scripts/hud_layout.gd`, `hud_editor.gd` | **HUD styles and layouts** (v0.12): a style is a line in `SabotHud.STYLES` (colors) and one in `HudLayout.STYLES` (what shows, where). Parts are drawn at `_base()` size and scaled. His own layouts are in `user://hud_layout.json`; the editor opens from Settings > HUD |
| `scripts/menu_row.gd`, `menu_side.gd` | Look of a menu line ("Name: value" is split, on and off become a switch), and the map beside the first page |
| `tests/test_hud.gd` | Parts 0 to 2: styles, moving parts by controller and by mouse, saving and damaged files |
| `scripts/world_look.gd`, `shaders/` | **World styles**: one entry in `WorldLook.STYLES` is a complete style. Give every new world object its material with `WorldLook.paint()`, or it will not follow the style |
| `scripts/settings.gd` | Saved choices (`user://settings.json`). `Sandbox.CONTROLS` fills the help page: keep it up to date |
| `scripts/props.gd`, `prop_body.gd`, `debris.gd` | Table of materials and loose objects, how they sound and break, capped fading pieces |
| `scripts/machines.gd`, `machine.gd`, `plate.gd` | Things with joints: steel plate, swinging target, wrecking ball, seesaw |
| `scripts/hit_sounds.gd`, `source/sounds/make_hits.py` | Impact sounds per material, and the script that made the new ones |
| `source/installer/` | **The setup program** he asked for: raise `config/version` in `project.godot`, then `bash source/installer/build.sh` gives `build/SabotSimulator_Setup_v<version>.exe` (Inno Setup, per user, no administrator). `make_icon.gd` and `pack_icon.py` make the icon from the model. Never change the `AppId`. Not signed, so Windows SmartScreen warns on other PCs |
| `README.md`, `docs/screenshots/` | The GitHub page. Update its controls table with `Sandbox.CONTROLS`, and its pictures when the look changes. `docs/.gdignore` keeps them out of the game |
| `tests/run_all.sh` | Runs every test side by side, under a minute. Run after any change |
| `tests/test_aim.gd`, `test_gun.gd` | Fire stance rules; gels, marker accuracy and firing rules |
| `tests/test_zones.gd` | Scoring, rebuilding stacks, and a driver that walks the whole course |
| `tests/test_menu.gd` | Drives the menu with controller events, sound settings, how far shot objects fly |
| `tests/test_physics.gd` | Stacks, breaking, joints, 500 objects |
| `tests/test_terrain.gd`, `test_yard.gd` | Walking rules on ramps, stairs, rubble, gaps, walls and ledges; the real yard with physics |
| `tests/test_rig.gd` | Run after touching the rig: `godot --headless --path . -s tests/test_rig.gd` |
| `scripts/arm_ik.gd` | Arm IK and claw opening. Scene-free, like the leg IK |
| `scripts/sabot_arm.gd`, `holder.gd` | Driving the arm, what it may touch, gripping and carrying |
| `scripts/lever.gd`, `push_button.gd`, `crane.gd`, `zones/workshop_zone.gd` | Things the claw operates, and the workshop benches |
| `scripts/zones/terrain_zone.gd` | Hills from one height function `high(x, z)`, craters, mud (`player.slow`), gravel, curling on ice, flag run |
| `scripts/zones/city_zone.gd`, `blast.gd` | Ruined houses from the `HOUSES` table, cars, exploding barrels, timed sweep |
| `scripts/zones/park_zone.gd`, `flap.gd`, `fan.gd` | Machines set off by red plates, each a "station" with its own reset. Hinged panels, wind |
| `tests/test_places.gd` | Parts 0 to 5: flags in both feels, ice and mud, city, machines, bridge |
| `scripts/zones/district_zone.gd` | **Big city**, the battle district (v0.14): a ruined city, about 25 x 27 m. `NODES` (crossings) and `ROADS` (from, to, kind, corners to round off) are the whole street plan; blocks, pavements, buildings, markings and the tanks' routes follow from it. The ring road comes first, in order. `SPECIAL` holds the plaza, park, yards, deck and tower |
| `scripts/ruins.gd` | Ruined buildings (one line in `HOUSES` each), rubble heaps, bare trees. Each is made once and shared by all copies |
| `textures/`, `shaders/real.gdshader`, `sky_real`, `dust` | **Realistic style** (v0.14): CC0 pictures from Poly Haven. `WorldLook.SURFACES` says which one goes on what; `paint(..., what)` picks it (road, wall, concrete, pavement, sand, rubble) |
| `scripts/battle.gd`, `tank.gd` | Missions (`MISSIONS`), difficulty (`LEVELS`), tank types (`Tank.KINDS`), shells, armor. A tank without a battle is a practice target from the spawn menu |
| `tests/test_battle.gd` | Parts 0 to 4: streets, damage, a whole mission, armor and repair, the other missions; also the v0.13 fixes |
| `scripts/catalog.gd`, `built.gd` | **Spawn menu list**: one line in `GROUPS` and a case in `make()` adds a thing. Loose objects appear by themselves. `act` = what a link sets off |
| `scripts/builder.gd`, `builder_hud.gd` | Build mode, links, five layout slots in `user://layouts/`. What he built is kept in `current.json` |
| `scripts/parts_grid.gd` | All parts of build mode on one screen with pictures, filled from the catalog (he did not want to step through them one by one). Opens with build mode, D-pad left or right, or Tab |
| `scripts/world_rules.gd` | Wind, and `pace()`: how much soft gravity slows knocks. The physics panel is a page in `game_menu.gd` |
| `tests/test_build.gd` | Parts 0 to 3: building by controller, every catalog thing, physics panel, crosshair |
| `tests/test_arm.gd` | Parts 0 to 3: arm against the CAD, sitting and stacking, sorting and cameras, levers and crane |
| `scripts/sound.gd`, `shot_sound.gd`, `robot_sound.gd` | Sound settings and channels, the layered shot, motors, steps and servos |
| `sounds/` | Shot layers, motors, servos, steps, splats, hits, menu |
| `reference/look_1..3.png` | The approved layout and HUD. The robot in them is a stand-in, and the white world is replaced by the styles below |
| `reference/style_pencil.png`, `style_grey.png`, `style_dark.png`, `look_realistic.png` | The approved world styles, and his photo for the realistic one (`look_realistic.png` is on his disk only, never commit it: the repo is meant to be public) |
| `reference/walking_code_from_render.py` | The gait he liked, in Python. `gait.gd` already replaces it. Kept for reference |

Do not edit the exports in `source/` by hand.

## Making changes easy later

He will want new skins, objects, zones and CAD updates. Build for that:

- **Skins** are a list in one place (`SabotRig.SKINS`), and Settings fills its menu from that list. A color-only skin should be a set of material colors applied to an existing model, not a new model file.
- Same idea for sandbox objects, zones, world styles and HUD variants: one list or folder each, and adding an entry is enough to make it appear in the menus.
- **CAD changed?** Run `source/exp.py` inside Fusion, then `source/converter/build_models.py camo` and `redwhite`. If a joint moved, also update the pivots in that script and `data/rig.json`. If parts were added or removed in the camo file, `groups.json` needs updating too. Then run both tests.
- Use Git from the first day. Commit at every working step and tag every version he plays, so any change can be undone.

## Setup

- Godot 4.8 standard build (not .NET), plus its Windows export templates. GDScript, Jolt physics, Forward+.
- His PC: Ryzen 5 7600X, RX 7800 XT, Windows, Xbox One controller. Target 60 fps or better at his native resolution with both views rendering.

## Scale and axes

- **1 unit = 10 cm.** Gravity is therefore 98.1. Small-object physics is unreliable at true scale, so keep this. Show real units (m, m/s) in the UI. True gravity looked sped up to Tejwant, so he picked **Floaty**, 20 percent of true gravity, as the default (`GRAVITY` in `yard_test.gd`). Shots use the same gravity, so the marker and the world agree.
- Forward is -Z, up is +Y. Feet rest at y = -0.017 in the CAD pose, so lift the robot by 0.017.
- Leg names come from the CAD, viewed from the front: **"FL" is on Sabot's own RIGHT**. Use `robot_side` in `rig.json` for left/right logic and UI labels.

## Controls (Xbox One, with keyboard and mouse fallback)

| Input | Walk | Fire mode | Arm mode |
|---|---|---|---|
| Left stick | Walk in any direction, diagonals included | Locked, feet planted | Reach in/out, swivel base |
| Right stick X | Rotate | Body twist | Wrist |
| Right stick Y | Camera tilt | Gun elevation | Raise/lower |
| LB (press once) | Enter fire or arm mode | Back to walk | Stand up, tuck the arm |
| RT | - | Half pull spins the wheels, full pull fires | Close claw |
| LT | - | - | Open claw |
| Y | Swap main view and inset | same | same |
| Right stick click | Toggle free cam | same | same |
| D-pad up/down | Zoom | same | same |
| Menu | Pause and settings | same | same |

Provide a sandbox reset in the pause menu and on D-pad left.

**Free cam** (working in `walk_test.gd`, carry it over): while on, the right stick orbits the bot instead of turning or aiming, and the left stick still works. Turning it off glides the camera back behind him. In fire mode, hold the last aim.

**The stick is linear.** A slight push gives small, slow steps. Stride and speed both grow linearly to the maximum at full stick. Only add a small dead zone, rescaled so motion starts from zero.

## Omnidirectional walking (left stick): built and tested

`SabotGait.update(dt, stick, turn)` takes the stick as one 2D vector (x right, y forward) and gives back `body_transform()` and world positions in `feet`. Use `SabotGait.shape()` for the dead zone.

- Stick angle is the direction of travel, distance pushed is the speed. Any angle, no snapping. The hull keeps its heading unless the right stick turns it.
- A foot in the air aims for where its home spot will be half a stance after landing, following the planned speed ramp, then locks on touchdown.
- Walking and turning share one step budget, so doing both flat out slows him down (to about half speed at worst).
- `set_feel("real")`: 10.6 cm/s, about 1 cm lift, servos peak near 430 deg/s, the no-load rating of an MG996R at 6 V. `set_feel("arcade")`: 17 cm/s, about 760 deg/s, which the real servos cannot do. He picked both speeds, so keep them.
- `gait.ground` is a callable `(x, z) -> height` and `gait.hull` gives wall distances. He tilts and lifts the body to match, shortens or shifts steps to find a foothold, glides along edges he cannot climb, and stops when pushed straight at them. He must always be able to walk away from an edge (`test_yard.gd` checks it). He crouches up to 3.6 cm under low ceilings (`gait.ceiling`), and planted feet ride up and down with moving ground. Flat-ground walking is unchanged from the version he approved.

## Walking rules (he has corrected these before)

- Never two feet of the same side in the air. Only opposite corners may lift together.
- Never step in place. No stick input means no stepping. Turning in place is fine.
- A planted foot must not slide.
- Feet land on the real ground height: ramps, stairs, rubble. Tilt the body to match, smoothly.
- If a foot cannot reach within the joint limits, shorten the stride rather than cheat.

## Fire mode

- Sabot plants, and the camera glides in behind and slightly above the gun.
- Right stick X twists the hull over planted feet. The joint limits allow **27.5 degrees** either way in the CAD stance.
- From about 80 percent of that, the feet re-step one at a time underneath while the barrel keeps turning slowly, then the twist re-centers. The crosshair must never stop dead or jerk.
- `SabotGait.aim()` does the stance. While leaning, the body also shifts forward so the legs keep reach; at full lean the twist limit is about 19 degrees.
- Gun elevation is 0 to 25 degrees. Beyond that, lean the body (up to about 19 degrees in the CAD stance).
- Use the same ballistics function for the shot and the predicted landing marker. Show the marker in both views, plus a faint arc that can be turned off.
- The HUD shows two marks: a **crosshair where the barrel points** and the landing marker. He read the landing marker alone as "cannot aim above the horizon", because long shots land there. Keep both.
- Marker is hollow while the wheels spin up, solid when ready. Fire is blocked until then.
- On firing: recoil kick, piston and crank animation, `cannon_fire_1..5` at random with a little pitch change.

## Gel physics

- Defaults, all in a tuning file: diameter 7.5 mm, mass 0.22 g, muzzle speed 45 m/s, magazine 40, small random spread and speed variation.
- 45 m/s is an estimate: two 20.9 mm wheels on 7500 KV motors at 7.4 V give about 61 m/s with no load. Real loaded speed is unknown until he measures it.
- Gravity plus air drag (sphere, Cd about 0.47). Drag matters: it slows quickly.
- At this speed gel tunnels through colliders. Step it yourself with a swept sphere cast, then apply the impulse to what it hits.
- Hard hits burst with a splat and a mark. Weak hits bounce.
- **Knockback** (`SabotGun._shove`): he saw things fly off "at mach 50". A gel and what it hits can at most end up moving together, the knock is slowed by the square root of the gravity share (soft gravity is slow motion, so speeds must match it), and light objects have air drag (`Props.air`). `test_menu.gd` checks that shots send things about as far in Floaty as at true gravity.
- The heavy round is 20 times the mass at 20 m/s.
- A gel carries very little momentum, so knockables must be light: paper cups about 3 g, foam blocks about 5 g. Add a "heavy round" toggle for fun.

## Attachments (Settings: Cannon / Gripper arm)

- Same mount on the hull, so only one is ever visible: `SabotRig.set_attachment()`.
- Entering arm mode, Sabot **sits**: lower the body 0.40 units (4 cm) with the feet where they are, then treat the leg servos as off. He cannot walk until he stands up.
- Drive the arm by its claw position (two-link IK for shoulder and elbow), clamped to `rig.json`. Tuck to the Fusion rest pose when walking.
- `set_arm(..., claw)` turns fingers and gear 1:1. That ratio is a guess, so check that the gear teeth look right.
- The claw picks up cups and blocks by a joint at `grip_point` when both jaws touch, with a grip limit. The person can build stacks, then switch to the cannon.
- As built in v0.9: a held object is steered by its speed (`holder.gd`), not a joint, so it slips out when it gets stuck. The 0.15 kg grip limit is a guess.
- **The claw opens only about 2.8 cm** in the CAD, so normal paper cups do not fit ("Too wide for the claw"). The workshop uses small cups and cubes.
- Bench objects must sit between his front legs: his own legs block the far corners.
- The Sense camera is mounted on the cannon, so the real robot has **no camera in arm mode**. Use a virtual one on the claw and label it "Claw cam (sim only)".

## Views and look

- Default: 3rd person full screen, with the barrel (Sense) camera in an inset at the bottom center. The inset grows slightly in fire mode. Y swaps them.
- Sense camera is the `sense_cam` node on the gun, looking along the barrel, about 62 degrees horizontal field of view.
- 3rd person camera is smooth and damped, frames Sabot slightly above center, and never goes through objects.
- **World style is a setting with four choices, switchable live without restarting.** Plain white was dropped because it tires the eyes.
  1. **Pencil**, `style_pencil.png`: grey paper, graphite outlines and hatching on the world, white chalk on lit faces, muted red-pencil targets. Sabot stays in full color with pencil outlines.
  2. **Grey studio (default, his choice in v0.8)**, `style_grey.png`: plain mid-grey world, soft shadows.
  3. **Dark range**, `style_dark.png`: charcoal world with warm range lights.
- Keep each style in one resource (colors, lights, fog, materials, HUD theme) so adding a fourth is easy. The HUD is dark text on light panels for Pencil, light text on dark panels for the other two.
- Pencil shader: outlines from depth and normals. **Anchor the hatching and paper grain to world surfaces** (triplanar), not to the screen, or it will swim when the camera moves. Apply the style in the Sense view too. Watch the frame rate with both views on.
- **Realistic** (v0.14), `look_realistic.png`: the fourth style, after his photo of a bombed-out city. Teal sky, warm low sun, sand and dust, no floor grid. Sabot keeps his own paint with a light layer of dust: my choice, he has not said whether he wants him clean or worn.
- **He dislikes heavy fog.** Keep the view open to the far end of the map in every style.
- Keep the floor grid faint in every style. Red accents and Chakra Petch throughout.
- Compass (v0.8): slim strip with N/E/S/W, heading in the middle, and amber markers with distance to the other zones. Nothing may cover it: help text belongs in the menu.
- HUD: mode, shots left, wheel state, compass heading, body twist dial with amber ends, foot contacts while walking.
- Default skin is camo. Red and white is a setting.

## HUD options (Settings > HUD)

- **Variants, switchable live:** *Standard* (the approved layout), *Minimal* (landing marker, shots and Sense view only), *Military* (olive panels, stencil labels, range ticks), *Engineer* (adds all 12 servo angles, foot contacts and speed). Each works in all three world styles.
- As built in v0.12: all four styles, the layout editor and the servo monitor work. Positions are 0 to 1 of the free room, so a part cannot leave the screen. Picture sizes change only once a part is let go (driver hangs).
- **Edit layout mode:** drag any HUD part, and resize it from its corners. This covers the Sense view, mode panel, twist dial, compass and servo monitor. The Sense view matters most: allow 15 to 60 percent of the screen width with its shape locked.
- Works with the mouse and with the controller (left stick moves, right stick resizes, A picks up and drops, B cancels).
- Snap lightly to edges, center and other parts, keep everything on screen, and give each part a show/hide switch.
- Save to `user://` per variant, as fractions of the screen so it survives a resolution change. Include "Reset layout".
- Build every HUD part as its own scene with one shared move/resize wrapper. Render the Sense view at the size it is shown, so enlarging it stays sharp.

## Sandbox: big, open, lots to do

One large open map, about 40 x 40 m at Sabot's scale (400 x 400 units), split into zones he can walk between with no loading. Pause menu has fast travel to each zone and a reset for one zone or everything. Walking is slow, so put the zones close together and always have something in reach.

| Zone | What is there |
|---|---|
| **Firing range** | Bullseye with score and distance, steel plates that ding and reset, swinging targets, moving targets on rails, pop-up targets, long-range lane where drop matters |
| **Knockdown yard** | Cup pyramids, block towers, dominoes, cans, bottles, a stacked wall to breach. One button rebuilds a stack |
| **Obstacle course** | Ramps, stairs, rubble, stepping stones, narrow beam, seesaw, gaps, low tunnel he must crouch through, start and finish timer |
| **Terrain field** | Hills, craters, slopes, gravel, mud that slows him, ice that is slippery for objects |
| **Small ruins** (first called Mini city; renamed because he took it for the big one) | Small destroyed streets like the city render: walls, cars, crates, doorways, targets hidden behind cover |
| **Workshop** | Arm area: sorting bins, cups to stack, levers, buttons and a crane to operate, a crate to load |
| **Machine park** | Chain reactions: marble runs, trapdoors, pendulums, spinning fans, a bridge that drops when its target is hit |

- He decided against medals and challenges (Dec 2026). Do not build them.
- **Battle missions** (his idea, like an Armored Core mission against normal tanks): Clear the district, Deathmatch, Last stand.

**Things to do**

- **Free play** is the default. Nothing is locked.
- **Spawn menu:** place, move, rotate, copy and delete any object, target or ramp, then save the layout and load it later. Several save slots.
- **Challenges** in each zone: timed target runs, accuracy, obstacle time trials, knock everything down with the fewest shots, arm stacking. Bronze, silver and gold, with best scores saved.
- **Physics panel:** gravity (Earth, Moon, Mars, zero, custom), wind, time speed, gel size, speed and bounce, heavy round.
- Objects tied together: hitting a target can open a door, drop a bridge or start a machine.

Build it from reusable pieces, one scene per object, so adding more later is quick.

## Physics quality

- Jolt, 120 Hz. Test stacks: a 10-cup pyramid and a 12-high tower must stand still untouched for 60 seconds.
- Placed objects start asleep and wake when touched. At true gravity a 12-high tower slumps once woken (the blocks are small for a 120 Hz step). Floaty and Soft hold.
- Give each object a real mass, friction, bounce and center of mass. Keep these in one table so they are easy to tune.
- Sabot is a real presence: his feet and hull push loose objects, and light ones cannot shove him. His feet follow slopes, stairs and moving platforms, and the body tilts to match.
- Joints for hinges, ropes, seesaws and pendulums. Some objects break, into a limited number of pieces.
- Different hit sounds and effects per material (paper, wood, steel, foam).
- **Drawing:** `Zone.merge_still()` turns everything that never moves into a few big meshes after `build()`. Decoration without a collider goes through `_deco()`, which skips the nodes entirely (3,300 pieces took 0.8 s to load as nodes). A mesh that must move or change color may not sit under a StaticBody3D.
- Going away calls `Zone.left()`: anything with a clock must stop there. A result shows only while `Zone.news` is above zero (10 s), so nothing stays on screen or follows him to another zone.
- Sleep idle objects, and cap and fade old gels and debris. Stay above 60 fps with about 500 loose objects awake or asleep on his PC. Measure it, do not assume.
- New tests that load the sandbox must set `Scores.keep`, `Sound.keep`, `Settings.keep`, `Builder.keep` and `HudLayout.keep` to false, or they overwrite his own files.
- A shape query lists a hollow cup once per collision piece (11 times). Use `Props.found()` before pushing anything, or it flies off.
- **First use of an effect freezes the game** while the driver builds its shader (the first shot: 0.6 s). Show every new effect once in `Sandbox._warm_up()`. To see it in a test, start with an empty `APPDATA` and `LOCALAPPDATA` and `AMD_VK_USE_PIPELINE_CACHE=0`; with a warm cache it hides.
- **Graphics driver hangs on his PC** (Windows event 141, since before this project): v0.8 went down with one at 1440p, full screen, no frame limit. Keep the frame limit (120 by default). Run graphics tests in a window at 60 fps, never uncapped.
- Physics tests run headless, like the gait tests: stacks stay up, gel never passes through a wall, nothing falls through the floor.

## Also in version one

- Servo monitor: 12 leg angles, red when a joint reaches its real limit (`LegIK` returns `ok`)
- Slow motion, and a replay that follows the last shot
- Controller rumble on firing and footsteps
- Photo mode: pause, free camera, save a clean PNG
- Settings: attachment, skin, world style, HUD variant and layout, sound volume, aim arc, heavy round, real or arcade feel (real is the default)

## Audio

His verdict on v0.4: firing "sounds like somebody hitting a bass drum", and the motor spinning gets annoying fast. He wants a punchy, howitzer-like shot. Reworked in v0.7, waiting for his verdict:

- **Shot in layers** (`shot_sound.gd`): crack, boom, breech clunk, 1 to 3 second rumble, with random takes: the field howitzer has 12 booms, he asked for at least 10. Takes are dealt like shuffled cards. Other sounds dip briefly, and rapid fire shares one rumble. Noise leads the boom: a clean low tone is what sounded like a drum.
- **Three shots** in `ShotSound.STYLES`: Field howitzer (default), Tank gun, Scaled-down howitzer. All made by `source/sounds/make_cannon.py`, which holds their numbers in one table. If they do not sound real enough, the next step is free recordings.
- **Motors** (`robot_sound.gd`): whine while spinning up, then a very quiet hum, a small dip on each shot. Footsteps and leg servos live there too.
- **Settings** (`sound.gd`): one table makes the sliders, saved values (`user://sound.json`) and channels. He wants many audio aspects adjustable one by one.
- `cannon_fire_*.wav`, `flywheel_loop.wav` and `servo_move.wav` are the old sounds, no longer used.

Claude cannot hear the result, so he judges every sound.

## Android port: on hold

Only when Tejwant asks. Until then, ignore this section. When he does: Godot's Mobile renderer, lighter models (camo is about 396k triangles), a cheaper Sense view, touch sticks, Xbox controller over Bluetooth.

## Later, not now

Driving the real Sabot over WiFi with the sim mirroring it. After that, and only when he asks, the Android port.

## Build order

1. Open the project, run both tests and `scenes/walk_test.tscn`. Confirm he sees the right model.
2. Ask how the walk feels on the controller and tune it with him before building on top of it.
3. Uneven ground, with body tilt, and pushing loose objects.
4. Sense inset and Y swap.
5. Fire mode, aiming, gel, marker. **Stop and let him try it.**
6. Physics foundation: object table, materials, stacks, breaking, joints, tests.
7. First three zones: firing range, knockdown yard, obstacle course. **Stop and let him try it.**
8. Arm mode and the workshop.
9. The other zones, spawn menu with saved layouts, physics panel.
10. ~~Challenges and medals.~~ Dropped by him.
11. HUD variants and layout editing, world styles, sound, rumble, replay, photo mode.
12. Export `build/SabotSimulator.exe` with the data embedded, and run it outside the editor.

Export a playable .exe at every stop, so he can try it without Godot.

Automate what you can: write tests for the walking rules above by stepping the gait and checking the feet, as `audit()` does in the Python reference.

## What the sim does not prove

Servo strength, wobble, real grip and real battery life. Weight is a rough 2 kg placeholder until he weighs the robot. Do not present sim results as proof that the real one can do it.
