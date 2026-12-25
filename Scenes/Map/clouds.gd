extends ColorRect

class_name Cloud

@export var CloudGradient : Gradient

var CloudMad : ShaderMaterial
var ShadowMat : ShaderMaterial

func _physics_process(_delta: float) -> void:
	var pos = global_position + size/2
	AdjustCloudCoverage(WeatherManage.StormValueInPosition(pos))

func SetCamOffset(offset : Vector2) -> void:
	CloudMad.set_shader_parameter("Camera_Offset", offset / 600)
	ShadowMat.set_shader_parameter("Camera_Offset", offset / 600)

func SetLight(l : float) -> void:
	CloudMad.set_shader_parameter("Light", l)
	ShadowMat.set_shader_parameter("Light", l)

#coverage is normalised float from 0 to 1
func AdjustCloudCoverage(Coverage : float) -> void:
	var mapped = Helper.mapf(Coverage, 0, 1, 0.55, 1)
	var cov = Helper.mapvalue(mapped, CloudGradient.get_offset(2), CloudGradient.get_offset(0))
	CloudGradient.set_offset(1 ,cov)
	#CloudMad.set_shader_parameter("density", Coverage * 3)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	CloudMad = material
	ShadowMat = get_child(0).material
