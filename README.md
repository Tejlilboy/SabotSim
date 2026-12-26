# Sabot Simulator

Drive Sabot, a four-legged walking howitzer, around a large open sandbox. Walk him over hills and rubble, fire gel rounds at anything that falls over, fight tanks in a ruined city, or swap the cannon for a gripper arm and stack cups.

Sabot is a small robot designed in Fusion. The game uses his real CAD model, leg geometry and joint limits.

![Sabot in the ruined city](docs/screenshots/hero.jpg)

## Download and play

1. Get `SabotSimulator_Setup_v….exe` from the [latest release](https://github.com/Tejlilboy/SabotSim/releases/latest).
2. Run it. It installs for your user only and needs no administrator rights.
3. The setup file is not signed, so Windows may show "Windows protected your PC". Choose **More info**, then **Run anyway**.

You need 64-bit Windows 10 or 11 and a graphics card with Vulkan or Direct3D 12. An Xbox controller is the best way to play; keyboard and mouse work too.

## What you can do

| | |
|---|---|
| ![Battle in the city](docs/screenshots/battle.jpg) | ![Cup pyramid flying apart](docs/screenshots/knockdown.jpg) |
| **Fight tanks.** Three missions in the big city, with light, medium and heavy tanks and three difficulty levels. | **Knock things over.** Cups, cans, bottles, blocks and walls, each with its own weight, sound and way of breaking. |
| ![Gripper arm stacking cups](docs/screenshots/arm.jpg) | ![All parts of build mode](docs/screenshots/build.jpg) |
| **Use the gripper arm.** Sabot sits down, then you sort, stack and work a crane with the claw. | **Build your own.** Place 60 parts, link targets to machines, and save up to five layouts. |

You can also change gravity, wind, time speed and the gel itself in the physics panel. Nothing is locked.

### Places

![The big city from above](docs/screenshots/city.jpg)

| Place | What is there |
|---|---|
| **Firing range** | Bullseye, steel plates, swinging, moving and pop-up targets |
| **Knockdown yard** | Stacks to shoot down, rebuilt with one button |
| **Obstacle course** | Ramps, stairs, rubble, gaps, a seesaw and a low tunnel, against the clock |
| **Workshop** | Benches for the gripper arm: sorting, stacking and a crane |
| **Terrain field** | Hills, craters, mud, gravel, and curling on ice |
| **Small ruins** | Ruined streets with hidden targets and exploding barrels |
| **Machine park** | Chain reactions set off by hitting red plates |
| **Big city** | About 25 x 27 m of ruined streets at Sabot's scale, home of the tank missions |

| ![Terrain field](docs/screenshots/terrain.jpg) | ![Machine park](docs/screenshots/machines.jpg) |
|---|---|
| Terrain field | Machine park |

### Four world styles

Switch between them at any time in Settings.

| Grey studio (default) | Realistic |
|---|---|
| ![Grey studio style](docs/screenshots/style_grey.jpg) | ![Realistic style](docs/screenshots/style_realistic.jpg) |
| **Pencil** | **Dark range** |
| ![Pencil style](docs/screenshots/style_pencil.jpg) | ![Dark range style](docs/screenshots/style_dark.jpg) |

The on-screen display has four styles of its own (Standard, Minimal, Military, Engineer), and you can move and resize every part of it.

## Controls

Press **View** or **F1** in the game to see this list.

| Action | Xbox controller | Keyboard and mouse |
|---|---|---|
| Walk | Left stick | W A S D |
| Turn, or aim in fire mode | Right stick | Arrow keys or mouse |
| Fire mode on or off | LB | Space |
| Spin up the wheels | RT half way | Right click |
| Fire | RT all the way | Left click or Enter |
| Reload | B | T |
| Heavy round | Left stick click | H |
| Do what the screen offers | A | X |
| Swap the two views | Y | Q |
| Free camera | Right stick click | V |
| Zoom | D-pad up, down | R, E |
| Next zone | RB | Tab |
| Put this zone back | D-pad left | Backspace |
| Change gravity | D-pad right | G |
| Real or arcade feel | X | F |
| Swap cannon and gripper arm | Settings menu | K |
| Arm: swivel and reach | Left stick | W A S D |
| Arm: height and hand tilt | Right stick | Arrow keys |
| Claw: close, open | RT, LT | Left, right click |
| Change skin | Settings menu | C |
| Build mode | Menu, then Build | N |
| Aim arc | Settings menu | L |
| Full screen | Settings menu | F11 |
| Menu | Menu | Esc |

To fire, enter fire mode, hold the trigger half way until the wheels are up to speed, then pull it all the way.

## Run it from source

The game is written in GDScript for [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET), with Jolt physics.

```bash
git clone https://github.com/Tejlilboy/SabotSim.git
```

Open the folder in Godot, let it import the files, and press F5.

The scripts below run in Git Bash on Windows. They look for Godot in `%LOCALAPPDATA%\Programs\Godot`; set `GODOT` to use another copy.

| Command | What it does |
|---|---|
| `bash tests/run_all.sh` | Runs every test, in about a minute and a half |
| `bash source/installer/build.sh` | Exports the game and packs the setup program into `build/`. Needs the Windows export templates and Inno Setup 6 |

### Where things are

| Folder | Contents |
|---|---|
| `scenes/`, `scripts/` | The game. `scenes/sandbox.tscn` is the main scene |
| `scripts/zones/` | One script per place |
| `scripts/gait.gd`, `leg_ik.gd`, `arm_ik.gd` | Walking and joint math, kept independent of Godot scenes |
| `models/`, `data/` | Sabot's models, joint limits and tuning numbers |
| `shaders/`, `textures/`, `sounds/`, `fonts/` | Looks and audio |
| `tests/` | Headless tests for walking, physics, aiming, zones, menus and battles |
| `source/` | CAD exports and the scripts that make the models, sounds and installer |

[CLAUDE.md](CLAUDE.md) holds the full design notes.

## How real is it?

Leg geometry and joint limits come from the CAD. The default "real" walking speed keeps the leg servos just within their rated no-load speed. Weight (2 kg), gel speed (45 m/s) and grip strength are estimates that have not been measured, and gravity is set to a slower "Floaty" by default because it looks better at this size. The simulator does not show that the physical robot can do the same things.

## Credits

- Engine: [Godot](https://godotengine.org), with [Jolt Physics](https://github.com/jrouwe/JoltPhysics)
- Surface textures: [Poly Haven](https://polyhaven.com/textures), CC0
- Font: [Chakra Petch](https://fonts.google.com/specimen/Chakra+Petch)
