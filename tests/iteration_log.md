# Runen-Koloss — 50-Iterationen Verbesserungs-Protokoll

| Iter | Fokus | Änderung | Metriken | Status |
| :--- | :--- | :--- | :--- | :--- |
| 01/50 | Playtest-Bot & Baseline | `tests/AutoPlaytest.gd`, `tests/verify_all.ps1`, `tests/iteration_log.md` erstellt | `missions=10`, `bosses=10`, `parts=4`, `stuck=113`, `step_ms=0.084`, `log_err=25 (DamageNumber3D !is_inside_tree)` | BASELINE (gefunden: `DamageNumber3D` + `Projectile/FireZone/RuneShard` `global_position` vor `add_child`) |
