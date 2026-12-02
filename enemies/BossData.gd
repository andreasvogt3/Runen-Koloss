class_name BossData
extends Resource

## Datengetriebene Konfiguration fuer die 10 einzigartigen Bosskaempfe.

enum BossArchetype {
	HARVEST_WAGON,
	PYRO_CART,
	SHIELD_COLOSSUS,
	FOREST_SAW,
	GRANITE_BREAKER,
	BELL_SHRINE,
	IRON_TRAIN,
	FIRE_TREBUCHET,
	TWIN_TOWERS,
	RUNE_TITAN
}

@export var boss_name: String = "Der Dorfvogt"
@export var boss_title: String = "Gepanzerter Erntewagen"
@export var archetype: BossArchetype = BossArchetype.HARVEST_WAGON
@export var max_hp: float = 580.0
@export var move_speed: float = 4.6
@export var contact_damage: float = 18.0
@export var special_damage: float = 26.0
@export var special_cooldown: float = 4.2
@export var phase_count: int = 1
@export var collision_radius: float = 1.45
@export var primary_color: Color = Color(0.62, 0.22, 0.18, 1.0)
@export var accent_color: Color = Color(0.88, 0.68, 0.24, 1.0)
