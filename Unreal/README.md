# SIGKILL for Unreal Engine 5.9

An experimental native Linux port of the single-player game. This directory is a separate C++ project. The Godot original stays at the repository root. The Linux game has no shell integration. The commands in terminal logs are story text.

## See the direction

Open [the gallery](../docs/unreal.html) from a local checkout in Brave. Use arrows or **1** through **7** for missions, **G** to cycle sources, **F** for fullscreen and **H** to hide the interface.

Combat opens on the automated playthrough. Engine and HUD show staged views with the interface hidden or visible. All three sets come from the packaged 0.2.7 Linux game at 1920 × 1080 on Vulkan SM6, Epic quality. Concept shows the seven AI-generated targets from the [art prompts](../docs/media/unreal/prompts.txt). Geometry shows the C++ models posed in an offline CPU renderer with test lighting.

## Scope

- The first pass covers the opener, seven missions from `login` through `kill -9`, the scripted guide and auditor, the final credit sequence, and a free arena.
- [Story.cpp](Source/Sigkill/Story.cpp) holds a snapshot of the original authored mission, weapon, district and credit data from `b7d4e2e`. Changes to Godot resources require a corresponding update here.
- The simulation uses metres and radians. [Renderer.cpp](Source/Sigkill/Renderer.cpp) converts to Unreal coordinates, batches moving and static pieces separately, and manages the lights and fog. The project targets Vulkan SM6, Lumen with software tracing, conventional shadow maps and TSR. Software tracing still requires a graphics device for normal play.
- The editor generates the circuit material and imports the local combat effects into `Content/Generated`. The geometry, animation, mix, encounter tuning and level layouts are early approximations. The visual target still requires detailed art, lighting work and in-engine performance testing.
- Multiplayer, online services, live AI, machine data, optional world modes, skin and mod progression, the full settings suite and music remain outside this build. Use the Godot version for the full feature set.

## Build locally on Omarchy Linux

Version 0.2.8 passed editor and standalone Development builds on Omarchy Linux with Unreal 5.9.0. A packaged Vulkan playthrough on an RTX 5070 Laptop GPU completed all seven missions, 49 objectives and 154 kills. The 5106 × 2103 offscreen launch reached the free arena. Neither run reported unfreed Vulkan buffers on exit.

**Start with High.** In separate offscreen Core Lattice runs at 1920 × 1080 with a 60 FPS cap, High averaged 56.06 FPS with two intervals over 100 ms. Epic averaged 24.88 FPS with six. Each run used one simulation step per frame, no screenshots and no audio. GPU power varied between runs. A tiled window may be much larger than the requested size.

For an automated regression check, versions 0.2.7 and 0.2.8 ran the same 1920 × 1080 Epic campaign with 12 simulation steps per frame, a 20 FPS cap, GPU profiling and screenshots off. Across 1,263 comparable CSV frames after startup, the count above 100 ms fell from 51 to zero. Five-second VRAM samples in 0.2.8 ranged from 2,063 to 2,317 MiB. This measures accelerated playback under a cap. Manual controls, sound and extended interactive performance still need playtesting.

Start with a prepared Linux source checkout of [Unreal Engine](https://www.unrealengine.com/ue-on-github) at `5.9.0-release`. Follow Epic's license and source setup instructions. Allow space for source, dependencies, intermediate files and shader data. Use an engine tree and local build directories on the machine where you will run the game.

Run these commands from the repository root, with `UE` set to the absolute path of that checkout. First compile the editor target and its shader worker. The first compile can take hours.

```bash
project="$PWD/Unreal/Sigkill.uproject"
build="$UE/Engine/Build/BatchFiles/Linux/Build.sh"
nice -n 10 "$UE/Engine/Binaries/ThirdParty/DotNet/10.0/linux-x64/dotnet" build \
  "$UE/Engine/Source/Programs/UnrealBuildTool/UnrealBuildTool.csproj" \
  -c Development -o "$UE/Engine/Binaries/DotNET/UnrealBuildTool" --no-self-contained
nice -n 10 "$build" ShaderCompileWorker Linux Development -NoUBA -MaxParallelActions=4
nice -n 10 "$build" SigkillEditor Linux Development -Project="$project" -NoUBA -MaxParallelActions=4 -NoHotReloadFromIDE
```

Initialize the generated assets once with the editor before cooking. Use an unattended editor commandlet to run the module's startup code without a display. Inspect the log for errors and verify the generated files before launching.

```bash
editor="$UE/Engine/Binaries/Linux/UnrealEditor"
"$editor" "$project" -run=DerivedDataCache -StartupOnly -nullrhi -nosound -unattended -nop4 -nosplash -stdout
ls -lh Unreal/Content/Generated/
```

For a development check without graphics, the following command loads all seven districts and the arena with the Unreal pawn. Check the log for `SIGKILL smoke passed all 7 missions and arena`. This checks the content, instance counts and simulation without advancing campaign progress. It cannot check shader compilation, frame rate or the appearance of the renderer.

```bash
"$editor" "$project" -game -SigkillSmoke -nullrhi -nosound -unattended -nop4 -nosplash -stdout -benchmark -fps=60 -seconds=10
```

Compile the generated surface for the configured Linux shader targets without a display. The commandlet should find exactly one material. Check the log for compiler errors and fallback materials.

```bash
"$editor" "$project" -run=CompileShadersTestBed -TargetPlatform=Linux \
  -Materials=/Game/Generated/M_Circuit.M_Circuit -ExcludeDefaultMaterials -ExcludeGlobalShaders \
  -nullrhi -nosound -unattended -nop4 -nosplash -stdout -corelimit=5 -physicalcorelimit=5
```

A rendered interactive session needs a Vulkan SM6 capable system. Start it from a terminal on that system once the editor and assets are ready.

```bash
"$editor" "$project" -game -vulkan -windowed -ResX=1600 -ResY=900 -nosplash
```

For a standalone development build, run the following after asset generation. It writes the Linux build under the project's ignored Saved directory.

```bash
"$UE/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun -project="$project" -noP4 -platform=Linux \
  -clientconfig=Development -SkipBuildEditor -build -cook -stage -pak -archive -unattended \
  -AdditionalCookerOptions="-nullrhi -nosound -nop4 -nosplash" \
  -archivedirectory="$PWD/Unreal/Saved/Archive"
```

Allow local IPv6 for AutomationTool if Zen uses `[::1]`. Test the archive before launching a window.

```bash
game="$PWD/Unreal/Saved/Archive/Linux/Sigkill.sh"
"$game" -SigkillSmoke -nullrhi -nosound -unattended -stdout
"$game" -SigkillGallery -nullrhi -nosound -unattended -stdout
profile=$(mktemp -d)
"$game" -SigkillPlaythrough -SigkillSteps=1 -nullrhi -benchmark -fps=60 \
  -nosound -unattended -stdout "-UserDir=$profile"
```

The gallery rehearsal logs 14 capture points over 154 frames without writing images. For staged screenshots, add `-SigkillGallery -nosound` in Development on a Vulkan desktop. It waits for visible mesh instances, captures pairs with and without the HUD, and requests exit after the last scene or 20 seconds of game time measured by the platform clock.

### Test combat with the packaged renderer

The Development build shares [the input driver](Source/Sigkill/Playthrough.h) with the portable tests. It starts at mission 01, aims from the simulation state, and advances only after a win. A death, skipped objective, invalid pose or six-minute mission timeout fails the run. Look for `SIGKILL combat passed missions=7 objectives=49` in the log. A timed exit alone does not prove completion.

On a Vulkan desktop, use a separate test profile for graphics and captures. The following run uses the normal game camera and HUD. It bypasses the physical input adapter, menus and progress writes.

```bash
profile=$(mktemp -d)
"$game" -SigkillPlaythrough -SigkillSteps=3 -SigkillCaptures -vulkan -sm6 \
  -RenderOffScreen -ForceRes -windowed -ResX=1920 -ResY=1080 \
  -nosound -unattended -stdout "-UserDir=$profile" -ExecCmds="t.MaxFPS 20"
```

Each frame advances 1 to 12 simulation steps at 60 Hz. The default of three steps per frame approximates real time at 20 FPS. Captures are optional and saved under the profile's `Saved/Screenshots/Linux` directory when enemies are present. Use the regular launcher to check mouse feel and audio.

### Measure a single fight

Add `-SigkillDistrict=1` through `-SigkillDistrict=7` to the playthrough to run one mission. For example, this command plays the Core Lattice without screenshot stalls. It uses a fresh profile. Set the desired graphics quality in that profile before comparing presets.

```bash
profile=$(mktemp -d)
"$game" -SigkillPlaythrough -SigkillDistrict=7 -SigkillSteps=3 -vulkan -sm6 \
  -RenderOffScreen -ForceRes -windowed -ResX=1920 -ResY=1080 \
  -nosound -unattended -stdout "-UserDir=$profile" -ExecCmds="t.MaxFPS 20"
```

Check for `SIGKILL district test passed district=7`. A single district has its own success message so it cannot satisfy a campaign check. Each `SIGKILL timing` line measures wall time between consecutive ticks within that mission. It includes frame limiting and screenshot work, excludes the load between missions, and reports mean FPS, 95th percentile, worst interval and how many intervals exceeded 100 ms. Headless timing does not measure graphics performance.

Epic uses half-width, half-height Lumen reflection tracing with Epic reconstruction. To compare full-resolution tracing for one Development session, use `-ExecCmds="t.MaxFPS 20,r.Lumen.Reflections.DownsampleFactor 1"` with the same Epic profile. Leave other settings unchanged and compare runs with captures off.

### Keep one Linux launch command across builds

Each archive has its own executable and saved settings. An old terminal command can reopen a build that still loads Cinematic and crashes at startup. After the checks pass, point this stable link at the tested launcher. For a versioned archive, set `game` above to its actual launcher before testing. Repeat when promoting a new build.

```bash
play="$HOME/.local/share/sigkill-linux/Sigkill.sh"
if test -x "$game" && { test -L "$play" || ! test -e "$play"; }; then
  mkdir -p "$(dirname "$play")"
  ln -sfnT "$(realpath -e "$game")" "$play"
fi
test "$play" -ef "$game" && readlink -e "$play"
```

Use the stable link for normal play. Check the resolved archive above if the version in the Esc menu is unexpected. A tiling compositor can change the window size.

```bash
"$HOME/.local/share/sigkill-linux/Sigkill.sh" -vulkan -windowed -ResX=1280 -ResY=720
```

### Graphics diagnostics

The Esc menu displays the active graphics adapter and a live VRAM meter when the driver reports a local memory budget. Left and Right preview a preset for 12 seconds. Press Enter to save it or Esc to undo it. Waiting out the timer or exiting during the preview leaves the previous preset on disk.

If startup fails after saving a preset, add `-SigkillSafe` once to reset graphics to Medium. This keeps your mission unlocks and mouse preferences. Development builds log the viewport size, quality level and GPU memory use and budget every five seconds, on resize and around preset changes. Look for `SIGKILL graphics` in `Sigkill/Saved/Logs/Sigkill.log` inside the Linux package. Add `-stdout -FullStdOutLogOutput -forcelogflush` to follow the log in a terminal and flush each line while diagnosing a crash.

Tiling can expand a window beyond the requested dimensions. Unreal limits the 3D scene to the pixel count of 2560 × 1440 before upscaling and keeps the temporal history at output resolution. The HUD retains the window resolution. Gameplay presets stop at Epic. Existing Cinematic settings recover to High on launch.

## Controls

| Keys | Action |
| --- | --- |
| Hold Space or bottom gamepad face button during the opener | Skip the intro |
| WASD, mouse | Move and look |
| Space, C, X | Jump, slide, crouch |
| Left and right mouse | Fire and aim |
| E, G | Reload and select or throw the fork bomb |
| 1 to 9, Shift + 1 to 4 | Select an unlocked weapon |
| Mouse wheel, Q | Cycle and swap back |
| F, Z, V | SIGSTOP, sudo and code-rain vision |
| Y, U | Choose and run an ICEbreaker |
| I | Toggle Audit Trail and reveal process ancestry |
| Tab, R | Inspect processes and restart the mission |
| Esc | Open or leave the session menu |
| Menu Up or Down, Enter | Select and launch a mission or the free arena |
| Menu Left or Right, D-pad left or right | Preview graphics quality from Low through Epic |
| Enter or bottom face button during preview | Keep the preset and stay in the menu |
| Esc or right face button during preview | Undo the preview and stay in the menu |
| Menu - or +, mouse wheel | Adjust mouse sensitivity from 10% to 300% in 5% steps, default 100% |
| Menu Y or top gamepad face button | Invert vertical look for mouse and right stick, default off |
| Menu O, Q | Replay the opener or quit |
| Enter after a mission | Advance after the closing dialogue or retry after death |

Both look preferences save immediately. Mouse sensitivity leaves the right stick speed unchanged.

## The opener

Three CPU previews show the camera framing and 3D models with test lighting. These omit the HUD and Unreal post-processing.

| 60 s · Descent | 96 s · The copy | 104 s · First shot ready |
| --- | --- | --- |
| ![Folder shaft](../docs/media/unreal/opener-60.png) | ![Mirrored cursor](../docs/media/unreal/opener-96.png) | ![Forged rail rifle](../docs/media/unreal/opener-104.png) |

The first launch uses the invented `user@workstation` account and folder list. The camera drops through the directory stack, the scripted guide connects, and a copy of the player steps out of the pit. Fire when the rifle finishes printing, or wait for the automatic shot. The sequence ends in the free arena within 118 seconds of game time. Press Esc to select the campaign. Finishing or skipping the opener once takes you straight to the session menu on future launches. Press O in the menu to replay it and return to the menu.

## Surviving Black ICE

Black ICE gives you six seconds to get clear. Its two rings show the remaining seals. Normal fire cannot break them. Stock a second brute charge from a pickup, run exploit, then use brute twice within 4.5 m. Keep outside the 1.65 m contact radius. Wait for the recoil to end before striking again. The first seal repairs after 12 seconds. You can also escape. Cloak breaks on firing and decoy draws nearby enemies toward the landing spot.

In the free arena, Audit Trail can burn a link through a group of child processes, taking 0.42 seconds per link. Only the original kill grants resources. Mission scripts retain control of required enemies. The process IDs are fictional.

## CPU regression tests

These tests require a C++20 compiler. They run without Unreal Engine or a GPU. The campaign harness exercises scripted events, including some forced state changes, and validates the scene geometry. The second harness drives each mission exclusively through the simulation input structure. It reads enemy and objective positions directly and does not exercise the Unreal camera, input adapter, renderer or packaging.

```bash
cd Unreal
out=$(mktemp -d)
core=(Source/Sigkill/{Story,Session,Combat}.cpp)
nice -n 10 clang++ -std=c++20 -ISource/Sigkill -Wall -Wextra -Werror -g -fsanitize=address,undefined \
  Tests/Campaign.cpp "${core[@]}" Source/Sigkill/{District,Motion,Signs}.cpp -o "$out/campaign"
"$out/campaign"
nice -n 10 clang++ -std=c++20 -ISource/Sigkill -Wall -Wextra -Werror -O1 \
  Tests/Playthrough.cpp "${core[@]}" -o "$out/playthrough"
"$out/playthrough"
```
