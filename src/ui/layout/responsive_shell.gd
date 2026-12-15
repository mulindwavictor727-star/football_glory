class_name ResponsiveShell
extends Control

signal route_selected(route_id: String)

enum LayoutMode { DESKTOP, NARROW }

var active_route: String = ""
var nav_items: Array[Dictionary] = []

var _layout_mode: LayoutMode = LayoutMode.DESKTOP
var _root: VBoxContainer
var _desktop_row: HBoxContainer
var _navigation: PanelContainer
var _navigation_list: VBoxContainer
var _header: PanelContainer
var _header_label: Label
var _content: PanelContainer
var _narrow_bar: HBoxContainer
var _theme_palette: ClubThemePalette = ClubThemePalette.new()


func _ready() -> void:
	_build_shell()
	get_viewport().size_changed.connect(_refresh_layout)
	_refresh_layout()


func set_nav_items(items: Array[Dictionary]) -> void:
	nav_items = items
	_rebuild_navigation()
	if is_inside_tree() and get_viewport() != null:
		_refresh_layout()


func set_active_route(route_id: String) -> void:
	active_route = route_id
	_rebuild_navigation()


func set_club_theme(club: ClubData) -> void:
	if club == null:
		set_theme_palette(ClubThemePalette.new())
		return
	var kit: KitPaletteData = club.home_kit
	if kit == null:
		return
	var accent: Color = ContrastGuard.safe_club_accent(Color.html(kit.primary_hex))
	var secondary: Color = Color.html(kit.secondary_hex)
	var palette: ClubThemePalette = ClubThemePalette.new().with_values(
		club.id, accent, secondary, accent, Color(accent, 0.18), false
	)
	set_theme_palette(palette)


func set_theme_palette(palette: ClubThemePalette) -> void:
	_theme_palette = palette if palette != null else ClubThemePalette.new()
	if _header != null:
		_header.add_theme_stylebox_override("panel", _panel_style(_theme_palette.accent))
	_apply_palette_to_nav_buttons()


func set_layout_width(width: float) -> void:
	var has_nav: bool = not nav_items.is_empty()
	if width >= UiTokens.NARROW_BREAKPOINT_PX:
		_layout_mode = LayoutMode.DESKTOP
		_navigation.visible = has_nav
		_narrow_bar.visible = false
	else:
		_layout_mode = LayoutMode.NARROW
		_navigation.visible = false
		_narrow_bar.visible = has_nav
	queue_redraw()


func get_layout_mode() -> LayoutMode:
	return _layout_mode


func get_content_container() -> PanelContainer:
	return _content


func _build_shell() -> void:
	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_header = PanelContainer.new()
	_header.custom_minimum_size.y = 56.0
	_root.add_child(_header)
	_header_label = Label.new()
	_header_label.text = "FOOTBALL GLORY"
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_header_label)

	_desktop_row = HBoxContainer.new()
	_desktop_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(_desktop_row)

	_navigation = PanelContainer.new()
	_navigation.custom_minimum_size.x = 234.0
	_desktop_row.add_child(_navigation)
	_navigation_list = VBoxContainer.new()
	_navigation.add_child(_navigation_list)

	_content = PanelContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desktop_row.add_child(_content)

	_narrow_bar = HBoxContainer.new()
	_narrow_bar.visible = false
	_narrow_bar.custom_minimum_size.y = 56.0
	_root.add_child(_narrow_bar)
	_rebuild_navigation()


func _refresh_layout() -> void:
	var width: float = get_viewport_rect().size.x
	set_layout_width(width)


func _rebuild_navigation() -> void:
	if _navigation_list == null:
		return
	for child: Node in _navigation_list.get_children():
		child.queue_free()
	for child: Node in _narrow_bar.get_children():
		child.queue_free()
	for item: Dictionary in nav_items:
		var route_id: String = str(item.get("id", ""))
		var label: String = str(item.get("label", route_id))
		var rail_button: ActionButton = ActionButton.new()
		rail_button.text = label
		rail_button.variant = (
			ActionButton.Variant.PRIMARY if route_id == active_route else ActionButton.Variant.GHOST
		)
		rail_button.apply_palette(_theme_palette)
		rail_button.pressed.connect(_emit_route.bind(route_id))
		_navigation_list.add_child(rail_button)

		var compact_button: ActionButton = ActionButton.new()
		compact_button.text = label.substr(0, 1)
		compact_button.tooltip_text = label
		compact_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		compact_button.custom_minimum_size = Vector2(44.0, 44.0)
		compact_button.variant = (
			ActionButton.Variant.PRIMARY if route_id == active_route else ActionButton.Variant.GHOST
		)
		compact_button.apply_palette(_theme_palette)
		compact_button.pressed.connect(_emit_route.bind(route_id))
		_narrow_bar.add_child(compact_button)


func _apply_palette_to_nav_buttons() -> void:
	if _navigation_list != null:
		for child: Node in _navigation_list.get_children():
			if child is ActionButton:
				(child as ActionButton).apply_palette(_theme_palette)
	if _narrow_bar != null:
		for child: Node in _narrow_bar.get_children():
			if child is ActionButton:
				(child as ActionButton).apply_palette(_theme_palette)


func _emit_route(route_id: String) -> void:
	active_route = route_id
	_rebuild_navigation()
	route_selected.emit(route_id)


func _panel_style(accent: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiTokens.BG_PANEL
	style.border_width_bottom = 2
	style.border_color = accent
	style.content_margin_left = UiTokens.SPACE_4
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_3
	style.content_margin_bottom = UiTokens.SPACE_3
	return style
