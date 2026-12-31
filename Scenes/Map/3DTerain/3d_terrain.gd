@tool
extends Node3D

class_name DTerain

@export var townScene : PackedScene
@export var ControllerEvH : ShipControllerEventHandler

@export_group("Settings")
@export var TopoColor : Color
@export var terainSize : int = 3600
@export var terainRes : int = 50
@export var terainHeight : int = 100
@export var curTime : float :
	set(value):
		curTime = wrapf(value, 0, 24)

@export_group("Nodes")
@export var terain : MeshInstance3D
@export var camRotationPivot : Node3D
@export var camPivot : Node3D
@export var windRotationPivot : Node3D
@export var UIM : TriDUiMan
@export var cam : Camera3D
@export var WorldClutter : Node3D
@export_group("Enviroment")
@export var env : Environment
@export var sunLight : DirectionalLight3D
@export var MoonLight : DirectionalLight3D
@export var spotLight : SpotLight3D

@export_group("Particles")
@export var rain_Particles : GPUParticles3D
@export var dust_Particles : GPUParticles3D
@export var dust_cloud_Particles : GPUParticles3D

@export_group("Tools")
@export_file("*.png") var terainTexture : String = ""
@export_tool_button("Create clutter map") var clutterMap = GenerateClutterData

static var instance : DTerain

var storedSteer : Vector2 = Vector2.ZERO
var shipRot : float

var townPosition : Dictionary[Vector2, TownData]
var spawnedTowns : Dictionary[Vector2, Node3D]

var paths : Array[Array]
var spawnedPaths : Dictionary[Array, MapRoad]
var isTopo : bool

var zoom : float = 45
var lastLightStage : float = 0

func GenerateClutterData() -> void:
	var body : StaticBody3D = StaticBody3D.new()
	add_child(body)
	#Create collision for each mesh
	for g : MeshInstance3D in $Node3D.get_children():
		var mesh = g.mesh
		var collision : CollisionShape3D = CollisionShape3D.new()
		collision.shape = mesh.create_trimesh_shape()
		body.add_child(collision)
		collision.global_transform = g.global_transform
	
	await get_tree().physics_frame
	var terainImg : Texture2D = load(terainTexture) 	
	var tx : Image = terainImg.get_image()
	
	if (tx.is_compressed()):
		tx.decompress()

	var dataSize : Vector2 = tx.get_size()

	for x in dataSize.x:
		for y in dataSize.y:
			var twoDPos = Vector2((float(x) / dataSize.x), -(float(y) / dataSize.y)) * TopographyMap.SIZE
			var triDPos = ToTriD(twoDPos)
			var from = triDPos + Vector3(0, terainHeight, 0)
			var to =triDPos - Vector3(0, 100, 0) 
			var rayResault = raycast_world(from, to)

			var r = tx.get_pixel(x, dataSize.y - y - 1).r
			var finCol : Color = Color(r,0,0)
			if (rayResault):
				var world_height = rayResault.get("position").y
				var height = world_height / terainHeight
				height = height * 1.4 - 0.4
				var orig_height = height * 0.5 + 0.5
				finCol = Color(r, orig_height, 0)
			#	tx.set_pixel(x, dataSize.y - y - 1, Color(r, orig_height, 0))
		
			tx.set_pixel(x, dataSize.y - y - 1, finCol)

			#Helper.DrawWrappedCircle(tx, Vector2i(x, dataSize.y - y - 1), 4, finCol, false)

	tx.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Full_Visual_Data.png")
	body.queue_free()
	#cleanup:Terain
#	body.queue_free()
	
func raycast_world(from: Vector3, to: Vector3) -> Dictionary:
	var space_state = $Node3D.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.hit_from_inside = true
	query.collide_with_bodies = true
	query.collision_mask = 0xFFFFFFF
	return space_state.intersect_ray(query)
#---------------------------------------------------
func _ready() -> void:
	instance = self
	SimulationManager.GetInstance().SpeedChanged.connect(SimulationSpeedChanged)
	UpdateZoom(0)
	sunLight.rotation.y = PI / 2.0
	MoonLight.rotation.y = PI / 2.0

#---------------------------------------------------
func ToggleHeadLight():
	spotLight.visible = !spotLight.visible

#---------------------------------------------------
static func Get3DCam() -> Camera3D:
	return instance.cam

#---------------------------------------------------
func SetTerainSize(newSize : Vector2) -> void:
	terainSize = roundi(newSize.x)
	GetTerainShape().size = Vector2(terainSize, terainSize)
	GetTerainShape().center_offset = Vector3(terainSize / 2.0, 0, terainSize / 2.0)

#---------------------------------------------------
func ToggleSimulation(t : bool) -> void:
	if (!t):
		UpdateParticleSpeed(SimulationManager.SimSpeed() * 50.0)
	else:
		UpdateParticleSpeed(0)

#---------------------------------------------------
func SimulationSpeedChanged(_t : bool) -> void:
	if (SimulationManager.IsPaused()):
		return
	UpdateParticleSpeed(SimulationManager.SimSpeed() * 50.0)

#---------------------------------------------------
func UpdateParticleSpeed(speed : float) -> void:
	rain_Particles.speed_scale = speed
	dust_Particles.speed_scale = speed
	dust_cloud_Particles.speed_scale = speed

#---------------------------------------------------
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

#---------------------------------------------------
func get_mouse_world_position() -> Vector3:
	var mouse = get_viewport().get_mouse_position()

	var origin = cam.global_position
	var direction = cam.project_ray_normal(mouse)

	var max_distance = 10000.0
	var step = 10.0

	var distance = 0.0
	while distance < max_distance:
		var pos = origin + direction * distance
		
		var height = ((TopographyMap.GetAltitudeAtGlobalPosition(ToTwoD(pos)) - 0.4) / STAT_CONST.MAX_ALT) * terainHeight

		if pos.y <= height:
			return Vector3(pos.x, height, pos.z)

		distance += step

	return Vector3.INF

#---------------------------------------------------
func _physics_process(delta: float) -> void:
	#~if OS.has_feature("debug")
	if (Engine.is_editor_hint()):	
		camPivot.global_position = EditorInterface.get_editor_viewport_3d().get_camera_3d().global_position
		RenderingServer.global_shader_parameter_set("Time", RenderingServer.global_shader_parameter_get("Time") + delta)
		RenderingServer.global_shader_parameter_set("Cloud_Offset", RenderingServer.global_shader_parameter_get("Cloud_Offset") + Vector2(delta * 0.02, delta * 0.02))
	#~endif
	var terainRes_f = float(terainRes)
	terain.position = Vector3(snapped(camPivot.position.x - terainSize / 2.0, terainSize / terainRes_f),0,snapped(camPivot.position.z - terainSize / 2.0, terainSize / terainRes_f))
	
	if (storedSteer != Vector2.ZERO):
		var movedY = storedSteer.x * delta * 4
		var movedX = storedSteer.y * delta * 4
		cam.rotation.y = wrapf(cam.rotation.y + (movedY), -PI, PI)
		cam.rotation.x = clamp(cam.rotation.x + (movedX), -PI/2, PI/8.0)
		storedSteer.x -= movedY
		storedSteer.y -= movedX
		$CamPivor/CamRotPivot/ShipBody.global_rotation.y = -(shipRot - (PI/2.0))
		UIM.UpdateViewRot(cam.rotation.y)
	
	if (isTopo):
		env.background_color = TopoColor
		env.ambient_light_color = Color(1,1,1)
		sunLight.light_color = Color(1,1,1)
		sunLight.rotation.x = PI
		MoonLight.rotation.x = -PI
		spotLight.visible = false
		env.fog_light_color = Color(1,1,1)
		RenderingServer.global_shader_parameter_set("fog_color", Color(1,1,1))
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
		var skyColor = Color(0.617, 0.867, 0.95, 1.0) * Color(mappedLight, mappedLight, mappedLight, 1.0)
		var sky : ShaderMaterial = env.sky.sky_material
		RenderingServer.global_shader_parameter_set("sky_top_color", skyColor)
		RenderingServer.global_shader_parameter_set("sky_horizon_color", col * Color(0.8, 0.8, 0.8, 1.0))
		sky.set_shader_parameter("ground_horizon_color", col * Color(0.8, 0.8, 0.8, 1.0))
		sky.set_shader_parameter("ground_bottom_color", col)
		RenderingServer.global_shader_parameter_set("cloud_dark", lerpf(-0.4, 0.2, l))
		RenderingServer.global_shader_parameter_set("cloud_light", lerpf(-0.4, 0.5, l))
		env.fog_light_color = col
		RenderingServer.global_shader_parameter_set("fog_color", col)
		if (!Engine.is_editor_hint()):
			RenderingServer.global_shader_parameter_set("FADE_DISTANCE_START", lerpf(0, 3000, l))
			RenderingServer.global_shader_parameter_set("FADE_DISTANCE_END", lerpf(0, 4000, l))

		var sunRot = Helper.mapf(t, 0, 24, PI,  -PI)
		var moonRot = wrapf(sunRot + PI, -PI, PI)
		sunLight.rotation.x = sunRot
		sunLight.light_energy = 1 if sunRot < deg_to_rad(20) or sunRot > deg_to_rad(160) else 0
		MoonLight.rotation.x = moonRot
		MoonLight.light_energy = 1 if moonRot < deg_to_rad(20) or moonRot > deg_to_rad(160) else 0
		sunLight.light_color = Color(min(1, col.r * 1.2), min(1, col.g * 1.1), col.b)
		MoonLight.light_color = Color(col.r, col.g, min(1, col.b * 1.05))
		
		if (l > 0.9 and lastLightStage < 0.9):
			spotLight.visible = false
		else: if (l < 0.75 and lastLightStage > 0.75):
			spotLight.visible = true
			
		lastLightStage = l
	
#---------------------------------------------------
func RotCam(rot : Vector2) -> void:
	storedSteer += Vector2(rot.x * 0.002, rot.y * 0.0015)

#---------------------------------------------------
#func ToggleTopographicalView(t : bool) -> void:
	#Ingame_UIManager.GetInstance().Glitch()
#
	#env.background_mode = Environment.BG_COLOR if t else Environment.BG_SKY
	#env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if t else Environment.AMBIENT_SOURCE_SKY
	#env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if t else Environment.TONE_MAPPER_AGX
	#
	#RenderingServer.global_shader_parameter_set("TriDTopography", t)
	#ToggleParticleVisibility(!t)
	#env.fog_enabled = !t
	#isTopo = t
	#WorldClutter.visible = !t
	#terain.get_child(0).visible = !t

#---------------------------------------------------
func ToggleParticleVisibility(t : bool) -> void:
	rain_Particles.visible = t
	dust_Particles.visible = t
	dust_cloud_Particles.visible = t

#---------------------------------------------------
func ChangeWindRotation(rot : float) -> void:
	var rainmat : ParticleProcessMaterial = rain_Particles.process_material
	var dir = Vector2.from_angle(rot)
	windRotationPivot.rotation.y = -(rot - (PI/2.0)) + PI
	rainmat.direction = Vector3(dir.x, -1, dir.y)

#---------------------------------------------------
func GetDistanceToPath(pos : Vector3, path : Array) -> float:
	var shortestDist : float = INF
	var points : PackedInt32Array = [0, path.size() - 1, roundi((path.size() - 1) / 2.0)]
	for point in points:
		var dist = pos.distance_squared_to(ToTriD(path[point]))
		if (dist < shortestDist):
			shortestDist = dist
	return shortestDist

#---------------------------------------------------
func ChangeWindSpeed(speed : float) -> void:
	var mat : ParticleProcessMaterial = dust_Particles.process_material
	mat.initial_velocity_min = speed * 4 - 10
	mat.initial_velocity_max = speed * 4 + 10
	
	var mat2 : ParticleProcessMaterial = dust_cloud_Particles.process_material
	mat2.initial_velocity_min = speed - 10
	mat2.initial_velocity_max = speed + 10

#---------------------------------------------------
func ChangeRainAmm(amm : float) -> void:
	rain_Particles.amount_ratio = amm

#---------------------------------------------------
func UpdateZoom(z : float) -> void:
	zoom = clamp(zoom * (1 - z), 10, 45)
	cam.fov = zoom
	get_tree().call_group("ZoomAffected3D", "UpdateTriDCameraZoom", zoom)
	
#---------------------------------------------------
func UpdateCamPos(pos : Vector2, H : float, rot : float) -> void:
	var norm = ((H + 100) / 8000.0)
	
	var sizeMod = TopographyMap.GetSizeModif()
	
	camPivot.position.y = norm * terainHeight
	camPivot.position.z = (pos.y) / sizeMod
	camPivot.position.x = (pos.x) / sizeMod
	dust_cloud_Particles.global_position.y = 0.0
	shipRot = rot

	for g in range(spawnedTowns.size() - 1, -1, -1):
		var townLoc : Vector2 = spawnedTowns.keys()[g]
		var town = spawnedTowns[townLoc]
		if (townLoc.distance_squared_to(pos) > 750000):
			town.queue_free()
			spawnedTowns.erase(townLoc)
			UIM.RemoveTown(town.global_position)
	
	var newPos = Vector3(pos.x, 0, pos.y) / sizeMod
	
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
		if (g.distance_squared_to(pos) < 750000 and !spawnedTowns.has(g)):
			var newTown : TriDTown = townScene.instantiate()
			newTown.position = Vector3(g.x, 0, g.y) / sizeMod + Vector3(0, ((TopographyMap.GetAltitudeAtGlobalPosition(g) - 0.4) / 8000.0)  * terainHeight, 0)
			add_child(newTown)
			
			spawnedTowns[g] = newTown
			newTown.SetPop(townPosition[g].pop)
			UIM.AddTown(newTown.position ,townPosition[g].townName)

#---------------------------------------------------
func ToTriD(pos : Vector2) -> Vector3:
	return Vector3(pos[0], 0, pos[1]) / TopographyMap.GetSizeModif()

#---------------------------------------------------
func ToTwoD(pos: Vector3) -> Vector2:
	return Vector2(pos.x ,pos.z) * TopographyMap.GetSizeModif()

#---------------------------------------------------
func AddTown(pos : Vector2, townName : String, pop : float) -> void:
	var newData = TownData.new()
	newData.pop = pop
	newData.townName = townName
	townPosition[pos] = newData

#---------------------------------------------------
func AddPath(pathPoints : Array) -> void:
	if (pathPoints[0] == pathPoints[1]):
		return
	paths.append(pathPoints)

#---------------------------------------------------
func GetTerainMat() -> ShaderMaterial:
	return terain.get_surface_override_material(0)

#---------------------------------------------------
func GetTerainShape() -> PlaneMesh:
	return terain.mesh
