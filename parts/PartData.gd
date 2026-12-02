class_name PartData
extends Resource

## Datengetriebene Definition eines mittelalterlichen Runen-Koloss-Bauteils.

enum PartCategory { WOOD, STONE, RANGED, MELEE }

enum MeshType {
	PALISADE,
	WOOD_SHIELD,
	CASTLE_MERLON,
	MILLSTONE,
	BALLISTA,
	CATAPULT,
	SPEAR_BARRICADE,
	PITCH_CAULDRON,
	TREBUCHET
}

@export var part_name: String = "Palisade"
@export var category: PartCategory = PartCategory.WOOD
@export var max_hp: float = 50.0
@export var weight: float = 4.0
@export var is_flammable: bool = true
@export var weapon_damage: float = 0.0
@export var fire_rate: float = 0.0
@export var color: Color = Color(0.486, 0.325, 0.2, 1.0)
@export var mesh_type: MeshType = MeshType.PALISADE

@export var accent_color: Color = Color(0.263, 0.286, 0.322, 1.0)
@export var contact_damage: float = 12.0
@export var shrapnel_damage: float = 28.0
@export var projectile_range: float = 16.0
@export var projectile_speed: float = 24.0
@export var is_aoe_projectile: bool = false
@export var aoe_radius: float = 0.0
@export var causes_burn: bool = false
@export var is_merged_upgrade: bool = false
