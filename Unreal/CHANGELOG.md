# Unreal port changelog

## 0.2.8 · 2026-12-25

- Kept the district in Lumen's distance field and removed rapidly changing instances from it. Moving objects retain direct shadows and screen traces. Their indirect lighting and reflections can differ when they move off screen.
- Epic now traces reflections at half resolution per axis and reconstructs them at Epic quality. The main scene resolution stays the same.
- Switched to the regular Vulkan allocator to avoid pending transient buffers at shutdown. This uses more video memory.
- Development playthroughs now log frame times for each mission. Use `-SigkillPlaythrough -SigkillDistrict=7` to reproduce the final fight in isolation.

## 0.2.7 · 2026-12-25

Milestone `milestone/sigkill-unreal-combat-2026-12-25`

- Switched the instanced districts to conventional shadow maps. The Epic preview no longer overflowed the virtual shadow queue on the test laptop. Lumen, reflections and TSR remain enabled.
- Added a Development-only campaign playthrough using the portable input driver, the game camera and the renderer. It checks all 49 objectives without unlocking missions in the player profile.
- Captured all seven missions on Linux. The gallery now opens on automated combat and includes both staged views for every district.
- Verified a 5106 × 2103 arena launch, automatic graphics rollback, and saved sensitivity and Invert Y in isolated profiles. Epic still slowed down during the final fight. Vulkan logged buffer warnings at exit.

## 0.2.6 · 2026-12-25

- Preview a graphics preset for 12 seconds before saving it. Enter keeps it, Esc cancels, and closing the game during preview preserves the last saved preset.
- Added a live VRAM meter and a one-time `-SigkillSafe` launch option to reset graphics to Medium while keeping progress and mouse preferences.
- The game remembers finishing or skipping the opener. O still replays it. Opening the menu in free arena now highlights the arena.
- Verified the automatic Epic to High rollback in a windowed Vulkan session. Epic logged one virtual shadow map queue warning.

## 0.2.5 · 2026-12-24

- Added saved mouse sensitivity and Invert Y to the Esc menu, alongside the active graphics adapter.
- Limited scene resolution and temporal history after two Vulkan memory allocation failures on an ultrawide display. Gameplay presets now stop at Epic. Saved Cinematic settings recover to High.
- Development builds log GPU memory usage, viewport and quality changes. A 160-frame offscreen Vulkan check at 5106 × 2103 switched from High to Epic and exited normally.

## 0.2.4 · 2026-12-24

Linux standalone milestone `milestone/sigkill-unreal-linux-standalone-2026-12-24`

- Anchored the weapon bar and subtitles to the lower edge on tall windows. Reduced fog, light intensity, exposure and bloom after the first Vulkan pass.
- The gallery waits for rendered mesh instances before advancing, uses fewer frames per scene and reports incomplete runs separately. The standalone headless rehearsal reached all 14 points. A second hardware pass is still pending.

## 0.2.3 · 2026-12-24

- Packaged the Linux game and added staged camera poses for seven missions. The gallery compares concept art, CPU geometry and Unreal captures with and without the HUD.
- Vulkan SM6 captured usable pairs for missions 02 through 06. Mission 01 showed fog and lights only, mission 07 missed the time limit and shutdown exceeded the service timeout.

## 0.2.2 · 2026-12-24

Linux runtime milestone `milestone/sigkill-unreal-headless-2026-12-24`

- Built Unreal Editor 5.9.0 and SIGKILL from source on Linux. Fixed the two input-mode errors found at startup by selecting the Enhanced Input classes. Disabled the unused Android file server to prevent automatic writes to the Linux project's engine configuration.
- Imported the material and five sound assets. Verified a normal headless launch and the eight-scene smoke test. Compiled the circuit material for Linux Vulkan SM5 and SM6 on the CPU.
- These checks cover startup, asset loading, scene creation and shader compilation. Rendered gameplay still needs verification.

## 0.2.1 · 2026-12-24

- Restored the scripted terminal, directory descent, armored copy and rifle forge in the opener. The shot now fires automatically if the player waits. The first run enters the arena and a replay returns to the menu.
- Added CPU coverage of the camera and geometry at 60 Hz across all 118 seconds.

## 0.2.0 · 2026-12-24

- Black ICE now builds up over six seconds, darkens the district, and displays two breakable seals. Replenish individual ICEbreakers from pickups.
- Audit Trail shows simulated process ancestry. In the arena, a severed link can cascade through the process tree. Campaign scripts keep control of required kills.
- Added an animated clock to the cron floor, a tape archive to the oldest directory, and synchronized rain splashes, debris and weapon impacts. The comparison gallery now covers all seven districts.
- Added automated encounter checks and a development-only Unreal smoke test. The Linux prototype still needs rendered playtesting.

## 0.1.0 · 2026-12-24

Source milestone `milestone/sigkill-unreal-linux-prototype-2026-12-24`

- Added a native Unreal 5.9 Linux project alongside the Godot game.
- Adapted the seven-mission campaign, free arena, terminal logs, scripted dialogue and credits to C++.
- Added 13 procedural weapon models, animated daemons, district geometry, a generated surface material and five original combat effects made with Sound.
- Added CPU campaign tests and a comparison gallery with concept art and offline geometry previews.
- Compiled the project sources for both Linux game and editor targets. This milestone tracks the prototype source. A playable release, graphics validation and the remaining Godot features are still pending.
