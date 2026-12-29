extends VBoxContainer

class_name PilotInterfaceOrganiser
 

static var interfaces : PackedStringArray = []

func _ready() -> void:
	if (interfaces.is_empty()):
		for g : BasePilotScreenInterface in get_children():
			interfaces.append(g._getInterfaceName())
	else:
		for g : BasePilotScreenInterface in get_children():
			move_child(g, interfaces.find(g._getInterfaceName()))
	
	for g : BasePilotScreenInterface in get_children():
		g.Moved.connect(InterfaceMoved.bind(g))

func _exit_tree() -> void:
	interfaces.clear()
	for g : BasePilotScreenInterface in get_children():
		interfaces.append(g._getInterfaceName())

func InterfaceMoved(newHeight : float, interface : BasePilotScreenInterface) -> void:
	var myIndex = get_children().find(interface)
	#print(newHeight)
	if (newHeight < interface.global_position.y + interface.size.y / 2.0): #if mouse above panel
	#	print("trying to move above")
		for g in range(myIndex- 1, -1, -1): #go upwards in hierarchy 
			var interf = get_child(g)
			if (interf == interface):
				continue
			if (newHeight < interf.global_position.y + interf.size.y / 2.0): #if mouse heigher than panel switch them 
				move_child(interface, g)
				return
				
	else:
		#print("trying to move bellow")
		for g in range(myIndex + 1, get_child_count(), +1):
			var interf = get_child(g)
			if (interf == interface):
				continue
		#	print(interf.global_position.y)
			if (newHeight > interf.global_position.y + interf.size.y / 2.0):
				move_child(interface, g)
				return
