# Runen-Koloss — 50-Iterationen Verbesserungs-Protokoll

| Iter | Fokus | Änderung | Metriken | Status |
| :--- | :--- | :--- | :--- | :--- |
| 01/50 | Playtest-Bot & Baseline | `tests/AutoPlaytest.gd`, `tests/verify_all.ps1`, `tests/iteration_log.md` erstellt | `missions=10`, `bosses=10`, `parts=4`, `stuck=113`, `step_ms=0.084`, `log_err=25 (DamageNumber3D !is_inside_tree)` | BASELINE (gefunden: `DamageNumber3D` + `Projectile/FireZone/RuneShard` `global_position` vor `add_child`) |
| 02/50 | Baseline-Fehlerbehebung | `DamageNumber3D`, `FireZone`, `RuneShard` (`global_position` erst in `_ready()`), `AutoPlaytest` Physik-Frame-Messung | `missions=10`, `bosses=10`, `stuck=0`, `step_ms=0.062`, `log_err=0` | PASS |
| 03/50 | Szenenwechsel & Lifecycle-Haertung | `_exit_tree()` Signal-Disconnects, `Engine.time_scale`/Magnet-Hum-Reset & Tween/Timer-Guards in `JuiceManager`, `SynergyManager`, `WaveSpawner`, `CoreController`, `MainArena`, `HUD` | `missions=10`, `bosses=10`, `parts=6`, `stuck=0`, `step_ms=0.066`, `log_err=0` | PASS |
| 04/50 | 3D-Physik-Layer & Projektil-Gruppen | `Projectile.gd`: Masken getrennt (`PlayerProjectiles` vs `EnemyProjectiles`), Gruppe `enemy_projectiles` + `destroy_as_intercepted()` | `missions=10`, `bosses=10`, `parts=5`, `stuck=0`, `step_ms=0.067`, `log_err=0` | PASS |
| 05/50 | AutoPlaytest Erweiterung (Phase 1 Ende) | `tests/AutoPlaytest.gd`: Boss-Schadenstests (10/10), Synergie-Checks (3/3), Savegame-Roundtrip | `missions=10`, `bosses_dmg=10`, `synergies=3`, `save=true`, `stuck=4`, `step_ms=0.095`, `log_err=0` | PASS (Phase 1 Pushed) |
| 06/50 | Masse-vs-Agilitaets-Kurve | `CoreController.gd`: `BASE_MAX_SPEED=14.4`, `MIN_SPEED_RATIO=0.36`, `MASS_PENALTY=0.30` + Kurven-Assist | `parts=12`, `stuck=2`, `step_ms=0.075`, `log_err=0` | PASS |
| 07/50 | Kern-Roll, Neigung & Squash-Stretch | `CoreController.gd`: Geschwindigkeits-Banking auf Socket-Ring + Aufprall-Squash-and-Stretch | `parts=11`, `stuck=5`, `step_ms=0.078`, `log_err=0` | PASS |
| 08/50 | Magnet-Sog & Spiral-Flugbahn | `BasePart.gd`: Spiral-Tangente + Hoehen-Bogen ueber Hindernisse beim Einsaugen | `parts=12`, `stuck=2`, `step_ms=0.087`, `log_err=0` | PASS |
| 09/50 | Konzentrische Socket-Ringe & Kompaktierung | `SocketManager.gd`: Automatisches Nachruecken aeusserer Ruestung bei Luecken im Innenring + sichere Valid-Guards | `parts=8`, `stuck=5`, `step_ms=0.100`, `log_err=0` | PASS |
