extends Radar

class_name PlayerRadar

var RadarCircle : PackedVector2Array
var visibleContacts : PackedVector2Array
var CurrentRadarPointToEvaluate : int = 0

func _ready() -> void:
	super()
	if (RadarCircle.size() == 0):
		RadarCircle = get_circle_points(80, 80)

func UpdateVizRange():
	var NewRange : float
	var NewRadarRange : float = 0
	var stormP = clamp(stormCurve.sample(StormPenalty), 0, 1)
	
	if (!Working):
		NewRange = MapShip.BASE_SHIP_VIZ * VisualRangePenalty * stormP
	else:
		NewRadarRange = max(0.0 * VisualRangePenalty, RadarStat.GetCurrentValue(true)) * stormP
		NewRange = max(MapShip.BASE_SHIP_VIZ * VisualRangePenalty, VisStat.GetCurrentValue(true)) * stormP
	NewRange = roundi(NewRange)
	
	CurrentRadarRange = NewRadarRange
	CurrentVisualRange = NewRange
	(collision_shape_2d.shape as CircleShape2D).radius = max(CurrentVisualRange, CurrentRadarRange)
	VisuaLRangeChanged.emit()
	#RadarCircle = get_circle_points(NewRange, NewRange / 5.0)
	#CurrentRadarPointToEvaluate = wrap(CurrentRadarPointToEvaluate, 0, RadarCircle.size())
	
func EvaluateRadarTargets(Altitude : float) -> void:
	visibleContacts.clear()
	
	var visDistSQ = CurrentVisualRange * CurrentVisualRange
	var radarDistSQ = CurrentRadarRange * CurrentRadarRange
	
	for g in InsideRadar:
		var traceData : TraceData = TopographyMap.Trace(global_position, Altitude, g.global_position, g.Altitude)
		if (!traceData.Collided):
			var dist = global_position.distance_squared_to(g.global_position)
			
			if (radarDistSQ > dist):
				visibleContacts.append(g.global_position)
			
			if (visDistSQ > dist):
				g.OnShipSeen(get_parent())
		else:
			g.OnShipUnseen(get_parent())

func EvaluateRadarrPoint(Altitude : float) -> void:
	#var PointToEvaluate : Vector2 = RadarCircle[CurrentRadarPointToEvaluate]
	for g in 4:
		var Dir = GetPointInCircle(CurrentRadarPointToEvaluate, 80)
		var MaxPoint = Dir * CurrentVisualRange
		var GlobalPoint = global_position + MaxPoint
		var traceData : TraceData = TopographyMap.Trace(global_position, Altitude, GlobalPoint, STAT_CONST.MAX_ALT)
		
		RadarCircle[CurrentRadarPointToEvaluate] = traceData.CollisionPos - global_position
		CurrentRadarPointToEvaluate = wrap(CurrentRadarPointToEvaluate + 1, 0, RadarCircle.size())

func GetShipRadarLine() -> PackedVector2Array:
	var GlobalPoints : PackedVector2Array
	for g in RadarCircle:
		GlobalPoints.append(g + global_position)
	return GlobalPoints

func GetPointInCircle(Point : int, num_points : int = 20) -> Vector2:
	var angle = float(Point) / float(num_points) * PI * 2.0
	return Vector2(cos(angle), sin(angle))

func get_circle_points(radius: float, num_points: int = 20) -> PackedVector2Array:
	var circle_points = PackedVector2Array()
	for i in num_points:
		var angle = float(i) / float(num_points) * PI * 2.0
		var pt = Vector2(cos(angle), sin(angle)) * radius
		circle_points.append(pt)
	# Optionally close the loop:
	circle_points.append(circle_points[0])
	return circle_points

func BodyEnteredRadar(Body : Area2D) -> void:
	var Parent = Body.get_parent()
	if (Parent is HostileShip):
		InsideRadar.append(Parent)
		#Parent.OnShipSeen(self)
		if (Parent.Convoy):
			ActionTracker.OnActionCompleted(ActionTracker.Action.CONVOY)

	else: if (Parent is Missile):
		if (!Parent.Friendly):
			InsideRadar.append(Parent)
			#Parent.OnShipSeen(self)
			
	else : if (Parent is MapSpot):
		if (!Parent.Seen):
			if (Parent.EnemyCity):
				ActionTracker.OnActionCompleted(ActionTracker.Action.ENEMY_TOWN_APROACH)
			#else:
				#ActionTracker.OnActionCompleted(ActionTracker.Action.TOWN_APROACH)
			Parent.OnSpotSeen()

func BodyLeftRadar(Body : Area2D) -> void:
	var Parent = Body.get_parent()
	if (Parent is HostileShip):
		InsideRadar.erase(Parent)
		Parent.OnShipUnseen(get_parent())
		#Parent.OnShipUnseen(self)
	else: if (Parent is Missile):
		if (!Parent.Friendly):
			InsideRadar.erase(Parent)
			Parent.OnShipUnseen(get_parent())
			#Parent.OnShipUnseen(self)
