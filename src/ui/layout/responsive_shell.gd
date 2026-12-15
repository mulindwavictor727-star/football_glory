class_name ResponsiveShell
extends Control

signal route_selected(route_id: String)

enum LayoutMode { DESKTOP, NARROW }

var active_route: String = ""
var nav_items: Array[Dictionary] = []

var _layout_mode: LayoutMode = LayoutMode.DESKTOP
var _palette: ClubThemePalette = null
var _root: VBoxContainer
var _desktop_row: HBoxContainer
var _navigation: PanelContainer
var _navigation_list: VBoxContainer
var _header: PanelContainer
var _header_label: Label
var _content: PanelContainer
var _narrow_bar: HBoxContainer


func _ready() -> void:
	_build_shell()
	get_viewport().size_changed.connect(_refresh_layout)
	_refresh_layout()


func set_nav_items(items: Array[Dictionary]) -> void:
	nav_items = items
	_rebuild_navigation()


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
	set_theme_palette(
		ClubThemePalette.new().with_values(
			club.id, accent, secondary, accent, Color(accent, 0.18), false
		)
	)


func set_theme_palette(palette: ClubThemePalette) -> void:
	if palette == null:
		palette = ClubThemePalette.new()
	_palette = palette
	if _header != null:
		_header.add_theme_stylebox_override("panel", _panel_style(palette.accent))
	_sync_navigation_palettes()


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
	_sync_nav_container(_navigation_list, false)
	_sync_nav_container(_narrow_bar, true)


func _sync_nav_container(container: Container, compact: bool) -> void:
	var existing: Dictionary = {}
	for child: Node in container.get_children():
		if child is ActionButton and child.has_meta("route_id"):
			existing[child.get_meta("route_id")] = child
		else:
			child.queue_free()
	var seen: Dictionary = {}
	for item: Dictionary in nav_items:
		var route_id: String = str(item.get("id", ""))
		var label: String = str(item.get("label", route_id))
		var button: ActionButton = existing.get(route_id) as ActionButton
		if button == null:
			button = ActionButton.new()
			button.pressed.connect(_emit_route.bind(route_id))
			button.set_meta("route_id", route_id)
			container.add_child(button)
		seen[route_id] = true
		if compact:
			button.text = label.substr(0, 1)
			button.tooltip_text = label
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size = Vector2(44.0, 44.0)
		else:
			button.text = label
			button.tooltip_text = ""
		button.set_variant(
			ActionButton.Variant.PRIMARY if route_id == active_route else ActionButton.Variant.GHOST
		)
		if _palette != null:
			button.apply_palette(_palette)
	for route_id: Variant in existing:
		if not seen.has(route_id):
			(existing[route_id] as ActionButton).queue_free()
	var child_index: int = 0
	for item: Dictionary in nav_items:
		var route_id: String = str(item.get("id", ""))
		var button: ActionButton = _find_nav_button(container, route_id)
		if button != null:
			container.move_child(button, child_index)
			child_index += 1


func _find_nav_button(container: Container, route_id: String) -> ActionButton:
	for child: Node in container.get_children():
		if child is ActionButton and child.has_meta("route_id"):
			if child.get_meta("route_id") == route_id:
				return child
	return null


func _sync_navigation_palettes() -> void:
	if _palette == null:
		return
	for container: Container in [_navigation_list, _narrow_bar]:
		if container == null:
			continue
		for child: Node in container.get_children():
			if child is ActionButton:
				(child as ActionButton).apply_palette(_palette)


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
