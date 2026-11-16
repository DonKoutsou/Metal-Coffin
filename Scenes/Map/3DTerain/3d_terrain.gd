@tool
extends SubViewportContainer

class_name DTerain

@export var terain : MeshInstance3D
@export var cam : Camera3D
@export var offset : Vector2
@export var townScene : PackedScene

static var instance : DTerain

var storedSteer : Vector2 = Vector2.ZERO

var townPosition : PackedVector3Array

func _ready() -> void:
	instance = self

func _physics_process(delta: float) -> void:
	var movedY = storedSteer.x * delta * 4
	var movedX = storedSteer.y * delta * 4
	cam.rotation.y = wrapf(cam.rotation.y + (movedY), -PI, PI)
	cam.rotation.x = clamp(cam.rotation.x + (movedX), -PI/2, 0)
	storedSteer.x -= movedY
	storedSteer.y -= movedX
	
func RotCam(rot : Vector2) -> void:
	storedSteer += Vector2(rot.x * 0.002, rot.y * 0.0015)
	#cam.rotation.y = wrapf(cam.rotation.y + (rot.x * 0.002), -PI, PI)
	#cam.rotation.x = clamp(cam.rotation.x + (rot.y * 0.0015), -PI/2, 0)

func ChangeWindRotation(rot : float) -> void:
	$SubViewport/CamPivor/WindRotPivot.rotation.y = -(rot - (PI/2.0)) + PI
	
	var rainmat : ParticleProcessMaterial = $SubViewport/CamPivor/GPUParticles3D3.process_material
	var dir = Vector2.from_angle(rot)
	rainmat.direction = Vector3(dir.x, -1, dir.y)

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
	var norm = (H + 500) / 8000.0
	$SubViewport/CamPivor/CamRotPivot.rotation.y = -(rot - (PI/2.0)) + PI
	$SubViewport/CamPivor.position.y = norm * 100.0
	var p =(pos / 9000)
	#print(p)
	GetTerainMat().set_shader_parameter("offset", p)
	#cam.position.z = pos.y / 100.0
	#cam.position.x = pos.x / 100.0

func GetTerainMat() -> ShaderMaterial:
	return terain.get_surface_override_material(0)
