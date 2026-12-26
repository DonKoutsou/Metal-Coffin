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
	var stormP = stormCurve.sample(StormPenalty)
	
	if (!Working):
		NewRange = MapShip.BASE_SHIP_VIZ * VisualRangePenalty * stormP
	else:
		NewRange = max(MapShip.BASE_SHIP_VIZ * VisualRangePenalty, VisStat.GetCurrentValue(false)) * stormP
	NewRange = roundi(NewRange)
	if (NewRange == CurrentVisualRange):
		return
	CurrentVisualRange = NewRange
	(collision_shape_2d.shape as CircleShape2D).radius = CurrentVisualRange
	VisuaLRangeChanged.emit()

func EvaluateRadarrPoint(_Altitude : float) -> void:
	pass

func EvaluateRadarTargets(_Altitude : float) -> void:
	pass

func BodyEnteredRadar(_Body : Area2D) -> void:
	pass

func BodyLeftRadar(_Body : Area2D) -> void:
	pass
