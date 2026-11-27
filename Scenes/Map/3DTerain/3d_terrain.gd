@tool
extends Node3D

class_name DTerain

@export var terain : MeshInstance3D
@export var cam : Camera3D
@export var offset : Vector2
@export var townScene : PackedScene
@export var compassBody : MeshInstance3D
@export var compassNeedle : MeshInstance3D
@export var sunLight : DirectionalLight3D
@export var MoonLight : DirectionalLight3D
@export var env : Environment
@export var spotLight : SpotLight3D
@export var camRotationPivot : Node3D
@export var camPivot : Node3D
@export var windRotationPivot : Node3D
@export var UIM : TriDUiMan
@export var TopoColor : Color
@export var ControllerEvH : ShipControllerEventHandler

@export var curTime : float :
	set(value):
		curTime = wrapf(value, 0, 24)

static var instance : DTerain

var storedSteer : Vector2 = Vector2.ZERO

var townPosition : Dictionary[Vector2, TownData]

var spawnedTowns : Dictionary[Vector2, Node3D]
var shipRot : float

var paths : Array[Array]
var spawnedPaths : Dictionary[Array, MapRoad]
var pathlabels : Array[Label]
var isTopo : bool

var terainSize = Vector2(1800, 1800)
var terainRes = Vector2(1000,1000)

var zoom : float = 45
var lastLightStage : float = 0

func _ready() -> void:
	instance = self
	SimulationManager.GetInstance().SpeedChanged.connect(SimulationSpeedChanged)
	UpdateZoom(0)
	sunLight.rotation.y = PI / 2.0
	MoonLight.rotation.y = PI / 2.0

func ToggleHeadLight():
	spotLight.visible = !spotLight.visible

static func Get3DCam() -> Camera3D:
	return instance.cam

func SetTerainSize(newSize : Vector2) -> void:
	terainSize = newSize
	GetTerainShape().size = terainSize
	GetTerainShape().center_offset = Vector3(terainSize.x / 2.0, 0, terainSize.y / 2.0)

func ToggleSimulation(t : bool) -> void:
	if (!t):
		$CamPivor/WindRotPivot/GPUParticles3D.speed_scale = SimulationManager.SimSpeed() * 5.0
		$CamPivor/WindRotPivot/GPUParticles3D2.speed_scale = SimulationManager.SimSpeed() * 5.0
		$CamPivor/GPUParticles3D3.speed_scale = SimulationManager.SimSpeed() * 5.0
	else:
		$CamPivor/WindRotPivot/GPUParticles3D.speed_scale = 0
		$CamPivor/WindRotPivot/GPUParticles3D2.speed_scale = 0
		$CamPivor/GPUParticles3D3.speed_scale = 0

func SimulationSpeedChanged(_t : bool) -> void:
	if (SimulationManager.IsPaused()):
		return
	$CamPivor/WindRotPivot/GPUParticles3D.speed_scale = SimulationManager.SimSpeed() * 5.0
	$CamPivor/WindRotPivot/GPUParticles3D2.speed_scale = SimulationManager.SimSpeed() * 5.0
	$CamPivor/GPUParticles3D3.speed_scale = SimulationManager.SimSpeed() * 5.0

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton):
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			var wPos = get_mouse_world_position()
			var twoDW = ToTwoD(wPos)
			if (Input.is_action_pressed("Cnt")):
				ControllerEvH.OnTargetPositionAdded(twoDW)
				PopUpManager.GetInstance().DoFadeNotif("Updating Course")
			else:
				ControllerEvH.OnTargetPositionPicked(twoDW)
				PopUpManager.GetInstance().DoFadeNotif("Updating Course")

func get_mouse_world_position() -> Vector3:
	var mouse = get_viewport().get_mouse_position()

	var origin = cam.project_ray_origin(mouse)
	var direction = cam.project_ray_normal(mouse)

	var max_distance = 10000.0
	var step = 10.0

	var distance = 0.0

	while distance < max_distance:
		var pos = origin + direction * distance

		var height = ((TopographyMap.GetAltitudeAtGlobalPosition(Vector2(pos.x, pos.z)) + 500) / STAT_CONST.MAX_ALT) * 100.0

		if pos.y <= height:
			return Vector3(pos.x, height, pos.z)

		distance += step

	return Vector3.INF

func _physics_process(delta: float) -> void:
	if (Engine.is_editor_hint()):
		
		camPivot.global_position = EditorInterface.get_editor_viewport_3d().get_camera_3d().global_position * Vector3(1,0,1)
		
	terain.position = Vector3(snapped(camPivot.position.x - terainSize.x / 2.0, terainSize.x / terainRes.x),0,snapped(camPivot.position.z - terainSize.y / 2.0, terainSize.y / terainRes.y))
	
	var movedY = storedSteer.x * delta * 4
	var movedX = storedSteer.y * delta * 4
	cam.rotation.y = wrapf(cam.rotation.y + (movedY), -PI, PI)
	cam.rotation.x = clamp(cam.rotation.x + (movedX), -PI/2, 0)
	storedSteer.x -= movedY
	storedSteer.y -= movedX
	$CamPivor/CamRotPivot/ShipBody.global_rotation.y = -(shipRot - (PI/2.0))
	compassBody.global_rotation = Vector3.ZERO
	compassBody.global_rotation.y = -(shipRot - (PI/2.0)) + PI
	compassNeedle.global_rotation.y = 0
	
	
	if (isTopo):
		env.background_color = TopoColor
		env.ambient_light_color = Color(1,1,1)
		sunLight.light_color = Color(1,1,1)
		sunLight.rotation.x = PI
		MoonLight.rotation.x = -PI
		spotLight.visible = false
		env.fog_light_color = Color(1,1,1)
	else:
		var l : float = 0
		var t : float = 0
		if (Engine.is_editor_hint()):
			var lightCurve : Curve = load("res://Scenes/Map/WeatherMan/LightCurve.tres")
			t = wrapf(curTime + 5, 0, 24)
			l = lightCurve.sample(curTime)
		else:
			l = WeatherManage.GetLightAmm()
			t = wrapf(Clock.GetHours() + 5, 0, 24)

		var mappedLight = Helper.mapf(l, 0.6, 1, 0.4, 0.9)
		var col = Color(0.59, 0.543, 0.401, 1.0) * Color(mappedLight, mappedLight, max(0.53 , mappedLight), 1.0)
		var sky : ShaderMaterial = env.sky.sky_material
		sky.set_shader_parameter("sky_top_color", col)
		sky.set_shader_parameter("sky_horizon_color", col * Color(0.8, 0.8, 0.8, 1.0))
		sky.set_shader_parameter("ground_horizon_color", col * Color(0.8, 0.8, 0.8, 1.0))
		sky.set_shader_parameter("ground_bottom_color", col)
		sky.set_shader_parameter("cloud_dark", lerpf(-0.4, 0.2, l))
		env.fog_light_color = col
		
		RenderingServer.global_shader_parameter_set("FADE_DISTANCE_START", lerpf(0, 400, l))
		RenderingServer.global_shader_parameter_set("FADE_DISTANCE_END", lerpf(0, 900, l))

		var sunRot = Helper.mapf(t, 0, 24, PI,  -PI)
		var moonRot = wrapf(sunRot + PI, -PI, PI)
		#$DirectionalLight3D.rotation.y = PI / 2
		#$DirectionalLight3D2.rotation.y = PI / 2
		sunLight.rotation.x = sunRot
		sunLight.visible = sunRot < deg_to_rad(20) or sunRot > deg_to_rad(160)
		MoonLight.rotation.x = moonRot
		MoonLight.visible = moonRot < deg_to_rad(20) or moonRot > deg_to_rad(160)
		sunLight.light_color = Color(min(1, col.r * 1.2), min(1, col.g * 1.1), col.b)
		MoonLight.light_color = Color(col.r, col.g, min(1, col.b * 1.05))
		#sky.energy_multiplier = mappedLight
		#dirLight.light_color = col
		
		#env.background_color = col
		#env.ambient_light_color = col
		
		if (l > 0.9 and lastLightStage < 0.9):
			spotLight.visible = false
		else: if (l < 0.75 and lastLightStage > 0.75):
			spotLight.visible = true
			
		lastLightStage = l
	
func RotCam(rot : Vector2) -> void:
	storedSteer += Vector2(rot.x * 0.002, rot.y * 0.0015)
	#cam.rotation.y = wrapf(cam.rotation.y + (rot.x * 0.002), -PI, PI)
	#cam.rotation.x = clamp(cam.rotation.x + (rot.y * 0.0015), -PI/2, 0)

func ToggleTopographicalView(t : bool) -> void:
	Ingame_UIManager.GetInstance().Glitch()
	#var mat : ShaderMaterial = material
	if (t):
		#SetTerainSize(Vector2(1800, 1800))
		env.background_mode = Environment.BG_COLOR
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		#mat.set_shader_parameter("Transparency", 0)
	else:
		#SetTerainSize(Vector2(900, 900))
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		#mat.set_shader_parameter("Transparency", -0.165)
	RenderingServer.global_shader_parameter_set("TriDTopography", t)
	$CamPivor/CamRotPivot/Camera3D/MeshInstance3D2.visible = !t
	$CamPivor/WindRotPivot/GPUParticles3D.visible = !t
	$CamPivor/WindRotPivot/GPUParticles3D2.visible = !t
	$CamPivor/GPUParticles3D3.visible = !t
	env.fog_enabled = !t
	isTopo = t

func ChangeWindRotation(rot : float) -> void:
	windRotationPivot.rotation.y = -(rot - (PI/2.0)) + PI
	
	var rainmat : ParticleProcessMaterial = $CamPivor/GPUParticles3D3.process_material
	var dir = Vector2.from_angle(rot)
	rainmat.direction = Vector3(dir.x, -1, dir.y)

func GetDistanceToPath(pos : Vector3, path : Array) -> float:
	var shortestDist : float = INF
	var points : PackedInt32Array = [0, path.size() - 1, roundi((path.size() - 1) / 2.0)]
	for point in points:
		var dist = pos.distance_squared_to(ToTriD(path[point]))
		if (dist < shortestDist):
			shortestDist = dist
	return shortestDist

func ChangeWindSpeed(speed : float) -> void:
	var mat : ParticleProcessMaterial = $CamPivor/WindRotPivot/GPUParticles3D.process_material
	mat.initial_velocity_min = speed * 4 - 10
	mat.initial_velocity_max = speed * 4 + 10
	
	var mat2 : ParticleProcessMaterial = $CamPivor/WindRotPivot/GPUParticles3D2.process_material
	mat2.initial_velocity_min = speed - 10
	mat2.initial_velocity_max = speed + 10

func ChangeRainAmm(amm : float) -> void:
	$CamPivor/GPUParticles3D3.amount_ratio = amm

func UpdateZoom(z : float) -> void:
	zoom = clamp(zoom * (1 - z), 10, 75)
	cam.fov = zoom
	get_tree().call_group("ZoomAffected3D", "UpdateTriDCameraZoom", zoom)
	#print(cam.rotation)
	
func UpdateCamPos(pos : Vector2, H : float, rot : float) -> void:
	#print(pos)
	#$SubViewport/CamPivor.rotation.y = -(rot - (PI/2.0)) + PI
	var norm = (H + 500) / 8000.0
	#camRotationPivot.rotation.y = -(rot - (PI/2.0)) + PI
	camPivot.position.y = norm * 100.0
	camPivot.position.z = (pos.y) / 4.5
	camPivot.position.x = (pos.x) / 4.5
	#var p =(pos / 9000)
	#print(p)
	#GetTerainMat().set_shader_parameter("offset", p)
	shipRot = rot

	for g in range(spawnedTowns.size() - 1, -1, -1):
		var townLoc : Vector2 = spawnedTowns.keys()[g]
		var town = spawnedTowns[townLoc]
		if (townLoc.distance_squared_to(pos) > 25000000):
			town.queue_free()
			spawnedTowns.erase(townLoc)
			UIM.RemoveTown(town.global_position)
	
	var newPos = Vector3(pos.x, 0, pos.y) / 4.5
	
	for g in range(spawnedPaths.size() - 1, -1, -1):
		var key = spawnedPaths.keys()[g]
		var path = spawnedPaths[key]
		var d = path.get_dist(newPos)
		if (d > 1500 * 1500):
			spawnedPaths.erase(key)
			path.queue_free()
	
	
	for path in paths:
		if (spawnedPaths.has(path)):
			continue
		var dist = GetDistanceToPath(newPos, path)
		if (dist < 1500 * 1500):
			var mapPath = MapRoad.new()
			add_child(mapPath)
			
			var originalPos = ToTriD(path[0])
			mapPath.position = originalPos - Vector3(0, 0.1, 0)
			
			var curve : Curve3D = Curve3D.new()
			for point in path:
				var p = ToTriD(point) - originalPos
				curve.add_point(p)
				
			mapPath.curve = curve
			mapPath.generate_mesh()
			spawnedPaths[path] = mapPath
	
	for g in townPosition:
		if (g.distance_squared_to(pos) < 25000000 and !spawnedTowns.has(g)):
			var newTown : TriDTown = townScene.instantiate()
			newTown.position = Vector3(g.x, 0, g.y) / 4.5 + Vector3(0, (TopographyMap.GetAltitudeAtGlobalPosition(g) / 8000.0)  * 100.0, 0)
			add_child(newTown)
			
			spawnedTowns[g] = newTown
			newTown.SetPop(townPosition[g].pop)
			UIM.AddTown(newTown.position ,townPosition[g].townName)

func ToTriD(pos : Vector2) -> Vector3:
	return Vector3(pos[0], 0, pos[1]) / 4.5

func ToTwoD(pos: Vector3) -> Vector2:
	return Vector2(pos.x ,pos.z) * 4.5

func AddTown(pos : Vector2, townName : String, pop : float) -> void:
	var newData = TownData.new()
	newData.pop = pop
	newData.townName = townName
	townPosition[pos] = newData

func AddPath(pathPoints : Array) -> void:
	if (pathPoints[0] == pathPoints[1]):
		return
	paths.append(pathPoints)

func GetTerainMat() -> ShaderMaterial:
	return terain.get_surface_override_material(0)

func GetTerainShape() -> PlaneMesh:
	return terain.mesh
