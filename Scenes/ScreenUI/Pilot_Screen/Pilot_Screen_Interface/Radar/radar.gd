extends BasePilotScreenInterface

class_name RadarInterface

@export var cap: Control
@export var line : RadarLine
@export var l : Light
@export var toggleBut : BaseButton

var currentRadarRange : float = -1
var contacts : Dictionary[Vector2, float] = {}

#----------------------------------------------
func _ready() -> void:
	super()
	uiEventHandler.RadarUpdated.connect(RadarToggled)
	uiEventHandler.RadarButtonPressed.connect(RadarToggled)

#----------------------------------------------
func RadarToggled(t : bool) -> void:
	l.ToggleNoAnim(true, t)
	toggleBut.set_pressed_no_signal(t)

#----------------------------------------------
func Update(delta: float) -> void:
	if (!controller.RadarShape.Working):
		return
	
	contacts.clear()
	
	var squadContacts = controller.GetRadarContacts()
	for target in squadContacts:
		contacts[(target - controller.global_position) / currentRadarRange] = squadContacts[target]
	
	line.Update(contacts, delta)

#----------------------------------------------
func _onControlledShipUpdated(newController: PlayerDrivenShip) -> void:
	if (controller == newController):
		return
	if controller != null:
		controller.RadarRangeChanged.disconnect(CheckIfWorking)
	controller = newController
	
	controller.RadarRangeChanged.connect(CheckIfWorking)

	CheckIfWorking()

#----------------------------------------------
func CheckIfWorking() -> void:
	currentRadarRange = GetFleetRadarRange()
	var hasRadar = currentRadarRange > 0
	if (hasRadar):
		var working = controller.RadarShape.Working
		cap.visible = false
		line.visible = working
		l.ToggleNoAnim(true, working)
	else:
		cap.visible = true
		line.visible = false
		l.ToggleNoAnim(true, false)

#----------------------------------------
func GetFleetRadarRange() -> float:
	var radarRange : float = controller.RadarShape.CurrentRadarRange
	for c: MapShip in controller.GetDock().GetDockedShips():
		var dronerange = c.RadarShape.CurrentRadarRange
		if dronerange > radarRange:
			radarRange = dronerange
	return radarRange

#----------------------------------------------
func _on_toggle_toggled(toggled_on: bool) -> void:
	uiEventHandler.OnRadarButtonPressed(toggled_on)
	uiEventHandler.OnRadarUpdated(toggled_on)
	l.ToggleNoAnim(true, toggled_on)
	line.visible = toggled_on

#----------------------------------------------
