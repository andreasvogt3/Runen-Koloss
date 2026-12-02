class_name MissionData
extends Resource

## Datengetriebene Definition einer der 10 Kampagnen-Missionen von Runen-Koloss.

enum BiomeType {
	MILL_VILLAGE,
	MARKET_TOWN,
	RIVER_BRIDGE,
	MISTY_FOREST,
	STONE_QUARRY,
	RUINED_ABBEY,
	WAR_CAMP,
	BURNING_FIELDS,
	CASTLE_BASTION,
	THRONE_COURT
}

@export var mission_id: int = 1
@export var title: String = "Brennendes Muehlendorf"
@export var subtitle: String = "Sonniges Bauerndorf mit Windmuehlen & Zaeunen"
@export var biome_type: BiomeType = BiomeType.MILL_VILLAGE
@export var lighting_preset: int = 1
@export var village_density: float = 1.0
@export var wave_count: int = 3
@export var base_enemy_count: int = 8
@export var hp_multiplier: float = 1.0
@export var damage_multiplier: float = 1.0
@export var archer_weight: float = 0.25
@export var lancer_weight: float = 0.0
@export var catapult_weight: float = 0.0
@export var boss_data_path: String = "res://enemies/bosses/boss_01.tres"
@export var boss_display_name: String = "Der Dorfvogt (Erntewagen)"
@export var reward_description: String = "+10% Runen-Splitter & naechstes Gebiet freigeschaltet"
