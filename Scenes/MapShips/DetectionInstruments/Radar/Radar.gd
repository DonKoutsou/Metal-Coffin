extends Area2D

class_name Radar

@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D
@export var stormCurve : Curve
var VisStat : ShipStat
var RadarStat : ShipStat

var Working : bool = true
var Detectable = true

var CurrentVisualRange : float = MapShip.BASE_SHIP_VIZ
var CurrentRadarRange : float = 0
var StormPenalty : float = 1
var VisualRangePenalty : float = 1

var InsideRadar : Array[Node2D]

signal VisuaLRangeChanged
signal RadarRangeChanged

func _ready() -> void:
	area_entered.connect(BodyEnteredRadar)
	area_exited.connect(BodyLeftRadar)

func ToggleRadar(t : bool):
	Detectable = t
	Working = t
	UpdateVizRange()


func UpdateVizRange():
	var NewRange : float
	var NewRadarRange : float = 0
	var stormP = clamp(stormCurve.sample(StormPenalty), 0, 1)
	
	if (!Working):
		NewRange = MapShip.BASE_SHIP_VIZ * VisualRangePenalty * stormP
	else:
		NewRadarRange = max(0.0, RadarStat.GetCurrentValue(true)) * stormP
		#Get either base "visual" range affected by day night. Or range from instruments
		NewRange = max(MapShip.BASE_SHIP_VIZ * VisualRangePenalty, VisStat.GetPartCurrentValue()) * stormP

	NewRange = roundi(NewRange)
		
	if (CurrentRadarRange != NewRadarRange):
		CurrentRadarRange = NewRadarRange
		RadarRangeChanged.emit()
	if (CurrentVisualRange != NewRange):
		CurrentVisualRange = NewRange
		VisuaLRangeChanged.emit()
		
	(collision_shape_2d.shape as CircleShape2D).radius = max(CurrentVisualRange, CurrentRadarRange)
	

func EvaluateRadarrPoint(_Altitude : float) -> void:
	pass

func EvaluateRadarTargets(_Altitude : float) -> void:
	pass

func BodyEnteredRadar(_Body : Area2D) -> void:
	pass

func BodyLeftRadar(_Body : Area2D) -> void:
	pass
