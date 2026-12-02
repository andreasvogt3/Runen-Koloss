class_name UpgradeData
extends Resource

## Permanentes Run-Upgrade fuer die Auswahl zwischen den Wellen.

enum StatType {
	MAGNET_POWER,
	CORE_HP,
	AGILITY,
	SHRAPNEL_POWER,
	PART_ARMOR,
	WEAPON_POWER
}

@export var upgrade_id: String = ""
@export var title: String = "Upgrade"
@export var description: String = ""
@export var accent_color: Color = Color(0.22, 0.714, 1.0, 1.0)
@export var stat_type: StatType = StatType.MAGNET_POWER
@export var value: float = 0.2
