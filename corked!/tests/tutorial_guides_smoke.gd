extends Node
var failures: int = 0

func _ready() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("GUIDE TEST: " + message)

func _run() -> void:
	var roster = get_tree().root.get_node("PlayerManager")
	roster.clear()
	roster.join(-1)
	roster.join(0)
	var game = load("res://scenes/game.tscn").instantiate()
	# SceneTree current_scene is assigned after add_child below.
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	await get_tree().process_frame
	await get_tree().physics_frame
	var guide = game.get_node("TutorialGuides")
	var players: Array[Player] = []
	for child in game.get_children():
		if child is Player:
			players.append(child)
	check(players.size() == 2, "Two couch players spawned")
	var p: Player = players[0]
	p.set_physics_process(false)
	check(guide._binding(p, "interact2") == "K", "Keyboard pickup mapping")
	check(guide._binding(players[1], "interact2") in ["A", "B", "Cross"], "Controller mapping remains independent")
	var stomp: StompingStation
	var ferment: FermentationStation
	var bottle: BottlingStation
	var table: CrateTable
	var zone: DeliveryZone
	var vine: GrapeVine
	for node in guide._stations:
		if node is StompingStation: stomp = node
		if node is FermentationStation: ferment = node
		if node is BottlingStation: bottle = node
		if node is CrateTable: table = node
		if node is DeliveryZone: zone = node
		if node is GrapeVine: vine = node
	check(stomp != null and ferment != null and bottle != null and table != null and zone != null and vine != null, "Actual map stations discovered")
	var saved_learning: Dictionary = guide._learned.duplicate()
	for stage in ["harvest", "grapes", "dock", "stomp", "pour", "ferment"]:
		guide._learned[stage] = true
	var bottling_goal: Dictionary = guide._next_goal(players)
	check(bottling_goal.at.is_equal_approx(bottle.barrel_marker.global_position), "Wine placement arrow points to barrel snap, not operating position")
	check(bottling_goal.text == "Place wine barrel here", "Undocked bottling marker describes barrel placement")
	var wine_barrel: Barrel = load("res://scenes/items/barrel.tscn").instantiate()
	game.add_child(wine_barrel)
	wine_barrel.is_wine = true
	wine_barrel.juice_amount = 4
	p.recieve_item(wine_barrel)
	bottle.accept_item(p)
	bottling_goal = guide._next_goal(players)
	check(bottling_goal.text == "Bottle wine here" and bottling_goal.at.is_equal_approx(bottle.global_position), "Docked barrel changes marker to operating instruction")
	wine_barrel.reparent(game)
	bottle._check_barrel()
	wine_barrel.queue_free()
	guide._learned.clear()
	guide._learned.merge(saved_learning)
	guide._elapsed = 3.0
	guide._next_hint = 0.0
	guide._refresh_guides()
	check("Pick a bunch" in guide._hint_text, "Picking grapes is always the first message")
	var opening_until: float = guide._hint_until
	guide._refresh_guides()
	check(guide._hint_until == opening_until, "Opening message plays only once")
	for index in 4:
		var grape: Grape = load("res://scenes/items/grape.tscn").instantiate()
		game.add_child(grape)
		p.recieve_item(grape)
		guide._refresh_guides()
		if index == 0:
			guide._next_hint = 0.0
			guide._refresh_guides()
			check(not guide._spoken.has("grapes"), "Grape counter does not get duplicate speech")
			check(guide._destination_markers().is_empty(), "Grape counter does not get a duplicate marker")
		stomp.accept_item(p)
		guide._refresh_guides()
		check(guide._learned.has("grapes") == (index == 3), "Vat milestone waits for all four grapes")
	var barrel: Barrel = load("res://scenes/items/barrel.tscn").instantiate()
	game.add_child(barrel)
	p.recieve_item(barrel)
	for station in [stomp, ferment, bottle]:
		check(guide._placement(station, barrel).at.is_equal_approx(station.barrel_marker.global_position), "Exact barrel marker " + station.name)
	p.global_position = stomp.global_position + Vector3(0, 0, 0.5)
	for i in 5: await get_tree().physics_frame
	guide._refresh_guides()
	var candidate: Dictionary = guide._candidate(p)
	check(not candidate.is_empty() and candidate.action == "interact2" and candidate.text == "Place barrel", "Real overlap offers barrel docking")
	stomp.accept_item(p)
	for i in 3: await get_tree().physics_frame
	guide._refresh_guides()
	check(guide._learned.has("dock"), "Shared milestone observes actual docking")
	check(stomp.barrel == barrel, "Guide never replaces station items")
	var manager = game.get_node("StationWindowManager")
	manager._on_station_interacted(stomp, p)
	check(guide._minigame_visible(stomp), "Stomping minigame is visible")
	guide._update_minigame_guides(players)
	var stomp_footer = manager._windows[stomp].window.get_node("Frame/Layout/GuideButtons")
	check("Spam" in stomp_footer.text and "J" in stomp_footer.text, "Stomping panel contains actual keyboard spam instruction")
	var original_second_position: Vector3 = players[1].global_position
	players[1].set_physics_process(false)
	players[1].global_position = p.global_position + Vector3(0.3, 0, 0)
	for i in 5: await get_tree().physics_frame
	guide._update_minigame_guides(players)
	check("P2" in stomp_footer.text, "Shared minigame lists nearby second player's control too")
	players[1].global_position = original_second_position
	check(guide._candidate(p).is_empty(), "Stomping button hides while its minigame is open")
	guide._camera = get_viewport().get_camera_3d()
	check(not guide._minigame_rects().is_empty(), "Visible minigames reserve screen space")
	manager._active_by_player.clear()
	manager._refresh_windows()
	check(guide._candidate(p).get("text") == "Stomp grapes", "Stomping button returns when minigame closes")
	barrel.juice_amount = 1
	guide._refresh_guides()
	check(not guide._learned.has("stomp"), "Partial barrel does not finish stomping guidance")
	barrel.juice_amount = barrel.MAX_CAPACITY
	guide._next_hint = 0.0
	guide._refresh_guides()
	check(guide._learned.has("stomp") and "friend" in guide._hint_text, "Full barrel unlocks fermentation-room help hint")
	var pressure_hint: Dictionary = guide._pressure_destination(players)
	check(not pressure_hint.is_empty(), "Full juice barrel directs a teammate to the plate")
	var plate: PressurePlate = game.get_node("PressurePlate")
	check(pressure_hint.at.is_equal_approx(plate.global_position), "Marker is on the linked pressure plate")
	plate._on_body_entered(players[1])
	check(guide._pressure_destination(players).is_empty(), "Plate marker hides once a teammate opens the door")
	plate._on_body_exited(players[1])
	barrel.juice_amount = 0
	p.global_position = Vector3(1000, 0, 1000)
	for i in 3: await get_tree().physics_frame
	check(guide._candidate(p).is_empty(), "Out-of-range prompt hides")
	p.global_position = bottle.global_position + Vector3(0, 0, 0.5)
	for i in 5: await get_tree().physics_frame
	check((p.get_node("InteractArea") as Area3D).get_overlapping_bodies().has(bottle), "Test player is physically in bottling range")
	bottle._busy = true
	guide._update_minigame_guides(players)
	var bottle_footer = manager._windows[bottle].window.get_node("Frame/Layout/GuideButtons")
	check("Bottling..." in bottle_footer.text and not "Move closer" in bottle_footer.text, "Busy bottling does not misreport distance")
	bottle._busy = false
	bottle.is_broken = true
	guide._update_minigame_guides(players)
	check("Bring the hammer" in bottle_footer.text and not "Move closer" in bottle_footer.text, "Nearby broken machine requests hammer, not proximity")
	var hammer: Hammer = load("res://scenes/items/hammer.tscn").instantiate()
	game.add_child(hammer)
	p.recieve_item(hammer)
	guide._update_minigame_guides(players)
	check("with the hammer" in bottle_footer.text and "J" in bottle_footer.text, "Nearby repair instruction uses actual key")
	p.transfer_item().reparent(game)
	hammer.queue_free()
	bottle.is_broken = false
	p.global_position = Vector3(1000, 0, 1000)
	for i in 3: await get_tree().physics_frame
	guide._update_minigame_guides(players)
	check("Move closer" in bottle_footer.text, "Distance hint is reserved for no nearby players")
	var box: WineBox = load("res://scenes/items/wine_box.tscn").instantiate()
	game.add_child(box)
	box.bottles = 4
	check(not zone.can_accept_item(box), "Guide does not open closed truck")
	check(guide._placement(table, box).text == "Store crate", "Waiting-table prompt")
	p.recieve_item(box)
	check(guide._crate_destination(players).at.is_equal_approx(table._spot_global_position(table._free_spot())), "Ready crate highlights waiting table from a distance")
	guide._goal = {"key": "store", "at": table.global_position}
	guide._crate_goal = guide._crate_destination(players)
	check(guide._destination_markers().size() == 1, "Tutorial and live crate destination render a single marker")
	table.accept_item(p)
	guide._refresh_guides()
	check(guide._learned.has("store"), "Placing a crate completes waiting-table step")
	check(guide._crate_destination(players).is_empty(), "Stored crate no longer requests placement while truck is closed")
	for step in ["harvest", "grapes", "dock", "stomp", "pour", "ferment", "bottle"]:
		guide._learned[step] = true
	guide._refresh_guides()
	check(guide._goal.is_empty() and guide._destination_markers().is_empty(), "Completed table step leaves no stale crate waypoint")
	p.recieve_item(box)
	zone.open()
	guide._refresh_guides()
	check("football" in guide._hint_text, "Truck opening announces loading and football")
	var open_until: float = guide._hint_until
	guide._refresh_guides()
	check(guide._hint_until == open_until, "Truck announcement does not repeat")
	check(guide._crate_destination(players).text == "Load wine", "Open doors redirect crate waypoint to truck")
	p.transfer_item().reparent(game)
	check(guide._placement(zone, box).text == "Load crate", "Open truck prompt")
	guide._spoken["harvest"] = true
	check(game.get_meta("guide_spoken").has("harvest"), "Shared hint memory survives manager rebuild")
	guide.enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(not guide._canvas.visible, "Inspector disable hides guides")
	# Final summary is printed after the round-reset checks.
	if "--guide-preview" in OS.get_cmdline_user_args():
		get_window().size = Vector2i(1648, 936)
		guide.enabled = true
		p.recieve_item(barrel)
		p.global_position = stomp.global_position + Vector3(0, 0, 0.5)
		players[1].set_physics_process(false)
		players[1].global_position = vine.global_position + Vector3(0, 0, 0.5)
		guide._hint_text = "Mamma mia! Wine starts with grapes. Pick a bunch!"
		guide._hint_until = guide._elapsed + 30.0
		for i in 25: await get_tree().physics_frame
		guide._refresh_guides()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/Users/nummi/OneDrive/Dokumenter/ChatGPT/corked/guide-work/guide-preview.png")
		stomp.accept_item(p)
		manager._on_station_interacted(stomp, p)
		guide._refresh_guides()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("C:/Users/nummi/OneDrive/Dokumenter/ChatGPT/corked/guide-work/guide-minigame-preview.png")
	game.round_transition.fade_duration = 0.0
	await game._start_next_round()
	var rebuilt = game.get_node("TutorialGuides")
	check(rebuilt != guide, "New round rebuilds overlay")
	check(rebuilt._learned.has("dock") and rebuilt._spoken.has("harvest"), "Actual round reset retains learned and spoken milestones")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	print("GUIDE TESTS COMPLETE: %d failures" % failures)
	get_tree().quit(1 if failures else 0)
