@tool
extends Control

class_name TriDUiMan

@export var MarkerScene : PackedScene
@export var FriendlyColor : Color
@export var EnemyColor : Color
@export var ConvoyColor : Color

var labels : Dictionary[Vector3, Label]
var shipMarkers : Dictionary[Node2D, ShipMarker]

#2D transform from -PI to PI
var currentViewDir : float

func _physics_process(delta: float) -> void:
	var camPos = get_viewport().get_camera_3d().global_position
	camPos.y = 0
	for g in labels.size():
		var pos = labels.keys()[g]
		var lab = labels[pos]
		if (get_viewport().get_camera_3d().is_position_behind(pos)):
			lab.visible = false
			continue
			
		var p = get_viewport().get_camera_3d().unproject_position(pos)
		
		lab.position = p - Vector2(lab.size.x / 2.0, 0)
		lab.visible = true
	
	for ship : MapShip in shipMarkers:
		#var pos = Vector3(ship.global_position.x + 450, 0, ship.global_position.y + 450) / 4.5 + Vector3(900, (ship.Altitude / 8000.0)  * 100.0, 900)
		#var p = get_viewport().get_camera_3d().unproject_position(pos)
		var marker = shipMarkers[ship]
		marker.Update3D(false, delta)

func _draw() -> void:
	var lines : PackedVector2Array
	var thickLines : PackedVector2Array
	
	var s = get_viewport_rect().size.x * 2
	var startPos = -(get_viewport_rect().size.x / 2.0)
	var normRot : float = (currentViewDir + PI) / (PI * 2)
	var currentPos = startPos + (normRot * s)
	
	var div = 4.5
	var lineAmm : int = roundi(360.0 / div)
	
	var offset = s / lineAmm
	
	var f : Font = get_theme_default_font()
	var lineStartingPos : float = 45
	var lineSize : float = 20

	for g in lineAmm:
		var pos = wrap(currentPos + (offset * g), startPos, startPos + s)
		var num = roundi(g * div)
		if (num % 45 == 0):
			thickLines.append(Vector2(pos, lineStartingPos))
			thickLines.append(Vector2(pos, lineStartingPos + lineSize))
			
			var str = Helper.AngleToDirectionShort(deg_to_rad(wrap(num - 90, 0, 360)))
			var stringSize = f.get_string_size(str, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
			
			draw_string(f, Vector2(pos + 1.0 - stringSize.x /2.0, lineStartingPos + lineSize + 15), str,HORIZONTAL_ALIGNMENT_CENTER, -1, 16, ColorManager.GetCurrentColor())
		else:
			lines.append(Vector2(pos, lineStartingPos))
			lines.append(Vector2(pos, lineStartingPos + lineSize))
				
			var str = var_to_str(num)
			var stringSize = f.get_string_size(str, HORIZONTAL_ALIGNMENT_CENTER, -1, 8)
			
			draw_string(f, Vector2(pos + 1.0 - stringSize.x /2.0, lineStartingPos + lineSize + 10), str,HORIZONTAL_ALIGNMENT_CENTER, -1, 8, ColorManager.GetCurrentColor())
		

		
	draw_multiline(thickLines, ColorManager.GetCurrentColor(), 4)
	draw_multiline(lines, ColorManager.GetCurrentColor())

func AddShip(ship : Node2D, Friend : bool, notify : bool) -> void:
	if (shipMarkers.has(ship)):
		if (ship is MapShip):
			if (!ship.Friendly() and !ship.Destroyed and notify):
				if (ship.Convoy):
					shipMarkers[ship].PlayHostileShipNotif("Convoy\nLocated")
				else:
					shipMarkers[ship].PlayHostileShipNotif("Hostile Ship\nLocated")
		return

	var marker = MarkerScene.instantiate() as ShipMarker
	marker.isTriD = true
	marker.scale = Vector2(0.8, 0.8)
	add_child(marker)
	shipMarkers[ship] = marker

	if (Friend):
		marker.modulate = FriendlyColor
	else:
		marker.modulate = EnemyColor
		#_ShipMarkers[Ships.find(Ship)].PlayHostileShipNotif()
	
	if (ship is MapShip):
		if (!ship.Friendly()):
			if (ship.Convoy):
				marker.modulate = ConvoyColor

			if (!ship.Destroyed and notify):
				marker.PlayHostileShipNotif("Hostile Ship\nLocated")
		else :
			ship.Crosswind.connect(marker.PlayCounterWindNotif)
		
	marker.Init(ship)

func RemoveShip(ship : MapShip) -> void:
	var lab = shipMarkers[ship]
	lab.queue_free()
	shipMarkers.erase(ship)

func AddTown(townPos : Vector3, townName : String) -> void:
	var newLab = Label.new()
	add_child(newLab)
	newLab.text = townName
	labels[townPos] = newLab

func RemoveTown(townPos : Vector3) -> void:
	var lab = labels[townPos]
	lab.queue_free()
	labels.erase(townPos)
