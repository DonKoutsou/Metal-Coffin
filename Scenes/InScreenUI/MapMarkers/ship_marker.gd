extends Node2D

class_name ShipMarker

@export_group("Nodes")
@export var Direction : Label
@export var ShipCallsign : Label
@export var ShipDetailLabel : Label
@export var DetailPanel : Control
@export var ShipIcon : TextureRect
@export var VisualContactCountdown : ProgressBar
@export var Line : Line2D
@export var RadarRange : ColorRect
@export_group("Resources")
@export var ResuplyNotificationScene : PackedScene
@export var NotificationScene : PackedScene
@export var Icons : Dictionary
@export var AlarmVisual : PackedScene

#Stored string values
var ShipNameText : String = ""
var ShipSpeedText : String = ""
var TimeSeenText : String = ""
var FuelText : String = ""
var HullText : String = ""
var DestinationText : String = ""

var CurrentZoom : float #Current camera zoom

#Destination Data
var TargetLocations : Array[Vector2]
var TargetShip : MapShip
var TargetShipPos : Vector2

var Fuel_Range : float

var CurrentShip : Node2D
var SavedPosition : Vector2
var Paralax_Offset : Vector2

var isTriD : bool = false #If this marker exists in the 2D or 3D world

#Current spawned notifications
var hostileNotif : ShipMarkerNotif
var windNotif : ShipMarkerNotif
var ElintNotif : ShipMarkerNotif
var LandingNotif : ShipMarkerNotif
var ResuplyNotif : ResuplyNotification

var AltitudeChangeCooldown : float = 0

signal ShipSelected #Emitted when the ship marker is clicked on
signal ShipTargetSelected(Marker : ShipMarker) #Emitted when this marker is right clicked as a target destination for the currently controlled ship
signal RemoveSelf

#----------------------------------------------------
func _ready() -> void:
	VisualContactCountdown.visible = false
	if (!isTriD):
		UpdateCameraZoom(Map.GetCameraZoom())
		add_to_group("ZoomAffected")

#----------------------------------------------------
func Init(Ship : Node2D) -> void:
	CurrentShip = Ship
	ToggleShipDetails(true)
	
	if (Ship is MapShip):
		if (!Ship.Friendly()):
			
			if (Ship.Destroyed):
				OnHostileShipDestroyed()
			else:
				if (Helper.ENEMY_DEBUG):
					SetMarkerDetails(Ship.ShipName + " LOD : {0}".format([Ship.currentLOD]), Ship.Cpt.ShipCallsign ,Ship.GetShipSpeed())
				else:
					SetMarkerDetails(Ship.ShipName, Ship.Cpt.ShipCallsign ,Ship.GetShipSpeed())
				SetType("Ship")
				Ship.connect("ShipWrecked", OnHostileShipDestroyed)
			
			Ship.RadarShape.VisualContactCountdownStarted.connect(VisualCountountStarted)
			ToggleVisualContactProgress(true)
			Ship.Alarmed.connect(DoAlarm)
			Ship.AltitudeChanged.connect(AltitudeChanged)
			
		else:
			Ship.ShipDockActions.connect(ToggleShowRefuel)
			Ship.ShipDeparted.connect(OnShipDeparted)
			Ship.Cpt.OnNameChanged.connect(OnCaptainNameChanged)
			Ship.AltitudeChanged.connect(AltitudeChanged)
			Ship.DroneReturning.connect(DroneReturning)
			
			ToggleShipDetails(true)
			SetMarkerDetails(Ship.Cpt.GetCaptainName(), "F",Ship.GetShipSpeed())
			SetType("Ship")
		
	else : if (Ship is Missile):
		if (!Ship.Friendly):
			PlayHostileShipNotif("Hostile Missile Located")

		SetMarkerDetails(Ship.MissileName, "M",Ship.GetSpeed())
		Ship.AltitudeChanged.connect(AltitudeChanged)
		SetType("Missile")
	
	if (Ship is Missile):
		RadarRange.visible = Ship.Friendly
	else:
		RadarRange.visible = false

#----------------------------------------------------
func _draw() -> void:
	if (!is_visible_in_tree()):
		return
	
	if (isTriD != Map.IsTriD):
		return
	
	draw_set_transform(-global_position)
	
	var distancetotravel : float = 0.0
	
	var fontsize = clamp(15.0 / CurrentZoom, 1, 100)
	var f : Font = load("res://MetalEngineBase/Fonts/Bank Gothic Light Regular.otf")
	
	var fuel_range_sq = Fuel_Range * Fuel_Range

	if (TargetShip != null):
		if (isTriD):
			var triDTarget = Vector3(TargetShipPos.x, 0, TargetShipPos.y) / TopographyMap.GetSizeModif()
			triDTarget += Vector3(0, (TargetShip.Altitude / 8000.0) * DTerain.instance.terainHeight, 0) #Add height separetly

			var origin = position
			var topos = DTerain.Get3DCam().unproject_position(triDTarget)
			
			distancetotravel += CurrentShip.global_position.distance_squared_to(TargetShipPos)
			
			if (distancetotravel > fuel_range_sq):
				draw_dashed_line(origin, topos, Color(1,0,0), 4, 20)
			else:
				draw_dashed_line(origin, topos, Color(1,1,1), 4, 20)
				
		else:
			var origin = position
			var topos = TargetShipPos

			distancetotravel += (origin - Paralax_Offset).distance_squared_to(topos)

			if (distancetotravel > fuel_range_sq):
				draw_dashed_line(origin, topos, Color(1,0,0), 1 / CurrentZoom, 10 / CurrentZoom)
			else:
				draw_dashed_line(origin, topos, Color(1,1,1), 1 / CurrentZoom, 10 / CurrentZoom)
			
			
	for g in TargetLocations.size():
		if (isTriD):
			var triDTarget : Vector3 = Vector3(TargetLocations[g].x, 0, TargetLocations[g].y) / TopographyMap.GetSizeModif() + Vector3(0, (TopographyMap.GetAltitudeAtGlobalPosition(TargetLocations[g]) / 8000.0) * DTerain.instance.terainHeight, 0)
			var LineOrigin : Vector2 = position
			var disttopos : float
			if (g > 0):
				var originAlt = Vector3(0, (TopographyMap.GetAltitudeAtGlobalPosition(TargetLocations[g - 1]) / 8000.0) * DTerain.instance.terainHeight, 0)
				var lineOrigin2D = Vector3(TargetLocations[g - 1].x, 0, TargetLocations[g - 1].y) / TopographyMap.GetSizeModif() + originAlt
				
				LineOrigin = DTerain.Get3DCam().unproject_position(lineOrigin2D)
				disttopos = TargetLocations[g].distance_squared_to(TargetLocations[g - 1])
			else:
				disttopos = CurrentShip.global_position.distance_squared_to(TargetLocations[g])
			
			distancetotravel += disttopos
			
			var topos : Vector2 = position
			if (not DTerain.Get3DCam().is_position_behind(triDTarget)):
				topos = DTerain.Get3DCam().unproject_position(triDTarget)
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > fuel_range_sq):
				Col = (Color(100,0,0))
			
			draw_dashed_line(LineOrigin, topos, Col, 4, 20)
			
			#var shipSpeed : float = CurrentShip.GetShipSpeed()
			#if (shipSpeed > 0): #Showing distance and arrival ETA
			#	var sq_dist = sqrt(disttopos) 
			#	var TimeToDest = Helper.FromMinutesToStringShort((sq_dist / shipSpeed * 60))
			#	var pos = LineOrigin + (LineOrigin.direction_to(topos) * (sq_dist/ 2.0))
			#	var string = "{0} km\n{1}".format([roundi(sq_dist), TimeToDest])
			#	
			#	var string_size = f.get_multiline_string_size(string, HORIZONTAL_ALIGNMENT_CENTER, -1, 20, -1)
			#	pos -= string_size / 2.0
#
			#	draw_multiline_string(f, pos, string, HORIZONTAL_ALIGNMENT_CENTER, -1, 20, -1, Col)

		else:
			var origin : Vector2 = position
			var LineOrigin : Vector2 = position
			var topos : Vector2 = TargetLocations[g]
			if (g > 0):
				origin = TargetLocations[g - 1]
				LineOrigin = origin
			
			var disttopos = (origin - Paralax_Offset).distance_squared_to(topos)
			distancetotravel += disttopos
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > fuel_range_sq):
				Col = (Color(100,0,0))
			
			draw_dashed_line(LineOrigin, topos, Col, 1 / CurrentZoom, 10 / CurrentZoom)
			
			#var shipspeed : float = currentship.getshipspeed()
			#if (shipspeed > 0): #showing distance and arrival eta
			#	var sq_dist = sqrt(disttopos) 
			#	var timetodest = helper.fromminutestostringshort((sq_dist / shipspeed * 60))
			#	var pos = lineorigin + (lineorigin.direction_to(topos) * (sq_dist/ 2.0))
			#	var string = "{0} km\n{1}".format([roundi(sq_dist), timetodest])
			#	
			#	var string_size = f.get_multiline_string_size(string, horizontal_alignment_center, -1, fontsize, -1)
			#	pos -= string_size / 2.0
#
			#	draw_multiline_string(f, pos, string, horizontal_alignment_center, -1, fontsize, -1, col)
	
	var canreach = distancetotravel < fuel_range_sq
	if (TargetLocations.size() == 0):
		return
	
	if (!canreach):
		if (isTriD):
			var pos = TargetLocations[TargetLocations.size() - 1]
			var triDTarget : Vector3 = Vector3(pos.x, 0, pos.y) / TopographyMap.GetSizeModif() + Vector3(0, (TopographyMap.GetAltitudeAtGlobalPosition(pos) / 8000.0) * DTerain.instance.terainHeight, 0)
			var DrawPos = DTerain.Get3DCam().unproject_position(triDTarget)
			var string_size = f.get_multiline_string_size("Can't reach", HORIZONTAL_ALIGNMENT_CENTER, -1, 20, -1)
			DrawPos -= string_size / 2.0
			draw_string(f, DrawPos, "Can't reach", HORIZONTAL_ALIGNMENT_FILL, -1, 20, Color(100,0,0))
		else:
			var DrawPos = TargetLocations[TargetLocations.size() - 1]
			var string_size = f.get_multiline_string_size("Can't reach", HORIZONTAL_ALIGNMENT_CENTER, -1, fontsize, -1)
			DrawPos -= string_size / 2.0
			draw_string(f, DrawPos, "Can't reach", HORIZONTAL_ALIGNMENT_FILL, -1, fontsize, Color(100,0,0))

#----------------------------------------------------
func Update(IsControlled : bool, CamPos : Vector2, delta : float) -> void:
	AltitudeChangeCooldown = max(0, AltitudeChangeCooldown - delta)
	if (AltitudeChangeCooldown == 0 and LandingNotif != null):
		LandingNotif.queue_free()
	
	var shipPos
	if (isTriD):
		shipPos = Vector3(CurrentShip.global_position.x, 0, CurrentShip.global_position.y) / TopographyMap.GetSizeModif() + Vector3(0, (CurrentShip.Altitude / 8000.0) * DTerain.instance.terainHeight, 0)
		if (DTerain.Get3DCam().is_position_behind(shipPos)):
			visible = false
			return
	else:
		shipPos = CurrentShip.global_position
	
	#SHIP LOGIC
	if (CurrentShip is MapShip):
		if (CurrentShip.Docked):
			hide()
			return
		else:
			show()
				
		if (!CurrentShip.Friendly()):
			ToggleShipDetails(true)
			
			ToggleVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown < 20)
			if (CurrentShip.RadarShape.VisualContactCountdown < 20):
				UpdateVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown)

			ClearFuel()
			modulate.a = 1
			
			if (CurrentShip.Destroyed):
				SetMarkerDetails("Ship Debris", "" ,0)
				global_position = SavedPosition
				
			#Is visible
			else: if (CurrentShip.VisibleBy.size() > 0 or Helper.ENEMY_DEBUG):
				if (isTriD):
					global_position = DTerain.Get3DCam().unproject_position(shipPos)
				else:
					global_position = CurrentShip.GetShipParalaxPosition(CamPos, CurrentZoom)
					Paralax_Offset = global_position - CurrentShip.global_position
					
				SavedPosition = global_position
				
				if (Helper.ENEMY_DEBUG):
					OnCaptainNameChanged(CurrentShip.ShipName + " LOD : {0}".format([CurrentShip.currentLOD]))
					
					if (LandingNotif != null):
						UpdateAltitude(CurrentShip.Altitude)
					
					UpdateSpeed(CurrentShip.GetShipSpeed())
					UpdateTrajectory(CurrentShip.global_rotation)
					
				else:
					if (CurrentShip.ExposedValue > 4):
						UpdateSpeed(CurrentShip.GetShipSpeed())
					else:
						SetSpeedUnknown()
						
					if (CurrentShip.ExposedValue > 2):
						UpdateTrajectory(CurrentShip.global_rotation)
					else:
						HideTrajectory()
					
				ClearTime()
				CurrentShip.TimeLastSeen = Clock.GetTimeInHours()
				
			#Not visible
			else : 
				modulate.a = 0.5
				var timepast = Clock.GetHoursSince(CurrentShip.TimeLastSeen)
				if (timepast > 12):
					RemoveSelf.emit()
				else:
					UpdateTime(timepast)
					global_position = SavedPosition
					
		else:
			if (isTriD):
				global_position = DTerain.Get3DCam().unproject_position(shipPos)
			else:
				global_position = CurrentShip.GetShipParalaxPosition(CamPos, CurrentZoom)
				Paralax_Offset = global_position - CurrentShip.global_position
				
			SavedPosition = global_position
			
			TargetLocations = CurrentShip.TargetLocations
			TargetShip = CurrentShip.TargetShip
			TargetShipPos = CurrentShip.TargetShipPos
			Fuel_Range = CurrentShip.GetFuelRange()
			
			UpdateTrajectory(CurrentShip.LastRecordedOffset.angle())
			UpdateSpeed(CurrentShip.GetShipSpeed())
			ToggleShipDetails(IsControlled)
			var shipspeed : float = CurrentShip.GetShipSpeed()
		
			if (TargetLocations.size() > 0 and shipspeed > 0):
				var distancetotravel : float = 0
				for g in TargetLocations.size():
					var origin : Vector2 = position
					var LineOrigin : Vector2 = position
					var topos : Vector2 = TargetLocations[g]
					if (g > 0):
						origin = TargetLocations[g - 1]
					LineOrigin = origin
			
					var disttopos = (origin - Paralax_Offset).distance_squared_to(topos)
					distancetotravel += disttopos

				var sq_dist = sqrt(distancetotravel)
				var timetodest = Helper.FromMonitesToStringSimple(Clock.GetInstance().TimeAfterInMinutes(sq_dist / shipspeed * 60), true)
				var string = "ETA : {1}".format([roundi(sq_dist), timetodest])

				DestinationText = string
			else:
				DestinationText = ""
			#ALTITUDE
			if (LandingNotif != null):
				UpdateAltitude(CurrentShip.Altitude)
			
			#FUEL
			var fuelstats = CurrentShip.GetFuelStats()
			UpdateDroneFuel(roundi(fuelstats["CurrentFuel"]), fuelstats["MaxFuel"])
	
	#MISSILE LOGIC
	else : if (CurrentShip is Missile):
		if (CurrentShip.Friendly or CurrentShip.VisibleBy.size() > 0):
		
			if (isTriD):
				global_position = DTerain.Get3DCam().unproject_position(shipPos)
			else:
				global_position = CurrentShip.global_position
				
			SavedPosition = global_position
			RadarRange.rotation = CurrentShip.rotation
			
			if (LandingNotif != null):
				#OnLandingStarted()
				UpdateAltitude(CurrentShip.Altitude)
			visible = true
			ClearTime()
			UpdateTrajectory(CurrentShip.global_rotation)
			UpdateSpeed(CurrentShip.GetAffectedSpeed())
			ClearTime()
			CurrentShip.TimeLastSeen = Clock.GetTimeInHours() 
		else :
			modulate.a = 0.5
			var timepast = Clock.GetHoursSince(CurrentShip.TimeLastSeen)
			if (timepast > 2):
				RemoveSelf.emit()
			else:
				UpdateTime(timepast)
				global_position = SavedPosition
				
	queue_redraw()
	UpdateTexts()

#----------------------------------------------------
func UpdateTexts() -> void:
	var T = ""
	T += ShipNameText
	if (ShipSpeedText != ""):
		T += "\n" + ShipSpeedText
	if (TimeSeenText != ""):
		T += "\n" + TimeSeenText
	if (FuelText != ""):
		T += "\n" + FuelText
	if (HullText != ""):
		T += "\n" + HullText
	if (DestinationText != ""):
		T += "\n" + DestinationText
	ShipDetailLabel.text = T

#----------------------------------------------------
func PlayHostileShipNotif(text : String) -> void:
	if (is_instance_valid(hostileNotif)):
		return
	hostileNotif = NotificationScene.instantiate() as ShipMarkerNotif
	hostileNotif.IsTriD = isTriD
	hostileNotif.SetText(text)
	RadioSpeaker.AddSoundToQueue(RadioSpeaker.RadioSound.RADAR_DETECTED)
	add_child(hostileNotif)

#----------------------------------------------------
##Called from `Crosswind` signal on ship
func PlayCounterWindNotif(windAmm : float) -> void:
	return
	if (is_instance_valid(windNotif)):
		return
	var actualWind = windAmm * WeatherManage.WindSpeed
	if (actualWind < 30):
		return
	windNotif = NotificationScene.instantiate() as ShipMarkerNotif
	windNotif.IsTriD = isTriD
	var text : String = "Cross Wind"
	if (actualWind > 80):
		text = "Strong Cross Wind"
	windNotif.SetText(text)
	add_child(windNotif)

#----------------------------------------------------	
func OnShipDeparted(DepartedFrom : MapSpot) -> void:
	if (ResuplyNotif != null):
		ResuplyNotif.OnShipDeparted(DepartedFrom)
	ToggleShowRefuel("Refueling", false, 0)
	ToggleShowRefuel("Repairing", false, 0)
	ToggleShowRefuel("Upgrading", false, 0)
	ToggleShowRefuel("Installing", false, 0)

#----------------------------------------------------
func UpdateTrajectory(Dir : float) -> void:
	Direction.rotation = Dir

#----------------------------------------------------
func DroneReturning() -> void:
	var notif = NotificationScene.instantiate() as ShipMarkerNotif
	notif.SetText("Regrouping with fleet")
	add_child(notif)

#----------------------------------------------------
func SetType(T : String) -> void:
	ShipIcon.texture = Icons[T]

#----------------------------------------------------
func ToggleShowRefuel(Stats : String, t : bool, timel : float = 0):
	if (ResuplyNotif != null):
		ResuplyNotif.ToggleStat(Stats, t, timel)
		return
	if (t):
		ResuplyNotif = ResuplyNotificationScene.instantiate() as ResuplyNotification
		ResuplyNotif.IsTriD = isTriD
		ResuplyNotif.ToggleStat(Stats, t, timel)
		#connect("ShipDeparted", ResuplyNotif.OnShipDeparted)
		add_child(ResuplyNotif)

#----------------------------------------------------
func ToggleShowElint( t : bool, ElingLevel : int, ElintDirection : float):
	if ElintNotif != null:
		if (t):
			ElintNotif.SetText("ELINT : Lvl {0} \nDirection : {1}".format([var_to_str(ElingLevel), Helper.AngleToDirection(ElintDirection)]))
			return
		else :
			ElintNotif.queue_free()
			ElintNotif = null
			return
	if (t):
		ElintNotif = NotificationScene.instantiate() as ShipMarkerNotif
		ElintNotif.IsTriD = isTriD
		ElintNotif.SetText("ELINT : {0} \nDirection : {1}".format([var_to_str(ElingLevel), Helper.AngleToDirection(ElintDirection)]))
		ElintNotif.Blink = true
		ElintNotif.Fast = true
		#connect("ShipDeparted", notif.OnShipDeparted)
		add_child(ElintNotif)

#----------------------------------------------------
func OnCaptainNameChanged(NewName : String) -> void:
	ShipNameText = NewName

#----------------------------------------------------
func AltitudeChanged(_NewAlt : float) -> void:
	AltitudeChangeCooldown = 1
	if (is_instance_valid(LandingNotif)):
		return
	LandingNotif = NotificationScene.instantiate() as ShipMarkerNotif
	LandingNotif.IsTriD = isTriD
	LandingNotif.Blink = false
	add_child(LandingNotif)

#----------------------------------------------------
func DoAlarm() -> void:
	add_child(AlarmVisual.instantiate())

#----------------------------------------------------
func VisualCountountStarted(Value : float) -> void:
	VisualContactCountdown.max_value = Value
	VisualContactCountdown.size.x = Value * 4

#----------------------------------------------------
func ToggleShipDetails(T : bool):
	if (T):
		DetailPanel.modulate.a = 1.0
		Line.modulate.a = 1.0
	else:
		DetailPanel.modulate.a = 0.5
		Line.modulate.a = 0.5
	#Direction.visible = T
	#set_physics_process(T)
	
#----------------------------------------------------
func SetMarkerDetails(ShipName : String, ShipCasllSign : String, ShipSpeed : float):
	ShipNameText = ShipName
	UpdateSpeed(ShipSpeed)
	ShipCallsign.text = ShipCasllSign
	
#----------------------------------------------------
func UpdateCameraZoom(NewZoom : float) -> void:
	UpdateLine(NewZoom)
	if (isTriD):
		return
	DetailPanel.scale = Vector2(1.0,1.0) / NewZoom
	ShipIcon.scale = (Vector2(0.7,0.7) / NewZoom)

	Line.width =  1 / NewZoom
	CurrentZoom = NewZoom
	queue_redraw()

#----------------------------------------------------
func UpdateLine(Zoom : float)-> void:
	var scaleBefor = scale
	scale = Vector2(1.0,1.0)
	var locp = get_closest_point_on_rect(ShipDetailLabel.get_global_rect(), DetailPanel.global_position)
	Line.set_point_position(1, locp - Line.global_position)
	if (isTriD):
		Line.set_point_position(0, global_position.direction_to(locp) * 20)
	else:
		Line.set_point_position(0, global_position.direction_to(locp) * 20 / (Zoom))
	scale = scaleBefor
	
#----------------------------------------------------
func UpdateAltitude(Alt : float):
	LandingNotif.SetText("ALT : " + var_to_str(roundi(Alt)))

#----------------------------------------------------
func EnteredScreen() -> void:
	ShipDetailLabel.add_to_group("MapInfo")
	ShipIcon.add_to_group("UnmovableMapInfo")
	add_to_group("ZoomAffected")
	UpdateCameraZoom(Map.GetCameraZoom())

#----------------------------------------------------
func ExitedScreen() -> void:
	ShipDetailLabel.remove_from_group("MapInfo")
	ShipIcon.remove_from_group("UnmovableMapInfo")
	remove_from_group("ZoomAffected")
	
#----------------------------------------------------
func UpdateSignRotation() -> void:
	DetailPanel.rotation += 0.02
	ShipDetailLabel.pivot_offset = ShipDetailLabel.size / 2
	$Control/PanelContainer.rotation -= 0.02
	var locp = get_closest_point_on_rect(ShipDetailLabel.get_global_rect(), DetailPanel.global_position)
	Line.set_point_position(1, locp - Line.global_position)
	if (isTriD):
		Line.set_point_position(0, global_position.direction_to(locp) * 30)
	else:
		Line.set_point_position(0, global_position.direction_to(locp) * 30 / (CurrentZoom))

#----------------------------------------------------
func OnHostileShipDestroyed() -> void:
	modulate = Color(1,1,1)
	ShipCallsign.text = ""
	UpdateSpeed(0)
	SetType("Wreck") 

#----------------------------------------------------
func get_closest_point_on_rect(rect: Rect2, point: Vector2) -> Vector2:
	var closest_x = clamp(point.x, rect.position.x, rect.position.x + rect.size.x)
	var closest_y = clamp(point.y, rect.position.y, rect.position.y + rect.size.y)
	return Vector2(closest_x, closest_y)

#----------------------------------------------------
func UpdateVisualContactProgress(val : float) -> void:
	VisualContactCountdown.value = val

#----------------------------------------------------
func ToggleVisualContactProgress(t : bool) -> void:
	VisualContactCountdown.visible = t

#----------------------------------------------------
func ClearTime() -> void:
	TimeSeenText = ""

#----------------------------------------------------
func UpdateTime(timepast : float):
	TimeSeenText = "{0}h ago".format([snappedf((timepast) , 0.01)])

#----------------------------------------------------
func ClearFuel() -> void:
	FuelText = ""

#----------------------------------------------------
func UpdateDroneFuel(amm : float, maxamm : float):
	FuelText = "FUEL {0}%".format([roundi(amm / maxamm * 100)])

#----------------------------------------------------
func HideTrajectory() -> void:
	Direction.visible = false

#----------------------------------------------------
func ClearSpeed() -> void:
	ShipSpeedText = ""

#----------------------------------------------------
func SetSpeedUnknown() -> void:
	ShipSpeedText = "CALCULATING SPEED"

#----------------------------------------------------
func UpdateSpeed(Spd : float):
	Direction.visible = Spd > 0
	var spd = roundi(Spd)
	ShipSpeedText = "SPEED " + var_to_str(spd).replace(".0", "") + " km/h"

#----------------------------------------------------
func GetSaveData() -> SD_ShipMarker:
	var Data = SD_ShipMarker.new()
	Data.ShipName = ShipNameText
	#Data.TimeLastSeen = TimeLastSeen
	Data.Pos = global_position
	Data.Trajectory = Direction.rotation
	return Data

#----------------------------------------------------
func _on_icon_gui_input(event: InputEvent) -> void:
	if (event.is_action_pressed("Click")):
		ShipSelected.emit()
	else : if (event is InputEventMouseButton):
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			ShipTargetSelected.emit(self)
			#get_viewport().set_input_as_handled()
