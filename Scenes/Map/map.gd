extends CanvasLayer
#/////////////////////////////////////////////////////////////
#███    ███  █████  ██████  
#████  ████ ██   ██ ██   ██ 
#██ ████ ██ ███████ ██████  
#██  ██  ██ ██   ██ ██      
#██      ██ ██   ██ ██      
#/////////////////////////////////////////////////////////////
#Map contains all the game. Here everything is generated from the town plecement to the enemy spawing.

#/////////////////////////////////////////////////////////////
class_name Map
@export_group("Nodes")
@export var _InScreenUI : Ingame_UIManager
@export var _ScreenUI : ScreenUI
@export var _Camera : ShipCamera
@export var MapLines : Node2D
@export var MapSpots : Node2D
@export var Region : RegionLineDrawer
@export var Road : MapLineDrawer
@export var MapLine : MapLineDrawer
@export var WorldParent : Node2D
@export var MapPointerMan : MapPointerManager
#@export var _StatPanel : StatPanel
@export_group("Map Generation")
@export var TownSpotScene : PackedScene
@export_file("*.tscn") var EnemyScene : String
@export var TutorialTrigger : PackedScene
@export var MandSpots : MandatorySpots

@export_file("*.tres") var VillageType : String
@export_file("*.tres") var CityType : String
@export_file("*.tres") var CapitalType : String
@export_file("*.tres") var FinalCityType : String

@export_file("*.tres") var EnemyShipNameList : String
#@export var MapGenerationDistanceCurve : Curve
@export var MapShape : Texture2D
@export var MapSize : int
@export var VillageAmm : int
@export var CapitalAmm : int = 3
@export var MinDistance : float = 3000
@export var MaxDistance : float = 6000
@export var SpawningBounds : Vector2
@export var EnSpawner : SpawnDecider
@export var ControllerEvH : ShipControllerEventHandler
@export var MissileDockEventH : MissileDockEventHandler
@export var UIEventH : UIEventHandler
@export var TwoDView : Node2D
@export var ThreeDView : CanvasLayer
@export var Terain : DTerain
signal MAP_EnemyArrival(FriendlyShips : Array[MapShip] , EnemyShips : Array[MapShip], Missiles : Array[Missile])
#Signal called when all cities have their neighbors configured
signal MAP_NeighborsSet
signal GenerationFinished

var TempEnemyNames: PackedStringArray
var SpotList : Array[Town]
var ShowingTutorial = false

##Threads
var EnemySpawnTh : Thread
var Maplt : Thread
var Roadt : Thread
var Regiont : Thread
var GenThread : Thread
var EventThread : Thread
var Mut : Mutex

var MinDistanceSQ : float = MinDistance * MinDistance
var MaxDistanceSQ : float = MaxDistance * MaxDistance

static var Instance : Map
static var IsTriD : bool

static func GetInstance() -> Map:
	return Instance

func Toggle3DView(t : bool) -> void:
	TwoDView.visible = !t
	ThreeDView.visible = t
	IsTriD = t
	_InScreenUI.ThreeDViewToggled(t)

#func ToggleTopo(t : bool) -> void:
	#Terain.ToggleTopographicalView(t)

func _enter_tree() -> void:
	Instance = self

func _ready() -> void:
	set_physics_process(false)
	$SubViewportContainer.visible = false
	_ScreenUI.StateSwitched.connect(ToggleFullScreen)
	_InScreenUI.GetInventory().InventoryToggled.connect(HideWorld)
	MapPointerMan.TargetSelected.connect(MoveTargetSelected)
	MapPointerMan.TargetSpotSelected.connect(MoveTargetSpotSelected)
	UIEventH.TriDToggled.connect(Toggle3DView)
	#UIEventH.TopoPressed.connect(ToggleTopo)
	UIEventH.LightToggled.connect(Terain.ToggleHeadLight)

func Update(delta : float) -> void:
	_ScreenUI.Update(delta)

func HideWorld(t : bool) -> void:
	WorldParent.visible = !t
	MapPointerMan.visible = !t
	$"SubViewportContainer/SubViewport/3D_View/SubViewportContainer".visible = !t

func _exit_tree() -> void:
	if (Roadt != null):
		Roadt.wait_to_finish()
	if (Maplt != null):
		Maplt.wait_to_finish()


func _InitialPlayerPlacament(StartingFuel : float, IsPrologue : bool = false):
	#find first village and make sure its visible
	var firstvilage : MapSpot
	
	if (IsPrologue):
		firstvilage = MapHelper.GetSpotByName("Cardi")
	else:
		firstvilage = MapHelper.GetSpotByName("Armak")
		
	firstvilage.OnSpotSeen(false)
	#place player close to first village
	var pos = firstvilage.global_position
	pos.y += 500
	var PlShip = get_tree().get_nodes_in_group("PlayerShips")[0] as PlayerDrivenShip
	
	PlShip.SetShipPosition(pos)
	#_Camera.FrameCamToPlayer()
	PlShip.ShipLookAt(firstvilage.global_position)
	PlShip.Cpt.ConsumeResource(STAT_CONST.STATS.FUEL_TANK, PlShip.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - StartingFuel)
	if (IsPrologue):
		for g : Captain in PlShip.Cpt.ProvidingCaptains:
			PlShip.GetDock().AddCaptain(g, false)
			g.ConsumeResource(STAT_CONST.STATS.FUEL_TANK, g.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK) - StartingFuel)
	
		var SimulationTrigger = TutorialTrigger.instantiate() as TutTrigger
		SimulationTrigger.Inscreen = false
		SimulationTrigger.TutorialToShow = ActionTracker.Action.SIMULATION
		WorldParent.add_child(SimulationTrigger)
		var triggerpos = pos
		triggerpos.y -= 20
		SimulationTrigger.global_position = triggerpos
		
		var ElevationTrigger = TutorialTrigger.instantiate() as TutTrigger
		ElevationTrigger.Inscreen = false
		ElevationTrigger.TutorialToShow = ActionTracker.Action.ELEVATION
		WorldParent.add_child(ElevationTrigger)
		var Elevationtriggerpos = pos
		Elevationtriggerpos.y -= 350
		ElevationTrigger.global_position = Elevationtriggerpos
		
		var MapMarkerTrigger = TutorialTrigger.instantiate() as TutTrigger
		MapMarkerTrigger.Inscreen = false
		MapMarkerTrigger.TutorialToShow = ActionTracker.Action.MAP_MARKER
		WorldParent.add_child(MapMarkerTrigger)
		var MapMarkerTriggerpos = pos
		MapMarkerTriggerpos.y -= 750
		MapMarkerTrigger.global_position = MapMarkerTriggerpos
	

#Called when enemy ship touches friendly one to strart a fight
func EnemyMet(PlayerShips : Array[MapShip] , EnemyShips : Array[MapShip], PlayerMissiles : Array[Missile], EnemyMissiles : Array[Missile]):
	MAP_EnemyArrival.emit(PlayerShips, EnemyShips, PlayerMissiles, EnemyMissiles)

func ScreenControls(t : bool) -> void:
	$OuterUI/ButtonCover.visible = !t

func GetMapMarkerEditor() -> MapMarkerEditor:
	return GetInScreenUI().GetMapMarkerEditor()
	
func GetInScreenUI() -> Ingame_UIManager:
	return _InScreenUI

func GetScreenUi() -> ScreenUI:
	return _ScreenUI
	
func GetCamera() -> ShipCamera:
	return _Camera

#CAMERA DATA
static var CamZoom : float = 1
static var CamPos : Vector2 = Vector2.ZERO

func UpdateCameraPosition(NewPos : Vector2) -> void:
	CamPos = NewPos

func UpdateCameraZoom(NewZoom : float) -> void:
	CamZoom = NewZoom
	WorldParent.visible = NewZoom > ShipCamera.ZoomSwitchStage

static func GetCameraPosition() -> Vector2:
	return CamPos

static func GetCameraZoom() -> float:
	return CamZoom

#CALLED BY WORLD AFTER STAGE IS FINISHED AND WE HAVE REACHED THE NEW PLANET
func Arrival(Spot : MapSpot) -> void:
	var PlayerShips : Array[MapShip]
	var HostileShips : Array[MapShip]
	var Convoys : Array[MapShip]
	
	#TODO find better way for this
	for Ship in Spot.VisitingShips:
		if (!PlayerShips.has(Ship)):
			PlayerShips.append(Ship)
			if (Ship.Command == null):
				for Docked in Ship.GetDock().GetDockedShips():
					if (Docked is MapShip and !PlayerShips.has(Docked)):
						PlayerShips.append(Docked)
					else: if (Docked is HostileShip and !HostileShips.has(Docked)):
						HostileShips.append(Docked)
						Convoys.append(Docked)
	for Ship in Spot.VisitingHostiles:
		if (!HostileShips.has(Ship)):
			HostileShips.append(Ship)
			if (Ship.Convoy):
				Convoys.append(Ship)
			if (Ship.Command == null):
				for Docked in Ship.GetDock().GetDockedShips():
					if (!HostileShips.has(Docked)):
						HostileShips.append(Docked)
					if (Docked.Convoy):
						Convoys.append(Docked)
	
	var StartFight : bool = false
	
	if (PlayerShips.size() > 0 and HostileShips.size() > 0):
		for g in HostileShips:
			if (g.Convoy == false):
				StartFight = true
				break
	
	if (StartFight):
		EnemyMet(PlayerShips, HostileShips, [], [])
	#else:
		#for g in Convoys:
			#g.Command.GetDock().UndockCaptive(g)
			#World.GetInstance().PlayerWallet.AddFunds(g.Cpt.ProvidingFunds * 2)
			#g.Evaporate()
	#var plships : Array[Node2D] = []
	#var hostships : Array[Node2D] = []
	#if (Docked):
		#hostships.append(Command)
		#hostships.append_array(Command.GetDock().DockedDrones)
	#else:
		#hostships.append(self)
		#hostships.append_array(GetDock().DockedDrones)
		#
	#if (Body.get_parent() is PlayerShip):
		#var player = Body.get_parent() as PlayerShip
		#plships.append(player)
		#plships.append_array(player.GetDock().DockedDrones)
	#else:
		#var drn = Body.get_parent() as Drone
		#if (drn.Docked):
			#var player = drn.Command
			#plships.append(player)
			#plships.append_array(player.GetDock().DockedDrones)
		#else:
			#plships.append(drn)
			#plships.append_array(drn.GetDock().DockedDrones)
	#if (ShowingTutorial):
		#SimulationManager.GetInstance().TogglePause(true)
		#var DiagText : Array[String] = ["You have reached a place you can land, make sure you stop in time so you can land.", "Landing on different prots allows you to refuel, repair and upgrade you ship and also fine possible recruits"]
		#Ingame_UIManager.GetInstance().CallbackDiag(DiagText, load("res://Assets/artificial-hive.png"), "Seg", LandTutorialShown, false)
	
func LandTutorialShown():
	SimulationManager.GetInstance().TogglePause(false)
	ShowingTutorial = false

#/////////////////////////////////////////////////////////////
#███████  █████  ██    ██ ███████     ██ ██       ██████   █████  ██████  
#██      ██   ██ ██    ██ ██         ██  ██      ██    ██ ██   ██ ██   ██ 
#███████ ███████ ██    ██ █████     ██   ██      ██    ██ ███████ ██   ██ 
	 #██ ██   ██  ██  ██  ██       ██    ██      ██    ██ ██   ██ ██   ██ 
#███████ ██   ██   ████   ███████ ██     ███████  ██████  ██   ██ ██████ 
 
func GetSaveData() ->SaveData:
	var dat = SaveData.new()
	dat.DataName = "Towns"
	var Datas : Array[Resource] = []
	for g in SpotList.size():
		if (SpotList[g] == null):
			continue
		Datas.append(SpotList[g].GetSaveData())
	dat.Datas = Datas
	return dat

func GetMapMarkerEditorSaveData() -> SaveData:
	var dat = SaveData.new()
	dat.DataName = "MarkerEditor"
	var EditorData = SD_MapMarkerEditor.new()
	for g in MapLines.get_children():
		if (g is MapMarkerLine):
			EditorData.AddLine(g)
		else : if (g is MapMarkerText):
			EditorData.AddText(g)
	dat.Datas.append(EditorData)
	return dat


func LoadMapMarkerEditorSaveData(Data : SD_MapMarkerEditor) -> void:
	GetMapMarkerEditor().LoadData(Data)


func LoadSaveData(Data : Array[Resource]) -> void:
	var WorldSize : float = 100000
	for g in Data.size():
		var dat = Data[g] as TownSaveData
		
		var sc = load(dat.TownScenePath).instantiate() as Town
		sc.LoadingData = true
		MapSpots.add_child(sc)
		sc.connect("TownSpotAproached", Arrival)
		
		sc.LoadSaveData(dat)
		SpotList.insert(g, sc)
		
		if (dat.TownLoc.y < WorldSize): 
			WorldSize = dat.TownLoc.y
			
	ShipCamera.WorldBounds = (Vector2(SpawningBounds.x, WorldSize))
	#call_deferred("GenerateRoads")
	#_Camera.call_deferred("FrameCamToPlayer")

#/////////////////////////////////////////////////////////////
#██ ███    ██ ██████  ██    ██ ████████     ██   ██  █████  ███    ██ ██████  ██      ██ ███    ██  ██████  
#██ ████   ██ ██   ██ ██    ██    ██        ██   ██ ██   ██ ████   ██ ██   ██ ██      ██ ████   ██ ██       
#██ ██ ██  ██ ██████  ██    ██    ██        ███████ ███████ ██ ██  ██ ██   ██ ██      ██ ██ ██  ██ ██   ███ 
#██ ██  ██ ██ ██      ██    ██    ██        ██   ██ ██   ██ ██  ██ ██ ██   ██ ██      ██ ██  ██ ██ ██    ██ 
#██ ██   ████ ██       ██████     ██        ██   ██ ██   ██ ██   ████ ██████  ███████ ██ ██   ████  ██████ 


func _MAP_INPUT(event: InputEvent) -> void:
	if (GetMapMarkerEditor().visible and GetMapMarkerEditor().IsDrawingText()):
		return
	
	
	
	if (CommandLine.Typing):
		return
	
	if (World.WORLDST != World.WORLDSTATE.NORMAL):
		return
	
	if (_InScreenUI.GetInventory().visible):
		return
	
	if (event.is_action_pressed("Click")):
		if (GetMapMarkerEditor().visible):
			GetMapMarkerEditor()._OnTextButtonPressed()
		if (GetScreenUi().PilotScreen.missileUI.armed):
			MissileDockEventH.OnMissileCustomLaunch()
	if (event is InputEventMouseMotion):
		if (GetMapMarkerEditor().visible):
			GetMapMarkerEditor().UpdatePosCustom()
		
		if (GetScreenUi().PilotScreen.missileUI.armed):
			MissileDockEventH.MissileDirectionCustom()
	
	if (event is InputEventScreenTouch):
		_Camera._HANDLE_TOUCH(event)
	else : if (event is InputEventScreenDrag):
		_Camera._HANDLE_DRAG(event)
	else : if (event.is_action_pressed("ZoomIn")):
		if (Map.IsTriD):
			Terain.UpdateZoom(0.25)
			UIEventH.OnZoomChangedFromScreen(0.25)
		else:
			_Camera._HANDLE_ZOOM(0.25)
	else : if (event.is_action_pressed("ZoomOut")):
		if (Map.IsTriD):
			Terain.UpdateZoom(-0.25)
			UIEventH.OnZoomChangedFromScreen(-0.25)
		else:
			_Camera._HANDLE_ZOOM(-0.25)
	else : if (event is InputEventMouseMotion):
		if (Input.is_action_pressed("Click")):
			_Camera.UpdateCameraPos(event.relative)
			_InScreenUI.MousePointer.SwitchMouse(InScreenCursor.MouseMode.DIRECTIONAL)
	else : if (event.is_action_released("Click")):
		_InScreenUI.MousePointer.SwitchMouse(InScreenCursor.MouseMode.NORMAL)
		#_InScreenUI.MousePosChanged(event.position)
	else : if (event is InputEventMouseButton):
		if (IsTriD):
			return
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			if (GetMapMarkerEditor().visible):
				GetMapMarkerEditor()._on_drone_button_pressed()
			else:
				_Camera.get_global_mouse_position()
				var pos = _Camera.get_global_mouse_position()
				if (Input.is_action_pressed("Cnt")):
					ControllerEvH.OnTargetPositionAdded(pos)
					PopUpManager.GetInstance().DoFadeNotif("Updating Course")
				else:
					ControllerEvH.OnTargetPositionPicked(pos)
					PopUpManager.GetInstance().DoFadeNotif("Updating Course")
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.is_released()):
			if (GetMapMarkerEditor().visible and GetMapMarkerEditor().IsDrawingLine()):
				GetMapMarkerEditor()._on_drone_button_pressed()

func MouseIn() -> void:
	_InScreenUI.MousePointer.MouseIn()

func MouseOut() -> void:
	_InScreenUI.MousePointer.MouseOut()

func MoveTargetSpotSelected(Spot : SpotMarker) -> void:
	if (GetMapMarkerEditor().visible):
		return
	if (Input.is_action_pressed("Cnt")):
		ControllerEvH.OnTargetPositionAdded(Spot.global_position)
		PopUpManager.GetInstance().DoFadeNotif("Updating Course Towards\n{0}".format([Spot.SpotNameLabel.text]))
	else:
		ControllerEvH.OnTargetPositionPicked(Spot.global_position)
		PopUpManager.GetInstance().DoFadeNotif("Updating Course Towards\n{0}".format([Spot.SpotNameLabel.text]))

func MoveTargetSelected(Target : MapShip) -> void:
	if (GetMapMarkerEditor().visible):
		return
	ControllerEvH.OnTargetShipSelected(Target)
	

#/////////////////////////////////////////////////////////////
#███    ███  █████  ██████       ██████  ███████ ███    ██ ███████ ██████   █████  ████████ ██  ██████  ███    ██ 
#████  ████ ██   ██ ██   ██     ██       ██      ████   ██ ██      ██   ██ ██   ██    ██    ██ ██    ██ ████   ██ 
#██ ████ ██ ███████ ██████      ██   ███ █████   ██ ██  ██ █████   ██████  ███████    ██    ██ ██    ██ ██ ██  ██ 
#██  ██  ██ ██   ██ ██          ██    ██ ██      ██  ██ ██ ██      ██   ██ ██   ██    ██    ██ ██    ██ ██  ██ ██ 
#██      ██ ██   ██ ██           ██████  ███████ ██   ████ ███████ ██   ██ ██   ██    ██    ██  ██████  ██   ████ 
#/////////////////////////////////////////////////////////////

func GenerateMap(premadeSpots : Array[Resource] = []) -> void:
	TopographyMap.SetData(MapShape)
	MinDistanceSQ = MinDistance * MinDistance
	MaxDistanceSQ = MaxDistance * MaxDistance
	#if (SpotList.size() == 0):
	GenThread = Thread.new()
	GenThread.start(GenerateMapThreaded.bind(premadeSpots))
	#_InitialPlayerPlacament()
	ShowingTutorial = true

func GenerateMapThreaded(premadeSpots : Array[Resource]) -> void:
	print("||||||||||||||||||||||| SPAWNING SPOTS |||||||||||||||||||||||")
	
	var town_positions = poisson_disk_sampling(premadeSpots, MandSpots.Spots, SpawningBounds, MapSize)
	
	var GeneratedSpots : Array[Town] = []
	
	var WorldSize : float = 100000
	
	for g in premadeSpots.size():
		var dat = premadeSpots[g] as TownSaveData
		
		var sc = load(dat.TownScenePath).instantiate() as Town
		sc.LoadingData = true
		MapSpots.call_deferred("add_child", sc)

		sc.connect("TownSpotAproached", Arrival)
		
		sc.LoadSaveData(dat)
		
		town_positions.erase(dat.TownLoc)
		
		GeneratedSpots.append(sc)
	
	var sorted_positions = sort_positions_by_y(town_positions)
	
	var time = Time.get_ticks_msec()
	
	#City Spots
	var CitySpots : Array[int] = []
	
	for z in sorted_positions.size():
		CitySpots.append(z)
	
	#Capital City Spots
	var CapitalCitySpots : Array[int] = []
	
	for z in CapitalAmm:
		var spot = roundi(sorted_positions.size()/ float(CapitalAmm) * (z + 1)) - Rand.InstanceRandom.RandIRange(2, 5)
		CapitalCitySpots.append(spot)
		CitySpots.erase(spot)
	
	#Vilage Spots
	var VillageSpots : Array[int] = []

	for z in VillageAmm:
		var spot = roundi(sorted_positions.size() / float(VillageAmm) * z)
		if (CapitalCitySpots.has(spot)):
			spot += 1
		VillageSpots.append(spot)
		CitySpots.erase(spot)
	
	var FinalCitySpotType = ResourceLoader.load(FinalCityType) as MapSpotType
	var FinalCityData = FinalCitySpotType.GetData()
	var CapitalSpotType = ResourceLoader.load(CapitalType) as MapSpotType
	var CapitalData = CapitalSpotType.GetData()
	var VillageSpotType = ResourceLoader.load(VillageType) as MapSpotType
	var VillageData = VillageSpotType.GetData()
	var CitySpotType = ResourceLoader.load(CityType) as MapSpotType
	var CityData = CitySpotType.GetData()

	var finalCitySpot #Place final city a few spots before the end
	#Find spot that matches the final spot type and replace it
	if (FinalCitySpotType.SpotK == MapSpotType.SpotKind.VILLAGE):
		finalCitySpot = VillageSpots.pop_back()
	else: if (FinalCitySpotType.SpotK == MapSpotType.SpotKind.CAPITAL):
		finalCitySpot = CapitalCitySpots.pop_back()
	else: 
		finalCitySpot = CitySpots.pop_back()
	
	for g in sorted_positions.size() :
		var sc = TownSpotScene.instantiate() as Town
		var pos = sorted_positions[g]
		
		#SET THE TYPE
		if (g == finalCitySpot):
			sc.GenerateCity(FinalCitySpotType, FinalCityData)
		else : if (CapitalCitySpots.has(g)):
			sc.GenerateCity(CapitalSpotType, CapitalData)
		else :if (VillageSpots.has(g)):
			sc.GenerateCity(VillageSpotType, VillageData)
		else:
			sc.GenerateCity(CitySpotType, CityData)
			
		sc.connect("TownSpotAproached", Arrival)

		sc.Pos = pos
		if (pos.y < WorldSize):
			WorldSize = pos.y
		MapSpots.call_deferred("add_child", sc)
		
		GeneratedSpots.append(sc)
	
	Happening.OnWorldGenerated(-SpawningBounds.y)
	
	for g in GeneratedSpots:
		var isCapital = g.GetSpot().SpotType.SpotK == MapSpotType.SpotKind.CAPITAL
		var workShopMerch : Dictionary[String, int] = EnSpawner.GetWorkshopMerchForPosition(g.Pos.y, g.GetSpot().HasUpgrade(), isCapital)
		var merch : Dictionary[String, int] = EnSpawner.GetMerchForPosition(g.Pos.y, g.GetSpot().HasUpgrade(), isCapital)
		g.call_deferred("SetMerch", merch, workShopMerch)
		
		var Recruits = EnSpawner.GetRecruitsForPosition(g.Pos.y, g.GetSpot().HasRecruit(), isCapital)
		var recruitCallsigns = []
		for rec in Recruits:
			recruitCallsigns.append(rec.CaptainName)
			
		print("Recruits for {1} was decided as {0}".format([var_to_str(recruitCallsigns), g.GetCityName()]))
		
		g.call_deferred("SetRecruits", Recruits)

	call_deferred("MapGenFinished", GeneratedSpots, WorldSize)
	
	if (OS.is_debug_build()):
		print("Generating map took " + var_to_str(Time.get_ticks_msec() - time) + " msec")

func sort_positions_by_y(positions: Array) -> Array:
	var sorted = positions.duplicate()
	sorted.sort_custom(
		func(a: Vector2, b: Vector2) -> bool:
			return a.y > b.y
	)
	return sorted

#--------------------------------------------------------------------------------
##Generation of map points
func poisson_disk_sampling(premadeSpots : Array[Resource], mandatorySpots : PackedVector2Array, region_size: Vector2, max_samples: int = 0) -> Array:
	const K := 90 # samples per point
	
	var cell_size = MinDistance / sqrt(2)
	var grid_size = Vector2(ceil(region_size.x / cell_size), ceil(region_size.y / cell_size))
	var grid = []
	for i in range(int(grid_size.x * grid_size.y)):
		grid.append(null)
	
	var points = []
	var spawn_points = []
	
	if (premadeSpots.is_empty()):
		#start from 0 height and move up
		var initial_point = Vector2(0 , 0)
		
		while !IsOnLand(initial_point):
			initial_point += Vector2(50, -50)
		
		points.append(initial_point)
		spawn_points.append(initial_point)
		grid[_grid_index(initial_point, cell_size, grid_size, region_size)] = initial_point
	else:
		for g : TownSaveData in premadeSpots:
			points.append(g.TownLoc)
			spawn_points.append(g.TownLoc)
			grid[_grid_index(g.TownLoc, cell_size, grid_size, region_size)] = g.TownLoc
	
	for g in mandatorySpots:
		points.append(g)
		#spawn_points.append(g)
		grid[_grid_index(g, cell_size, grid_size, region_size)] = g
	
	while spawn_points.size() > 0:
		var spawn_index = Rand.InstanceRandom.RandI() % spawn_points.size()
		var center = spawn_points[spawn_index]
		var found = false
		
		#Look for spots around the selected spawnpoint
		for i in range(K):
			var angle = Rand.InstanceRandom.RandF() * PI * 2.0
			var rad = Rand.InstanceRandom.RandFRange(MinDistance, MaxDistance)
			var dir = Vector2(cos(angle), sin(angle))
			var candidate = center + dir * rad
			
			#If we found a point that works we add it to points and spawnpoints and break out of loop
			if _is_valid(candidate, region_size, cell_size, grid, grid_size):
				points.append(candidate)
				spawn_points.append(candidate)
				grid[_grid_index(candidate, cell_size, grid_size, region_size)] = candidate
				found = true
				break
				
		if not found:
			spawn_points.remove_at(spawn_index)
		if max_samples > 0 and points.size() >= max_samples:
			break
	return points

#-----------------------------------------------------------------------------
##Used to evaluate points
func _is_valid(point: Vector2, region_size: Vector2, cell_size: float, grid: Array, grid_size: Vector2) -> bool:
	# Check within bounds
	if point.x < 0 or point.x >= region_size.x or point.y < -region_size.y or point.y >= 0:
		return false

	if (!IsOnLand(point)):
		return false
	
	var has_close := false
	var cell := _grid_cell(point, cell_size, region_size, grid_size)

	for y in range(max(cell.y - 2, 0), min(cell.y + 3, int(grid_size.y))):
		for x in range(max(cell.x - 2, 0), min(cell.x + 3, int(grid_size.x))):
			var idx := x + y * int(grid_size.x)
			var other = grid[idx]

			if other == null:
				continue

			var dist := point.distance_squared_to(other)

			if dist < MinDistanceSQ:
				return false

			if dist < MaxDistanceSQ:
				has_close = true
				
	return has_close

#-----------------------------------------------------------------------------
func IsOnLand(point : Vector2) -> bool:
	var alt = TopographyMap.GetAltitudeAtGlobalPosition(point)
	return alt > 25

#-----------------------------------------------------------------------------
func _grid_cell(point: Vector2,cell_size: float,region_size: Vector2,grid_size: Vector2) -> Vector2i:

	var local := point - Vector2(
		0,
		-region_size.y
	)

	var cell := Vector2i(local / cell_size)

	cell.x = clamp(cell.x, 0, int(grid_size.x) - 1)
	cell.y = clamp(cell.y, 0, int(grid_size.y) - 1)

	return cell

#-----------------------------------------------------------------------------
func _grid_index(point: Vector2,cell_size: float,grid_size: Vector2,region_size: Vector2) -> int:

	var cell := _grid_cell(point,cell_size,region_size,grid_size)

	return cell.x + cell.y * int(grid_size.x)

#-----------------------------------------------------------------------------
func MapGenFinished(Spots : Array[Town], WorldSize : float) -> void:
	SpotList.append_array(Spots)
	GenThread.wait_to_finish()
	GenerationFinished.emit()
	ShipCamera.WorldBounds = (Vector2(SpawningBounds.x, WorldSize))
	#_Camera.ForceZoom(_Camera.zoom)

#-----------------------------------------------------------------------------
func GenerateEvents() -> void:
	EventThread = Thread.new()
	EventThread.start(GenerateEventsThreaded)

#-----------------------------------------------------------------------------
func GenerateEventsThreaded() -> void:
	var SpotGroups = ["CAPITAL", "CITY_CENTER", "VILLAGE"]

	for g in SpotGroups:
		
		var Spots : Array = get_tree().get_nodes_in_group(g)
		
		for spotIndex in range(Spots.size() - 1, -1, -1):
			var spot : MapSpot = Spots[spotIndex]
			if (spot.loadingData):
				Spots.remove_at(spotIndex)
		
		var SpEvents : Array[Happening] = EventManager.GetInstance().GetSpecialEventsForSpotType(MapSpotType.SpotKind[g])
		
		FigureOutMandatoryEvents(SpEvents, Spots)
		
		Rand.InstanceRandom.shuffle_array(Spots)
		
		while SpEvents.size() > 0 and Spots.size() > 0:
			#var EventToGive = SpEvents[0]
			var randomIndex = Rand.InstanceRandom.RandIRange(0, Spots.size() - 1)
			var S = Spots[randomIndex] as MapSpot
			var YPos = S.get_parent().Pos.y
			var E = FigureOutEvent(YPos, SpEvents)

			if (E != null):
				S.Event = E
				E.PickedBy.append(S)
				SpEvents.erase(E)
				print("Picked happening {0} for {1}".format([E.HappeningName, S.GetSpotName()]))
				if (E.CrewRecruit):
					S.call_deferred("add_to_group", "CrewRecruitTown")
					
			Spots.erase(S)

		#var Events = (Spots[0] as MapSpot).SpotType.GetNormalEvents()
		Spots.clear()
		Spots = get_tree().get_nodes_in_group(g)
		var Events : Array[Happening] = EventManager.GetInstance().GetEventsForSpotType(MapSpotType.SpotKind[g])
		
		FigureOutMandatoryEvents(Events, Spots)
		
		Rand.InstanceRandom.shuffle_array(Spots)
		
		while Events.size() > 0 and Spots.size() > 0:
			var randomIndex = Rand.InstanceRandom.RandIRange(0, Spots.size() - 1)
			var Sp = Spots[randomIndex]
			if (Sp.Event == null):
				var Hap = FigureOutEvent(Sp.get_parent().Pos.y, Events)
				if (Hap != null):
					if (Hap.MandatoryLocaiton != "" and Hap.MandatoryLocaiton != Sp.GetSpotName()):
						pass
					else:
						print("Picked happening {0} for {1}".format([Hap.HappeningName, Sp.GetSpotName()]))

						Hap.PickedBy.append(Sp)
						Sp.Event = Hap
			
			Spots.erase(Sp)
	call_deferred("EventGenFinished")

#-----------------------------------------------------------------------------
func FigureOutMandatoryEvents(events : Array[Happening], spots : Array) -> void:
	for event in range(events.size() - 1, -1, -1):
		var hap : Happening = events[event]
		if (hap.MandatoryLocaiton != ""):
			var spot = MapHelper.GetCityByName(hap.MandatoryLocaiton)
			if (spot != null):
				spot.Event = hap
				hap.PickedBy.append(spot)
				events.erase(hap)
				print("Picked happening {0} for {1}".format([hap.HappeningName, spot.GetSpotName()]))
				if (hap.CrewRecruit):
					spot.call_deferred("add_to_group", "CrewRecruitTown")
				spots.erase(spot)

#-----------------------------------------------------------------------------
func FigureOutEvent(YPos : float, Events : Array) -> Happening:
	if (Events == null or Events.size() == 0):
		return null
	var GameSt : Happening.GameStage = Happening.GetStageForYPos(YPos)
	
	var PossibleHappenings : Array[Happening]
	for g in Events:
		if (g.PickedBy.size() >= g.AllowedAppearances):
			continue
		if (g.HappeningAppearance == GameSt or g.HappeningAppearance == Happening.GameStage.ANY):
			PossibleHappenings.append(g)
	
	if (PossibleHappenings.size() > 0):
		var randomIndex = Rand.InstanceRandom.RandIRange(0, PossibleHappenings.size() - 1)
		var Hap = PossibleHappenings[randomIndex] as Happening
		if (Hap != null):
			return Hap
	
	return null

func EventGenFinished() -> void:
	EventThread.wait_to_finish()
	GenerationFinished.emit()

#/////////////////////////////////////////////////////////////
#███████ ███    ██ ███████ ███    ███ ██    ██     ███████ ██████   █████  ██     ██ ███    ██ ██ ███    ██  ██████  
#██      ████   ██ ██      ████  ████  ██  ██      ██      ██   ██ ██   ██ ██     ██ ████   ██ ██ ████   ██ ██       
#█████   ██ ██  ██ █████   ██ ████ ██   ████       ███████ ██████  ███████ ██  █  ██ ██ ██  ██ ██ ██ ██  ██ ██   ███ 
#██      ██  ██ ██ ██      ██  ██  ██    ██             ██ ██      ██   ██ ██ ███ ██ ██  ██ ██ ██ ██  ██ ██ ██    ██ 
#███████ ██   ████ ███████ ██      ██    ██        ███████ ██      ██   ██  ███ ███  ██   ████ ██ ██   ████  ██████  




func SpawnTownEnemies() -> void:
	Mut = Mutex.new()
	EnSpawner.Init()
	TempEnemyNames.clear()
	var List : StringList = await Helper.LoadThreaded(EnemyShipNameList).Sign
	TempEnemyNames.append_array(List.Texts)
	EnemySpawnTh = Thread.new()
	EnemySpawnTh.start(SpawnTownEnemiesThreaded.bind(SpotList))
	
	
func RespawnEnemies(EnemyData : Array[Resource]) -> void:
	Mut = Mutex.new()
	EnSpawner.Init()
	#TempEnemyNames.append_array(EnemyShipNames)
	EnemySpawnTh = Thread.new()
	EnemySpawnTh.start(RespawnEnemiesThreaded.bind(EnemyData))


func SpawnTownEnemiesThreaded(Towns : Array[Town]) -> void:
	for T in Towns:
		var Spot = T.GetSpot()
		#var time = Time.get_ticks_msec()
		if (T.IsEnemy()):
			SpawnSpotFleet(Spot, false, false, T.Pos)
		if (Spot.GetPossibleDrops().size() == 4): #TODO find better way to define capital
			SpawnSpotFleet(Spot, true, false, T.Pos)
		#print("Spawning fleet took " + var_to_str(Time.get_ticks_msec() - time) + " msec")
	
	#spawn convoy
	for g in Towns.size() / 3.0:
		var T = Towns[g * 3]
		var Spot = T.GetSpot()
		if (T.IsEnemy()):
			SpawnSpotFleet(Spot, false, true, T.Pos)
	
	#GenerationFinished.emit()
	call_deferred("SpawnFin")

func SpawnFin() -> void:
	call_deferred("FGenerationFinished")
	EnSpawner.Unload()

func SpawnSpotFleet(Spot : MapSpot, Patrol : bool, Convoy : bool,  Pos : Vector2) -> void:
	#print("Spawning for {0}".format([Spot.GetSpotName()]))
	var Fleet = EnSpawner.GetSpawnsForLocation(Pos.y, Patrol, Convoy, Spot.SpotType.SpotK == MapSpotType.SpotKind.CAPITAL)
	var SpawnedFleet = []
	var SpawnedCallsigns = []
	for f in Fleet:
		var Ship = load(EnemyScene).instantiate() as HostileShip
		Ship.Cpt = f

		Ship.CurrentPort = Spot
		Ship.Patrol = Patrol
		Ship.Convoy = Convoy
		#if (TempEnemyNames.size() > 0):
		Mut.lock()
		var ShipName = TempEnemyNames[TempEnemyNames.size() - 1]
		Ship.ShipName = ShipName
		TempEnemyNames.remove_at(TempEnemyNames.size() - 1)
		Mut.unlock()
		SpawnedCallsigns.append(f.ShipCallsign)
		SpawnedFleet.append(Ship)
		Ship.global_position = Pos
		Ship.connect("OnPlayerShipMet", EnemyMet)
		WorldParent.call_deferred("add_child", Ship)
		#call_deferred("AddEnemyToHierarchy", Ship, Pos)
		if (Fleet.find(f) != 0):
			Ship.ToggleDocked(true)
			Ship.Command = SpawnedFleet[0]
			SpawnedFleet[0].GetDock().call_deferred("DockShip", Ship)
	print("A fleet consisting of {0} was spawned at the port of {1}. Patrol = {2}".format([var_to_str(SpawnedCallsigns), Spot.GetSpotName(), Patrol]))
	#TempEnemyNames.clear()

func RespawnEnemiesThreaded(EnemyData : Array[Resource]) -> void:
	var SpawnedEnems : Array[HostileShip] = []
	for g in EnemyData:
		var ship = load(EnemyScene).instantiate() as HostileShip
		ship.LoadSaveData(g)
		SpawnedEnems.append(ship)
		ship.global_position = g.Position
		ship.connect("OnPlayerShipMet", EnemyMet)
		WorldParent.call_deferred("add_child", ship)

		#call_deferred("AddEnemyToHierarchy", ship, g.Position)
		if (g.CommandName != ""):
			var com
			for z in SpawnedEnems:
				if (z.GetShipName() == g.CommandName):
					com = z
			ship.ToggleDocked(true)
			ship.Command = com
			com.GetDock().call_deferred("DockShip", ship)
			
		
	#call_deferred("FGenerationFinished")
	call_deferred("EnemySpawnFinished")


func FindEnemyByName(Name : String) -> HostileShip:
	for g in get_tree().get_nodes_in_group("Enemy"):
		if (g.GetShipName() == Name):
			return g
	return null


func FGenerationFinished() -> void:
	GenerationFinished.emit()


func RespawnMissiles(MissileData : Array[Resource]) -> void:
	for g in MissileData:
		var dat = g as MissileSaveData
		var missile = (load(dat.Scene) as PackedScene).instantiate() as Missile
		missile.Distance = dat.Distance
		missile.MissileName = dat.MisName
		missile.Speed = dat.MisSpeed
		WorldParent.add_child(missile)
		missile.global_position = dat.Pos
		missile.global_rotation = dat.Rot
		missile.DistanceTraveled = dat.DistanceTraveled
		missile.ShipMet.connect(EnemyMet)
	for g in get_tree().get_nodes_in_group("Enemy"):
		g.connect("OnShipMet", EnemyMet)


func GetMissileSaveData() -> SaveData:
	var dat = SaveData.new()
	dat.DataName = "Missiles"
	var Datas : Array[Resource] = []
	for g in get_tree().get_nodes_in_group("Missiles"):
		var mis = g as Missile
		Datas.append(mis.GetSaveData())
	dat.Datas = Datas
	return dat


func EnemySpawnFinished() -> void:
	EnemySpawnTh.wait_to_finish()
	EnSpawner.Unload()
	#set_physics_process(true)
	
	
	
#/////////////////////////////////////////////////////////////
#██████   ██████   █████  ██████       ██████  ███████ ███    ██ ███████ ██████   █████  ████████ ██  ██████  ███    ██ 
#██   ██ ██    ██ ██   ██ ██   ██     ██       ██      ████   ██ ██      ██   ██ ██   ██    ██    ██ ██    ██ ████   ██ 
#██████  ██    ██ ███████ ██   ██     ██   ███ █████   ██ ██  ██ █████   ██████  ███████    ██    ██ ██    ██ ██ ██  ██ 
#██   ██ ██    ██ ██   ██ ██   ██     ██    ██ ██      ██  ██ ██ ██      ██   ██ ██   ██    ██    ██ ██    ██ ██  ██ ██ 
#██   ██  ██████  ██   ██ ██████       ██████  ███████ ██   ████ ███████ ██   ██ ██   ██    ██    ██  ██████  ██   ████



func GenerateRoads() -> void:
	var CityGroups = ["CAPITAL", "CITY_CENTER"]
	var AllSpotGroups = ["CAPITAL", "CITY_CENTER", "VILLAGE"]
	var Spots : Array
	for g in CityGroups:
		Spots.append_array(get_tree().get_nodes_in_group(g))
	var cityloc : Dictionary[Vector2, float] = {}
	for g : MapSpot in Spots:
		cityloc[g.global_position] = g.Population
		
	var Spots2 : Array
	for g in AllSpotGroups:
		Spots2.append_array(get_tree().get_nodes_in_group(g))
	var cityloc2 : Dictionary[Vector2, float] = {}
	for g : MapSpot in Spots2:
		cityloc2[g.global_position] = 0
		
	Region._DrawBorders(Spots2)
	
	Road.Generate(cityloc2)
	MapLine.Generate(cityloc)
	
	Road.PathsGenerated.connect(RoadsGenerated)
	MapLine.PathsGenerated.connect(GeneratePathsFromLines)
	#Regiont = Thread.new()
	#Regiont.start(_DrawBorders.bind(Spots2))
	
func RoadsGenerated(Lines : Array):
	var image = Image.create(
		2048, 2048, false, Image.FORMAT_RGBA8
	)

	image.fill(Color.BLACK)
	
	for Line in Lines:
		#DTerain.instance.AddPath(Line)
		Helper.DrawPathOnImage(image, Line, 0.5, Color.RED, Color(0,1,0,1), Vector2.ZERO, TopographyMap.SIZE.x)
	
	image.generate_mipmaps()
	var tx : ImageTexture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set("PathMap", tx)
	#image.save_png("res://road_mask.png")

func GeneratePathsFromLines(Lines : Array):
	GenerationFinished.emit()
	var time = Time.get_ticks_msec()
	if (OS.is_debug_build()):
		print("Connecting neighboring cities based on generated paths")
	
	var SpotGroups = ["CAPITAL", "CITY_CENTER"]
	var Cits : Array
	for g in SpotGroups:
		Cits.append_array(get_tree().get_nodes_in_group(g))

	for g : MapSpot in Cits:
		var SpotPos = g.global_position
		var Neighbors : Array[String] = []
		for Line in Lines:
			if (Line.has(SpotPos)):
				for v in Cits:
					if (v == g):
						continue
					if (Neighbors.has(v.SpotName)):
						continue
					var SpotPos2 = v.global_position
					if (Line.has(SpotPos2)):
						Neighbors.append(v.SpotName)
						break
		g.SetNeighbord(Neighbors)
	MAP_NeighborsSet.emit()
	GenerationFinished.emit()
	if (OS.is_debug_build()):
		print("Connection of neighboring cities finished in {0} ms".format([Time.get_ticks_msec() - time]))


#/////////////////////////////////////////////////////////////
#SCREEN RESIZING
const ScreenPos = Vector2(40.0,40.0)
const PilotPos = Vector2(116.0,41.0)
const NormalPos = Vector2(342, 62)
const OriginalSize = Vector2(926.0, 643.0)
const PilotSize = Vector2(852.0, 640.0)
const NormalSize = Vector2(595, 595)
const FullSize = Vector2(1200.0, 640.0)

func ToggleFullScreen(NewState : ScreenUI.ScreenState) -> void:
	
	#$SubViewportContainer.visible = false
	
	#var toggle = await _ScreenUI.FullScreenToggleStarted
	
	if (NewState == ScreenUI.ScreenState.FULL_SCREEN):
		$SubViewportContainer.size = FullSize
		$SubViewportContainer.global_position = ScreenPos
		
		$PointLight2D.position = ScreenPos + FullSize / 2.0
		$PointLight2D.scale = FullSize / 220 + Vector2(0, 1.5)
		
		#$SubViewportContainer._queue_recalc_force_viewport_sizes()
		_InScreenUI.ToggleCrtEffect(true)
		_InScreenUI.SetScreenRes(FullSize)
	
	else: if (NewState == ScreenUI.ScreenState.HALF_SCREEN):
		$SubViewportContainer.size = OriginalSize
		$SubViewportContainer.global_position = ScreenPos
		
		$PointLight2D.position = ScreenPos + OriginalSize / 2.0
		$PointLight2D.scale = OriginalSize / 220 + Vector2(0, 1.5)
		
		#$SubViewportContainer._queue_recalc_force_viewport_sizes()
		_InScreenUI.ToggleCrtEffect(true)
		_InScreenUI.SetScreenRes(OriginalSize)
	else: if (NewState == ScreenUI.ScreenState.PILOT_SCREEN):
		$SubViewportContainer.size = PilotSize
		$SubViewportContainer.global_position = PilotPos
		
		$PointLight2D.position = PilotPos + PilotSize / 2.0
		$PointLight2D.scale = PilotSize / 220 + Vector2(0, 1.5)
		
		#$SubViewportContainer._queue_recalc_force_viewport_sizes()
		_InScreenUI.ToggleCrtEffect(true)
		_InScreenUI.SetScreenRes(PilotSize)
	else: if (NewState == ScreenUI.ScreenState.NORMAL_SCREEN):
		$SubViewportContainer.size = OriginalSize
		$SubViewportContainer.global_position = ScreenPos
		
		$PointLight2D.position = ScreenPos + OriginalSize / 2.0
		$PointLight2D.scale = OriginalSize / 220 + Vector2(0, 1.5)
		
		#$SubViewportContainer._queue_recalc_force_viewport_sizes()
		_InScreenUI.ToggleCrtEffect(true)
		_InScreenUI.SetScreenRes(OriginalSize)
	else:
		$SubViewportContainer.size = get_viewport().get_visible_rect().size
		$SubViewportContainer.global_position = Vector2.ZERO
		$PointLight2D.position = get_viewport().get_visible_rect().size / 2.0
		$PointLight2D.scale = get_viewport().get_visible_rect().size / 20
		
		_InScreenUI.ToggleCrtEffect(false)
	$SubViewportContainer.visible = true
