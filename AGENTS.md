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
| `autoload/EventBus.gd` | Globale Signale fuer Teile, Schaden, Synergien, Wellen, Bosse, Missionen, POIs, Schwung & Combo |
| `autoload/SoundManager.gd` | Prozeduraler 16-Bit-PCM-Synthesizer (`AudioStreamWAV`) fuer 21 SFX-Cues + Ambience-, Boss-Trommel- & Magnet-Loops |
| `autoload/MissionManager.gd` | Kampagnen-Manager (10 Missionen), Fortschritt & atomare `user://savegame.json`-Persistenz mit Schema-Validierung |
| `core/Core.tscn`, `CoreController.gd` | Spieler-`CharacterBody3D`, Hangabtriebs-Schwung (`2.2x`), Verwuestungs-Combo, Roll-Furchen, Salve+Dash / 360°-Nova & Temp-Ruestung |
| `core/SocketManager.gd` | 3 konzentrische Socket-Ringe (6 / 12 / 24 = 42 Slots), Kompaktierung, Smart-Prio-Salve, Tribok-Fusion & Bauteil-Boni |
| `shaders/*.gdshader` | 5 Custom Stylized Shader: `terrain_splat`, `medieval_water`, `stylized_grass`, `banner_wave`, `rune_energy` |
| `parts/PartData.gd`, `BasePart.tscn/.gd`, `PartWeapon.gd` | 5 Kategorien, 13 `MeshType`s, Zustandsmaschine (`LOOSE`, `PULLING`, `ATTACHED`, `SHRAPNEL`), Durchschlags-Schrapnell, Vorhalte-Zielen |
| `parts/resources/*.tres` | 13 Bauteile inkl. Windmuehlenfluegel, Eisen-Rammbock, Runen-Kristall & Schwarzpulver-Fass |
| `enemies/EnemyData.gd`, `WaveData.gd`, `BaseEnemy.tscn/.gd`, `WaveSpawner.gd` | 4 Standardgegner + datengetriebener Kampagnen-Spawner |
| `enemies/BossData.gd`, `Boss.tscn`, `BossController.gd`, `bosses/*.tres` | 10 mechanisch einzigartige Bosse mit Boden-Telegraphen und Phasen |
| `systems/MedievalMaterials.gd`, `VisualBuilder.gd` | Prozedurale PBR-Materialien, detaillierte Mittelalter-Modelle, Gebaeude, Baeume & Beleuchtung |
| `systems/SynergyManager.gd` | 4 Synergien: *Brennender Rammbock*, *Lawinen-Masse*, *Belagerungs-Krone*, *Eiserne Jungfrau* |
| `systems/JuiceManager.gd`, `DamageNumber3D.gd` | Hit-Stop (`0,04s`), Screen-Shake & schwebende 3D-Schadenszahlen |
| `systems/MissionData.gd`, `UpgradeData.gd`, `Projectile.gd`, `FireZone.gd`, `RuneShard.gd` | Missions-, Upgrade-, Projektil-, Feuerzonen- & XP-Splitter-Systeme |
| `world/MedievalLevelBuilder.gd`, `WorldFoliageBuilder.gd`, `WorldPOI.gd` | `320m x 320m` Multi-Distrikt-Terrain (Vertex-Splatting, geschwungene Strassen), GPU-`MultiMesh`-Vegetation & 6 POI-Arten |
| `world/DestructibleCamp.tscn/.gd`, `MainArena.tscn/.gd` | Domino-Gebaeudeeinsturz, Ruinen-Truemmer, Schornsteinrauch, Garnisonen, Look-Ahead-Kamera & Biom-Luftpartikel |
| `world/missions/mission_01.tres`..`mission_10.tres` | 10 Kampagnen-Missionen mit eigenen Biomen, Lichtstimmungen & Bossen |
| `ui/MainMenu.tscn/.gd`, `ui/HUD.tscn/.gd`, `ui/MinimapWidget.gd` | 3D-Diorama-Hauptmenue mit Gras/Bannern, Live-Vektor-Minimap, Schwung-/Combo-HUD, Bossbar, Upgrade-Hotkeys `1`/`2`/`3` & Overlays |
| `tests/AutoPlaytest.gd`, `tests/verify_all.ps1`, `tests/iteration_log.md` | Automatisierte 10-Missionen-Testsuite (`--headless`), statische GDScript-/Resource-Pruefung & 50-Iterationen-Logbuch |

---

## 3. Steuerung & Kernmechaniken (`shrapnel_blast`)

- **Bewegung (`WASD`):** Massetraeger `CharacterBody3D`-Rollkern mit Boden-Steigungsanpassung und elastischem Soft-Bounce am Arena-Rand (`ARENA_BOUND`).
- **Magnet-Sog (Rechte Maustaste / `magnet_pull`):** Zieht lose Truemmer (`PartState.LOOSE`) auf Spiralbahnen in freie aeussere/innere Sockel (`SocketManager`).
- **Leertaste (`shrapnel_blast`) – Zweistufiges System:**
  - **Kurz druecken (Tap `< 0.35 s`):** Feuert maximal `5` aeusserste Teile gezielt als `±18°`-Kegelsalve Richtung Mauszeiger (Smart-Prio: brennendes Holz > Pulverfass > aeussere Ruestung; Fernkampf-Geschuetze & Ring 1 bleiben geschont) und loest gleichzeitig einen Ausweich-Dash (`0.18 s`, `0.25 s` I-Frames) aus.
  - **Halten (`>= 0.35 s`):** Laedt eine sichtbare Runen-Nova und entlaedt bei voller Ladung eine `360°`-Notfall-Nova (`9.5 m` Radius), die Gegner wegschleudert und feindliche `"enemy_projectiles"` abfaengt.
  - **Recycelbare Schrapnell-Truemmer:** Abgefeuerte Bauteile durchschlagen bis zu `3` Gegner (Stein betaubt / bricht Boss-3-Schild, brennendes Holz legt `FireZone`, Pulverfass explodiert) und kehren danach mit `1.5 s` Magnet-Sperre in `PartState.LOOSE` zurueck.

---

## 4. Physics-Layer-Belegung (3D)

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

## 5. Erweiterungs-Leitfaden

### Neues Bauteil / Neue Mission / Neuen Boss hinzufuegen
- **Bauteil:** `.tres` in `parts/resources/` (`PartData`) anlegen, ggf. `PartData.MeshType` + `VisualBuilder.build_part_visual()` erweitern und in `BaseEnemy.DROP_PART_PATHS` / `DestructibleCamp.PART_DROP_PATHS` aufnehmen.
- **Mission:** `.tres` in `world/missions/` (`MissionData`) anlegen und in `MissionManager.MISSION_PATHS` registrieren.
- **Boss:** `.tres` in `enemies/bosses/` (`BossData`) anlegen und ggf. `BossData.BossArchetype` in `VisualBuilder.build_boss_visual()` + `BossController._trigger_archetype_special()` ergaenzen.

### Code-Konventionen & Lebenszyklus
- Ausschliesslich Godot 4.x GDScript (`@export`, `@onready`, `move_and_slide()` ohne Argumente, `signal.connect(...)`).
- Strikte Typisierung fuer alle `var`-Deklarationen (`:=` vermeiden), Funktionsparameter und Rueckgabewerte; `is_instance_valid()` immer **vor** einem `as`-Cast auf `Variant` oder `Node` pruefen.
- Statische Material-/Mesh-Caches (`MedievalMaterials.clear_cache()`, `VisualBuilder.clear_cache()`) und aktive Audio-Streams (`SoundManager.stop_all_for_shutdown()`) beim Herunterfahren sauber freigeben.
- Verifikation ueber `powershell -ExecutionPolicy Bypass -File "tests/verify_all.ps1"`.
