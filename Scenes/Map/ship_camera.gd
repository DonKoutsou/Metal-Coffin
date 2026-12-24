extends Camera2D

class_name ShipCamera


@export var Background : Control
@export var Grid : MapGrid
@export var C : Cloud
@export var cloudNoise : FastNoiseLite
@export var Ground : Control
@export var heightBlud : Control
@export var GroundMap : TopographyMap
@export var WeatherMan : WeatherManage
@export var ClickSound : AudioStreamPlayer
@export var UIEventHandle : UIEventHandler
@export var NoiseNormalTexture : NoiseTexture2D
static var MinZoom = 0.3
static var MaxZoom = 5.0
static var ZoomSwitchStage = 3.0

static var Instance : ShipCamera
static var WorldBounds : Vector2

#signal ZoomChanged(NewVal : float)
#signal PositionChanged(NewVal : Vector2)

var CloudMat : ShaderMaterial
var GroundMat : ShaderMaterial
var heightMat : ShaderMaterial
var FocusedShip : MapShip
var FocusingShipCD : float = 0.0

#----------------------------------------------------
func _ready() -> void:
	Instance = self
	
	CloudMat = C.material
	GroundMat = Ground.material
	heightMat = heightBlud.material
	#GroundMat2 = Ground2.GetTerainMat()
	CloudMat.set_shader_parameter("Camera_Offset", global_position / 1500)
	GroundMat.set_shader_parameter("offset",( global_position / Ground.size.x))
	heightMat.set_shader_parameter("offset",( global_position / 9000))
	#Ground2.UpdateCamPos(global_position)
	
	GroundMap.ChangeOffset((global_position / GroundMap.size))
	WeatherMan.UpdateCameraOffset((global_position / WeatherMan.size))
	UIEventHandle.ZoomDialMoved.connect(_HANDLE_ZOOM.bind(false))
	UIEventHandle.YDialMoved.connect(MoveCameraY)
	UIEventHandle.XDialMoved.connect(MoveCameraX)
	UIEventHandle.TopoPressed.connect(ToggleTopo)
	
	var mat : ParticleProcessMaterial = $GPUParticles2D.process_material
	mat.direction = Vector3(WeatherMan.WindDirection.x, WeatherMan.WindDirection.y, 0)
	mat.initial_velocity_min = (WeatherMan.WindSpeed / WeatherManage.MAX_WIND_SPEED) * 2000 #Range it from 0 to 2
	mat.initial_velocity_max = (WeatherMan.WindSpeed / WeatherManage.MAX_WIND_SPEED) * 2000 #Range it from 0 to 2
	
	call_deferred("ForceZoom", zoom)
	

#---------------------------------------
func ToggleTopo(t : bool) -> void:
	GroundMap.visible = t
	#GroundMap.ToggleRegions(t)

static func GetInstance() -> ShipCamera:
	return Instance

#////////////////////////////
var ZoomStage = 1
var ZoomStageMulti = 0.5

var ZoomTw : Tween
var prevzoom = Vector2(1,1)

func _HANDLE_ZOOM(zoomval : float, FromSelf : bool = true):
	#prevzoom = zoom
	if (is_instance_valid(ZoomTw)):
		ZoomTw.kill()
	ZoomTw = create_tween()
	ZoomTw.set_ease(Tween.EASE_OUT)
	ZoomTw.set_trans(Tween.TRANS_QUART)
	var newzoom = clamp(prevzoom * Vector2(1 + zoomval, 1 + zoomval), Vector2(MinZoom, MinZoom), Vector2(MaxZoom,MaxZoom))
	#ZoomTw.tween_property(self, "zoom", newzoom, 1)
	ZoomTw.tween_method(UpdateZoom, zoom, newzoom, 1)

	if (FromSelf):
		UIEventHandle.OnZoomChangedFromScreen(zoomval)
	ZoomTw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	prevzoom = newzoom

func ForceZoomOut() -> void:
	if (is_instance_valid(ZoomTw)):
		ZoomTw.kill()
	ZoomTw = create_tween()
	ZoomTw.set_ease(Tween.EASE_OUT)
	ZoomTw.set_trans(Tween.TRANS_QUART)
	ZoomTw.tween_method(UpdateZoom, zoom, Vector2(MinZoom, MinZoom), 1)
	prevzoom = Vector2(MinZoom, MinZoom)

func UpdateZoom(Zoom : Vector2) -> void:
	zoom = Zoom
	for g in get_tree().get_nodes_in_group("MapLines"):
		g.material.set_shader_parameter("line_width", lerp(0.01, 0.001, Zoom.x / 2))
	get_tree().call_group("ZoomAffected", "UpdateCameraZoom", Zoom.x)
	#ZoomChanged.emit(Zoom.x)
	_UpdateMapGridVisibility()
	UpdateCameraPos(Vector2.ZERO, false)
	var mat : ParticleProcessMaterial = $GPUParticles2D.process_material
	#mat.emission_box_extents = Vector3(640, 360, 1) / Zoom.x
	mat.scale_min = lerp(1.5, 0.1, Zoom.x)
	mat.scale_max = lerp(1.5, 0.1, Zoom.x)
	#UpdateCameraPos(Vector2.ZERO)

func ForceZoom(Zoom : Vector2) -> void:
	prevzoom = Zoom
	zoom = Zoom
	for g in get_tree().get_nodes_in_group("MapLines"):
		g.material.set_shader_parameter("line_width", lerp(0.01, 0.001, Zoom.x / 2))
	get_tree().call_group("ZoomAffected", "UpdateCameraZoom", Zoom.x)
	#ZoomChanged.emit(Zoom.x)
	_UpdateMapGridVisibility()
	var mat : ParticleProcessMaterial = $GPUParticles2D.process_material
	#mat.emission_box_extents = Vector3(640, 360, 1) / Zoom.x
	mat.scale_min = lerp(2.0, 0.1, Zoom.x)
	mat.scale_max = lerp(2.0, 0.1, Zoom.x)
	
#////////////////////////////
#PHONE TOUCH INPUT HANDLING
var touch_points: Dictionary = {}
var start_zoom: Vector2
var start_dist: float
func _HANDLE_TOUCH(event: InputEventScreenTouch):
	if event.pressed:
		touch_points[event.index] = event.position
	else:
		touch_points.erase(event.index)

	if touch_points.size() == 2:
		var touch_point_positions = touch_points.values()
		start_dist = touch_point_positions[0].distance_squared_to(touch_point_positions[1])
		start_zoom = zoom
		#start_dist = 0

func _HANDLE_DRAG(event: InputEventScreenDrag):
	touch_points[event.index] = event.position
	if touch_points.size() == 2 :
		var touch_point_positions = touch_points.values()
		var current_dist = touch_point_positions[0].distance_squared_to(touch_point_positions[1])
		var zoom_factor = (start_dist / current_dist)
		UpdateZoom(clamp(start_zoom / zoom_factor, Vector2(MinZoom,MinZoom), Vector2(MaxZoom,MaxZoom)))
		if (!ClickSound.playing):
			ClickSound.play()
	else:
		UpdateCameraPos(event.relative)
#////////////////////////////
var CloudShowing = true
var GridShowing = false

var MapGridTween : Tween
var TopographyTween : Tween
var WeatherTween : Tween
var GridTween : Tween

func _UpdateMapGridVisibility():
	if (zoom.x < ZoomSwitchStage and !GridShowing):
		if (is_instance_valid(MapGridTween)):
			MapGridTween.kill()
		if (is_instance_valid(WeatherTween)):
			WeatherTween.kill()
		if (is_instance_valid(GridTween)):
			GridTween.kill()
			
		MapGridTween = create_tween()
		MapGridTween.tween_property(Background, "modulate", Color(1,1,1,1), 0.5)
		MapGridTween.set_parallel(true)
		MapGridTween.tween_property(GroundMap, "modulate", Color(1,1,1,1), 0.5)
		WeatherTween = create_tween()
		WeatherTween.tween_property(WeatherMan, "modulate", Color(1,1,1,1), 0.5)
		if (!Grid.Dissabled):
			GridTween = create_tween()
			GridTween.tween_property(Grid, "modulate", Color(1,1,1,1), 0.5)
			Grid.show()
		MapGridTween.finished.connect(C.hide)
		MapGridTween.finished.connect(Ground.hide)
		
		
		GridShowing = true
	
	else: if (zoom.x >= ZoomSwitchStage):
		C.visible = true
		#var cloudv = clamp(zoom.x -2, 0, 5) / 5
		#CloudMat.set_shader_parameter("Alpha", 1 - cloudv)
		if (GridShowing):
			if (is_instance_valid(MapGridTween)):
				MapGridTween.kill()
			if (is_instance_valid(WeatherTween)):
				WeatherTween.kill()
			if (is_instance_valid(GridTween)):
				GridTween.kill()
			
			Ground.show()
			MapGridTween = create_tween()
			MapGridTween.tween_property(Background, "modulate", Color(1,1,1,0), 0.5)
			MapGridTween.set_parallel(true)
			MapGridTween.tween_property(GroundMap, "modulate", Color(1,1,1,0), 0.5)
			WeatherTween = create_tween()
			WeatherTween.tween_property(WeatherMan, "modulate", Color(1,1,1,0), 0.5)
			if (!Grid.Dissabled):
				GridTween = create_tween()
				GridTween.tween_property(Grid, "modulate", Color(1,1,1,0), 0.5)
				GridTween.finished.connect(Grid.hide)
			GridShowing = false

func MoveCameraY(value : float) -> void:
	UpdateCameraPos(Vector2(0, value), true , false)

func MoveCameraX(value : float) -> void:
	UpdateCameraPos(Vector2(value, 0), true, false)

func UpdateCameraPos(relativeMovement : Vector2, Unfocus : bool = true, FromSelf : bool = true):
	if (Unfocus and Map.IsTriD):
		DTerain.instance.RotCam(relativeMovement)
		if (FromSelf):
			UIEventHandle.OnYChangedFromScreen(relativeMovement.y / 100)
			UIEventHandle.OnXchangedFromScreen(relativeMovement.x / 100)
		return
		
	if (Unfocus):
		if (FocusingShipCD > 0):
			return
		FocusedShip = null
	
	
	
	var extent = get_viewport_rect().size / 2 / zoom.x
	
	var maxposY : Vector2 = Vector2(1000 - extent.y, WorldBounds.y - 1000 + extent.y)
	var maxposX : Vector2 = Vector2(extent.x - 500, ((WorldBounds.x + 1000) - extent.x) + 500)
	#maxposY += Vector2(WorldSpawnOffset.y, WorldSpawnOffset.y)
	#maxposX += Vector2(WorldSpawnOffset.x, WorldSpawnOffset.x)
	
	var rel = relativeMovement / zoom
	var newpos = Vector2(clamp(position.x - rel.x, maxposX.x, maxposX.y) ,clamp(position.y - rel.y, maxposY.y, maxposY.x) )
	
	if (newpos == position):
		return
	
	var actualmovement = newpos - position
	
	if (FromSelf):
		UIEventHandle.OnYChangedFromScreen(actualmovement.y / 100)
		UIEventHandle.OnXchangedFromScreen(actualmovement.x / 100)
	
	if (FrameTween != null):
		FrameTween.kill()
	position = newpos
	Grid.UpdateOffset(position)
	
	CloudMat.set_shader_parameter("Camera_Offset", global_position / 1500)
	GroundMat.set_shader_parameter("offset", (global_position / Ground.size.x))
	heightMat.set_shader_parameter("offset",( global_position / 11000))
#Ground2.UpdateCamPos(global_position / 100)
	GroundMap.ChangeOffset((global_position / GroundMap.size))
	WeatherMan.UpdateCameraOffset((global_position / WeatherMan.size))
	
	get_tree().call_group("CameraPositionAffected", "UpdateCameraPosition", position)
	#$"CanvasLayer/3dTerrain".UpdateCamPos(global_position, 0, 0)

#var CloudTime = 0.0
var CloudOffset = Vector2.ZERO

func _physics_process(delta: float) -> void:
	#if (World.WORLDST != World.WORLDSTATE.NORMAL):
		#return
		
	if (!SimulationManager.IsPaused()):
		#CloudTime += delta * SimulationManager.SimSpeed()
		#CloudMat.set_shader_parameter("custom_time", CloudTime)
		CloudOffset += WeatherMan.WindDirection * (SimulationManager.SimSpeed() / 10000)
		cloudNoise.offset.z += delta * SimulationManager.SimSpeed() / 10
		RenderingServer.global_shader_parameter_set("Cloud_Offset", CloudOffset)
		var mat : ParticleProcessMaterial = $GPUParticles2D.process_material
		mat.direction = Vector3(WeatherMan.WindDirection.x, WeatherMan.WindDirection.y, 0)
		mat.initial_velocity_min = (WeatherMan.WindSpeed / WeatherManage.MAX_WIND_SPEED) * 2000 #Range it from 0 to 2
		mat.initial_velocity_max = (WeatherMan.WindSpeed / WeatherManage.MAX_WIND_SPEED) * 2000 #Range it from 0 to 2
		#NoiseNormalTexture.noise.fractal_lacunarity = clamp(NoiseNormalTexture.noise.fractal_lacunarity + (randf_range(-0.001,0.001) * SimulationManager.SimSpeed()), 1, 2)
		#CloudMat.set_shader_parameter("fractal_lacunarity", clamp(l + randf_range(-0.01,0.01), 1,2))
	
	FocusingShipCD = max(0, FocusingShipCD - delta)
	if (FocusedShip != null):
		var pos = (global_position - FocusedShip.global_position) * delta * zoom.x * 10
		UpdateCameraPos(pos, false, true)
		
		#ForceCamPosition(FocusedShip.global_position)
	if (!GridShowing):
		var light = WeatherManage.GetLightAmm()
		CloudMat.set_shader_parameter("Light", light)
		GroundMat.set_shader_parameter("Light", light)
	
	if (CommandLine.Typing):
		return
	
	if (MapMarkerEditor.WritingText):
		return
	
	var rel : Vector2
	if (Input.is_action_pressed("MapDown")):
		rel.y -= 10
	if (Input.is_action_pressed("MapUp")):
		rel.y += 10
	if (Input.is_action_pressed("MapRight")):
		rel.x -= 10
	if (Input.is_action_pressed("MapLeft")):
		rel.x += 10
	
	if (Input.is_action_pressed("ZoomIn")):
		_HANDLE_ZOOM(0.1)
	else: if (Input.is_action_pressed("ZoomOut")):
		_HANDLE_ZOOM(-0.1)
		
	if (rel != Vector2.ZERO):
		UpdateCameraPos(rel)
	
	

var FrameTween : Tween

func FrameCamToPlayer():
	var plShip = get_tree().get_nodes_in_group("PlayerShips")[0]
	var plpos = plShip.global_position
	FrameCamToPos(plpos, 6, false)

func FrameCamToPos(pos : Vector2, OverrideTime : float = 1, Unzoom : bool = true) -> void:
	if (FrameTween != null):
		FrameTween.kill()

	FocusedShip = null
	FrameTween = create_tween()
	FrameTween.set_trans(Tween.TRANS_QUAD)
	FrameTween.set_ease(Tween.EASE_OUT)
	FrameTween.tween_method(ForceCamPosition, global_position, pos, OverrideTime)
	
	if (Unzoom):
		ForceZoomOut()

func FrameCamToShip(Ship : MapShip, _OverrideTime : float = 1, _Unzoom : bool = true) -> void:
	if (FrameTween != null):
		FrameTween.kill()
	FocusedShip = Ship
	FocusingShipCD = 0.2


func ForceCamPosition(Pos : Vector2) -> void:
	var extent = get_viewport_rect().size / 2 / zoom.x
	
	var maxposY : Vector2 = Vector2(3000 - extent.y, WorldBounds.y - 3000 + extent.y)
	var maxposX : Vector2 = Vector2(-(- extent.x) - 1000, ((WorldBounds.x + 3000) - extent.x) + 1000)
	#maxposY += Vector2(WorldSpawnOffset.y, WorldSpawnOffset.y)
	#maxposX += Vector2(WorldSpawnOffset.x, WorldSpawnOffset.x)
	
	var newpos = Vector2(clamp(Pos.x, maxposX.x, maxposX.y) ,clamp(Pos.y, maxposY.y, maxposY.x) )
	var relativeMovement = newpos - global_position

	UIEventHandle.OnYChangedFromScreen(relativeMovement.y / 100)
	UIEventHandle.OnXchangedFromScreen(relativeMovement.x / 100)
	position = newpos
	CloudMat.set_shader_parameter("Camera_Offset", newpos / 1500)
	GroundMat.set_shader_parameter("offset", (newpos / Ground.size.x))
	heightMat.set_shader_parameter("offset",( newpos / 9000))
	#Ground2.UpdateCamPos(newpos / 9000)
	GroundMap.ChangeOffset((newpos / GroundMap.size))
	WeatherMan.UpdateCameraOffset((newpos / WeatherMan.size))
	Grid.UpdateOffset(newpos)
	
	get_tree().call_group("CameraPositionAffected", "UpdateCameraPosition", newpos)
