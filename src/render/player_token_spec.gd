class_name PlayerTokenSpec
extends RefCounted

var shirt_number: int = 0
var role_group: String = "MID"
var primary_color: Color = Color("#07111d")
var secondary_color: Color = Color("#e9eef2")
var number_color: Color = Color("#e9eef2")
var stamina_ratio: float = 1.0
var is_selected: bool = false
var show_stamina_ring: bool = true


func with_values(
	p_shirt_number: int,
	p_role_group: String,
	p_primary_color: Color,
	p_secondary_color: Color,
	p_number_color: Color,
	p_stamina_ratio: float,
	p_is_selected: bool,
	p_show_stamina_ring: bool
) -> PlayerTokenSpec:
	shirt_number = p_shirt_number
	role_group = normalize_role_group(p_role_group)
	primary_color = p_primary_color
	secondary_color = p_secondary_color
	number_color = p_number_color
	stamina_ratio = clampf(p_stamina_ratio, 0.0, 1.0)
	is_selected = p_is_selected
	show_stamina_ring = p_show_stamina_ring
	return self


static func normalize_role_group(role_code: String) -> String:
	match role_code.to_upper():
		"GK":
			return "GK"
		"CB", "FB", "LB", "RB", "WB", "DEF":
			return "DEF"
		"DM", "CM", "AM", "MID":
			return "MID"
		"W", "LW", "RW", "ST", "CF", "FWD":
			return "FWD"
		_:
			return "MID"
