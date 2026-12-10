extends CanvasLayer
## Presentation only: never handles input or moves/creates gameplay items.
## One prompt per player; learning milestones are shared and survive day resets.
@export var enabled: bool = true
@export var giorgio_hints: bool = true
@export var hint_duration: float = 6.0
@export var hint_cooldown: float = 20.0

const FONT = preload("res://assets/ui/PatrickHand-Regular.ttf")
const COLOURS = [Color("e8af24"), Color("b928df"), Color("36ac45"), Color("258fdf")]
var _canvas: Control
var _stations: Array[Node] = []
var _prompts: Array[Dictionary] = []
var _learned: Dictionary = {}
var _spoken: Dictionary = {}
var _elapsed: float = 0.0
var _refresh: float = 0.0
var _next_hint: float = 2.0
var _hint_until: float = 0.0
var _hint_text: String = ""
var _goal: Dictionary = {}
var _camera: Camera3D
var _crate_goal: Dictionary = {}
var _truck_announced: bool = false
var _plates: Array[PressurePlate] = []
var _plate_goal: Dictionary = {}
var _broom: Broom
var _seen_spills: Array[int] = []
var _broom_spill: Spill
var _broom_until: float = 0.0
var _broom_next_cue: float = 0.0
## Minigame bounds for the current draw; computed once per frame.
var _window_rects: Array[Rect2] = []
## Style boxes are reused; allocating them in draw calls ran every frame.
var _key_style: StyleBoxFlat
var _panel_styles: Dictionary = {}
const BUTTON_INK = {"A": Color("6fdd75"), "B": Color("f46d6d"), "X": Color("69baff"), "Y": Color("ffe16b"), "Cross": Color("69baff"), "Circle": Color("f46d6d"), "Square": Color("f1a0de"), "Triangle": Color("6fddbd")}
var _markup := RegEx.create_from_string("\\[[^\\]]*\\]")

func _ready() -> void:
	layer = 4
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.draw.connect(_draw_guides)
	_learned = get_parent().get_meta("guide_learned", {})
	_spoken = get_parent().get_meta("guide_spoken", {})
	get_parent().set_meta("guide_learned", _learned)
	get_parent().set_meta("guide_spoken", _spoken)
	for node in get_parent().find_children("*", "", true, false):
		if node is Interactable:
			_stations.append(node)
		if node is Broom:
			_broom = node
		if node is PressurePlate:
			_plates.append(node)

func _process(delta: float) -> void:
	_canvas.visible = enabled and not get_tree().paused
	if not _canvas.visible:
		if not enabled:
			_update_minigame_guides([])
		return
	_camera = get_viewport().get_camera_3d()
	if _camera == null:
		return
	_elapsed += delta
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.12
		_refresh_guides()
	_canvas.queue_redraw()

func _refresh_guides() -> void:
	_prompts.clear()
	var players: Array[Player] = []
	for child in get_parent().get_children():
		if child is Player and not child.is_queued_for_deletion():
			players.append(child)
			if child.held_item is Grape:
				_learned["harvest"] = true
			if child.held_item is WineBox and child.held_item.is_full():
				_learned["bottle"] = true
			if child.held_item is Barrel and not child.held_item.is_wine and child.held_item.juice_amount >= child.held_item.MAX_CAPACITY:
				_learned["stomp"] = true
				_learned["grapes"] = true
			if child.held_item is Barrel and child.held_item.is_wine and child.held_item.juice_amount >= child.held_item.MAX_CAPACITY:
				_learned["ferment"] = true
				_learned["pour"] = true
	for station in _stations:
		if not is_instance_valid(station):
			continue
		if station is GrapeVine and not station.has_grape:
			_learned["harvest"] = true
		if station is StompingStation:
			var grape_units: int = 0
			for grape in station._grapes:
				grape_units += grape.amount
			if grape_units >= station.max_grape_capacity:
				_learned["grapes"] = true
			if is_instance_valid(station.barrel) and station.barrel.get_parent() == station.barrel_marker:
				_learned["dock"] = true
				if station.barrel.juice_amount >= station.barrel.MAX_CAPACITY:
					_learned["stomp"] = true
					_learned["grapes"] = true
		if station is FermentationStation and station.get_tank_amount() >= 4:
			_learned["pour"] = true
		if station is FermentationStation and is_instance_valid(station.barrel) and station.barrel.is_wine and station.barrel.juice_amount >= station.barrel.MAX_CAPACITY:
			_learned["ferment"] = true
			_learned["pour"] = true
		if station is BottlingStation and is_instance_valid(station.crate) and station.crate.is_full():
			_learned["bottle"] = true
		if station is DeliveryZone and station.bottle_count() > 0:
			_learned["load"] = true
			# Loading directly into an open truck legitimately skips storage.
			_learned["store"] = true
		if station is CrateTable:
			station._check_spots()
			for box in station._spots:
				if is_instance_valid(box) and box.get_parent() == station and box.bottles > 0:
					_learned["store"] = true
	for player in players:
		if player.is_stunned():
			continue
		var prompt := _candidate(player)
		if not prompt.is_empty():
			prompt["player"] = player
			# Resolved here (every 120 ms) instead of in every draw.
			prompt["binding"] = _binding(player, prompt.action)
			prompt["keyboard"] = PlayerManager.slots[player.player_index] == PlayerManager.KEYBOARD
			prompt["target"] = player._get_target() if prompt.action == "interact" else null
			_prompts.append(prompt)
	_goal = _next_goal(players)
	_crate_goal = _crate_destination(players)
	_plate_goal = _pressure_destination(players)
	_update_minigame_guides(players)
	_update_broom_cue(players)
	# The introduction is the one exception to completion-driven step hints.
	# Show it first even if a quick player already harvested during the opening.
	if giorgio_hints and not _spoken.has("harvest"):
		if _elapsed >= 2.0:
			_spoken["harvest"] = true
			_show_hint("Mamma mia! Wine starts with grapes. Pick a bunch!")
		return
	# Opening is a completed world event, independent of tutorial progress.
	for station in _stations:
		if is_instance_valid(station) and station is DeliveryZone and station.is_open() and not _truck_announced:
			_truck_announced = true
			if giorgio_hints:
				_show_hint("Time to load the wine! Presto, I'll miss the football!")
			return
	# After the introduction, speech follows completed steps only.
	if giorgio_hints and not _goal.is_empty() and _goal.key not in ["harvest", "grapes"] and _elapsed >= _next_hint:
		var key: String = _goal.key
		if not _spoken.has(key):
			_spoken[key] = true
			_show_hint(_goal.hint)

## Brief, shared cleanup cue; existing spills never restart its timer.
func _update_broom_cue(players: Array[Player]) -> void:
	var active_ids: Array[int] = []
	var newest: Spill = null
	for spill in get_tree().get_nodes_in_group("spills"):
		if spill.is_queued_for_deletion() or not spill.can_sweep():
			continue
		var id: int = spill.get_instance_id()
		active_ids.append(id)
		if not _seen_spills.has(id):
			newest = spill
	_seen_spills = active_ids
	for player in players:
		if player.held_item is Broom:
			_broom_until = 0.0
			return
	if not is_instance_valid(_broom) or not _broom.can_pick_up:
		_broom_until = 0.0
		return
	if newest != null and _elapsed >= _broom_next_cue:
		_broom_spill = newest
		_broom_until = _elapsed + 5.0
		_broom_next_cue = _elapsed + 25.0
	if not is_instance_valid(_broom_spill) or not _broom_spill.can_sweep():
		_broom_until = 0.0

## Follow the same nearest-target priorities as Player: give, pickup, interact.
func _candidate(player: Player) -> Dictionary:
	var area := player.get_node("InteractArea") as Area3D
	var bodies := area.get_overlapping_bodies()
	var nearest: Node3D = null
	var distance: float = INF
	if player.is_holding():
		for body in bodies:
			if body is Interactable and body.can_accept_item(player.held_item):
				var d := player.global_position.distance_to(body.global_position)
				if d < distance:
					distance = d
					nearest = body
		if nearest != null:
			return _placement(nearest, player.held_item)
	else:
		for body in bodies:
			var available: bool = (body is Item and body.can_pick_up) or (body is BarrelStack and body.has_barrels())
			if available:
				var d := player.global_position.distance_to(body.global_position)
				if d < distance:
					distance = d
					nearest = body
		if nearest != null:
			var name_text: String = "Take barrel" if nearest is BarrelStack else "Take " + nearest.display_name.to_lower()
			return _entry(nearest.global_position + Vector3.UP * 0.5, name_text, "interact2")
	# Broom uses J for sweeping instead of station interaction.
	if player.held_item is Broom:
		for spill in get_tree().get_nodes_in_group("spills"):
			if spill.can_sweep() and Vector2(spill.global_position.x - player.global_position.x, spill.global_position.z - player.global_position.z).length() <= spill.radius + player.held_item.reach:
				return _entry(spill.global_position, "Sweep", "interact")
		return {}
	nearest = player._get_target()
	if nearest == null:
		return {}
	# Once opened, the minigame itself is the instruction for this action.
	if _minigame_visible(nearest):
		return {}
	if nearest is GrapeVine:
		return _entry(nearest.global_position + Vector3.UP, "Pick grapes", "interact")
	if nearest is StompingStation:
		return _entry(nearest.global_position + Vector3.UP, "Stomp grapes", "interact")
	if nearest is FermentationStation:
		if nearest._can_pour(player):
			return _entry(nearest.pour_marker.global_position, "Pour juice", "interact", true)
		return _entry(nearest.global_position + Vector3.UP, "Keep pressure", "interact")
	if nearest is BottlingStation:
		return _entry(nearest.global_position + Vector3.UP, "Repair" if nearest.is_broken else "Bottle wine", "interact")
	if nearest is DeliveryMan:
		# Warn about the real consequence without changing the shipping rules.
		var enough: bool = nearest.delivery_zone.bottle_count() >= get_parent().quota
		return _entry(nearest.global_position + Vector3.UP, "Send truck" if enough else "Send truck (quota short!)", "interact")
	return {}

func _placement(station: Interactable, item: Item) -> Dictionary:
	if item is Barrel:
		if station is StompingStation or station is FermentationStation or station is BottlingStation:
			return _entry(station.barrel_marker.global_position, "Place barrel", "interact2", true)
		if station is BarrelStack:
			return _entry(station.global_position + Vector3.UP, "Return barrel", "interact2", true)
	if station is StompingStation and item is Grape:
		return _entry(station.grape_fill.global_position + Vector3.UP * 0.5, "Add grapes", "interact2", true)
	if station is CrateTable:
		return _entry(station._spot_global_position(station._free_spot()), "Store crate", "interact2", true)
	if station is DeliveryZone:
		return _entry(station.to_global(station._slot_position(station.held_items.size())), "Load crate", "interact2", true)
	if station is HammerShelf:
		return _entry(station.hammer_marker.global_position, "Return hammer", "interact2", true)
	return _entry(station.global_position, "Place item", "interact2", true)

func _entry(at: Vector3, text: String, action: String, ring: bool = false) -> Dictionary:
	return {"at": at, "text": text, "action": action, "ring": ring}

## Each milestone is inferred from real play, including another player's work.
func _next_goal(players: Array[Player]) -> Dictionary:
	var key := ""
	var hint := ""
	var target: Node3D = null
	for stage in ["harvest", "grapes", "dock", "stomp", "pour", "ferment", "bottle", "store", "load"]:
		if not _learned.has(stage):
			key = stage
			break
	for station in _stations:
		if not is_instance_valid(station):
			continue
		if key == "harvest" and station is GrapeVine and station.has_grape:
			if target == null or (not players.is_empty() and players[0].global_position.distance_to(station.global_position) < players[0].global_position.distance_to(target.global_position)):
				target = station
		elif key == "dock" and station is BarrelStack and station.has_barrels():
			target = station
		elif key in ["grapes", "stomp"] and station is StompingStation:
			target = station
		elif key in ["pour", "ferment"] and station is FermentationStation:
			target = station
		elif key == "bottle" and station is BottlingStation:
			target = station
		elif key == "store" and station is CrateTable:
			target = station
		elif key == "load" and station is DeliveryZone and station.is_open() and not station._locked:
			target = station
	var lines := {
		"harvest": "Mamma mia! Wine starts with grapes. Pick a bunch!",
		"grapes": "", # The station already displays its grape counter.
		"dock": "Fetch a barrel and place it at the stomping station's output!",
		"stomp": "Grapes in, barrel ready. Give those feet some work!",
		"pour": "Juice ready! You may need a friend to enter fermentation.",
		"ferment": "Empty barrel at the tank's output. Then mind the pressure!",
		"bottle": "Wine! At last! Take it to the bottling machine.",
		"store": "Truck closed? Crates on the waiting table. Not my shoes!",
		"load": "Doors open! Load the wine, then come see Giorgio."
	}
	if key.is_empty() or target == null:
		return {}
	hint = lines[key]
	var at: Vector3 = target.global_position
	if key == "dock":
		# If someone already carries an empty barrel, point to its destination.
		for player in players:
			if player.held_item is Barrel and player.held_item.juice_amount == 0:
				for station in _stations:
					if station is StompingStation and not is_instance_valid(station.barrel):
						at = station.barrel_marker.global_position
	if key in ["ferment", "bottle"]:
		at = target.barrel_marker.global_position
	if key == "pour":
		at = target.pour_marker.global_position
	if key == "load":
		for station in _stations:
			if station is DeliveryZone and station.is_open():
				at = station._anchor.global_position
				hint = "Doors open! Load the wine, then come see Giorgio."
	var marker_text := ""
	if key == "bottle":
		var docked: bool = is_instance_valid(target.barrel) and target.barrel.get_parent() == target.barrel_marker
		if docked and target.barrel.is_wine and target.barrel.juice_amount > 0:
			at = target.global_position
			marker_text = "Bottle wine here"
		else:
			marker_text = "Place wine barrel here"
	return {"key": key, "hint": hint, "at": at, "text": marker_text}

func _show_hint(text: String) -> void:
	_hint_text = text
	_hint_until = _elapsed + hint_duration
	_next_hint = _elapsed + maxf(hint_cooldown, hint_duration)

## Instructions live in the panel layout, never over its meters or controls.
func _update_minigame_guides(players: Array[Player]) -> void:
	var manager := get_parent().get_node_or_null("StationWindowManager")
	if manager == null:
		return
	for station in manager._windows:
		var mount = manager._windows[station]
		if not is_instance_valid(mount) or not is_instance_valid(mount.window):
			continue
		var layout: Node = mount.window.get_node_or_null("Frame/Layout")
		if layout == null:
			continue
		var footer := layout.get_node_or_null("GuideButtons") as RichTextLabel
		if footer == null:
			footer = RichTextLabel.new()
			footer.name = "GuideButtons"
			footer.bbcode_enabled = true
			footer.fit_content = true
			footer.scroll_active = false
			footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer.add_theme_font_size_override("normal_font_size", 26)
			footer.add_theme_font_size_override("bold_font_size", 26)
			layout.add_child(footer)
			mount.set_meta("guide_base_size", mount.panel_size)
		var base_size: Vector2i = mount.get_meta("guide_base_size")
		if not enabled:
			footer.hide()
			# The setter resizes the SubViewport, so only assign on change.
			if mount.panel_size != base_size:
				mount.panel_size = base_size
			continue
		var lines: PackedStringArray = []
		for player in players:
			if not (player.get_node("InteractArea") as Area3D).get_overlapping_bodies().has(station):
				continue
			var instruction := _station_instruction(player, station)
			if not instruction.is_empty():
				lines.append("[color=#%s]P%d[/color]  %s" % [COLOURS[player.player_variant].to_html(false), player.player_index + 1, instruction])
		if lines.is_empty():
			lines.append("Move closer to use this station")
		var text := "\n".join(lines)
		# Re-setting identical text still re-parses BBCode and re-renders the panel viewport.
		if footer.visible and footer.text == text:
			continue
		footer.text = text
		footer.show()
		# Reserve wrapped rows too, especially in the narrow repair panel.
		var rows: int = 0
		var font := footer.get_theme_font("normal_font")
		for line in lines:
			var plain := _markup.sub(line, "", true)
			var width := font.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			rows += maxi(1, ceili(width * 1.05 / maxf(base_size.x - 24.0, 1.0)))
		var footer_height := rows * 38 + 10
		if footer.custom_minimum_size.y != footer_height:
			footer.custom_minimum_size.y = footer_height
		var desired := base_size + Vector2i(0, footer_height + 6)
		if mount.panel_size != desired:
			mount.panel_size = desired

## Range and action readiness are separate: a busy/broken station is still nearby.
func _station_instruction(player: Player, station: Interactable) -> String:
	if player.is_stunned():
		return "Wait until you stand up"
	if player.held_item is Broom:
		return "Put down the broom first"
	if station is BottlingStation:
		station._check_barrel()
		if station.is_broken and not player.held_item is Hammer:
			return "Bring the hammer to repair"
		if not station.is_broken:
			if station._busy:
				return "Bottling... wait a moment"
			if is_instance_valid(station.crate) and station.crate.is_full():
				return "Crate ready - pick it up"
			if not is_instance_valid(station.barrel):
				return "Place a wine barrel here"
			if not station.barrel.is_wine or station.barrel.juice_amount <= 0:
				return "Barrel empty - refill it"
	if not station.can_interact(player):
		return station.get_prompt()
	if player._get_target() != station:
		return "Another station is selected"
	var key := _binding(player, "interact")
	key = {"Cross": "×", "Circle": "○", "Square": "□", "Triangle": "△"}.get(key, key)
	if station is StompingStation:
		return "Spam [b]%s[/b] to stomp" % key
	if station is FermentationStation:
		return ("Tap [b]%s[/b] to pour juice" if station._can_pour(player) else "Press [b]%s[/b] in the target zone") % key
	if station is BottlingStation:
		return ("Tap [b]%s[/b] with the hammer" if station.is_broken else "Tap [b]%s[/b] to bottle wine") % key
	return ""

func _pressure_destination(players: Array[Player]) -> Dictionary:
	var needs_entry: bool = not _goal.is_empty() and _goal.key in ["pour", "ferment"]
	for player in players:
		if player.held_item is Barrel and not player.held_item.is_wine and player.held_item.juice_amount > 0:
			needs_entry = true
	if not needs_entry:
		return {}
	var target: FermentationStation = null
	for station in _stations:
		if station is FermentationStation:
			target = station
	if target == null:
		return {}
	var nearest: PressurePlate = null
	var best := INF
	# Select by linked door location, not plate location, for maps with several plates.
	for plate in _plates:
		if not is_instance_valid(plate):
			continue
		for door in plate.doors:
			if is_instance_valid(door):
				var distance := door.global_position.distance_to(target.global_position)
				if distance < best:
					best = distance
					nearest = plate
	if nearest == null or nearest.is_pressed():
		return {}
	return {"at": nearest.global_position, "text": "Friend: stand here to open door"}

## Guide crates to the table from anywhere, not just after finding it by chance.
func _crate_destination(players: Array[Player]) -> Dictionary:
	var has_crate := false
	var stored_crate := false
	var table: CrateTable = null
	var zone: DeliveryZone = null
	for player in players:
		if player.held_item is WineBox and player.held_item.bottles > 0:
			has_crate = true
	for station in _stations:
		if not is_instance_valid(station):
			continue
		if station is BottlingStation and is_instance_valid(station.crate) and station.crate.get_parent() == station.crate_marker and station.crate.is_full():
			has_crate = true
		if station is CrateTable:
			table = station
			station._check_spots()
			for box in station._spots:
				if is_instance_valid(box) and box.get_parent() == station and box.bottles > 0:
					stored_crate = true
		if station is DeliveryZone:
			zone = station
	if (has_crate or stored_crate) and zone != null and zone.is_open() and not zone._locked:
		return {"at": zone.to_global(zone._slot_position(zone.held_items.size())), "text": "Load wine"}
	if has_crate and table != null and table._free_spot() >= 0:
		return {"at": table._spot_global_position(table._free_spot()), "text": "Waiting table"}
	return {}

func _destination_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	if not _goal.is_empty() and _goal.key != "grapes" and (not _goal.key in ["store", "load"] or _crate_goal.is_empty()):
		var labels := {"harvest": "Pick grapes", "dock": "Barrel needed", "stomp": "Stomp here", "pour": "Pour juice here", "ferment": "Empty barrel here", "bottle": "Wine goes here", "store": "Waiting table", "load": "Load wine"}
		markers.append({"at": _goal.at, "text": _goal.text if not _goal.get("text", "").is_empty() else labels.get(_goal.key, "Go here")})
	if not _crate_goal.is_empty():
		markers.append(_crate_goal)
	return markers

## Resolve the assigned player's actual InputMap, never a global last-input flag.
func _binding(player: Player, action: String) -> String:
	var device = PlayerManager.slots[player.player_index]
	for event in InputMap.action_get_events(player.act(action)):
		if device == PlayerManager.KEYBOARD and event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
		if device != PlayerManager.KEYBOARD and event is InputEventJoypadButton:
			var joy_name := Input.get_joy_name(int(device)).to_lower()
			if "playstation" in joy_name or "dualsense" in joy_name or "dualshock" in joy_name or "ps4" in joy_name or "ps5" in joy_name:
				return ["Cross", "Circle", "Square", "Triangle"][event.button_index] if event.button_index < 4 else "Pad %d" % event.button_index
			if "nintendo" in joy_name or "switch" in joy_name:
				return ["B", "A", "Y", "X"][event.button_index] if event.button_index < 4 else "Pad %d" % event.button_index
			return ["A", "B", "X", "Y"][event.button_index] if event.button_index < 4 else "Pad %d" % event.button_index
	return "?"

func _screen(at: Vector3) -> Vector2:
	return _camera.unproject_position(at)

func _minigame_visible(station: Node) -> bool:
	var manager := get_parent().get_node_or_null("StationWindowManager")
	if manager == null:
		return false
	var window = manager._windows.get(station)
	return is_instance_valid(window) and window.is_visible_in_tree()

## Reserve visible minigame bounds for other players' nearby prompts too.
func _minigame_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var manager := get_parent().get_node_or_null("StationWindowManager")
	if manager == null or _camera == null:
		return rects
	for window in manager._windows.values():
		if not is_instance_valid(window) or not window.is_visible_in_tree():
			continue
		var sprite := window.get_node_or_null("PanelVisual") as Sprite3D
		if sprite == null:
			continue
		var bounds := sprite.get_aabb()
		var right := _camera.global_basis.x.normalized() * bounds.size.x * sprite.global_basis.x.length() * 0.5
		var up := _camera.global_basis.y.normalized() * bounds.size.y * sprite.global_basis.y.length() * 0.5
		var center := sprite.global_position
		var rect := Rect2(_screen(center - right - up), Vector2.ZERO)
		for corner in [center + right - up, center - right + up, center + right + up]:
			rect = rect.expand(_screen(corner))
		rects.append(rect.grow(8.0))
	return rects

func _draw_guides() -> void:
	if _camera == null or not enabled or get_tree().paused:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_ui := clampf(viewport_size.x / 1648.0, 0.75, 1.25)
	_window_rects = _minigame_rects()
	var occupied: Array[Rect2] = _window_rects.duplicate()
	# First-time destinations remain visible until completed, not for a short timer.
	for marker in _destination_markers():
		_waypoint(marker.at, marker.text, Color("f7d478"), scale_ui)
	if not _plate_goal.is_empty():
		_waypoint(_plate_goal.at, _plate_goal.text, Color("f7d478"), scale_ui)
	if _elapsed < _broom_until and is_instance_valid(_broom) and is_instance_valid(_broom_spill):
		var cue_colour := Color("f7d478")
		_waypoint(_broom.global_position, "", cue_colour, scale_ui)
		_ring(_broom_spill.global_position, cue_colour, _broom_spill.radius)
	for prompt in _prompts:
		var player: Player = prompt.player
		if not is_instance_valid(player) or _camera.is_position_behind(prompt.at):
			continue
		# Visibility may change between the 120 ms guide refreshes.
		if is_instance_valid(prompt.target) and _minigame_visible(prompt.target):
			continue
		var colour: Color = COLOURS[player.player_variant]
		if prompt.ring:
			_ring(prompt.at, colour, 0.55)
		var binding: String = prompt.binding
		var keyboard: bool = prompt.keyboard
		var font_size := roundi(21.0 * scale_ui)
		var key_width := maxf(32.0 * scale_ui, FONT.get_string_size(binding, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 14.0 * scale_ui) if keyboard else 32.0 * scale_ui
		var width: float = key_width + FONT.get_string_size(prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 38.0 * scale_ui
		var rect := Rect2(_screen(prompt.at) - Vector2(width * 0.5, 45.0 * scale_ui), Vector2(width, 34.0 * scale_ui))
		rect.position.x = clampf(rect.position.x, 8.0, maxf(8.0, viewport_size.x - width - 8.0))
		rect.position.y = clampf(rect.position.y, 110.0 * scale_ui, maxf(110.0 * scale_ui, viewport_size.y - rect.size.y - 10.0))
		for previous in occupied:
			if rect.intersects(previous.grow(3.0)):
				rect.position.y = previous.end.y + 4.0
		occupied.append(rect)
		var tag_at := rect.position + Vector2(0, 23) * scale_ui
		_canvas.draw_string_outline(FONT, tag_at, "P%d" % (player.player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * scale_ui), 4, Color("30251e"))
		_canvas.draw_string(FONT, tag_at, "P%d" % (player.player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(16 * scale_ui), colour)
		var key_rect := Rect2(rect.position + Vector2(25, 0) * scale_ui, Vector2(key_width, 32 * scale_ui))
		_button(key_rect, binding, keyboard, scale_ui)
		var action_at := key_rect.position + Vector2(key_width + 8 * scale_ui, 24 * scale_ui)
		_canvas.draw_string_outline(FONT, action_at, prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("30251e"))
		_canvas.draw_string(FONT, action_at, prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff9ed"))
	if giorgio_hints and _elapsed < _hint_until:
		var width := minf(620.0 * scale_ui, viewport_size.x - 32.0)
		var rect := Rect2(Vector2((viewport_size.x - width) * 0.5, viewport_size.y - 83.0 * scale_ui), Vector2(width, 65.0 * scale_ui))
		_panel(rect, Color("bb9256"))
		_canvas.draw_string(FONT, rect.position + Vector2(14, 22) * scale_ui, "GIORGIO", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18 * scale_ui), Color("8b572c"))
		_canvas.draw_string(FONT, rect.position + Vector2(14, 48) * scale_ui, _hint_text, HORIZONTAL_ALIGNMENT_LEFT, width - 28 * scale_ui, roundi(21 * scale_ui), Color("49382b"))

## Native vector button glyphs stay sharp at any resolution; no icon font needed.
func _button(rect: Rect2, binding: String, keyboard: bool, scale_ui: float) -> void:
	var center := rect.get_center()
	var radius := rect.size.y * 0.5
	if keyboard:
		if _key_style == null:
			_key_style = StyleBoxFlat.new()
			_key_style.bg_color = Color("fff9ed")
			_key_style.border_color = Color("b6aea2")
			_key_style.set_border_width_all(2)
			_key_style.border_width_bottom = 4
			_key_style.set_corner_radius_all(5)
		_canvas.draw_style_box(_key_style, rect)
	else:
		_canvas.draw_circle(center + Vector2(0, 2) * scale_ui, radius + 1, Color(0, 0, 0, 0.5))
		_canvas.draw_circle(center, radius, Color("292c31"))
	var ink: Color = Color("49382b") if keyboard else BUTTON_INK.get(binding, Color.WHITE)
	var r := 8.0 * scale_ui
	if not keyboard and binding == "Cross":
		_canvas.draw_line(center - Vector2(r, r), center + Vector2(r, r), ink, 2.5, true)
		_canvas.draw_line(center + Vector2(-r, r), center + Vector2(r, -r), ink, 2.5, true)
	elif not keyboard and binding == "Circle":
		_canvas.draw_arc(center, r, 0, TAU, 32, ink, 2.5, true)
	elif not keyboard and binding == "Square":
		_canvas.draw_rect(Rect2(center - Vector2.ONE * r, Vector2.ONE * r * 2), ink, false, 2.5)
	elif not keyboard and binding == "Triangle":
		_canvas.draw_polyline(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, r), center + Vector2(-r, r), center + Vector2(0, -r)]), ink, 2.5, true)
	else:
		var font_size := roundi(22 * scale_ui)
		var text_width := FONT.get_string_size(binding, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_canvas.draw_string(FONT, center + Vector2(-text_width * 0.5, 7 * scale_ui), binding, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

func _panel(rect: Rect2, colour: Color) -> void:
	var style: StyleBoxFlat = _panel_styles.get(colour)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = Color("fff9ed")
		style.border_color = colour
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		style.shadow_color = Color(0.15, 0.09, 0.04, 0.25)
		style.shadow_size = 3
		_panel_styles[colour] = style
	_canvas.draw_style_box(style, rect)

func _waypoint(at: Vector3, text: String, colour: Color, scale_ui: float) -> void:
	if _camera.is_position_behind(at):
		return
	_ring(at, colour, 0.7)
	var tip := _screen(at) + Vector2(0, -14.0 + sin(_elapsed * 2.0) * 3.0) * scale_ui
	var arrow_bounds := Rect2(tip - Vector2(16, 24) * scale_ui, Vector2(32, 24) * scale_ui)
	for window_rect in _window_rects:
		if window_rect.intersects(arrow_bounds):
			return
	var arrow := PackedVector2Array([tip, tip + Vector2(-12, -14) * scale_ui, tip + Vector2(-5, -14) * scale_ui, tip + Vector2(-5, -24) * scale_ui, tip + Vector2(5, -24) * scale_ui, tip + Vector2(5, -14) * scale_ui, tip + Vector2(12, -14) * scale_ui, tip])
	_canvas.draw_colored_polygon(arrow, colour)
	_canvas.draw_polyline(arrow, Color("38291f"), 2.0, true)
	if text.is_empty():
		return
	var font_size := roundi(19 * scale_ui)
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var label_at := tip + Vector2(-width * 0.5, -31 * scale_ui)
	var label_rect := Rect2(label_at - Vector2(0, font_size), Vector2(width, font_size + 4))
	for window_rect in _window_rects:
		if window_rect.intersects(label_rect):
			return
	_canvas.draw_string_outline(FONT, label_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("38291f"))
	_canvas.draw_string(FONT, label_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)

## Project a world-space ring so it follows the exact snap point and camera zoom.
func _ring(at: Vector3, colour: Color, radius: float) -> void:
	if _camera.is_position_behind(at):
		return
	var points := PackedVector2Array()
	for i in 33:
		var angle := TAU * float(i) / 32.0
		points.append(_screen(at + Vector3(cos(angle) * radius, 0.025, sin(angle) * radius)))
	var screen_bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		screen_bounds = screen_bounds.expand(point)
	for window_rect in _window_rects:
		if window_rect.intersects(screen_bounds):
			return
	_canvas.draw_polyline(points, colour, 2.5, true)
	_canvas.draw_circle(_screen(at), 3.0, colour)
