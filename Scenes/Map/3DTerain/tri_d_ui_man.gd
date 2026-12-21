@tool
extends Control

class_name TriDUiMan

@export var MarkerScene : PackedScene
@export var FriendlyColor : Color
@export var EnemyColor : Color
@export var ConvoyColor : Color

var labels : Dictionary[Vector3, Label]
var shipMarkers : Dictionary[Node2D, ShipMarker]
@onready var compass: TriDViewCompass = $Compass

#2D transform from -PI to PI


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
	
	for ship in shipMarkers:
		#var pos = Vector3(ship.global_position.x + 450, 0, ship.global_position.y + 450) / 4.5 + Vector3(900, (ship.Altitude / 8000.0)  * 100.0, 900)
		#var p = get_viewport().get_camera_3d().unproject_position(pos)
		var marker = shipMarkers[ship]
		marker.Update(marker.CurrentShip == ShipContoller.GetInstance().ControlledShip, Vector2.ZERO, delta)

func UpdateViewRot(newRot : float) -> void:
	compass.currentViewDir = newRot
	compass.queue_redraw()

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

func RemoveShip(ship : Node2D) -> void:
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
