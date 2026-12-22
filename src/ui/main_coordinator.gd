class_name MainCoordinator
extends Control

## Thin app coordinator hosted by scenes/main.tscn. Boots into
## SquadTacticsScreen and swaps to scenes/match_screen.tscn on kickoff,
## preserving the MatchSessionData so setups survive the round trip.

const MATCH_SCREEN_SCENE: String = "res://scenes/match_screen.tscn"

var save_root_dir: String = "user://"

var _squad_screen: SquadTacticsScreen = null
var _match_screen: MatchScreen = null
var _session: MatchSessionData = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var repo: SaveRepository = SaveRepository.new()
	repo.init(save_root_dir)
	LocaleManager.bootstrap_locale(repo)
	_squad_screen = SquadTacticsScreen.new()
	_squad_screen.name = "SquadTacticsScreen"
	_squad_screen.save_root_dir = save_root_dir
	_squad_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_squad_screen.launch_match_requested.connect(_on_launch_match)
	add_child(_squad_screen)


func start_match(session: MatchSessionData, config: MatchConfigData) -> void:
	_on_launch_match(session, config)


func _on_launch_match(session: MatchSessionData, config: MatchConfigData) -> void:
	if session == null or config == null:
		push_error("MainCoordinator received an incomplete match launch request")
		return
	_session = session
	if _match_screen == null:
		_match_screen = (load(MATCH_SCREEN_SCENE) as PackedScene).instantiate() as MatchScreen
		_match_screen.name = "MatchScreen"
		_match_screen.save_root_dir = save_root_dir
		_match_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		_match_screen.configure_session(session, config)
		_match_screen.return_to_tactics_requested.connect(_on_return_to_tactics)
		add_child(_match_screen)
	else:
		_match_screen.configure_session(session, config)
	_match_screen.set_process(true)
	_match_screen.set_process_unhandled_input(true)
	_squad_screen.visible = false
	_match_screen.visible = true


func _on_return_to_tactics(session: MatchSessionData) -> void:
	if session != null:
		_session = session
	if _squad_screen != null:
		_squad_screen.configure_session(_session)
	if _match_screen != null:
		_match_screen.set_process(false)
		_match_screen.set_process_unhandled_input(false)
		_match_screen.visible = false
	if _squad_screen != null:
		_squad_screen.visible = true
