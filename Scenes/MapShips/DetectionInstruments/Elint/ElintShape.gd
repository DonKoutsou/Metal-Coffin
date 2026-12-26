extends Area2D

class_name Elint

@onready var collision_shape_2d: CollisionShape2D = $CollisionShape2D

var ElintStat : ShipStat

#signal ElintTriggered(T : bool, Lvl : int, Dir : float)
signal ElintRangeChanged

##Key = Ship Value = Elint Level
var ElintContacts : Dictionary

#-----------------------------------------------------------------------------------
func _ready() -> void:
	area_entered.connect(BodyEnteredElint)
	area_exited.connect(BodyLeftElint)

#-----------------------------------------------------------------------------------
func ToggleElint(t : bool):
	if (!t):
		ElintContacts.clear()
		
	collision_shape_2d.set_deferred("disabled", t)

#-----------------------------------------------------------------------------------
func UpdateELINTTRange():
	(collision_shape_2d.shape as CircleShape2D).radius = ElintStat.GetCurrentValue(true)
	ElintRangeChanged.emit()

var d = 0.4
#-----------------------------------------------------------------------------------
func UpdateElint(delta: float) -> void:
	d -= delta
	if (d > 0):
		return
	d = 0.4
	#var BiggestLevel = -1
	#var Dir : float
	for g in ElintContacts.size():
		var ship = ElintContacts.keys()[g] as MapShip
		var lvl = ElintContacts[ship]
		var radarRange = MapShip.BASE_SHIP_VIZ
		if (ship.RadarWorking()):
			radarRange = ship.Cpt.GetStatCurrentValue(STAT_CONST.STATS.TRACKING_RANGE)
		var Newlvl = GetElintLevel(global_position.distance_squared_to(ship.global_position), radarRange)
		#if (Newlvl > BiggestLevel):
			#BiggestLevel = Newlvl
			#Dir = global_position.angle_to_point(ship.global_position)
		if (Newlvl != lvl):
			ElintContacts[ship] = Newlvl
	#if (BiggestLevel > -1):
		#ActionTracker.OnActionCompleted(ActionTracker.Action.ELINT_CONTACT)
		#ElintTriggered.emit(true, BiggestLevel, Dir)
	#else:
		#ElintTriggered.emit(false, -1, 0)

#-----------------------------------------------------------------------------------
func GetELintTargetInfo() -> Array[ElintTargetInfo]:
	var TargetInfo : Array[ElintTargetInfo]
	for g : MapShip in ElintContacts:
		var lvl = ElintContacts[g]
		if (isPartOfFleet(get_parent(), g)):
			continue
		if (lvl < 0):
			continue
		var Info := ElintTargetInfo.new()
		Info.Altitude = g.Altitude
		Info.Position = g.global_position
		Info.ElintLevel = lvl
		TargetInfo.append(Info)
	return TargetInfo

#-----------------------------------------------------------------------------------
func isPartOfFleet(controller : MapShip,target: Node2D) -> bool:
	if (controller.Command != null):
		return target == controller.Command or target in controller.Command.GetDock().GetDockedShips()
	return target == controller or target in controller.GetDock().GetDockedShips()

#-----------------------------------------------------------------------------------
func GetClosestElint() -> Vector2:
	var closest : Vector2 = Vector2.ZERO
	var closestdist : float = INF
	
	for g in ElintContacts.size():
		var ship = ElintContacts.keys()[g]
		var dist = global_position.distance_squared_to(ship.global_position)
		if (closestdist > dist):
			closest = ship.global_position
			closestdist = dist

	return closest

#-----------------------------------------------------------------------------------
func GetClosestElintLevel() -> int:
	if (ElintContacts.size() == 0):
		return -1
	var closest : MapShip
	var closestdist : float = 9999999999999999
	for g in ElintContacts.size():
		var ship = ElintContacts.keys()[g]
		if (ship.Cpt.GetStatCurrentValue(STAT_CONST.STATS.TRACKING_RANGE) <= MapShip.BASE_SHIP_VIZ):
			continue
		var dist = global_position.distance_squared_to(ship.global_position)
		if (closestdist > dist):
			closest = ship
			closestdist = dist
	
	var Newlvl = GetElintLevel(closestdist, closest.Cpt.GetStatCurrentValue(STAT_CONST.STATS.TRACKING_RANGE))
	
	return Newlvl
	
#-----------------------------------------------------------------------------------
func GetElintLevel(DistSq : float, RadarL : float) -> int:
	var Lvl = -1
	var RadarLSq = RadarL * RadarL
	var ElintDist = ElintStat.GetCurrentValue(true)
	if (ElintDist == 0 or RadarL <= MapShip.BASE_SHIP_VIZ):
		return Lvl
	if (DistSq < RadarLSq):
		Lvl = 3
	else : if (DistSq < RadarLSq * 2):
		Lvl = 2
	else : if (DistSq < RadarLSq * 10):
		Lvl = 1
	return Lvl

#-----------------------------------------------------------------------------------
func BodyEnteredElint(Body: Area2D) -> void:
	if (Body.get_parent() == self):
		return
	ElintContacts[Body.get_parent()] = 0
	#Elint.emit(true, 1)

#-----------------------------------------------------------------------------------
func BodyLeftElint(Body: Area2D) -> void:
	if (Body.get_parent() == self):
		return
	ElintContacts.erase(Body.get_parent())
	#Elint.emit(false, 0)
