extends SubViewportContainer

class_name Tavern

signal RecShop
signal Arcade

func _on_button_pressed() -> void:
	$SubViewport/Camera2D.make_current()
	RecShop.emit()
	queue_free()

func _on_button_2_pressed() -> void:
	Arcade.emit()
	queue_free()

func _on_button_3_pressed() -> void:
	queue_free()

func _physics_process(_delta: float) -> void:
	var midpoint = $SubViewport/PanelContainer.position + ($SubViewport/PanelContainer.size / 2)
	
	var Mousepos = get_viewport().get_mouse_position()
	var vpSize = get_viewport().get_visible_rect().size.x
	
	var minX = $SubViewport/PanelContainer.position.x
	var maxX = $SubViewport/PanelContainer.position.x + $SubViewport/PanelContainer.size.x - vpSize
	
	var Dist = max(0, midpoint.distance_squared_to(Mousepos) - 50000)
	var MovementMagnitude = midpoint.direction_to(Mousepos) * Dist

	var NewX = clamp($SubViewport/Camera2D.position.x + MovementMagnitude.x / 5000, minX, maxX)
	#if ($Camera2D.global_position != Vector2(NewX, NewY)):
		
	$SubViewport/Camera2D.position = Vector2(NewX, 0)
