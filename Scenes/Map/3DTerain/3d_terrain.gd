extends SubViewportContainer

class_name DTerain

@export var terain : MeshInstance3D
@export var cam : Camera3D
@export var offset : Vector2
@export var townScene : PackedScene
@export var compassBody : MeshInstance3D
@export var compassNeedle : MeshInstance3D
@export var dirLight : DirectionalLight3D
@export var env : Environment
@export var spotLight : SpotLight3D
@export var camRotationPivot : Node3D
@export var camPivot : Node3D
@export var windRotationPivot : Node3D
@export var UIM : TriDUiMan

@export var mats : Array[ShaderMaterial]

static var instance : DTerain

var storedSteer : Vector2 = Vector2.ZERO

var townPosition : Dictionary[Vector2, TownData]

var spawnedTowns : Dictionary[Vector2, Node3D]
var shipRot : float

var paths : Array[Array]
var spawnedPaths : Dictionary[Array, MapRoad]
var pathlabels : Array[Label]

func _ready() -> void:
	instance = self

static func Get3DCam() -> Camera3D:
	return instance.cam

func _physics_process(delta: float) -> void:
	terain.position = Vector3(snapped(camPivot.position.x - 450, 900 / 100.0),0,snapped(camPivot.position.z - 450, 900 / 100.0))
	
	var movedY = storedSteer.x * delta * 4
	var movedX = storedSteer.y * delta * 4
	cam.rotation.y = wrapf(cam.rotation.y + (movedY), -PI, PI)
	cam.rotation.x = clamp(cam.rotation.x + (movedX), -PI/2, 0)
	storedSteer.x -= movedY
	storedSteer.y -= movedX
	$SubViewport/CamPivor/CamRotPivot/ShipBody.global_rotation.y = -(shipRot - (PI/2.0))
	compassBody.global_rotation = Vector3.ZERO
	compassBody.global_rotation.y = -(shipRot - (PI/2.0)) + PI
	compassNeedle.global_rotation.y = 0
	
	var l = WeatherManage.GetLightAmm()
	var mappedLight = Helper.mapf(l, 0.6, 1, 0.4, 0.9)
	var col = Color(0.51, 0.478, 0.384) * mappedLight
	dirLight.light_color = col
	env.fog_light_color = col
	env.background_color = col
	env.ambient_light_color = col
	spotLight.visible = l < 0.75
	
func RotCam(rot : Vector2) -> void:
	storedSteer += Vector2(rot.x * 0.002, rot.y * 0.0015)
	#cam.rotation.y = wrapf(cam.rotation.y + (rot.x * 0.002), -PI, PI)
	#cam.rotation.x = clamp(cam.rotation.x + (rot.y * 0.0015), -PI/2, 0)

func ChangeWindRotation(rot : float) -> void:
	windRotationPivot.rotation.y = -(rot - (PI/2.0)) + PI
	
	var rainmat : ParticleProcessMaterial = $SubViewport/CamPivor/GPUParticles3D3.process_material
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
	var mat : ParticleProcessMaterial = $SubViewport/CamPivor/WindRotPivot/GPUParticles3D.process_material
	mat.initial_velocity_min = speed * 4 - 10
	mat.initial_velocity_max = speed * 4 + 10
	
	var mat2 : ParticleProcessMaterial = $SubViewport/CamPivor/WindRotPivot/GPUParticles3D2.process_material
	mat2.initial_velocity_min = speed - 10
	mat2.initial_velocity_max = speed + 10

func ChangeRainAmm(amm : float) -> void:
	$SubViewport/CamPivor/GPUParticles3D3.amount_ratio = amm

func UpdateZoom(z : float) -> void:
	cam.fov = clamp(cam.fov - (z * 10), 10, 75)
	#print(cam.rotation)
	
func UpdateCamPos(pos : Vector2, H : float, rot : float) -> void:
	#print(pos)
	#$SubViewport/CamPivor.rotation.y = -(rot - (PI/2.0)) + PI
	var norm = (H) / 8000.0
	#camRotationPivot.rotation.y = -(rot - (PI/2.0)) + PI
	camPivot.position.y = norm * 100.0
	camPivot.position.z = (pos.y + 450) / 4.5 + 900
	camPivot.position.x = (pos.x + 450) / 4.5 + 900
	#var p =(pos / 9000)
	#print(p)
	#GetTerainMat().set_shader_parameter("offset", p)
	shipRot = rot
	
	var newCenter = terain.position + Vector3(450, 0, 450)
	
	for g in range(spawnedTowns.size() - 1, -1, -1):
		var townLoc = spawnedTowns.keys()[g]
		var town = spawnedTowns[townLoc]
		if (townLoc.distance_to(pos) > 2500):
			town.queue_free()
			spawnedTowns.erase(townLoc)
			UIM.RemoveTown(town.global_position)
	
	var newPos = Vector3(pos.x + 450, 0, pos.y + 450) / 4.5 + Vector3(900, 0, 900)
	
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
			$SubViewport.add_child(mapPath)
			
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
		if (g.distance_to(pos) < 2500 and !spawnedTowns.has(g)):
			var newTown : TriDTown = townScene.instantiate()
			newTown.position = Vector3(g.x + 450, 0, g.y + 450) / 4.5 + Vector3(900, (TopographyMap.GetAltitudeAtGlobalPosition(g) / 8000.0)  * 100.0, 900)
			$SubViewport.add_child(newTown)
			
			spawnedTowns[g] = newTown
			newTown.SetPop(townPosition[g].pop)
			UIM.AddTown(newTown.position ,townPosition[g].townName)

func ToTriD(pos : Vector2) -> Vector3:
	return Vector3(pos[0] + 450, 0, pos[1] + 450) / 4.5 + Vector3(900, 0, 900)
	
func AddTown(pos : Vector2, townName : String, pop : float) -> void:
	var newData = TownData.new()
	newData.pop = pop
	newData.townName = townName
	townPosition[pos] = newData
	

func ConfigurePathTexture(tx : ImageTexture) -> void:
	for g in mats:
		g.set_shader_parameter("pathMap", tx)

func AddPath(pathPoints : Array) -> void:
	if (pathPoints[0] == pathPoints[1]):
		return
	paths.append(pathPoints)

func GetTerainMat() -> ShaderMaterial:
	return terain.get_surface_override_material(0)
