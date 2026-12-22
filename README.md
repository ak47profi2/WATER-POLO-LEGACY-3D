# WATER POLO LEGACY 3D — Godot starter project

This is a **starter prototype**, not a finished commercial-quality game or a tested APK.

## Included
- Godot 4 project configuration (mobile-friendly GL Compatibility renderer).
- Main menu with the 10 requested national teams and provisional game ratings.
- Basic 3D placeholder pool, goals, player markers, camera and match HUD.
- Touch/mouse swipe recognizer:
  - up: lob
  - down: water skip
  - left: feint
  - right: back shot
  - tap: normal shot
- GitHub Actions workflow for Android export.

## Not yet implemented
- Production-quality player/goalkeeper models, water shaders, pool environment and sound.
- Motion-captured or hand-authored realistic water-polo animation clips.
- Full player movement, ball physics, goalkeeper/field-player AI, match rules, multiplayer, tournaments.
- Signed release APK. The workflow requires Android export templates and signing configuration.

## Build
Open the project with Godot 4.3+ and install matching export templates. Configure an Android export preset named `Android`. The workflow runs on pushes and can be manually started from GitHub Actions. It expects `export_presets.cfg` to be committed and a valid Android export setup.

## Important
The ratings are gameplay balancing values, not official sporting rankings. Team names/flags/crests and any licensed assets should be reviewed before public release.
