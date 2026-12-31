extends Line2D

class_name MapMarkerLine

var StartingPos : Vector2
var LineLeangth : float = 0
var w : float = 2
#var a : float = 0

func UpdateLine(Pos : Vector2, CamZoom : float) -> void:
	#global_position = StartingPos
	set_point_position(1, Pos)
	LineLeangth = Vector2(0,0).distance_to(get_point_position(1))
	$Label.text = "{0} km\n{1}°".format([roundi(LineLeangth / CamZoom), roundi(rad_to_deg(Vector2.ZERO.angle_to_point(Pos.rotated(deg_to_rad(-90)))) + 180)])
	CenterText()
	$Label.pivot_offset = $Label.size / 2

func _enter_tree() -> void:
	call_deferred("CenterText")
	
func CenterText() -> void:
	var MiddlePos = get_point_position(0) + (get_point_position(1) / 2)
	$Label.position = MiddlePos - ($Label.size / 2)

func UpdateCameraZoom(NewZoom : float) -> void:
	width = 1 / (NewZoom)
	w = 1 / (NewZoom)
	$Label.scale = Vector2(1 / (NewZoom), 1 / (NewZoom))
	visible = NewZoom < ShipCamera.ZoomSwitchStage
#	a = max(ShipCamera.MaxZoom - NewZoom, 0.1)
#	modulate.a = m
	queue_redraw()

func GetSaveData() -> SD_MapMarkerLine:
	var saveData = SD_MapMarkerLine.new()
	saveData.pos = position
	for g in get_point_count():
		saveData.Pointpos.append(get_point_position(g))
	saveData.LineLeangth = LineLeangth
	return saveData

func LoadData(Data : SD_MapMarkerLine):
	position = Data.pos
	for g in Data.Pointpos:
		add_point(g)
	LineLeangth = Data.LineLeangth
	$Label.text = var_to_str(roundi(LineLeangth)) + " km"
	var MiddlePos = get_point_position(0) + (get_point_position(1) / 2)
	$Label.position = MiddlePos - ($Label.size / 2)
	$Label.pivot_offset = $Label.size / 2
	add_to_group("ZoomAffected")

func _draw() -> void:
	draw_circle(points[0], points[0].distance_to(points[1]), default_color, false, w)
