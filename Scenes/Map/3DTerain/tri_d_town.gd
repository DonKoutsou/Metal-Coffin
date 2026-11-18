extends Node3D

class_name TriDTown

func SetPop(pop : float) -> void:
	#var shape : CylinderMesh = $MeshInstance3D.mesh
	var sizething = (pop / 150000.0) as float
	$MeshInstance3D.scale.x = lerp(1, 15, sizething)
	$MeshInstance3D.scale.z = lerp(1, 15, sizething)
	$MeshInstance3D.scale.y = lerp(1, 15, sizething / 2.0)
	$MeshInstance3D.global_position.y = -0.1
