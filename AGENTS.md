# Runen-Koloss — Architektur & Entwickler-Handbuch

**Runen-Koloss** ist ein sofort spielbares 3D-Action-Roguelike fuer **Godot 4.x** (GDScript) im minimalistischen Stil von *Thronefall* und *Wanderburg*. Alle 3D-Modelle, Partikel und Materialien werden prozedural aus Godot-Primitives erzeugt (`systems/VisualBuilder.gd`).

---

## 1. Architektur-Ueberblick

```text
                       +-----------------------+
                       |   autoload/EventBus   |  <-- Einzige globale Signal-Drehscheibe
                       +-----------------------+
                         ^    ^    ^    ^    ^
         +---------------+    |    |    |    +---------------+
         |                    |    |    |                    |
+----------------+  +----------------+  +---------------+  +----------------+
| CoreController |  | SynergyManager |  |  WaveSpawner  |  |  JuiceManager  |
| SocketManager  |  | (3 Synergien)  |  | (WaveData)    |  | (HitStop/Shake)|
+----------------+  +----------------+  +---------------+  +----------------+
         |                                                         |
         v                                                         v
+----------------+                                         +----------------+
|    BasePart    |  (LOOSE -> PULLING -> ATTACHED -> SHRAPNEL) |      HUD       |
|   PartWeapon   |                                         | (Upgrades/End) |
+----------------+                                         +----------------+
```

Alle Systeme sind ueber `EventBus` entkoppelt. Keine zirkulaeren Skript-Abhaengigkeiten zwischen UI, Gegnern, Bauteilen und Kern.

---

## 2. Verzeichnisstruktur

| Pfad | Aufgabe |
| :--- | :--- |
| `project.godot` | Input Map (`WASD`, `magnet_pull`, `shrapnel_blast`), Autoload `EventBus`, Physics-Layer 1–8 |
| `autoload/EventBus.gd` | Globale Signale fuer Teile, Schaden, Wellen, Synergien, Spawns und Juice |
| `core/Core.tscn`, `CoreController.gd` | Spieler-`CharacterBody3D`, traegheitsbasierte Physik, Roll-Visual, Magnet & Schrapnell |
| `core/SocketManager.gd` | 3 konzentrische Socket-Ringe (6 / 12 / 24 = 42 Slots), radiales Absprengen & Tribok-Fusion |
| `parts/PartData.gd` | Custom Resource fuer Bauteil-Attribute (`PartCategory`, `MeshType`, HP, Gewicht, Schaden) |
| `parts/BasePart.tscn`, `BasePart.gd` | Zustandsmaschine (`LOOSE`, `PULLING`, `ATTACHED`, `SHRAPNEL`), Rammen, Brandausbreitung |
| `parts/PartWeapon.gd` | Auto-Zielerfassung & Rueckstoss-Animation fuer `RANGED`-Bauteile |
| `parts/resources/*.tres` | 9 vorkonfigurierte Bauteile (Palisade, Schild, Burgzinne, Muehlstein, Balliste, Katapult, Speer, Pechkessel, Tribok) |
| `enemies/EnemyData.gd`, `WaveData.gd` | Datenressourcen fuer Gegnertypen und Wellen-Kompositionen |
| `enemies/BaseEnemy.tscn`, `BaseEnemy.gd` | KI fuer Fussknecht, Brand-Bogenschuetze, Lanzenreiter (Charge) & Belagerungskatapult |
| `enemies/WaveSpawner.gd` | Datengetriebener Spawner fuer Wellen 1–5 sowie endlose Skalierung ab Welle 6 |
| `enemies/data/*.tres`, `waves/*.tres` | 4 Gegner-Ressourcen und 5 Wellen-Ressourcen |
| `systems/SynergyManager.gd` | Auswertung von *Brennender Rammbock*, *Lawinen-Masse* und *Belagerungs-Krone* |
| `systems/JuiceManager.gd` | `Engine.time_scale` Hit-Stop (0,04s) mit Token-Guard & Kamera-Screen-Shake |
| `systems/VisualBuilder.gd` | Prozedurale Low-Poly-Meshes, Hit-Flash, Schockwellen & Partikel |
| `systems/Projectile.gd`, `FireZone.gd`, `RuneShard.gd` | Projektile (gerade & Ballistik), Feuerzonen & magnetische XP-Splitter |
| `systems/UpgradeData.gd`, `upgrades/*.tres` | 6 permanente Run-Upgrades fuer die Wellen-Zwischenauswahl |
| `world/MainArena.tscn`, `MainArena.gd` | Hauptszene mit Beleuchtung, Kamera-Follow, Dekor, Start-Truemmern & Spawn-Handling |
| `world/DestructibleCamp.tscn`, `.gd` | Zerstoerbare Zeltlager mit Kisten-Drops |
| `ui/HUD.tscn`, `HUD.gd` | Lebens-, Masse/Tempo-, Schrapnell-, Synergie-, Upgrade- & Game-Over-UI |

---

## 3. Physics-Layer-Belegung (3D)

| Layer | Bit | Name | Verwendung |
| :--- | :--- | :--- | :--- |
| 1 | 1 | `World` | Arenaboden, zerstoerbare Zeltlager |
| 2 | 2 | `PlayerCore` | Spieler-Kern (`CharacterBody3D` & `RamArea`) |
| 3 | 4 | `AttachedParts` | Angedockte Bauteil-`HitArea` (Rammen & Trefferaufnahme) |
| 4 | 8 | `LooseParts` | Lose Truemmer auf dem Feld |
| 5 | 16 | `Enemies` | Alle Gegnertypen |
| 6 | 32 | `PlayerProjectiles` | Ballistenbolzen, Katapult- & Tribok-Geschosse |
| 7 | 64 | `EnemyProjectiles` | Brandpfeile & Belagerungsfelsen |
| 8 | 128 | `Pickups` | Runen-Splitter (`RuneShard`) |

---

## 4. Erweiterungs-Leitfaden

### Neues Bauteil hinzufuegen
1. Erstelle eine neue `.tres`-Datei in `parts/resources/` mit `script_class="PartData"`.
2. Falls eine neue Low-Poly-Form noetig ist, ergaenze `PartData.MeshType` und einen `match`-Zweig in `VisualBuilder.build_part_visual()`.
3. Fuege den Pfad optional in `BaseEnemy.DROP_PART_PATHS` und `DestructibleCamp.PART_DROP_PATHS` ein.

### Neue Synergie hinzufuegen
1. Ergaenze in `systems/SynergyManager.gd` eine Zaehl-/Prueflogik in `_evaluate_synergies()`.
2. Rufe `_set_synergy_state(id, aktiv_bool, name, beschreibung)` auf.
3. Konsumiere die Synergie ueber `get_tree().get_nodes_in_group("synergy_manager")` oder das `EventBus.synergy_activated`-Signal.

### Code-Konventionen
- Ausschliesslich Godot 4.x GDScript (`@export`, `@onready`, `move_and_slide()` ohne Argumente, `signal.connect(...)`).
- Strikte Typisierung fuer alle `var`-Deklarationen, Funktionsparameter und Rueckgabewerte.
- Keine Magic Numbers in Logikskripten; Datenwerte gehoeren in `.tres`-Ressourcen oder typisierte `const`/`@export`-Konstanten.
