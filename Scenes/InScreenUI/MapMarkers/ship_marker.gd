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

var ShipNameText : String = ""
var ShipSpeedText : String = ""
var TimeSeenText : String = ""
var FuelText : String = ""
var HullText : String = ""

var Showspeed : bool = false


var ElintNotif : ShipMarkerNotif
var LandingNotif : ShipMarkerNotif
var ResuplyNotif : ResuplyNotification

var CurrentZoom : float

var TargetLocations : Array[Vector2]
var TargetShip : MapShip
var TargetShipPos : Vector2
var Fuel_Range : float

var CurrentShip : Node2D
var SavedPosition : Vector2
var isTriD : bool = false

signal ShipSelected
signal ShipTargetSelected(Marker : ShipMarker)
signal RemoveSelf

func _ready() -> void:
	#DetailPanel.visible = false
	#Line.visible = false

	VisualContactCountdown.visible = false
	#set_physics_process(false)
	UpdateCameraZoom(Map.GetCameraZoom())
	#ShipDetailLabel.add_to_group("MapInfo")
	#ShipIcon.add_to_group("UnmovableMapInfo")
	add_to_group("ZoomAffected")

func Init(Ship : Node2D) -> void:
	CurrentShip = Ship
	
	if (Ship is MapShip):
		if (!Ship.Friendly()):
			#if (Commander.ENEMY_DEBUG):
				#HOSTILE_SHIP_DEBUG
				#marker.ToggleFriendlyShipDetails(true)
				#////
			
			ToggleShipDetails(true)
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
			#Ship.ElintShape.ElintTriggered.connect(ToggleShowElint)
			Ship.Cpt.OnNameChanged.connect(OnCaptainNameChanged)
			Ship.AltitudeChanged.connect(AltitudeChanged)
			#Ship.SonarToggled.connect(ToggleRadarRange)
			#Ship.SonarDirectionChanged.connect(UpdateRadarDir)
			Ship.DroneReturning.connect(DroneReturning)
			
			call_deferred("ToggleShipDetails", true)
			SetMarkerDetails(Ship.Cpt.GetCaptainName(), "F",Ship.GetShipSpeed())
			SetType("Ship")
		
	else : if (Ship is Missile):
		if (!Ship.Friendly):
			PlayHostileShipNotif("Hostile Missile Located")
		ToggleShipDetails(true)
		SetMarkerDetails(Ship.MissileName, "M",Ship.GetSpeed())
		Ship.AltitudeChanged.connect(AltitudeChanged)
		SetType("Missile")

	if (Ship is Missile):
		RadarRange.visible = Ship.Friendly
	else:
		RadarRange.visible = false

func ToggleRadarRange(t : bool) -> void:
	RadarRange.visible = t

#func UpdateRadarDir(NewDir : float) -> void:
	#RadarRange.rotation = NewDir

func DoAlarm() -> void:
	add_child(AlarmVisual.instantiate())

func VisualCountountStarted(Value : float) -> void:
	VisualContactCountdown.max_value = Value
	VisualContactCountdown.size.x = Value * 4

func _draw() -> void:
	if (!visible ):
		return
	#var f = load("res://Fonts/Bank Gothic Light Regular.otf")
	
	var distancetotravel : float = 0.0
	
	var fontsize = 15.0 / CurrentZoom
	var f = load("res://MetalEngineBase/Fonts/Bank Gothic Light Regular.otf")
	#var LinesToDraw : Array[Array]
	if (TargetShip != null):
		if (Map.IsTriD):
			var triDTarget = Vector3(TargetShipPos.x, 0, TargetShipPos.y) / TopographyMap.GetSizeModif() + Vector3(0, (TargetShip.Altitude / 8000.0) * DTerain.instance.terainHeight, 0)
			var disttopos = CurrentShip.global_position.distance_to(TargetShipPos)
			distancetotravel += disttopos
			var origin = Vector2.ZERO
			var topos = to_local(DTerain.Get3DCam().unproject_position(triDTarget))
			#LinesToDraw.append([origin, topos])
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > Fuel_Range):
				Col = (Color(1,0,0))
				
			draw_dashed_line(origin, topos, Col, 4, 20)
		else:
			var origin = Vector2.ZERO
			var topos = to_local(TargetShipPos)
			
			var disttopos = origin.distance_to(topos)
			distancetotravel += disttopos
			#LinesToDraw.append([origin, topos])
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > Fuel_Range):
				Col = (Color(1,0,0))
				
			draw_dashed_line(origin, topos, Col, 1 / CurrentZoom, 10 / CurrentZoom)
			
			#var TimeToDest = Helper.FromMinutesToStringShort((disttopos / CurrentShip.GetAffectedSpeed()* 60))
			#var string = "{0} km\n{1}".format([roundi(disttopos), TimeToDest])
			#var pos = origin + (origin.direction_to(topos) * (disttopos / 2.0)) - Vector2((TimeToDest.length() / CurrentZoom * 5.0), 0)
			##pos.x -= string.length() / 2 * fontsize
			#
			#draw_multiline_string(f, pos, string, HORIZONTAL_ALIGNMENT_CENTER, -1, fontsize, -1, Col)

	for g in TargetLocations.size():
		if (Map.IsTriD):
			#var triDOrigin = Vector2.ZERO
			var triDTarget = Vector3(TargetLocations[g].x, 0, TargetLocations[g].y) / TopographyMap.GetSizeModif() + Vector3(0, (TopographyMap.GetAltitudeAtGlobalPosition(TargetLocations[g]) / 8000.0) * DTerain.instance.terainHeight, 0)
			var LineOrigin = Vector2.ZERO
			var disttopos
			if (g > 0):
				#triDOrigin = Vector3(CurrentShip.global_position.x + 450, 0, CurrentShip.global_position.y + 450) / 4.5 + Vector3(900, ((CurrentShip.Altitude) / 8000.0)  * 100.0, 900)
				var originAlt = (TopographyMap.GetAltitudeAtGlobalPosition(TargetLocations[g - 1]) / 8000.0)  * DTerain.instance.terainHeight
				LineOrigin = DTerain.Get3DCam().unproject_position(Vector3(TargetLocations[g - 1].x, 0, TargetLocations[g - 1].y) / TopographyMap.GetSizeModif() + Vector3(0, originAlt, 0))
				LineOrigin = to_local(LineOrigin)
				disttopos = TargetLocations[g].distance_to(TargetLocations[g - 1])
			else:
				disttopos = CurrentShip.global_position.distance_to(TargetLocations[g])
				#triDOrigin = Vector3(CurrentShip.global_position.x + 450, 0, CurrentShip.global_position.y + 450) / 4.5 + Vector3(900, ((CurrentShip.Altitude) / 8000.0)  * 100.0, 900)

			var topos
			#var origin = to_local(DTerain.Get3DCam().unproject_position(triDOrigin))
			if (DTerain.Get3DCam().is_position_behind(triDTarget)):
				topos = Vector2.ZERO
			else:
				topos = to_local(DTerain.Get3DCam().unproject_position(triDTarget))

			distancetotravel += disttopos
			#LinesToDraw.append([origin, topos])
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > Fuel_Range):
				Col = (Color(1,0,0))
			
			draw_dashed_line(LineOrigin, topos, Col, 4, 20)
			
		else:
			var origin = Vector2.ZERO
			var LineOrigin = Vector2.ZERO
			var topos = to_local(TargetLocations[g])
			if (g > 0):
				origin = to_local(TargetLocations[g - 1])
				LineOrigin = to_local(TargetLocations[g - 1])
			
			var disttopos = origin.distance_to(topos)
			distancetotravel += disttopos
			#LinesToDraw.append([origin, topos])
			
			var Col = Color(1,1,1)
			
			if (distancetotravel > Fuel_Range):
				Col = (Color(1,0,0))
			
			draw_dashed_line(LineOrigin, topos, Col, 1 / CurrentZoom, 10 / CurrentZoom)
			
			#var TimeToDest = Helper.FromMinutesToStringShort((disttopos / CurrentShip.GetAffectedSpeed()* 60))
			#var pos = origin + (origin.direction_to(topos) * (disttopos / 2.0))
			#var string = "{0} km\n{1}".format([roundi(disttopos), TimeToDest])
			#var pos = origin + (origin.direction_to(topos) * (disttopos / 2.0)) - Vector2((TimeToDest.length() / CurrentZoom * 3.0), 0)
			#pos.x -= string.length() / 2 * fontsize
			
			#draw_multiline_string(f, pos, string, HORIZONTAL_ALIGNMENT_CENTER, -1, fontsize, -1, Col)
	
	var canreach = distancetotravel < Fuel_Range
	if (TargetLocations.size() == 0):
		return
	if (!canreach):
		var DrawPos = to_local(TargetLocations[TargetLocations.size() - 1]) - Vector2(("Can't reach".length() / CurrentZoom * 5.0), 0)
		draw_string(f, DrawPos, "Can't reach", HORIZONTAL_ALIGNMENT_FILL, -1, fontsize, Color(100,0,0))
	
	#for g in LinesToDraw:
		#if (!canreach):
			#draw_dashed_line(g[0], g[1], Color(100,0,0), 1 / CurrentZoom, 10 / CurrentZoom)
		#else:
			#draw_dashed_line(g[0], g[1], Color(1,1,1), 1 / CurrentZoom, 10 / CurrentZoom)

func Update(IsControlled : bool, CamPos : Vector2, delta : float) -> void:
	queue_redraw()

	AltitudeChangeCooldown = max(0, AltitudeChangeCooldown - delta)
	if (AltitudeChangeCooldown == 0 and LandingNotif != null):
		LandingNotif.queue_free()
	
	
	if (CurrentShip is MapShip):
		if (!CurrentShip.Friendly()):
			if (CurrentShip.Docked):
				visible = false
				return
			else:
				visible = true
			ToggleShipDetails(!CurrentShip.Docked)
			ToggleVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown < 20)
			if (CurrentShip.RadarShape.VisualContactCountdown < 20):
				UpdateVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown)
			#if (EnemyDebug):
				#global_position = ship.GetShipParalaxPosition(CamPos, Zoom)
				#UpdateSpeed(ship.GetShipSpeed())
				#
				#Marker.ClearTime()
				#var fuelstats
				#if (ship.Docked):
					#fuelstats = ship.Command.GetFuelStats()
				#else:
					#fuelstats = ship.GetFuelStats()
				#Marker.UpdateDroneFuel(roundi(fuelstats["CurrentFuel"]), fuelstats["MaxFuel"])
				#Marker.UpdateTrajectory(ship.global_rotation)
			#else:
			ClearFuel()
			modulate.a = 1
			if (CurrentShip.Destroyed):
				SetMarkerDetails("Ship Debris", "" ,0)
				global_position = SavedPosition
			else: if (CurrentShip.VisibleBy.size() > 0 or Helper.ENEMY_DEBUG):
				#if (ship.StormValue > 0.9):
					#var newpos = ship.GetShipParalaxPosition(CamPos, CurrentZoom)
					#newpos += Vector2(randf_range(20, -20), randf_range(20, -20))
					#global_position = newpos
					#UpdateTrajectory(randf_range(PI * 2, PI * -2))
				#else:
				if (Helper.ENEMY_DEBUG):
					OnCaptainNameChanged(CurrentShip.ShipName + " LOD : {0}".format([CurrentShip.currentLOD]))
					
				global_position = CurrentShip.GetShipParalaxPosition(CamPos, CurrentZoom)
				SavedPosition = global_position
				if (Helper.ENEMY_DEBUG):
					if (LandingNotif != null):
						UpdateAltitude(CurrentShip.Altitude)
				
				if (CurrentShip.ExposedValue > 4 or Helper.ENEMY_DEBUG):
					UpdateSpeed(CurrentShip.GetShipSpeed())
				else:
					SetSpeedUnknown()
					
				if (CurrentShip.ExposedValue > 2 or Helper.ENEMY_DEBUG):
					UpdateTrajectory(CurrentShip.global_rotation)
				else:
					HideTrajectory()
					
				ClearTime()
				CurrentShip.TimeLastSeen = Clock.GetTimeInHours() 
			else :
				modulate.a = 0.5
				var timepast = Clock.GetHoursSince(CurrentShip.TimeLastSeen)
				if (timepast > 24):
					RemoveSelf.emit()
				else:
					UpdateTime(timepast)
					global_position = SavedPosition
		else:
			if (CurrentShip.Docked):
				visible = false
				return
			else:
				visible = true
			TargetLocations = CurrentShip.TargetLocations
			TargetShip = CurrentShip.TargetShip
			TargetShipPos = CurrentShip.TargetShipPos
			Fuel_Range = CurrentShip.GetFuelRange()
				
			global_position = CurrentShip.GetShipParalaxPosition(CamPos, CurrentZoom)
			SavedPosition = global_position
			UpdateTrajectory(CurrentShip.LastRecordedOffset.angle())
				
			ToggleShipDetails(IsControlled)
			#if (!ShipContoller.AutoCorrectWind):
			UpdateSpeed(CurrentShip.GetShipSpeed())
			#else:
				#UpdateSpeed(CurrentShip.GetShipSpeed())
			
			#if (CurrentShip.Landing or CurrentShip.TakingOff or CurrentShip.MatchingAltitude):
				#TODO find proper fix
			if (LandingNotif != null):
				#OnLandingStarted()
				UpdateAltitude(CurrentShip.Altitude)
			
			#if (!IsControlled):
				#return
			var fuelstats = CurrentShip.GetFuelStats()
			UpdateDroneFuel(roundi(fuelstats["CurrentFuel"]), fuelstats["MaxFuel"])

	else : if (CurrentShip is Missile):
		if (CurrentShip.Friendly or CurrentShip.VisibleBy.size() > 0):
			RadarRange.rotation = CurrentShip.rotation
			global_position = CurrentShip.global_position
			SavedPosition = global_position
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
	
	
	UpdateTexts()

func Update3D(IsControlled : bool, delta : float) -> void:
	queue_redraw()
	
	AltitudeChangeCooldown = max(0, AltitudeChangeCooldown - delta)
	if (AltitudeChangeCooldown == 0 and LandingNotif != null):
		LandingNotif.queue_free()
	
	var triD = Vector3(CurrentShip.global_position.x, 0, CurrentShip.global_position.y) / TopographyMap.GetSizeModif() + Vector3(0, (CurrentShip.Altitude / 8000.0)  * DTerain.instance.terainHeight, 0)
	if (CurrentShip is MapShip):
		if (!CurrentShip.Friendly()):
			if (CurrentShip.Docked or DTerain.Get3DCam().is_position_behind(triD)):
				visible = false
				return
			else:
				visible = true
			ToggleShipDetails(!CurrentShip.Docked)
			ToggleVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown < 20)
			if (CurrentShip.RadarShape.VisualContactCountdown < 20):
				UpdateVisualContactProgress(CurrentShip.RadarShape.VisualContactCountdown)
			#if (EnemyDebug):
				#global_position = ship.GetShipParalaxPosition(CamPos, Zoom)
				#UpdateSpeed(ship.GetShipSpeed())
				#
				#Marker.ClearTime()
				#var fuelstats
				#if (ship.Docked):
					#fuelstats = ship.Command.GetFuelStats()
				#else:
					#fuelstats = ship.GetFuelStats()
				#Marker.UpdateDroneFuel(roundi(fuelstats["CurrentFuel"]), fuelstats["MaxFuel"])
				#Marker.UpdateTrajectory(ship.global_rotation)
			#else:
			ClearFuel()
			modulate.a = 1
			if (CurrentShip.Destroyed):
				SetMarkerDetails("Ship Debris", "" ,0)
				global_position = SavedPosition
			else: if (CurrentShip.VisibleBy.size() > 0 or Helper.ENEMY_DEBUG):
				#if (ship.StormValue > 0.9):
					#var newpos = ship.GetShipParalaxPosition(CamPos, CurrentZoom)
					#newpos += Vector2(randf_range(20, -20), randf_range(20, -20))
					#global_position = newpos
					#UpdateTrajectory(randf_range(PI * 2, PI * -2))
				#else:
				if (Helper.ENEMY_DEBUG):
					OnCaptainNameChanged(CurrentShip.ShipName + " LOD : {0}".format([CurrentShip.currentLOD]))
				
				global_position = DTerain.Get3DCam().unproject_position(triD)
				SavedPosition = global_position
				if (Helper.ENEMY_DEBUG):
					if (LandingNotif != null):
						UpdateAltitude(CurrentShip.Altitude)
				
				if (CurrentShip.ExposedValue > 4 or Helper.ENEMY_DEBUG):
					UpdateSpeed(CurrentShip.GetShipSpeed())
				else:
					SetSpeedUnknown()
					
				if (CurrentShip.ExposedValue > 2 or Helper.ENEMY_DEBUG):
					UpdateTrajectory(CurrentShip.global_rotation)
				else:
					HideTrajectory()
					
				ClearTime()
				CurrentShip.TimeLastSeen = Clock.GetTimeInHours() 
			else :
				modulate.a = 0.5
				var timepast = Clock.GetHoursSince(CurrentShip.TimeLastSeen)
				if (timepast > 24):
					RemoveSelf.emit()
				else:
					UpdateTime(timepast)
					var lastSeenTriD = Vector3(CurrentShip.LastSeenPos.x, 0, CurrentShip.LastSeenPos.z) / TopographyMap.GetSizeModif() + Vector3(0, ((CurrentShip.LastSeenPos.y) / 8000.0)  * DTerain.instance.terainHeight, 0)
					global_position = DTerain.Get3DCam().unproject_position(lastSeenTriD)
		else:
			var isControlled = ShipContoller.GetInstance().ControlledShip == CurrentShip
			if (CurrentShip.Docked or (DTerain.Get3DCam().is_position_behind(triD) and !isControlled)):
				visible = false
				return
			else:
				visible = true
			
			
			
			TargetLocations = CurrentShip.TargetLocations
			TargetShip = CurrentShip.TargetShip
			TargetShipPos = CurrentShip.TargetShipPos
			Fuel_Range = CurrentShip.GetFuelRange()
			
			if (isControlled):
				position = Vector2(get_viewport_rect().size.x / 2.0, get_viewport_rect().size.y + 80)
			else:
				global_position = DTerain.Get3DCam().unproject_position(triD)
				var dir = triD + Vector3(CurrentShip.LastRecordedOffset.x, (CurrentShip.TargetAltitude - CurrentShip.Altitude) * 0.00001, CurrentShip.LastRecordedOffset.y)
				if (!DTerain.Get3DCam().is_position_behind(dir)):
					var dirLoc = DTerain.Get3DCam().unproject_position(dir)
					UpdateTrajectory(global_position.direction_to(dirLoc).angle())
			SavedPosition = global_position
			
				
			ToggleShipDetails(IsControlled)
			#if (!ShipContoller.AutoCorrectWind):
			UpdateSpeed(CurrentShip.GetShipSpeed())
			#else:
				#UpdateSpeed(CurrentShip.GetShipSpeed())
			
			#if (CurrentShip.Landing or CurrentShip.TakingOff or CurrentShip.MatchingAltitude):
				#TODO find proper fix
			if (LandingNotif != null):
				#OnLandingStarted()
				UpdateAltitude(CurrentShip.Altitude)
			
			#if (!IsControlled):
				#return
			var fuelstats = CurrentShip.GetFuelStats()
			UpdateDroneFuel(roundi(fuelstats["CurrentFuel"]), fuelstats["MaxFuel"])

	else : if (CurrentShip is Missile):
		if (CurrentShip.Friendly or CurrentShip.VisibleBy.size() > 0):
			RadarRange.rotation = CurrentShip.rotation
			global_position = DTerain.Get3DCam().unproject_position(triD)
			SavedPosition = global_position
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
	
	
	UpdateTexts()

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
	ShipDetailLabel.text = T

var hostileNotif : ShipMarkerNotif
var windNotif : ShipMarkerNotif

func PlayHostileShipNotif(text : String) -> void:
	if (is_instance_valid(hostileNotif)):
		return
	hostileNotif = NotificationScene.instantiate() as ShipMarkerNotif
	hostileNotif.IsTriD = isTriD
	hostileNotif.SetText(text)
	RadioSpeaker.AddSoundToQueue(RadioSpeaker.RadioSound.RADAR_DETECTED)
	add_child(hostileNotif)

func PlayCounterWindNotif(windAmm : float) -> void:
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
	
func OnShipDeparted(DepartedFrom : MapSpot) -> void:
	if (ResuplyNotif != null):
		ResuplyNotif.OnShipDeparted(DepartedFrom)
	ToggleShowRefuel("Refueling", false, 0)
	ToggleShowRefuel("Repairing", false, 0)
	ToggleShowRefuel("Upgrading", false, 0)
	ToggleShowRefuel("Installing", false, 0)

func UpdateTrajectory(Dir : float) -> void:
	Direction.rotation = Dir

func DroneReturning() -> void:
	var notif = NotificationScene.instantiate() as ShipMarkerNotif
	notif.SetText("Regrouping with fleet")
	add_child(notif)

func SetType(T : String) -> void:
	ShipIcon.texture = Icons[T]
	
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

func OnCaptainNameChanged(NewName : String) -> void:
	ShipNameText = NewName

var AltitudeChangeCooldown : float = 0

func AltitudeChanged(_NewAlt : float) -> void:
	AltitudeChangeCooldown = 1
	if (is_instance_valid(LandingNotif)):
		return
	LandingNotif = NotificationScene.instantiate() as ShipMarkerNotif
	LandingNotif.IsTriD = isTriD
	LandingNotif.Blink = false
	add_child(LandingNotif)

func ToggleShipDetails(T : bool):
	if (T):
		DetailPanel.modulate.a = 1.0
		Line.modulate.a = 1.0
	else:
		DetailPanel.modulate.a = 0.5
		Line.modulate.a = 0.5
	#Direction.visible = T
	#set_physics_process(T)

func OnStatLow(StatName : String) -> void:
	var notif = NotificationScene.instantiate() as ShipMarkerNotif
	notif.SetText(StatName + " bellow 20%")
	#notif.SetStatData(StatName)
	#notif.rotation = -rotation
	#notif.EntityToFollow = self
	add_child(notif)
	
func SetMarkerDetails(ShipName : String, ShipCasllSign : String, ShipSpeed : float):
	ShipNameText = ShipName
	UpdateSpeed(ShipSpeed)
	ShipCallsign.text = ShipCasllSign
	
func UpdateCameraZoom(NewZoom : float) -> void:
	#scale = Vector2(1.0,1.0) / NewZoom
	UpdateLine(NewZoom)
	if (isTriD):
		return
	DetailPanel.scale = Vector2(1.0,1.0) / NewZoom
	ShipIcon.scale = (Vector2(0.7,0.7) / NewZoom)
	#$ShipSymbol.scale = Vector2(1,1) / camera.zoom
	
	Line.width =  1.5 / NewZoom
	CurrentZoom = NewZoom
	queue_redraw()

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
	
func UpdateAltitude(Alt : float):
	LandingNotif.SetText("ALT : " + var_to_str(roundi(Alt)))


func EnteredScreen() -> void:
	ShipDetailLabel.add_to_group("MapInfo")
	ShipIcon.add_to_group("UnmovableMapInfo")
	add_to_group("ZoomAffected")
	UpdateCameraZoom(Map.GetCameraZoom())

func ExitedScreen() -> void:
	ShipDetailLabel.remove_from_group("MapInfo")
	ShipIcon.remove_from_group("UnmovableMapInfo")
	remove_from_group("ZoomAffected")
	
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

func OnHostileShipDestroyed() -> void:
	modulate = Color(1,1,1)
	ShipCallsign.text = ""
	UpdateSpeed(0)
	SetType("Wreck") 

func get_closest_point_on_rect(rect: Rect2, point: Vector2) -> Vector2:
	var closest_x = clamp(point.x, rect.position.x, rect.position.x + rect.size.x)
	var closest_y = clamp(point.y, rect.position.y, rect.position.y + rect.size.y)
	return Vector2(closest_x, closest_y)

func UpdateVisualContactProgress(val : float) -> void:
	VisualContactCountdown.value = val

func ToggleVisualContactProgress(t : bool) -> void:
	VisualContactCountdown.visible = t

func ClearTime() -> void:
	TimeSeenText = ""

#func SetTime() -> void:
	#TimeLastSeen = Clock.GetTimeInHours() 

func UpdateTime(timepast : float):
	TimeSeenText = "{0}h ago".format([snappedf((timepast) , 0.01)])

func ClearFuel() -> void:
	FuelText = ""

func UpdateDroneFuel(amm : float, maxamm : float):
	FuelText = "FUEL {0}%".format([roundi(amm / maxamm * 100)])
	#roundi(amm / maxamm * 100)

func HideTrajectory() -> void:
	Direction.visible = false

func ClearSpeed() -> void:
	ShipSpeedText = ""

func SetSpeedUnknown() -> void:
	ShipSpeedText = "CALCULATING SPEED"

func UpdateSpeed(Spd : float):
	Direction.visible = Spd > 0
	var spd = roundi(Spd)
	ShipSpeedText = "VELOCITY " + var_to_str(spd).replace(".0", "")

func GetSaveData() -> SD_ShipMarker:
	var Data = SD_ShipMarker.new()
	Data.ShipName = ShipNameText
	#Data.TimeLastSeen = TimeLastSeen
	Data.Pos = global_position
	Data.Trajectory = Direction.rotation
	
	return Data


func _on_icon_gui_input(event: InputEvent) -> void:
	if (event.is_action_pressed("Click")):
		ShipSelected.emit()
	else : if (event is InputEventMouseButton):
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			ShipTargetSelected.emit(self)
			#get_viewport().set_input_as_handled()
