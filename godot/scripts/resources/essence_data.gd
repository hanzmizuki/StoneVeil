class_name EssenceData
extends Resource
## Data resource defining a monster essence for Dungeon & Stone progression.

@export var id: String = ""
@export var display_name: String = ""
@export var orb_color: Color = Color.WHITE
@export var synergy_tag: StringName = &"Beast"
@export var conflict_tag: StringName = &"Stone"
@export var passive_type: String = ""
@export var passive_value: float = 0.0
@export var active_skill_id: String = ""
@export var cooldown: float = 8.0
@export_multiline var description: String = ""


func get_aura_description() -> String:
	return "%s Orb - %s Aura. Effects Unknown" % [get_color_name(), synergy_tag]


func get_color_name() -> String:
	if orb_color.r > 0.7 and orb_color.g < 0.3 and orb_color.b < 0.3:
		return "Crimson"
	elif orb_color.b > 0.7 and orb_color.r < 0.5:
		return "Azure"
	elif orb_color.g > 0.7 and orb_color.r < 0.5:
		return "Emerald"
	elif orb_color.r > 0.5 and orb_color.b > 0.5:
		return "Amethyst"
	elif orb_color.r > 0.6 and orb_color.g > 0.4 and orb_color.b < 0.3:
		return "Amber"
	return "Gleaming"
