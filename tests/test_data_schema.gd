extends GutTest


# covers: AC-1, AC-6, AC-7
func test_core_refcounted_models_round_trip_and_clone() -> void:
	var player: PlayerData = (
		PlayerData
		. new()
		. from_dict(
			{
				"schema_version": 1,
				"id": "player_1",
				"name": "Test Player",
				"shirt_number": 9,
				"natural_position": "ST",
				"secondary_positions": ["W"],
				"outfield_attrs": {"passing": 70, "shooting": 80},
				"gk_attrs": {"reflexes": 40},
				"personality": {"creative": 65, "tactical_awareness": 60},
				"ext": {"future_field": true},
			}
		)
	)

	var copied: PlayerData = player.clone()
	copied.name = "Changed Copy"
	copied.ext["future_field"] = false

	assert_eq(player.name, "Test Player")
	assert_eq(player.ext["future_field"], true)
	assert_eq(copied.to_dict()["name"], "Changed Copy")


# covers: AC-2
func test_tactical_slot_custom_anchor_round_trip() -> void:
	var slot: TacticalSlotData = (
		TacticalSlotData
		. new()
		. from_dict(
			{
				"slot_index": 7,
				"position_code": "AM",
				"player_id": "player_1",
				"has_custom_anchor": true,
				"custom_anchor": {"x": 0.65, "y": 0.25},
				"role_id": "am",
				"duty": "attack",
				"roam": true,
			}
		)
	)

	var restored: TacticalSlotData = TacticalSlotData.new().from_dict(slot.to_dict())
	assert_eq(restored.custom_anchor, Vector2(0.65, 0.25))
	assert_true(restored.roam)
	assert_eq(restored.duty, "attack")


# covers: AC-1, AC-2, AC-6
func test_data_registry_loads_all_builtin_data() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var result: LoadResultData = registry.load_all("res://data")

	assert_eq(result.errors, [])
	assert_eq(result.clubs.size(), 4)
	assert_eq(result.formations.size(), 3)
	assert_eq(result.tactics.size(), 4)
	assert_not_null(result.tuning)

	for club: ClubData in result.clubs:
		assert_true(club.players.size() >= 11)
		assert_true(club.players.size() <= 25)
		assert_not_null(club.home_kit)
		assert_not_null(club.away_kit)
		assert_true(registry.tactics.has(club.default_setup_id))

	for formation: FormationData in result.formations:
		assert_eq(formation.slots.size(), 11)

	for tactic: TacticalSetupData in result.tactics:
		assert_eq(tactic.slots.size(), 11)
		assert_true(tactic.bench_player_ids.size() <= 7)
		var club: ClubData = registry.get_club(tactic.club_id)
		var roster_ids: Dictionary = {}
		for player: PlayerData in club.players:
			roster_ids[player.id] = true
		var starter_ids: Dictionary = {}
		for slot: TacticalSlotData in tactic.slots:
			assert_false(starter_ids.has(slot.player_id))
			assert_true(roster_ids.has(slot.player_id))
			starter_ids[slot.player_id] = true
		for bench_player_id: String in tactic.bench_player_ids:
			assert_false(starter_ids.has(bench_player_id))
			assert_true(roster_ids.has(bench_player_id))


# covers: AC-3, AC-5
func test_match_config_resolves_builtin_kit_clash_and_isolates_setup() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var harbor: ClubData = registry.get_club("harbor_fc")
	var redwood: ClubData = registry.get_club("redwood_athletic")
	var harbor_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var redwood_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var tuning: MatchTuningData = registry.get_tuning()

	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	var result: MatchConfigResultData = builder.build(
		harbor, harbor_setup, redwood, redwood_setup, tuning, 2026
	)

	assert_eq(result.errors, [])
	assert_not_null(result.config)
	assert_true(result.config.use_away_kit_for_away)
	assert_eq(result.config.home_kit_resolved.to_dict(), harbor.home_kit.to_dict())
	assert_eq(result.config.away_kit_resolved.to_dict(), redwood.away_kit.to_dict())

	harbor_setup.slots[0].player_id = "harbor_12"
	assert_ne(result.config.home_setup.slots[0].player_id, harbor_setup.slots[0].player_id)


# covers: AC-3
func test_match_config_keeps_home_kit_when_primary_colors_do_not_clash() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var harbor: ClubData = registry.get_club("harbor_fc")
	var coastal: ClubData = registry.get_club("coastal_united")
	var harbor_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var coastal_setup: TacticalSetupData = registry.get_tactic("coastal_united_352")
	var tuning: MatchTuningData = registry.get_tuning()

	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	var result: MatchConfigResultData = builder.build(
		harbor, harbor_setup, coastal, coastal_setup, tuning, 2027
	)

	assert_eq(result.errors, [])
	assert_not_null(result.config)
	assert_false(result.config.use_away_kit_for_away)
	assert_eq(result.config.away_kit_resolved.to_dict(), coastal.home_kit.to_dict())


# covers: AC-3
func test_match_config_accepts_roster_players_in_any_position() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var harbor: ClubData = registry.get_club("harbor_fc")
	var coastal: ClubData = registry.get_club("coastal_united")
	var harbor_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	var coastal_setup: TacticalSetupData = registry.get_tactic("coastal_united_352")
	var striker_slot_index: int = -1

	for index: int in range(harbor_setup.slots.size()):
		if harbor_setup.slots[index].player_id == "harbor_11":
			striker_slot_index = index
			break

	if striker_slot_index < 1:
		assert_true(false, "Expected the built in striker to occupy an outfield slot")
		return

	var goalkeeper_id: String = harbor_setup.slots[0].player_id
	harbor_setup.slots[0].player_id = harbor_setup.slots[striker_slot_index].player_id
	harbor_setup.slots[striker_slot_index].player_id = goalkeeper_id

	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	var result: MatchConfigResultData = builder.build(
		harbor, harbor_setup, coastal, coastal_setup, registry.get_tuning(), 2028
	)

	assert_eq(result.errors, [])
	assert_not_null(result.config)


# covers: AC-5
func test_substitution_command_rejects_fifth_and_sixth_changes() -> void:
	var state: MatchStateData = MatchStateData.new()
	state.subs_used_home = 5
	var tuning: MatchTuningData = MatchTuningData.new()
	tuning.max_substitutions = 5
	var setup: TacticalSetupData = TacticalSetupData.new()
	setup.club_id = "test_club"
	for index: int in range(11):
		var slot: TacticalSlotData = TacticalSlotData.new()
		slot.slot_index = index
		slot.player_id = "player_%d" % index
		setup.slots.append(slot)
	setup.bench_player_ids = ["bench_1"]
	var command: SubstitutionCommand = SubstitutionCommand.new()
	command.team_id = "home"
	command.out_player_id = "player_1"
	command.in_player_id = "bench_1"

	var errors: Array[String] = command.validate(state, setup, tuning)
	assert_eq(errors.size(), 1)


# covers: AC-4, AC-6
func test_save_repository_persists_and_skips_corrupt_json() -> void:
	var root: String = "user://test_data_schema"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	setup.id = "harbor_custom_test"
	setup.is_custom = true
	setup.ext["test"] = true
	setup.mentality = 5
	setup.slots[0].has_custom_anchor = true
	setup.slots[0].custom_anchor = Vector2(0.42, 0.58)
	var setup_result: SaveResultData = repository.save_tactic(setup)
	assert_true(setup_result.ok)

	var loaded_tactics: LoadResultData = repository.load_tactics("harbor_fc")
	assert_eq(loaded_tactics.tactics.size(), 1)
	assert_true(loaded_tactics.tactics[0].ext["test"])
	assert_eq(loaded_tactics.tactics[0].mentality, 5)
	assert_eq(loaded_tactics.tactics[0].slots[0].custom_anchor, Vector2(0.42, 0.58))

	var corrupt_path: String = root.path_join("tactics").path_join("corrupt.json")
	var corrupt_file: FileAccess = FileAccess.open(corrupt_path, FileAccess.WRITE)
	corrupt_file.store_string("{bad json")
	corrupt_file.close()

	var incompatible_path: String = root.path_join("tactics").path_join("future.json")
	var incompatible_data: Dictionary = setup.to_dict()
	incompatible_data["schema_version"] = 2
	var incompatible_file: FileAccess = FileAccess.open(incompatible_path, FileAccess.WRITE)
	incompatible_file.store_string(JSON.stringify(incompatible_data))
	incompatible_file.close()

	var recovered: LoadResultData = repository.load_tactics()
	assert_eq(recovered.tactics.size(), 1)
	assert_eq(recovered.warnings.size(), 2)

	var report: MatchReportData = MatchReportData.new()
	report.match_id = "match_test"
	report.home_club_id = "harbor_fc"
	report.away_club_id = "coastal_united"
	report.home_score = 2
	report.away_score = 1
	report.home_stats = TeamMatchStatsData.new()
	report.home_stats.goals = 2
	report.home_stats.passes = 31
	report.away_stats = TeamMatchStatsData.new()
	var rating: PlayerMatchSummaryData = PlayerMatchSummaryData.new()
	rating.player_id = "harbor_11"
	rating.team_id = "harbor_fc"
	rating.rating = 8.25
	report.player_ratings.append(rating)
	var event: MatchEventData = MatchEventData.new()
	event.event_id = 1
	event.event_type = "goal"
	event.primary_player_id = "harbor_11"
	event.meta["minute"] = 42.0
	report.key_events.append(event)
	report.ext["custom_report_field"] = "preserved"
	var report_result: SaveResultData = repository.save_match_report(report)
	assert_true(report_result.ok)

	var reports: LoadResultData = repository.list_match_reports()
	assert_eq(reports.items.size(), 1)
	var loaded_report: MatchReportData = reports.items[0] as MatchReportData
	assert_eq(loaded_report.home_score, 2)
	assert_eq(loaded_report.away_score, 1)
	assert_eq(loaded_report.home_stats.passes, 31)
	assert_eq(loaded_report.player_ratings[0].rating, 8.25)
	assert_eq(loaded_report.key_events[0].meta["minute"], 42.0)
	assert_eq(loaded_report.ext["custom_report_field"], "preserved")


# covers: AC-2, AC-5
func test_match_snapshots_round_trip_renderable_fields() -> void:
	var ball: BallSnapshotData = BallSnapshotData.new()
	ball.position = Vector2(12.5, 37.25)
	ball.velocity = Vector2(4.0, -2.0)
	ball.owner_player_id = "harbor_9"
	ball.last_touch_team_id = "harbor_fc"
	ball.kick_cooldown_ticks = 3
	var restored_ball: BallSnapshotData = BallSnapshotData.new().from_dict(ball.to_dict())

	assert_eq(restored_ball.position, ball.position)
	assert_eq(restored_ball.velocity, ball.velocity)
	assert_eq(restored_ball.owner_player_id, ball.owner_player_id)
	assert_eq(restored_ball.last_touch_team_id, ball.last_touch_team_id)
	assert_eq(restored_ball.kick_cooldown_ticks, ball.kick_cooldown_ticks)

	var player: PlayerMatchData = PlayerMatchData.new()
	player.player_id = "harbor_9"
	player.team_id = "harbor_fc"
	player.position = Vector2(20.0, 40.0)
	player.velocity = Vector2(1.0, 2.0)
	player.stamina = 82.5
	player.state = "chase"
	player.facing_dir = Vector2.RIGHT
	player.shirt_number = 9
	player.role_group = "FWD"
	var restored_player: PlayerMatchData = PlayerMatchData.new().from_dict(player.to_dict())

	assert_eq(restored_player.position, player.position)
	assert_eq(restored_player.velocity, player.velocity)
	assert_eq(restored_player.stamina, player.stamina)
	assert_eq(restored_player.state, player.state)
	assert_eq(restored_player.facing_dir, player.facing_dir)
	assert_eq(restored_player.shirt_number, player.shirt_number)
	assert_eq(restored_player.role_group, player.role_group)


# covers: AC-2, AC-4
func test_match_config_clone_copies_formation_snapshots() -> void:
	var config: MatchConfigData = MatchConfigData.new()
	var formation: FormationData = FormationData.new()
	formation.id = "test_formation"
	var slot: FormationSlotData = FormationSlotData.new()
	slot.anchor = Vector2(0.35, 0.4)
	formation.slots.append(slot)
	config.home_formation = formation
	config.away_formation = formation.clone()

	var copied: MatchConfigData = config.clone()
	copied.home_formation.slots[0].anchor = Vector2(0.8, 0.8)

	assert_eq(config.home_formation.slots[0].anchor, Vector2(0.35, 0.4))
	assert_eq(copied.away_formation.slots[0].anchor, Vector2(0.35, 0.4))


# covers: AC-3, AC-4
func test_match_tuning_loads_simulation_values() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var result: LoadResultData = registry.load_all("res://data")
	var tuning: MatchTuningData = result.tuning

	assert_eq(result.errors, [])
	assert_eq(tuning.ball_drag, 0.85)
	assert_eq(tuning.ball_bounce, 0.78)
	assert_eq(tuning.ball_capture_radius_m, 1.8)
	assert_eq(tuning.kick_cooldown_ticks, 8)
	assert_eq(tuning.kick_speed_pass_mps, 14.5)
	assert_eq(tuning.kick_speed_shot_mps, 30.0)
	assert_eq(tuning.player_base_speed_mps, 6.4)
	assert_eq(tuning.player_chase_speed_mps, 7.2)
	assert_eq(tuning.gk_lateral_speed_mps, 5.6)
	assert_eq(tuning.gk_base_offset_m, 3.5)
	assert_eq(tuning.gk_max_advance_m, 28.0)


# covers: AC-2, AC-4
func test_match_config_builder_copies_resolved_formations() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var home_club: ClubData = registry.get_club("harbor_fc")
	var away_club: ClubData = registry.get_club("redwood_athletic")
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442")
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433")
	var home_formation: FormationData = registry.get_formation(home_setup.formation_id)
	var away_formation: FormationData = registry.get_formation(away_setup.formation_id)
	var builder: MatchConfigBuilder = MatchConfigBuilder.new()
	var result: MatchConfigResultData = builder.build(
		home_club,
		home_setup,
		away_club,
		away_setup,
		registry.get_tuning(),
		303,
		home_formation,
		away_formation
	)

	assert_eq(result.errors, [])
	assert_not_null(result.config)
	assert_ne(result.config.home_formation, home_formation)
	assert_ne(result.config.away_formation, away_formation)
	assert_eq(result.config.home_formation.to_dict(), home_formation.to_dict())
	assert_eq(result.config.away_formation.to_dict(), away_formation.to_dict())


# covers: AC-6
func test_save_repository_skips_bad_nested_types_and_recovers_backup() -> void:
	var root: String = "user://test_save_recovery"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	setup.id = "harbor_backup_only"
	setup.is_custom = true
	var bak_path: String = root.path_join("tactics").path_join("harbor_backup_only.json.bak")
	var bak_file: FileAccess = FileAccess.open(bak_path, FileAccess.WRITE)
	bak_file.store_string(JSON.stringify(setup.to_dict()))
	bak_file.close()

	var bad_ext_data: Dictionary = setup.to_dict()
	bad_ext_data["id"] = "harbor_bad_ext"
	bad_ext_data["ext"] = null
	var bad_ext_path: String = root.path_join("tactics").path_join("harbor_bad_ext.json")
	var bad_ext_file: FileAccess = FileAccess.open(bad_ext_path, FileAccess.WRITE)
	bad_ext_file.store_string(JSON.stringify(bad_ext_data))
	bad_ext_file.close()

	var bad_anchor_data: Dictionary = setup.to_dict()
	bad_anchor_data["id"] = "harbor_bad_anchor"
	bad_anchor_data["slots"][0]["custom_anchor"] = []
	var bad_anchor_path: String = root.path_join("tactics").path_join("harbor_bad_anchor.json")
	var bad_anchor_file: FileAccess = FileAccess.open(bad_anchor_path, FileAccess.WRITE)
	bad_anchor_file.store_string(JSON.stringify(bad_anchor_data))
	bad_anchor_file.close()

	var loaded: LoadResultData = repository.load_tactics("harbor_fc")
	assert_eq(loaded.tactics.size(), 1)
	assert_eq(loaded.tactics[0].id, "harbor_backup_only")
	assert_true(loaded.warnings.size() >= 3)
	DirAccess.remove_absolute(root.path_join("tactics").path_join("harbor_backup_only.json"))
	DirAccess.remove_absolute(bad_ext_path)
	DirAccess.remove_absolute(bad_anchor_path)


# covers: AC-5, AC-6
func test_data_registry_rejects_out_of_order_slots_and_missing_tuning_version() -> void:
	var registry: DataRegistry = DataRegistry.new()
	var errors: Array[String] = []
	var bad_tuning: Dictionary = {"id": "default"}
	assert_false(registry._validate_raw_schema_version(bad_tuning, "match tuning", errors))
	assert_false(errors.is_empty())

	var formation: FormationData = FormationData.new()
	formation.id = "out_of_order"
	for index: int in range(11):
		var slot: FormationSlotData = FormationSlotData.new()
		slot.slot_index = 1 if index == 0 else (0 if index == 1 else index)
		slot.position_code = "GK" if slot.slot_index == 0 else "CB"
		slot.anchor = Vector2(0.5, 0.5)
		slot.allowed_duties = ["defend"]
		formation.slots.append(slot)
	var formation_errors: Array[String] = registry._validate_formation(formation)
	assert_false(formation_errors.is_empty())


# covers: AC-5
func test_match_config_builder_rejects_bad_bench_and_generates_unique_ids() -> void:
	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var home_club: ClubData = registry.get_club("harbor_fc")
	var away_club: ClubData = registry.get_club("redwood_athletic")
	var home_setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	var away_setup: TacticalSetupData = registry.get_tactic("redwood_athletic_433").clone()
	var builder: MatchConfigBuilder = MatchConfigBuilder.new()

	var first: MatchConfigResultData = builder.build(
		home_club, home_setup, away_club, away_setup, registry.get_tuning(), -42
	)
	var second: MatchConfigResultData = builder.build(
		home_club, home_setup, away_club, away_setup, registry.get_tuning(), -42
	)
	assert_eq(first.errors, [])
	assert_eq(second.errors, [])
	assert_ne(first.config.match_id, second.config.match_id)
	assert_false(first.config.match_id.begins_with("-"))

	home_setup.bench_player_ids.append("missing_player")
	var invalid_bench: MatchConfigResultData = builder.build(
		home_club, home_setup, away_club, away_setup, registry.get_tuning(), 42
	)
	assert_false(invalid_bench.errors.is_empty())
