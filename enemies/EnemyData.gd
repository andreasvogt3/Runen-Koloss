class_name EnemyData
extends Resource

## Datengetriebene Konfiguration eines mittelalterlichen Gegnertyps.

enum EnemyType { FOOTMAN, ARCHER, LANCER, SIEGE_CATAPULT }

@export var enemy_name: String = "Fussknecht"
@export var enemy_type: EnemyType = EnemyType.FOOTMAN
@export var max_hp: float = 42.0
@export var move_speed: float = 4.6
@export var attack_damage: float = 10.0
@export var attack_range: float = 1.9
@export var attack_cooldown: float = 1.1
@export var is_ranged: bool = false
@export var fires_flaming_arrows: bool = false
@export var is_arrow_attack: bool = false
@export var projectile_speed: float = 18.0
@export var aoe_radius: float = 0.0
@export var charge_multiplier: float = 1.0
@export var knockback_resistance: float = 0.1
@export var xp_value: int = 8
@export var primary_color: Color = Color(0.722, 0.231, 0.231, 1.0)
@export var secondary_color: Color = Color(0.263, 0.286, 0.322, 1.0)
@export var collision_radius: float = 0.55
