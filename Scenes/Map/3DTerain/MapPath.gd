@tool
extends Path3D

class_name MapRoad

@export var width: float = 1.0
@export var step: float = 0.2
@export var ridge_height: float = 0.5
@export var generate: bool = false:
	set(value):
		if value:
			generate_mesh()
			
var m : MeshInstance3D

func _ready() -> void:
	m = MeshInstance3D.new()
	m.material_override = load("res://Scenes/Map/3DTerain/Path_SandMat.tres")
	add_child(m)

func get_dist(pos : Vector3) -> float:
	var shorterDist : float = INF
	
	for g in curve.point_count:
		var p = curve.get_point_position(g) + position
		var dist = p.distance_squared_to(pos)
		if (dist < shorterDist):
			shorterDist = dist
		
	return shorterDist

func generate_mesh():
	if curve == null:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
		
	var length := curve.get_baked_length()
	if length <= 0.0:
		return

	var segments := maxi(1, ceili(length / maxf(step, 0.001)))

	# Generate 3 vertices per cross-section
	for i in range(segments + 1):
		var distance := length * float(i) / segments
		var t := curve.sample_baked_with_rotation(
			distance, true, true
		)

		var center := t.origin
		var right := t.basis.x
		var up := t.basis.y

		var left_pos := center - right * width * 0.5
		var mid_pos := center + up * ridge_height
		var right_pos := center + right * width * 0.5

		st.set_uv(Vector2(0.0, distance))
		st.add_vertex(left_pos)

		st.set_uv(Vector2(0.5, distance))
		st.add_vertex(mid_pos)

		st.set_uv(Vector2(1.0, distance))
		st.add_vertex(right_pos)

	# Connect neighboring cross-sections
	for i in range(segments):
		var a := i * 3
		var b := (i + 1) * 3

		# Left slope
		st.add_index(a)
		st.add_index(b)
		st.add_index(a + 1)

		st.add_index(a + 1)
		st.add_index(b)
		st.add_index(b + 1)

		# Right slope
		st.add_index(a + 1)
		st.add_index(b + 1)
		st.add_index(a + 2)

		st.add_index(a + 2)
		st.add_index(b + 1)
		st.add_index(b + 2)

	st.generate_normals()
	m.mesh = st.commit()
