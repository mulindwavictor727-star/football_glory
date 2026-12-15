extends SceneTree

## Temporary duel contrast probe: same pairing run with attributes swapped to
## show tackling/strength vs dribbling/composure move the win rate.


func _init() -> void:
	var config: MatchConfigData = MatchConfigData.new()
	config.tuning.pitch_width_m = 68.0
	config.tuning.pitch_length_m = 105.0
	var strong_data: PlayerData = _roster(
		"strong", {"tackling": 95, "strength": 90, "composure": 80}
	)
	var weak_data: PlayerData = _roster(
		"weak", {"dribbling": 95, "ball_control": 90, "composure": 85, "strength": 85}
	)
	var mid_data: PlayerData = _roster("mid", {"tackling": 60, "strength": 60, "composure": 60})
	var mid_carrier: PlayerData = _roster(
		"midc", {"dribbling": 60, "ball_control": 60, "composure": 60, "strength": 60}
	)
	var rng: MatchRng = MatchRng.new(11)
	print(
		(
			"strong tackler vs elite carrier : %s"
			% _rate("strong", "weak", strong_data, weak_data, config, rng)
		)
	)
	print(
		(
			"mid tackler vs elite carrier    : %s"
			% _rate("mid", "weak", mid_data, weak_data, config, rng)
		)
	)
	print(
		(
			"strong tackler vs mid carrier   : %s"
			% _rate("strong", "midc", strong_data, mid_carrier, config, rng)
		)
	)
	quit(0)


func _rate(
	challenger_id: String,
	carrier_id: String,
	challenger_data: PlayerData,
	carrier_data: PlayerData,
	config: MatchConfigData,
	rng: MatchRng
) -> String:
	var wins: int = 0
	var attempts: int = 300
	for _i in range(attempts):
		var challenger: PlayerMatchData = PlayerMatchData.new()
		challenger.player_id = challenger_id
		challenger.team_id = "home"
		var carrier: PlayerMatchData = PlayerMatchData.new()
		carrier.player_id = carrier_id
		carrier.team_id = "away"
		if DuelResolver.new().resolve_tackle(
			challenger, carrier, challenger_data, carrier_data, config.tuning, rng
		):
			wins += 1
	return "%d/%d (%.0f%%)" % [wins, attempts, float(wins) / attempts * 100.0]


func _roster(player_id: String, attrs: Dictionary) -> PlayerData:
	var outfield: Dictionary = {}
	var gk: Dictionary = {}
	var personality: Dictionary = {}
	for key: String in attrs:
		outfield[key] = attrs[key]
	return (
		PlayerData
		. new()
		. from_dict(
			{
				"id": player_id,
				"shirt_number": 9,
				"outfield_attrs": outfield,
				"gk_attrs": gk,
				"personality": personality,
			}
		)
	)
