extends Control

class_name BasePilotScreenInterface

@export var controllerEventHandler: ShipControllerEventHandler
@export var droneDockEventHandler: DroneDockEventHandler
@export var uiEventHandler: UIEventHandler
@export var move_handle : Control
@export var clickSound : AudioStream

signal Moved(newHeight : float)

var controller: PlayerDrivenShip = null
var isHeld : bool
func _ready() -> void:
	droneDockEventHandler.DroneDocked.connect(_onDroneAdded)
	droneDockEventHandler.DroneUndocked.connect(_onDroneRemoved)
	controllerEventHandler.OnControlledShipChanged.connect(_onControlledShipUpdated)
	_onControlledShipUpdated(controllerEventHandler.CurrentControlled)
	CommandLine.AddText("{0} initialised.".format([_getInterfaceName()]))
	if (move_handle):
		move_handle.gui_input.connect(HandleInput)

func _process(_delta) -> void:
	if (isHeld):
		Moved.emit(get_global_mouse_position().y)

func HandleInput(event : InputEvent) -> void:
	if (event is InputEventMouseButton):
		if (event.button_index == MOUSE_BUTTON_LEFT):
			if (event.pressed):
				offset_transform_scale = Vector2(1.05, 1.05)
				z_index = 1
			else:
				offset_transform_scale = Vector2.ONE
				z_index = 0
			PlayClickSound(event.pressed)
			isHeld = event.pressed

func PlayClickSound(t : bool) -> void:
	var s : DeletableSound = DeletableSound.new()
	s.stream = clickSound
	add_child(s)
	s.bus = "MapSounds"
	s.volume_db = 10
	if (t):
		s.pitch_scale = 0.9
	else:
		s.pitch_scale = 0.8
	s.play()


func _onDroneAdded(_drone: PlayerDrivenShip, _target: MapShip) -> void:
	pass

func _onDroneRemoved(_drone: PlayerDrivenShip, _target: MapShip) -> void:
	pass

func _onControlledShipUpdated(newController: PlayerDrivenShip) -> void:
	controller = newController

func _getInterfaceName() -> String:
	return "Base"
