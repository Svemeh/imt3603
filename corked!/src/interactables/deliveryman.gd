# deliveryMan.gd
class_name DeliveryMan
extends Interactable

## Emitted the moment a player sends the truck, with total bottles on board
signal delivery_sent(bottles:int)
## Emitted when the truck has finished driving away
signal drive_off_finished

## The zone this desk ships from. Assign in the inspector.
@export var delivery_zone: DeliveryZone
## The node that moves when the truck drives off (the DeliveryPoint root)
@export var truck: Node3D
## Truck model with the back doors open, shown while loading
@export var open_model: Node3D
## Truck model with the back doors closed, shown while driving off
@export var closed_model: Node3D
## Where the driver walks to before getting in (Marker3D by the cab door)
@export var truck_door: Marker3D
## Seconds the driver takes to walk to the truck door
@export var walk_time: float = 2.5
## What the driver says when the truck opens
@export var open_line: String = "Load it up, I've gotta go soon!"
## Seconds between the horn and the speech bubble
@export var horn_delay: float = 0.6
## Seconds the speech bubble stays up
@export var bubble_time: float = 3.0
## How far the truck drives forwards before the day ends (this is a rand numb for now)
@export var drive_distance: float = 30.0
## Seconds the drive-off takes
@export var drive_time: float = 2.5

@onready var horn_sound: AudioStreamPlayer3D = $HornSound
@onready var talk_sound: AudioStreamPlayer3D = $TalkSound
@onready var speech_bubble: Node3D = $SpeechBubble
@onready var speech_label: Label3D = $SpeechBubble/Label3D

## True once the truck has been sent, so it cant be sent twice (a variable for now since I dont know
## if we should send the truck multiple times)
var _sent: bool = false

## DELIVERY MAN FUNCTIONS

func _ready() -> void:
	_set_doors_open(false)
	speech_bubble.visible = false

## Sends the driver off with everything on the pad.
func finish_delivery() -> void:
	_sent = true
	delivery_zone.lock()
	delivery_sent.emit(delivery_zone.bottle_count())
	
	_set_doors_open(false)
	
	if truck == null:
		_on_drive_off_done()
		return

	var tween := create_tween()
	print("truck_door is: ", truck_door)
	
	# 1 - Truck driver walking to the truck door
	if truck_door:
		print("walking to ", truck_door.global_position, " from ", global_position)
		var door_pos := truck_door.global_position
		look_at(Vector3(door_pos.x, global_position.y, door_pos.z))
		tween.tween_property(self, "global_position", door_pos, walk_time)
	
	# 2 - Truck driver drinks a redbull and gets in the truck
	tween.tween_callback(_hide_driver)
	
	# 3 - Drive away. The truck is at the trucks local -X, so drive that way
	# On our screen that will be north aka up aka out of map
	if truck:
		var forward: Vector3 = -truck.global_basis.x.normalized()
		var target: Vector3 = truck.global_position + forward * drive_distance
		tween.tween_property(truck, "global_position", target, drive_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	tween.tween_callback(_on_drive_off_done)
	
## Clears the crates once the truck is gone
func _on_drive_off_done() -> void:
	for box in delivery_zone.take_all():
		box.queue_free()
	drive_off_finished.emit()

## Shows the open or closed truck model
func _set_doors_open(open: bool) -> void:
	if open_model:
		open_model.visible = open
	if closed_model: 
		closed_model.visible = not open

## The driver is back from his smoke break: open the doors and the loading spot
func open_for_loading() -> void:
	if _sent:
		return
	delivery_zone.open()
	_set_doors_open(true)
	_announce_open()

## The driver dissapears, aka gets in the truck: I just hide him for now
func _hide_driver() -> void:
	visible = false
	$CollisionShape3D.set_deferred("disabled", true)

## INTERACTABLE FUNCTIONS

## Can only send once, and only with something in the truck
func can_interact(_player: Player) -> bool:
	return not _sent and delivery_zone != null and not delivery_zone.is_empty()

func interact(player: Player) -> void:
	if not can_interact(player):
		return
	finish_delivery()
	
## Horn, then the driver tells the player to hurry
func _announce_open() -> void:
	# Runs the steps one after another in the order they are in here under
	var tween := create_tween()
	tween.tween_callback(horn_sound.play)
	tween.tween_interval(horn_delay)
	tween.tween_callback(_show_bubble)
	tween.tween_interval(bubble_time)
	tween.tween_callback(_hide_bubble)

## Pops the bubble in with a little bounce and starts the italian talk
func _show_bubble() -> void:
	speech_label.text = open_line
	speech_bubble.scale = Vector3.ZERO
	speech_bubble.visible = true
	# Grows the bubble from nothing to full size in 0.25 s. TRANS_BACK + EASE_OUT
	# overshoots a little and settles back, which gives the "pop" effect
	create_tween().tween_property(speech_bubble, "scale", Vector3.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Keeping the pitch random, just to kinda make it more random, idk why i added this
	talk_sound.pitch_scale = randf_range(0.9, 1.15)
	talk_sound.play()

## Hide the bubble
func _hide_bubble() -> void:
	speech_bubble.visible = false
	talk_sound.stop()

func get_prompt() -> String:
	if _sent:
		return "On the way!"
	if not delivery_zone.is_open():
		return "Driver is on smoke break"
	return "Send truck and bottles (%d bottles)" % delivery_zone.bottle_count()
