class_name MatchSides
extends RefCounted

## Shared pitch-side helpers. Teams swap which end they attack at half time;
## every sim module must agree on the mapping, so it lives in one place.


static func attack_direction(team_id: String, config: MatchConfigData, half_number: int) -> float:
	var home_attacks_up: bool = half_number == 1
	if team_id == config.home_club_id:
		return -1.0 if home_attacks_up else 1.0
	return 1.0 if home_attacks_up else -1.0


static func defending_goal_y(team_id: String, config: MatchConfigData, half_number: int) -> float:
	if config == null or config.tuning == null:
		return 0.0
	var attacks_up: bool = half_number == 1
	if team_id == config.home_club_id:
		return config.tuning.pitch_length_m if attacks_up else 0.0
	return 0.0 if attacks_up else config.tuning.pitch_length_m
