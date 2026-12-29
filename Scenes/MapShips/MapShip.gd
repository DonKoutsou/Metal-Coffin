extends Node2D
#/////////////////////////////////////////////////////////////
#███    ███  █████  ██████      ███████ ██   ██ ██ ██████  
#████  ████ ██   ██ ██   ██     ██      ██   ██ ██ ██   ██ 
#██ ████ ██ ███████ ██████      ███████ ███████ ██ ██████  
#██  ██  ██ ██   ██ ██               ██ ██   ██ ██ ██      
#██      ██ ██   ██ ██          ███████ ██   ██ ██ ██      
#/////////////////////////////////////////////////////////////
#Main class where both enemies in the map and player controlled ships inherit from.
#Base functionality exists here, access to radars/elint, captain of ship etc...
#Player controlled ships are controlled from Ship controller existing as child of WORLD, enemies are controlled from Commander
#/////////////////////////////////////////////////////////////
class_name MapShip

@export var LowStatsToNotifyAbout : Array[String]
@export var Cpt : Captain

@export var TrailLines : Array[TrailLine]
@export_group("Nodes")
@export var RadarShape : Radar
@export var ElintShape : Elint
@export var SonarShape : Sonar
@export var BodyShape : Area2D
@export var Dock : Node2D
@export var ShipSprite : Sprite2D
@export var Acceleration : Node2D	
#var SimulationSpeed : float = 1
var CurrentPort : MapSpot

var Altitude : float = STAT_CONST.MAX_ALT
var TargetAltitude : float = STAT_CONST.MAX_ALT

var CurrentLandAltitude : float = 0
var Command : MapShip

var ShowFuelRange = true
var Docked = false

signal ShipDeparted(DepartedFrom : MapSpot)
@warning_ignore("unused_signal")
signal ShipDockActions(Stats : String, t : bool, timel : float)
signal StatLow(StatName : String)
signal OnShipDamaged(Amm : float, ShowVisuals : bool)
signal OnShipDestroyed(Sh : MapShip)

signal AltitudeChanged(NewAlt : float)
signal TargetAltitudeChanged(NewAlt : float)
@warning_ignore("unused_signal")
signal AChanged(NewAccel : float)
@warning_ignore("unused_signal")
signal AForced(NewAccel : float)
@warning_ignore("unused_signal")
signal SteerChanged(NewSteer : float)
@warning_ignore("unused_signal")
signal SteerForced(NewSteer : float)
signal Teleported

signal SonarRangeChanged
signal ElintRangeChanged
signal RadarRangeChanged

var LastRecordedOffset : Vector2

signal PortChanged()

var StormValue : float = 0
var WindVector : Vector2
var FuelWindEffect : float

const BASE_SHIP_VIZ : int = 90

func _ready() -> void:
	BodyShape.connect("area_entered", BodyEnteredBody)
	BodyShape.connect("area_exited", BodyLeftBody)
	Cpt.connect("ShipPartChanged", PartChanged)
	GetDock().SquadSonarRangeChanged.connect(OnSonarRangeChanged)
	GetDock().SquadElintRangeChanged.connect(OnElintRangeChanged)
	ElintShape.ElintRangeChanged.connect(OnElintRangeChanged)
	RadarShape.RadarRangeChanged.connect(OnRadarRangeChanged)
	SonarShape.AerosonarRangeChanged.connect(OnSonarRangeChanged)
	
	MapPointerManager.GetInstance().AddShip(self, true)

	RadarShape.VisStat = Cpt._GetStat(STAT_CONST.STATS.TRACKING_RANGE)
	RadarShape.RadarStat = Cpt._GetStat(STAT_CONST.STATS.RADAR_RANGE)
	ElintShape.ElintStat = Cpt._GetStat(STAT_CONST.STATS.ELINT)
	if (SonarShape != null):
		SonarShape.SonarStat = Cpt._GetStat(STAT_CONST.STATS.AEROSONAR_RANGE)
	_UpdateShipIcon(Cpt.GetHullData(), Cpt.col)
	Cpt.FullyRefilAll()

func IsCommander() -> bool:
	return Command == null
	
#Refuel logic
func Refuel() -> float:
	#Make sure that the ship is landed
	#Make sure that fuel tanks are not full
	#Make sure port has fuel
	#IsLanded = Altitude == 0
	var FuelIsFull = IsFuelFull()
	var TownHasFuel = CurrentPort.PlayerHasFuelReserves()
	
	var timeLeft : float = 0
	
	if (!FuelIsFull and TownHasFuel):
		var SimulationSpeed = SimulationManager.SimSpeed()
		
		if (SimulationManager.IsPaused()):
			SimulationSpeed = 0

		var FuelPerTic = STAT_CONST.REFUEL_TICK
		#Towns with fuel, refuel faster
		if (CurrentPort.HasFuel()):
			FuelPerTic *= 2
		#Ammount to refill on the current tic
		var AmmountRefilled = FuelPerTic * SimulationSpeed
		
		var ShipsToRefuel : Array[MapShip] = [self]
		ShipsToRefuel.append_array(GetSquad())
		
		var unsatisfiedShips : Dictionary[MapShip, float]
		
		for g in ShipsToRefuel:
			var Capt = g.Cpt
		
			var maxfuelcap = Capt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - Capt.GetStatShipPartDamage(STAT_CONST.STATS.FUEL_TANK)
			var currentfuel = Capt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
			var AmmountUntilFull = maxfuelcap - currentfuel
			if (AmmountUntilFull == 0):
				continue
				
			unsatisfiedShips[g] = 0.0
			
			var refilled = min(AmmountRefilled, AmmountUntilFull)
			Capt.RefillResource(STAT_CONST.STATS.FUEL_TANK, refilled)
			CurrentPort.AddToFuelReserves(-refilled)

		var excessFuel : float = CurrentPort.PlayerFuelReserves
		
		while (!is_equal_approx(excessFuel, 0) and unsatisfiedShips.size() > 1):
			var deservedFuel = excessFuel / unsatisfiedShips.size()
			for g in unsatisfiedShips:
				var maxfuelcap = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - g.Cpt.GetStatShipPartDamage(STAT_CONST.STATS.FUEL_TANK)
				var currentfuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK) + unsatisfiedShips[g]
				var neededFuel = maxfuelcap - currentfuel

				if (neededFuel < deservedFuel):
					excessFuel -= neededFuel
					unsatisfiedShips.erase(g)
					break
				else:
					unsatisfiedShips[g] += deservedFuel
					excessFuel -= deservedFuel
		
		if (unsatisfiedShips.size() == 0):
			return timeLeft
		
		var biggestFuelShip : MapShip = unsatisfiedShips.keys()[0]
		var maxFuel = biggestFuelShip.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - biggestFuelShip.Cpt.GetStatShipPartDamage(STAT_CONST.STATS.FUEL_TANK)
		var currentFuel = biggestFuelShip.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
		var biggestFuel = min(unsatisfiedShips[biggestFuelShip] + excessFuel, maxFuel - currentFuel)
		
		timeLeft = max(0, biggestFuel / FuelPerTic / 6)
		
	return timeLeft
	
func Repair() -> float:
	var timeLeft : float = 0
	
	if (!Cpt.IsResourceFull(STAT_CONST.STATS.HULL) and Cpt.GetRepairParts() > 0):
		var Simulationp = 0
		if (!SimulationManager.IsPaused()):
			Simulationp = 1
		var SimulationSpeed = SimulationManager.SimSpeed() * Simulationp
		var TimeMulti = 0.025
		
		if (CurrentPort.HasRepair()):
			TimeMulti = 0.10
		
		var biggestTimeLeft = (Cpt.Repair_Parts / TimeMulti / 6)

		#ShipDockActions.emit("Repairing", true, roundi(timeleft))
		
		var repairAmm : float = TimeMulti * SimulationSpeed
	
		var damagedShipPart : Array[ShipPart] = Cpt.GetCharacterInventory().GetDagamedShipParts()
		
		for shipPartToRepair in damagedShipPart:
			if (shipPartToRepair.Repair_Parts <= 0):
				continue
				
			if (shipPartToRepair.GetPartConditionNormalised() >= 1):
				continue

			var partRepairAmm = min(repairAmm, shipPartToRepair.Repair_Parts)
			shipPartToRepair.Repair(partRepairAmm)
			shipPartToRepair.Repair_Parts -= partRepairAmm
			var partRepairTime = (shipPartToRepair.Repair_Parts / TimeMulti / 6)
			if (partRepairTime > biggestTimeLeft):
				biggestTimeLeft = partRepairTime
		
		var hullRepair = min(repairAmm, Cpt.Repair_Parts)
		Cpt.RefillResource(STAT_CONST.STATS.HULL , hullRepair)
		Cpt.Repair_Parts -= hullRepair
		
		timeLeft = biggestTimeLeft
		
	for g in GetSquad():
		timeLeft = max(timeLeft, g.Repair())
	
	return timeLeft
	
func Upgrade(delta : float) -> float:
	var timeLeft : float = 0
	
	var inv = Cpt.GetCharacterInventory()

	if (inv._ItemBeingUpgraded != null):
		var upgradeProgress = (delta * 10)
		if (CurrentPort.HasUpgrade()):
			upgradeProgress *= 2
			
		inv._UpgradeTime -= upgradeProgress
		if (inv._UpgradeTime <= 0):
			inv.ItemUpgradeFinished()
		
		timeLeft = roundi(inv.GetUpgradeTimeLeft())
	
	for g in GetSquad():
		timeLeft = max(timeLeft, g.Upgrade(delta))
	
	if (CurrentPort.HasUpgrade()):
		timeLeft /= 2
			
	return timeLeft
	
func Install(delta :float) -> float:
	var timeLeft : float = 0
	var inv = Cpt.GetCharacterInventory()

	if (inv._ItemBeingEquipped != null):
		var equipProgress = (delta * 10)
		if (CurrentPort.HasUpgrade()):
			equipProgress *= 2
		inv._EquipTime -= equipProgress
		
		if (inv._EquipTime <= 0):
			inv.ItemEquipFinished()
		
		timeLeft = roundi(inv.GetEquipTimeLeft())
	
	for g in GetSquad():
		timeLeft = max(timeLeft, g.Install(delta))
	
	return timeLeft

#CALLED WHEN A SHIP PART IS REMOVED OR ADDED TO INVENTORY TO UPDATE VISUAL RANGE AND ELINT RANGE
func PartChanged(It : ShipPart) -> void:
	for g in It.Upgrades:
		if (g.UpgradeName == STAT_CONST.STATS.TRACKING_RANGE):
			RadarShape.UpdateVizRange()
		else : if (g.UpgradeName == STAT_CONST.STATS.ELINT):
			ElintShape.UpdateELINTTRange()
		#else : if (g.UpgradeName == STAT_CONST.STATS.AEROSONAR_RANGE):
			#UpdateELINTTRange(Cpt.GetStatFinalValue(STAT_CONST.STATS.ELINT))

func GetSonarTargets() -> Array[Node2D]:
	return [];

func GetSonarTargetInfo() -> Array[SonarTargetInfo]:
	return [];

func OnSonarRangeChanged() -> void:
	SonarRangeChanged.emit()

func GetElintTargetInfo() -> Array[ElintTargetInfo]:
	return [];

func GetClosestElint() -> Vector2:
	var closest : Vector2 = ElintShape.GetClosestElint()
	var closestdist = global_position.distance_squared_to(closest)
	for g:MapShip in GetSquad():
		var DroneClosest = g.ElintShape.GetClosestElint()
		var dist = global_position.distance_squared_to(DroneClosest)
		if(dist < closestdist):
			closest = DroneClosest
	return closest
	
func GetClosestElintLevel() -> int:
	var Newlvl = ElintShape.GetClosestElintLevel()
	for g:MapShip in GetSquad():
		Newlvl = max(Newlvl, g.ElintShape.GetClosestElintLevel())
	return Newlvl

func OnElintRangeChanged() -> void:
	ElintRangeChanged.emit()

func OnRadarRangeChanged() -> void:
	RadarRangeChanged.emit()

func ToggleFuelRangeVisibility(t : bool) -> void:
	ShowFuelRange = t

func Friendly() -> bool:
	return true

func SetCurrentPort(Port : MapSpot):
	CurrentPort = Port
	Cpt.CurrentPort = Port.GetSpotName()
	#Cpt.GetCharacterInventory().CurrentPort = CurrentPort
	for g in GetSquad():
		g.SetCurrentPort(Port)
	PortChanged.emit(0)
	
		
func SetSpeed(Spd : float) -> void:
	GetShipAcelerationNode().position.x = Spd / 360
	for g in GetSquad():
		g.GetShipAcelerationNode().position.x = Spd / 360

func _HandleLanding(delta : float) -> void:
	if (GetShipSpeedVec().length() > 0):
		CurrentLandAltitude = TopographyMap.GetAltitudeAtGlobalPosition(global_position, true) + 200
	else:
		CurrentLandAltitude = TopographyMap.GetAltitudeAtGlobalPosition(global_position, true)
		
	var NewAltitude = clamp(TargetAltitude, CurrentLandAltitude, STAT_CONST.MAX_ALT)

	if (Altitude != NewAltitude):
		UpdateAltitude(move_toward(Altitude, NewAltitude, delta * 1000))
		var landed = Landed()
		if (landed):
			OnLanded()

func OnLanded() -> void:
	pass

func RemovePort():
	ShipDeparted.emit(CurrentPort)
	CurrentPort = null
	#Cpt.GetCharacterInventory().CurrentPort = null
	#InventoryManager.GetInstance().CancelUpgrades(Cpt)
	Cpt.CurrentPort = ""

	for g in GetSquad():
		g.RemovePort()
	PortChanged.emit(0)

func OnStatLow(StatName : String) -> void:
	if (!LowStatsToNotifyAbout.has(StatName)):
		return
	StatLow.emit(StatName)

var ParalaxMulti : float

func _UpdateShipIcon(data : HullData, col : int) -> void:
	var Tex = ResourceLoader.load(data.hullTexture)
	ParalaxMulti = 1000 / Tex.get_size().x
	var shader : ShaderMaterial = ShipSprite.material
	shader.set_shader_parameter("color_T", col)
	shader.set_shader_parameter("palette_texture", ResourceLoader.load(data.hull_Pallete))

	ShipSprite.texture = Tex
	UpdateAltitude(Altitude)
#///////////////////////////////////////////////
#███████ ██   ██ ██ ██████       ██████  ██████  ███    ██ ████████ ██████   ██████  ██      ██      ██ ███    ██  ██████  
#██      ██   ██ ██ ██   ██     ██      ██    ██ ████   ██    ██    ██   ██ ██    ██ ██      ██      ██ ████   ██ ██       
#███████ ███████ ██ ██████      ██      ██    ██ ██ ██  ██    ██    ██████  ██    ██ ██      ██      ██ ██ ██  ██ ██   ███ 
#     ██ ██   ██ ██ ██          ██      ██    ██ ██  ██ ██    ██    ██   ██ ██    ██ ██      ██      ██ ██  ██ ██ ██    ██ 
#███████ ██   ██ ██ ██           ██████  ██████  ██   ████    ██    ██   ██  ██████  ███████ ███████ ██ ██   ████  ██████ 

func HaltShip():
	AccelerationChanged(0, true)
	#AccelerationChanged(0)

var AccelChanged = false

func AccelerationChanged(_value: float, _forced : bool = false) -> void:
	pass
	
func Steer(Rotation : float) -> void:
	rotation = wrap(rotation + (Rotation / 50), -PI, PI)
	
	var Mat = ShipSprite.material as ShaderMaterial
	Mat.set_shader_parameter("sprite_rotation", ShipSprite.global_rotation)

	for g in GetSquad():
		g.ForceSteer(rotation)

func ForceSteer(Rotation : float) -> void:
	rotation = wrap(Rotation, -PI, PI)

	#print("{0}'s new rotation is {1}".format([Cpt.GetCaptainName(), rotation]))
	var Mat = ShipSprite.material as ShaderMaterial
	Mat.set_shader_parameter("sprite_rotation", ShipSprite.global_rotation)
	for g in GetSquad():
		g.ForceSteer(rotation)
		
func ShipLookAt(pos : Vector2) -> void:
	if (is_equal_approx(global_position.angle_to_point(pos), global_rotation)):
		return
	look_at(pos)
	var Mat = ShipSprite.material as ShaderMaterial
	Mat.set_shader_parameter("sprite_rotation", ShipSprite.global_rotation)

	for g in GetSquad():
		g.ForceSteer(rotation)

func SetShipPosition(pos : Vector2) -> void:
	global_position = pos
	for g in TrailLines:
		g.Init()
	Teleported.emit()
#///////////////////////////////////////////////////
#██████   █████  ███    ███  █████   ██████  ██ ███    ██  ██████  
#██   ██ ██   ██ ████  ████ ██   ██ ██       ██ ████   ██ ██       
#██   ██ ███████ ██ ████ ██ ███████ ██   ███ ██ ██ ██  ██ ██   ███ 
#██   ██ ██   ██ ██  ██  ██ ██   ██ ██    ██ ██ ██  ██ ██ ██    ██ 
#██████  ██   ██ ██      ██ ██   ██  ██████  ██ ██   ████  ██████  

func Damage(amm : float, ShowVisuals : bool = true) -> void:
	OnShipDamaged.emit(amm, ShowVisuals)
	Cpt.ConsumeResource(STAT_CONST.STATS.HULL, amm)
	if (IsDead()):
		Kill()

func SetCondition(amm : float, ShowVisuals : bool = true) -> void:
	OnShipDamaged.emit(amm, ShowVisuals)
	Cpt.ConsumeBaseResource(STAT_CONST.STATS.HULL, amm)
	if (IsDead()):
		Kill()

func ApplyBattleStats(stats : BattleShipStats) -> void:
	SetCondition(Cpt.GetStatCurrentValue(STAT_CONST.STATS.HULL) - stats.CurrentHull, false)
	for g in stats.shipParts:
		g.ApplyDamage()

	FigureOutInventory(Cpt.GetCharacterInventory(), stats.Cards)

#--------------------------------------------------------
#Make sure to remove all items that their cards have been used
func FigureOutInventory(CharInv : CharacterInventory, Cards : Array[CardStats]):
	#get inventory contents, make sure to duplicate so that removing elements doesent fuck with this
	var Contents = CharInv.GetInventoryContents().duplicate()
	for It : Item in Contents.keys():
		if (It is AmmoItem and !CharInv.HasWeapon(It.WType)):
			continue
			
		for g in Contents[It]:
			#if item doesent provide a card then it def didnt get used
			if (It.CardProviding.size() > 0):
				for c in It.CardProviding:
				#if it did remove it from dictionary and leave ininside inventory
					var CartToCompare = c.duplicate() as CardStats
					CartToCompare.Tier = It.Tier
					
					var CardToRemove : CardStats
					for C in Cards:
						if (C.IsSame(CartToCompare)):
							CardToRemove = C
							break
					if (CardToRemove != null):
						Cards.erase(CardToRemove)
					
				#if it was used and we cant find it in the dictionary then remove it from inventory
					else:
						CharInv.RemoveItem(It)

func Kill() -> void:
	InventoryManager.GetInstance().OnCharacterRemoved(Cpt)
	OnShipDestroyed.emit(self)
	queue_free()
	
	#var docked = GetDock().GetDockedShips()
	#if (docked > 0):
		#var newCommander : MapShip = docked.pop_front()
		#newCommander.Command = null
		#GetDock().UndockShip(newCommander)
		#for g in docked:
			#GetDock().UndockShip(g)
			#newCommander.GetDock().DockShip(g)
	
	get_parent().remove_child(self)
	
	
	if (CurrentPort != null):
		CurrentPort.OnSpotDeparture(self)

func IsDead() -> bool:
	return Cpt.GetStatCurrentValue(STAT_CONST.STATS.HULL) <= 0

#///////////////////////////////////////////
#██       █████  ███    ██ ██████  ██ ███    ██  ██████  
#██      ██   ██ ████   ██ ██   ██ ██ ████   ██ ██       
#██      ███████ ██ ██  ██ ██   ██ ██ ██ ██  ██ ██   ███ 
#██      ██   ██ ██  ██ ██ ██   ██ ██ ██  ██ ██ ██    ██ 
#███████ ██   ██ ██   ████ ██████  ██ ██   ████  ██████  
#Only used by player controlled ships

#func StartLanding() -> void:
	#if (TakingOff):
		#TakeoffEnded.emit(null)
		#TakingOff = false
	#LandingStarted.emit()
	#Landing = true
	

func UpdateTargetAltitude(NewTarget : float) -> void:
	TargetAltitude = clamp(NewTarget, CurrentLandAltitude, STAT_CONST.MAX_ALT)
	TargetAltitudeChanged.emit(TargetAltitude)

func SetTargetAltitude(NewTarget : float) -> void:
	TargetAltitude = NewTarget

func Landed() -> bool:
	if (!IsCommander()):
		return Command.Landed()
	return is_equal_approx(Altitude, CurrentLandAltitude) and !Moving()

func Moving() -> bool:
	return Acceleration.position.x > 0

func UpdateAltitude(NewAlt : float) -> void:
	Altitude = NewAlt
	AltitudeChanged.emit(NewAlt)
	#var S = lerp(0.05, 0.1, Altitude / 10000.0)
	#ShipSprite.scale = Vector2(lerp(0.05, 0.1, Altitude / 10000.0), lerp(0.05, 0.1, Altitude / 10000.0))
	
	var Mat = ShipSprite.material as ShaderMaterial
	Mat.set_shader_parameter("shadow_parallax_amount", lerp(0.0, ParalaxMulti, Altitude / STAT_CONST.MAX_ALT))
	Mat.set_shader_parameter("ShipSize", lerp(0.001, 0.008, Altitude / STAT_CONST.MAX_ALT))

	for g in GetSquad():
		g.TargetAltitude = TargetAltitude
		g.UpdateAltitude(NewAlt)

func GetShipParalaxPosition(CamPos : Vector2, Zoom : float) -> Vector2:
	var offset = (CamPos - global_position) * Zoom * lerp(0.0, 0.88, Altitude / STAT_CONST.MAX_ALT) * 0.02
	offset.x /= 1.65
	return global_position - offset

#-------------------------------------------------
func ToggleDocked(t : bool) -> void:
	Docked = t

#//////////////////////////////////////////////////////////
#██████   █████  ██████   █████  ██████      ██ ███████ ██      ██ ███    ██ ████████ 
#██   ██ ██   ██ ██   ██ ██   ██ ██   ██    ██  ██      ██      ██ ████   ██    ██    
#██████  ███████ ██   ██ ███████ ██████    ██   █████   ██      ██ ██ ██  ██    ██    
#██   ██ ██   ██ ██   ██ ██   ██ ██   ██  ██    ██      ██      ██ ██  ██ ██    ██    
#██   ██ ██   ██ ██████  ██   ██ ██   ██ ██     ███████ ███████ ██ ██   ████    ██    

#-------------------------------------------------
func ToggleRadar(t : bool):
	RadarShape.ToggleRadar(t)
	for g in GetSquad():
		g.ToggleRadar(t)

#-------------------------------------------------
func RadarWorking() -> bool:
	return RadarShape.Working

#-------------------------------------------------
func ToggleElint(t : bool):
	ElintShape.ToggleElint(t)
	for g in GetSquad():
		g.ToggleElint(t)
	
#/////////////////////////////////////////////////////
#██████  ██   ██ ██    ██ ███████ ██  ██████ ███████     ███████ ██    ██ ███████ ███    ██ ████████ ███████ 
#██   ██ ██   ██  ██  ██  ██      ██ ██      ██          ██      ██    ██ ██      ████   ██    ██    ██      
#██████  ███████   ████   ███████ ██ ██      ███████     █████   ██    ██ █████   ██ ██  ██    ██    ███████ 
#██      ██   ██    ██         ██ ██ ██           ██     ██       ██  ██  ██      ██  ██ ██    ██         ██ 
#██      ██   ██    ██    ███████ ██  ██████ ███████     ███████   ████   ███████ ██   ████    ██    ███████ 


#-------------------------------------------------
func BodyEnteredBody(_Body : Area2D) -> void:
	pass

#-------------------------------------------------
func BodyLeftBody(_Body : Area2D) -> void:
	pass

#//////////////////////////////////////////////////////
 #██████  ███████ ████████ ████████ ███████ ██████  ███████ 
#██       ██         ██       ██    ██      ██   ██ ██      
#██   ███ █████      ██       ██    █████   ██████  ███████ 
#██    ██ ██         ██       ██    ██      ██   ██      ██ 
 #██████  ███████    ██       ██    ███████ ██   ██ ███████ 

#-------------------------------------------------
func GetShipBodyArea() -> Area2D:
	return BodyShape
	
#-------------------------------------------------
func GetShipRadarArea() -> Area2D:
	return RadarShape


#-------------------------------------------------
func GetShipAcelerationNode() -> Node2D:
	return Acceleration

#-------------------------------------------------
func GetShipIcon() -> Node2D:
	return ShipSprite

#-------------------------------------------------
func GetFuelStats() -> Dictionary[String, float]:
	var Stats : Dictionary[String, float]
	
	var Fleet = GetSquad()
	var fuel_ef = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
	var Weight =  Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
	
	var fleetsize = 1 + Fleet.size()
	var total_fuel = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
	var total_maxfuel = Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - Cpt.GetStatShipPartDamage(STAT_CONST.STATS.FUEL_TANK)
	var inverse_ef_sum = 1.0 / ((fuel_ef / pow(Weight, 0.5)) * 10)
	
	# Group ships fuel and efficiency calculations
	for g in Fleet:
		var ship_fuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
		var ship_maxfuel = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - g.Cpt.GetStatShipPartDamage(STAT_CONST.STATS.FUEL_TANK)
		var ship_efficiency = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
		var ship_weight = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
		
		total_fuel += ship_fuel
		total_maxfuel += ship_maxfuel
		inverse_ef_sum += 1.0 / ((ship_efficiency / pow(ship_weight, 0.5)) * 10)

	var effective_efficiency = fleetsize / inverse_ef_sum
	# Calculate average efficiency for the group
	Stats["CurrentFuel"] = total_fuel
	Stats["MaxFuel"] = total_maxfuel
	Stats["FleetRange"] = total_fuel * effective_efficiency / fleetsize
	return Stats

#-------------------------------------------------
func GetFleet() -> Array[MapShip]:
	var Fleet : Array[MapShip]
	
	if (Command != null):
		Fleet.append(Command)
		Fleet.append_array(Command.GetSquad())
	else:
		Fleet.append_array(GetSquad())
	
	return Fleet

#-------------------------------------------------
func GetFuelRange() -> float:
	if (Command != null):
		return Command.GetFuelRange()
	var Fleet = GetSquad()
	
	var Weight = Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
	var fuel = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
	var fuel_ef = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
	var fleetsize = 1 + Fleet.size()
	var total_fuel = fuel
	var inverse_ef_sum = 1.0 / ((fuel_ef / pow(Weight, 0.5)) * 10)
	
	# Group ships fuel and efficiency calculations
	for g in Fleet:
		var ship_fuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
		var ship_efficiency = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
		var ship_weight = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
		total_fuel += ship_fuel
		inverse_ef_sum += 1.0 / ((ship_efficiency / pow(ship_weight, 0.5)) * 10)
		

	var effective_efficiency = fleetsize / inverse_ef_sum
	# Calculate average efficiency for the group
	return total_fuel * effective_efficiency / fleetsize

static func RangeFunction(FuelCap : float, FuelEf : float, w : float) -> float:
	var rng =  500 * pow(FuelCap * FuelEf, 0.3)
	rng = FuelCap * ((FuelEf / pow(w, 0.5)) * 10)
	return rng

#-------------------------------------------------
func GetFuelRangeWithExtraFuel(ExtraFuel : float) -> float:
	if (Command != null):
		return Command.GetFuelRangeWithExtraFuel(ExtraFuel)
	var Fleet = GetSquad()
	
	var Weight = Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
	var fuel = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
	var fuel_ef = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
	var fleetsize = 1 + Fleet.size()
	var total_fuel = fuel + ExtraFuel
	var inverse_ef_sum = 1.0 / ((fuel_ef / pow(Weight, 0.5)) * 10)
	
	# Group ships fuel and efficiency calculations
	for g in Fleet:
		var ship_fuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
		var ship_efficiency = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
		var ship_weight = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
		total_fuel += ship_fuel
		inverse_ef_sum += 1.0 / ((ship_efficiency / pow(ship_weight, 0.5)) * 10)
		

	var effective_efficiency = fleetsize / inverse_ef_sum
	# Calculate average efficiency for the group
	return total_fuel * effective_efficiency / fleetsize

#-------------------------------------------------
func GetBattleStats() -> BattleShipStats:
	
	var stats = BattleShipStats.new()
	stats.hullData = Cpt.hullData
	stats.Hull = Cpt.GetStatBaseValue(STAT_CONST.STATS.HULL)
	stats.CurrentHull = Cpt.GetStatCurrentValue(STAT_CONST.STATS.HULL, false)
	#stats.Speed = (Cpt.GetStatCurrentValue(STAT_CONST.STATS.THRUST) * 1000) / Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
	stats.col = Cpt.col
	stats.pallete = Cpt.GetHullData().hull_Pallete
	#stats.FirePower = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FIREPOWER)
	stats.ShipIcon = Cpt.GetHullData().hullTexture
	for g in Cpt.GetHullData().cardFightHullTextures:
		stats.cardFightIcons.append(ResourceLoader.load(g))
	
	for g in Cpt.GetCharacterInventory().GetShipParts():
		stats.shipParts.append(g.GetBattleStats())
	
	stats.CaptainIcon = Cpt.CaptainPortrait
	stats.Name = GetShipName()
	stats.Cards = Cpt.GetCharacterInventory().GetCards()
	stats.Weight = Cpt.GetStatBaseValue(STAT_CONST.STATS.WEIGHT)
	stats.MaxShield =  Cpt.GetStatBaseValue(STAT_CONST.STATS.MAX_SHIELD)
	stats.WindPenalty = GetWindPenalty()
	#stats.Ammo = Cpt.GetCharacterInventory().GetCardAmmo()
	stats.Funds = Cpt.GetValue()
	stats.Convoy = false
	stats.Friendly = true
	return stats

#-------------------------------------------------
func GetShipMaxSpeed() -> float:
	var Spd
	if (Docked):
		Spd = Command.GetShipMaxSpeed()
	else:
		Spd = (Cpt.GetStatCurrentValue(STAT_CONST.STATS.THRUST) * 1000) / Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
		for g in GetSquad():
			var DroneSpd = (g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.THRUST) * 1000) / g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
			if (DroneSpd < Spd):
				Spd = DroneSpd

	return Spd

#-------------------------------------------------
func GetShipName() -> String:
	return Cpt.GetCaptainName()

#-------------------------------------------------
func GetShipRadarSignature() -> float:
	return Cpt.GetStatFinalValue(STAT_CONST.STATS.RADAR_SIGNATURE)

#-------------------------------------------------
func GetCurrentAcceleration() -> float:
	return Acceleration.position.x

#-------------------------------------------------
func GetShipSpeed() -> float:
	if (Command != null):
		return Command.GetShipSpeed()
	return LastRecordedOffset.length() * 360

#-------------------------------------------------
func GetShipSpeedVec() -> Vector2:
	return Acceleration.global_position - global_position

#-------------------------------------------------
func GetShipAffectedSpeedVec() -> Vector2:
	var Spd = Acceleration.global_position - global_position
	var Windage = Cpt.GetStatFinalValue(STAT_CONST.STATS.WINDAGE) * 0.0001
	var AffectedSpeed = Spd + (WindVector * Windage)
	return AffectedSpeed

func GetWindPenalty() -> float:
	var MaxSpeed = (Cpt.GetStatCurrentValue(STAT_CONST.STATS.THRUST) * 1000) / Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
	var Windage = Cpt.GetStatFinalValue(STAT_CONST.STATS.WINDAGE) * 0.0001
	var Penalty : float = (WindVector * Windage).length() * 360
	return Penalty / MaxSpeed

#-------------------------------------------------
func UpdateShipWindManipulationModifier() -> void:
	var StormAffectedWind = WeatherManage.WindDirection + (WeatherManage.WindDirection * StormValue)
	var WeightModifier = 1 - Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT) / STAT_CONST.GetStatMaxValue(STAT_CONST.STATS.WEIGHT)
	var Height = 0.3 + 0.7 * (Altitude / STAT_CONST.MAX_ALT)
	var WindProt = TopographyMap.GetWindProtection(global_position ,Altitude)
	WindVector = (StormAffectedWind * WeightModifier * Height) * WindProt
	for g in GetSquad():
		var droneWeightModifier = 1 - g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT) / STAT_CONST.GetStatMaxValue(STAT_CONST.STATS.WEIGHT)
		g.WindVector = (StormAffectedWind * droneWeightModifier * Height) * WindProt
#-------------------------------------------------
func GetShipThrust() -> float:
	var Thrust = Cpt.GetStatCurrentValue(STAT_CONST.STATS.THRUST)
	return Thrust

#-------------------------------------------------
func GetSquaddB() -> float:
	var sounds : Array[float]
	sounds.append(GetdB())
	for g:MapShip in GetSquad():
		sounds.append(g.GetdB())
	var finaldB = Helper.CombineNoiseAmplitude(sounds)
	return finaldB

func GetSquad() -> Array[MapShip]:
	var squad : Array[MapShip]
	#squad.append(self)
	squad.append_array(GetDock().GetDockedShips())
	return squad

func GetSquadCaptains() -> Array[Captain]:
	var squad : Array[Captain]
	for g : MapShip in GetSquad():
		squad.append(g.Cpt)
	return squad

func GetdB() -> float:
	if (Landed()):
		return 0
	var MaxdB = GetMaxdB()
	var CurrentdB = (max(GetCurrentAcceleration() / GetShipMaxSpeed(), 0.1)) * MaxdB
	return CurrentdB

func GetMaxdB() -> float:
	return GetShipThrust() / 10
	
func GetDock() -> BaseDock:
	return Dock
	
func IsFuelFull() -> bool:
	for g in GetSquad():
		if (!g.IsFuelFull()):
			return false
	return Cpt.IsResourceFull(STAT_CONST.STATS.FUEL_TANK)


func GetValue() -> int:
	var Value : int = roundi(Cpt.ProvidingFunds / 2.0)
	var InvContents : Dictionary[Item, int] = Cpt.GetCharacterInventory().GetInventoryContents()
	for g : Item in InvContents.keys():
		for z in InvContents[g]:
			Value += g.Cost
	return Value

#//////////////////////////////////////
#███████ ██ ███    ███ ██    ██ ██       █████  ████████ ██  ██████  ███    ██ 
#██      ██ ████  ████ ██    ██ ██      ██   ██    ██    ██ ██    ██ ████   ██ 
#███████ ██ ██ ████ ██ ██    ██ ██      ███████    ██    ██ ██    ██ ██ ██  ██ 
#     ██ ██ ██  ██  ██ ██    ██ ██      ██   ██    ██    ██ ██    ██ ██  ██ ██ 
#███████ ██ ██      ██  ██████  ███████ ██   ██    ██    ██  ██████  ██   ████ 


func TogglePause(t : bool):
	$AudioStreamPlayer2D.playing = !t
#/////////////////////////////////////

#func UpdateCameraZoom(NewZoom : float) -> void:
	#visible = NewZoom > 1.5
