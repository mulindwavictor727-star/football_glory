extends GutTest

## Coverage for SaveRepository: custom tactic persistence, corrupt and
## damaged save recovery, backup and interrupted write handling, and
## match report round trips. Split from test_data_schema.gd to keep both
## suites under the gdlint public method limit.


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


# covers: AC-4, AC-6
func test_save_repository_skips_damaged_nested_fields() -> void:
	var root: String = "user://test_damaged_saves"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var tactic_path: String = root.path_join("tactics").path_join("damaged_tactic.json")
	var tactic_file: FileAccess = FileAccess.open(tactic_path, FileAccess.WRITE)
	(
		tactic_file
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 1,
						"id": "damaged_tactic",
						"club_id": "harbor_fc",
						"is_custom": true,
						"slots": [{"slot_index": 0, "custom_anchor": []}],
						"bench_player_ids": [],
						"ext": null,
					}
				)
			)
		)
	)
	tactic_file.close()

	var report_dir: String = root.path_join("reports")
	for case: Dictionary in [
		{"file": "bad_ext.json", "data": {"schema_version": 1, "match_id": "bad_ext", "ext": null}},
		{
			"file": "bad_stats.json",
			"data": {"schema_version": 1, "match_id": "bad_stats", "home_stats": null},
		},
		{
			"file": "bad_ratings.json",
			"data":
			{
				"schema_version": 1,
				"match_id": "bad_ratings",
				"player_ratings": [null],
			},
		},
	]:
		var report_file: FileAccess = FileAccess.open(
			report_dir.path_join(str(case["file"])), FileAccess.WRITE
		)
		report_file.store_string(JSON.stringify(case["data"]))
		report_file.close()

	var tactics: LoadResultData = repository.load_tactics()
	assert_eq(tactics.tactics.size(), 0)
	assert_false(tactics.warnings.is_empty())

	var reports: LoadResultData = repository.list_match_reports()
	assert_eq(reports.items.size(), 0)
	assert_eq(reports.warnings.size(), 3)


# covers: AC-4, AC-6
func test_save_repository_recovers_backup_only_saves() -> void:
	var root: String = "user://test_recovery_saves"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	setup.id = "recovery_tactic"
	setup.is_custom = true
	assert_true(repository.save_tactic(setup).ok)

	var tactic_json: String = root.path_join("tactics").path_join("recovery_tactic.json")
	var tactic_bak: String = tactic_json + ".bak"
	assert_eq(DirAccess.rename_absolute(tactic_json, tactic_bak), OK)

	var recovered_tactics: LoadResultData = repository.load_tactics()
	assert_eq(recovered_tactics.tactics.size(), 1)
	assert_eq(recovered_tactics.tactics[0].id, "recovery_tactic")
	assert_true(FileAccess.file_exists(tactic_json))

	var report: MatchReportData = MatchReportData.new()
	report.match_id = "recovery_match"
	assert_true(repository.save_match_report(report).ok)

	var report_json: String = root.path_join("reports").path_join("recovery_match.json")
	var report_tmp: String = report_json + ".tmp"
	assert_eq(DirAccess.remove_absolute(report_json), OK)
	var tmp_file: FileAccess = FileAccess.open(report_tmp, FileAccess.WRITE)
	tmp_file.store_string(JSON.stringify(report.to_dict()))
	tmp_file.close()

	var recovered_reports: LoadResultData = repository.list_match_reports()
	assert_eq(recovered_reports.items.size(), 1)
	var loaded_report: MatchReportData = recovered_reports.items[0] as MatchReportData
	assert_eq(loaded_report.match_id, "recovery_match")


# covers: AC-4, AC-6
func test_delete_tactic_removes_backup_and_tmp_recovery_files() -> void:
	var root: String = "user://test_delete_tactic"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var registry: DataRegistry = DataRegistry.new()
	registry.load_all("res://data")
	var setup: TacticalSetupData = registry.get_tactic("harbor_fc_442").clone()
	setup.id = "doomed_tactic"
	setup.is_custom = true
	assert_true(repository.save_tactic(setup).ok)
	setup.mentality = 5
	assert_true(repository.save_tactic(setup).ok)

	var tactic_json: String = root.path_join("tactics").path_join("doomed_tactic.json")
	assert_true(FileAccess.file_exists(tactic_json + ".bak"))

	assert_true(repository.delete_tactic("doomed_tactic"))
	assert_false(FileAccess.file_exists(tactic_json))
	assert_false(FileAccess.file_exists(tactic_json + ".bak"))
	assert_false(FileAccess.file_exists(tactic_json + ".tmp"))

	var loaded: LoadResultData = repository.load_tactics()
	assert_eq(loaded.tactics.size(), 0)
	assert_false(FileAccess.file_exists(tactic_json))


# covers: AC-4, AC-6
func test_save_repository_skips_damaged_scalar_and_point_fields() -> void:
	var root: String = "user://test_damaged_scalar_saves"
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var tactic_path: String = root.path_join("tactics").path_join("bad_flags.json")
	var tactic_file: FileAccess = FileAccess.open(tactic_path, FileAccess.WRITE)
	(
		tactic_file
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 1,
						"id": "bad_flags",
						"club_id": "harbor_fc",
						"is_custom": true,
						"slots":
						[
							{
								"slot_index": 0,
								"roam": "yes",
								"custom_anchor": {"x": [], "y": 0.5},
							}
						],
						"bench_player_ids": [],
					}
				)
			)
		)
	)
	tactic_file.close()

	var report_path: String = root.path_join("reports").path_join("bad_event.json")
	var report_file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	(
		report_file
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 1,
						"match_id": "bad_event",
						"key_events": [{"event_id": 1, "pitch_pos": {"x": {}, "y": 0.0}}],
					}
				)
			)
		)
	)
	report_file.close()

	var tactics: LoadResultData = repository.load_tactics()
	assert_eq(tactics.tactics.size(), 0)
	assert_false(tactics.warnings.is_empty())

	var reports: LoadResultData = repository.list_match_reports()
	assert_eq(reports.items.size(), 0)
	assert_false(reports.warnings.is_empty())


# covers: AC-5, AC-6
func test_list_match_reports_rejects_non_numeric_player_rating_fields() -> void:
	var root: String = "user://test_report_bad_summary_%d" % Time.get_ticks_usec()
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	for bad_field: String in ["passes_attempted", "shots_on_target", "saves", "minutes_played"]:
		var summary: Dictionary = {"player_id": "p1", "team_id": "harbor_fc"}
		summary[bad_field] = "invalid"
		var report_path: String = root.path_join("reports").path_join("bad_%s.json" % bad_field)
		var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
		(
			file
			. store_string(
				(
					JSON
					. stringify(
						{
							"schema_version": 1,
							"match_id": "bad_%s" % bad_field,
							"home_stats": {},
							"away_stats": {},
							"player_ratings": [summary],
							"key_events": [],
						}
					)
				)
			)
		)
		file.close()

	var loaded: LoadResultData = repository.list_match_reports()
	assert_eq(loaded.items.size(), 0)
	assert_eq(loaded.warnings.size(), 4)


# covers: AC-5, AC-6
func test_list_match_reports_accepts_legacy_report_missing_new_summary_fields() -> void:
	var root: String = "user://test_report_legacy_summary_%d" % Time.get_ticks_usec()
	var repository: SaveRepository = SaveRepository.new()
	repository.init(root)

	var report_path: String = root.path_join("reports").path_join("legacy_match.json")
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	(
		file
		. store_string(
			(
				JSON
				. stringify(
					{
						"schema_version": 1,
						"match_id": "legacy_match",
						"home_stats": {},
						"away_stats": {},
						"player_ratings":
						[{"player_id": "harbor_1", "team_id": "harbor_fc", "rating": 7.2}],
						"key_events": [],
					}
				)
			)
		)
	)
	file.close()

	var loaded: LoadResultData = repository.list_match_reports()
	assert_eq(loaded.items.size(), 1)
	assert_true(loaded.warnings.is_empty())
	var report: MatchReportData = loaded.items[0] as MatchReportData
	assert_eq(report.player_ratings.size(), 1)
	var summary: PlayerMatchSummaryData = report.player_ratings[0]
	assert_eq(summary.passes_attempted, 0)
	assert_eq(summary.shots_on_target, 0)
	assert_eq(summary.saves, 0)
	assert_almost_eq(summary.minutes_played, 0.0, 0.0001)
