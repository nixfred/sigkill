# Unreal port changelog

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
