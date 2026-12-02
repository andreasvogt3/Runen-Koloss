# Runen-Koloss — Architektur & Entwickler-Handbuch

**Runen-Koloss** ist ein sofort spielbares 3D-Action-Roguelike fuer **Godot 4.x** (GDScript) mit prozeduralen PBR-Materialien (`NoiseTexture2D` + `FastNoiseLite`), prozeduraler Audio-Synthese (`AudioStreamWAV`), modularem Terrain-/Dorf-Generator, 10-Missionen-Kampagne und 10 einzigartigen Bosskaempfen.

---

## 1. Architektur-Ueberblick

```text
           +--------------------+   +--------------------+   +--------------------+
           | autoload/EventBus  |   | autoload/SoundMgr  |   | autoload/MissionMgr|
           +--------------------+   +--------------------+   +--------------------+
                     ^                         ^                       ^
     +---------------+-------------------------+-----------------------+
     |               |                         |                       |
+-------------+ +-------------+ +---------------------+ +------------------------+
| CoreCtrl &  | | SynergyMgr  | | MedievalLevelBuilder| | WaveSpawner & BossCtrl |
| SocketMgr   | | (4 Synerg.) | | & DestructibleCamp  | | (10 Missionen & Bosse) |
+-------------+ +-------------+ +---------------------+ +------------------------+
     |                                                                 |
     v                                                                 v
+-------------+                                         +------------------------+
| BasePart &  |                                         | MainMenu & HUD         |
| PartWeapon  |                                         | (Bossbar/Pause/Victory)|
+-------------+                                         +------------------------+
```

Alle Systeme sind ueber `EventBus`, `SoundManager` und `MissionManager` sauber entkoppelt. Keine zirkulaeren Skript-Abhaengigkeiten.

---

## 2. Verzeichnisstruktur

| Pfad | Aufgabe |
| :--- | :--- |
| `project.godot` | Input Map (`WASD`, `magnet_pull`, `shrapnel_blast`, `pause_menu`), Autoloads (`EventBus`, `SoundManager`, `MissionManager`), Physics-Layer 1–8, Startszene `ui/MainMenu.tscn` |
| `autoload/EventBus.gd` | Globale Signale fuer Teile, Schaden, Synergien, Wellen, Bosse, Missionen, Spawns & Juice |
| `autoload/SoundManager.gd` | Prozeduraler 16-Bit-PCM-Synthesizer (`AudioStreamWAV`) fuer 12 mittelalterliche SFX + Magnet-Loop |
| `autoload/MissionManager.gd` | Kampagnen-Manager (10 Missionen), Fortschritt & `user://savegame.json`-Persistenz |
| `core/Core.tscn`, `CoreController.gd` | Spieler-`CharacterBody3D`, Traegheit, Roll-Visual, Magnet, Schrapnell & Temp-Ruestung |
| `core/SocketManager.gd` | 3 konzentrische Socket-Ringe (6 / 12 / 24 = 42 Slots), Tribok-Fusion & Bauteil-Boni |
| `parts/PartData.gd`, `BasePart.tscn/.gd`, `PartWeapon.gd` | 5 Kategorien, 13 `MeshType`s, Zustandsmaschine (`LOOSE`, `PULLING`, `ATTACHED`, `SHRAPNEL`), Magnet-Strahl |
| `parts/resources/*.tres` | 13 Bauteile inkl. Windmuehlenfluegel, Eisen-Rammbock, Runen-Kristall & Schwarzpulver-Fass |
| `enemies/EnemyData.gd`, `WaveData.gd`, `BaseEnemy.tscn/.gd`, `WaveSpawner.gd` | 4 Standardgegner + datengetriebener Kampagnen-Spawner |
| `enemies/BossData.gd`, `Boss.tscn`, `BossController.gd`, `bosses/*.tres` | 10 mechanisch einzigartige Bosse mit Boden-Telegraphen und Phasen |
| `systems/MedievalMaterials.gd`, `VisualBuilder.gd` | Prozedurale PBR-Materialien, detaillierte Mittelalter-Modelle, Gebaeude, Baeume & Beleuchtung |
| `systems/SynergyManager.gd` | 4 Synergien: *Brennender Rammbock*, *Lawinen-Masse*, *Belagerungs-Krone*, *Eiserne Jungfrau* |
| `systems/JuiceManager.gd`, `DamageNumber3D.gd` | Hit-Stop (`0,04s`), Screen-Shake & schwebende 3D-Schadenszahlen |
| `systems/MissionData.gd`, `UpgradeData.gd`, `Projectile.gd`, `FireZone.gd`, `RuneShard.gd` | Missions-, Upgrade-, Projektil-, Feuerzonen- & XP-Splitter-Systeme |
| `world/MedievalLevelBuilder.gd`, `DestructibleCamp.tscn/.gd`, `MainArena.tscn/.gd` | Subdivided Terrain-`ArrayMesh` mit Trimesh-Kollision, 10 Biome, zerstoerbare Doerfer |
| `world/missions/mission_01.tres`..`mission_10.tres` | 10 Kampagnen-Missionen mit eigenen Biomen, Lichtstimmungen & Bossen |
| `ui/MainMenu.tscn/.gd`, `ui/HUD.tscn/.gd` | 3D-Diorama-Hauptmenue, 10-Missionen-Auswahl, Boss-HP-Leiste, Pause- (`ESC`) & Sieg-Overlay |

---

## 3. Physics-Layer-Belegung (3D)

| Layer | Bit | Name | Verwendung |
| :--- | :--- | :--- | :--- |
| 1 | 1 | `World` | Terrain-`StaticBody3D`, zerstoerbare Gebaeude/Lager |
| 2 | 2 | `PlayerCore` | Spieler-Kern (`CharacterBody3D` & `RamArea`) |
| 3 | 4 | `AttachedParts` | Angedockte Bauteil-`HitArea` |
| 4 | 8 | `LooseParts` | Lose Truemmer auf dem Feld |
| 5 | 16 | `Enemies` | Standardgegner & Bosse |
| 6 | 32 | `PlayerProjectiles` | Ballisten-, Katapult- & Tribok-Geschosse |
| 7 | 64 | `EnemyProjectiles` | Brandpfeile, Belagerungsfelsen & Boss-Salven |
| 8 | 128 | `Pickups` | Runen-Splitter (`RuneShard`) |

---

## 4. Erweiterungs-Leitfaden

### Neues Bauteil / Neue Mission / Neuen Boss hinzufuegen
- **Bauteil:** `.tres` in `parts/resources/` (`PartData`) anlegen, ggf. `PartData.MeshType` + `VisualBuilder.build_part_visual()` erweitern und in `BaseEnemy.DROP_PART_PATHS` / `DestructibleCamp.PART_DROP_PATHS` aufnehmen.
- **Mission:** `.tres` in `world/missions/` (`MissionData`) anlegen und in `MissionManager.MISSION_PATHS` registrieren.
- **Boss:** `.tres` in `enemies/bosses/` (`BossData`) anlegen und ggf. `BossData.BossArchetype` in `VisualBuilder.build_boss_visual()` + `BossController._trigger_archetype_special()` ergaenzen.

### Code-Konventionen
- Ausschliesslich Godot 4.x GDScript (`@export`, `@onready`, `move_and_slide()` ohne Argumente, `signal.connect(...)`).
- Strikte Typisierung fuer alle `var`-Deklarationen, Funktionsparameter und Rueckgabewerte; `is_instance_valid()` immer **vor** einem `as`-Cast auf `Variant` oder `Node` pruefen.
- Keine Magic Numbers in Logikskripten; Datenwerte gehoeren in `.tres`-Ressourcen oder typisierte `const`/`@export`-Konstanten.
