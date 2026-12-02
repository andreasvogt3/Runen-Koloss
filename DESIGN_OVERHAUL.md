# Runen-Koloss — Design Overhaul & Qualitäts-Masterplan

> **Status:** Übernahme als Lead Game Director, Art Director & Principal Godot 4.x Architect  
> **Ziel:** Von einer „kleinen, technisch zusammengebauten Prototyp-Arena (`74m × 74m`)“ hin zu einem runden, lebendigen, handgemachten Mittelalter-Action-Roguelike mit **`320m × 320m`** Landschaften (ca. **18,7× mehr Fläche**), echten Shadern, dynamischen Welt-Begegnungen und Indie-Feinschliff auf *Thronefall*-/*Wanderburg*-Niveau.

---

## 1. Schonungslose Eigen-Analyse: Die 10 größten Schwächen des Ist-Zustands

1. **Winzige Klaustrophobie-Box statt mittelalterlicher Schlachtfelder:**  
   `MedievalLevelBuilder.gd` erzeugt nur `TERRAIN_SIZE = 74.0` mit `ARENA_BOUND = 28.8` in `CoreController.gd` (`~57,6m` Durchmesser). Bei `BASE_MAX_SPEED = 14.4` durchquert der Golem die gesamte Welt in rund **4 Sekunden** — es gibt null Erkundung, null Flankenmanöver und null Gefühl von Größe.
2. **Steriler, lebloser Einheitsboden ohne Splatting oder Mikro-Vegetation:**  
   Das Terrain-Mesh nutzt pro Biom exakt **ein einziges** `StandardMaterial3D` (`MOSS_GROUND`, `COBBLESTONE`, etc.) ohne Vertex-Color-Splatting. Straßen sind rechteckig aufgesetzte `BoxMesh`-Klötze (`_place_road_tile` mit `5.3 × 3.8m` entlang starrer `X`/`Z`-Achsen). Gras, Weizenhalme, Wildblumen, Büsche und Bodendecker fehlen komplett (`0` `MultiMeshInstance3D`-Instanzen).
3. **Geometrische „Klotz-Schachtel“-Mauer am Rand:**  
   Vier orthogonale Quaderwände (`ARENA_WALL_HALF = 30.8`) mit gleichförmigen Toren umschließen die Karte wie ein Beton-Kasten statt wie eine organisch eingebettete mittelalterliche Region mit Bergkämmen, Wäldern und Fernhorizont.
4. **Null Navigation & null Orientierung:**  
   Es gibt keine **Minimap**, keinen Kompass und keine Ziel-Richtungsanzeige. Sobald eine Map größer als ein Bildschirm wird, weiß der Spieler ohne Minimap nicht, wo Straßen, Dörfer, Belagerungsdepots oder Boss-Bastionen liegen.
5. **Passives „Steh-in-der-Mitte“-Wellen-Warten:**  
   `WaveSpawner.gd` spawnt alle Gegner starr auf 12 Ring-Punkten (`SP_01`..`SP_12` auf Radius `26.5m`), die stumpf Richtung `(0,0)` laufen. Es gibt keine Dorf-Garnisonen, keine Straßen-Patrouillen, keine Konvois und keine Festungen auf der Map.
6. **Zerstörung ohne Kettenreaktion, Spuren oder Konsequenz:**  
   Wenn ein Haus oder Lager zerbricht, verschwindet es ohne Trümmerhügel, ohne Domino-Druckwelle auf Nachbargebäude und ohne echte **Roll-Furchen** des tonnenschweren Steinkolosses im Boden.
7. **Fehlende Belohnung für Schwung & Zerstörungsrausch:**  
   Wer mit `15+` Steinen einen Hügel hinabrollt, erhält keine spürbare Hangabtriebs-/Schwung-Wucht (`Momentum`) und keinen steigenden **Verwüstungs-Combo**, der aggressives Durchpflügen ganzer Dörfer belohnt.
8. **Statische Standard-Materialien statt handgemachter Shader-Atmosphäre:**  
   Wasser (`WATER_STREAM`), Banner, Runen-Kerne und Wolkenschatten sind statische Standard-Shader — keine wehenden Fahnen im Wind, keine Schaumkanten am Fluss, kein fresnel-konturierter Runenglanz, keine dynamischen Wolkenschatten und keine Biom-Luftpartikel (Pollen, Nebel, Funken).
9. **Starrer Kamera-Anker & fehlende räumliche Tiefe:**  
   `MainArena.gd` klebt die Kamera mit festem `fov = 48.0` leicht gedämpft auf den Kern ohne **Look-Ahead** in Bewegungsrichtung, ohne Geschwindigkeits-FOV-Dynamik und ohne abgestimmte Fern-Nebeltiefe für weite Sichtlinien (`camera.far` nur Standardwert).
10. **Funktionales, aber trockenes HUD & fehlende Welt-Ambience:**  
    Die Panels in `HUD.gd` und `MainMenu.gd` bestehen aus simplen einfarbigen `StyleBoxFlat`-Boxen ohne mittelalterliche Doppelrahmen-Ornamentik, ohne Minimap/Objektive-Anzeige, ohne Combo-/Schwung-Badges und ohne prozedurale Welt-Ambience (Windrauschen, Kriegstrommeln bei Bosskämpfen).

---

## 2. Kreativer Masterplan & Neue Features

### A. Neue Welt-Dimension (`320m × 320m` = `~102.400 m²` vs. vorher `5.476 m²` → **18,7× Fläche**)
- **`PLAYABLE_HALF = 138.0`** (`276m × 276m` frei befahrbarer Raum + bis `320m` landschaftliche Kulisse mit Höhenzügen, Wäldern und Festungs-Horizonten).
- **Echte geschwungene Straßennetze & 4-Schicht-Terrain-Splatting (`terrain_splat.gdshader`):** Vertex-Colors (`R` = geschwungene Dorf-/Kopfsteinpflaster-Wege & Plätze, `G` = felsige Hänge/Klippen, `B` = Uferschlamm/Asche/Kornfeld) + prozedurale Makro-Variation + langsam ziehende **Wolkenschatten**.
- **Performance durch `MultiMeshInstance3D` (`WorldFoliageBuilder.gd`):** Bis zu `3.600+` windgebeugte Gras-/Weizenbüschel (die sich physiknah vom rollenden Koloss wegbiegen!), hunderte Wildblumen/Büsche und `400+` mehrstufige Nadel-/Eichenbäume als reine GPU-Instanzen.
- **10 unverwechselbare Distrikt-Layouts:** Jede Mission besitzt benannte Viertel (Dorfkern, Flussfurt/Brücken, Klosteranlage, Belagerungsring, Steinbruch-Terrassen, Thronhof-Bastion), Garnisons-Anker und eine klar lokalisierte **Boss-Bastion**.

### B. Eigene neue Gameplay-Erweiterungen (Säule 3)
1. **Hangabtrieb & Schwung-System (`Schwung` 1.0× bis 2.2×):**  
   Bergab-Rollen und hohe gehaltene Geschwindigkeit laden die Schwung-Anzeige auf, erhöhen Ramm-Schaden + Knockback, ziehen leichte Erd-Furchen/Staubfahnen hinter dem Koloss und geben bei voller Aufladung ein leichtes FOV-/Kamera-Feeling.
2. **Domino-Gebäudeeinsturz & Schlachtfeld-Ruinen (`DestructibleCamp.gd`):**  
   Stürzt ein Gebäude oder Pulverfass ein, löst die Einsturz-Druckwelle (`7.5m`) Kettenreaktionen auf nahe Strukturen & Gegner aus und hinterlässt dauerhafte, flach überrollbare **Trümmerhügel** + qualmende Schornsteine an intakten Häusern.
3. **Verwüstungs-Combo-Streak (`x2` bis `x10`):**  
   Rasches Zerlegen von Gegnern, Lagern und Konvois hält eine `4.5s`-Combo-Leiste am Leben: erhöht Runen-Splitter-Ertrag und Bewegungstempo mit aufsteigendem Audio-Klang.
4. **6 interaktive Welt-Begegnungen (`WorldPOI.gd`):**
   - **Belagerungs-Depot (`SIEGE_DEPOT`):** Stark bewachtes Waffenlager mit garantierten Geschütz-/Pulver-Drops.
   - **Uralter Runen-Schrein (`RUNE_SHRINE`):** Durchrollen aktiviert einen leuchtenden Runenstrahl mit `20s` Overdrive-Buff (Magnet + Feuerrate + Tempo).
   - **Runen-Schmiedealtar (`FORGE_ALTAR`):** Härtet und repariert alle angedockten Bauteile (`+50%` HP + Gold-Rüstung + Tribok-Fusions-Check).
   - **Nachschub-Konvoi (`SUPPLY_CONVOY`):** Patrouillierender gepanzerter Karren auf den geschwungenen Straßen mit reicher Beute.
   - **Schlüssel-Festung (`STRONGHOLD`):** Zerstören aller Festungen einer Mission erweckt den Boss dramatisch vorzeitig mit geschwächter Anfangsrüstung!
   - **Schatzkarren (`TREASURE_CART`):** Bewachte Beute-Karren abseits der Hauptstraßen.
5. **Lebendiges Sektor-Spawning & Distrikt-Garnisonen (`WaveSpawner.gd`):**  
   Keine leeren Anmarschwege über `140m`: neue Wellen spawnen taktisch im `26m–44m`-Ring um den Koloss, während feste Dorf-Garnisonen & Elite-Champions die Viertel bewachen.

---

## 3. Umsetzungs-Blöcke & Verifikations-Checkliste

- [x] **Phase 0:** Analyse & `DESIGN_OVERHAUL.md` erstellt
- [x] **Block 1:** 5 Custom Stylized Shaders (`terrain_splat`, `medieval_water`, `stylized_grass`, `banner_wave`, `rune_energy`)
- [x] **Block 2:** `320m × 320m` Weltenbau, Vertex-Splatting, geschwungene Straßen, 10 Distrikt-Layouts & `MultiMesh`-Vegetation (`WorldFoliageBuilder.gd`)
- [x] **Block 3:** Dynamische Weltgrenzen, Schwung- & Combo-System, Distrikt-Garnisonen, Elite-Champions & Sektor-Spawning
- [ ] **Block 4:** 6 interaktive Welt-POIs (`WorldPOI.gd`), Domino-Einsturz + Ruinen, Look-Ahead-Kamera & Biom-Luftpartikel
- [ ] **Block 5:** Art-Direction-Harmonisierung, shader-gestützte Materialien, flatternde Banner, Landmark-Bauten & `320m`-Post-Processing
- [ ] **Block 6:** Lebendige Mittelalter-Ambience, Boss-Kriegstrommeln & neue Combo-/Schrein-/Schmiede-SFX
- [ ] **Block 7:** Handgefertigtes Indie-UI, Live-Vektor-Minimap (`MinimapWidget.gd`), Combo-/Schwung-HUD & ausgebautes 3D-Diorama-Menü
- [ ] **Block 8:** Großwelt-QA-Testsuite (`AutoPlaytest.gd`), Performance-Härtung (`avg_step_ms`), Doku-Update & finaler Push
