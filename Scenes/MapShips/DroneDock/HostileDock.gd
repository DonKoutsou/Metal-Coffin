extends BaseDock
class_name HostileDroneDock

func DroneDischarged(Dr : MapShip):
	if (DockedShips.has(Dr)):
		DockedShips.erase(Dr)
	Dr.queue_free()

func TrySetDockPath(RemoteT : RemoteTransform2D, Ship : MapShip):
	if (!Ship.Spawned):
		await  Ship.ShipSpawned
	super(RemoteT, Ship)

func LaunchShip(Ship : HostileShip) -> void:
	UndockShip(Ship)
	Ship.global_position = global_position

func DockShip(ship : MapShip):
	DockedShips.append(ship)

	var Command = get_parent() as MapShip
	ship.Command = Command

	var docks = $DroneSpots.get_children()

	var pos : Vector2
	var Offset = 2
	for g in docks.size() + 1:
		if (Helper.is_even(g)):
			pos = Vector2(-Offset, -Offset)
		else:
			pos = Vector2(-Offset, Offset)
			Offset += 2

	var trans = RemoteTransform2D.new()
	trans.update_rotation = false
	$DroneSpots.add_child(trans)
	trans.position = pos
	
	ship.ForceSteer(get_parent().rotation)
	
	if (ship.is_inside_tree()):
		ship.SetShipPosition(trans.global_position)
		trans.remote_path = ship.get_path()
	else:
		call_deferred("TrySetDockPath", trans, ship)

	ship.ToggleDocked(true)
	
	ship.OnShipDestroyed.connect(DroneDischarged)
	ship.SonarRangeChanged.connect(OnSonarRangeChanged)
	ship.ElintRangeChanged.connect(OnElintRangeChanged)

	ship.Altitude = Command.Altitude

	if (Command.GetShipSpeed() > 0):
		Command.AccelerationChanged(Command.GetShipSpeed() / Command.GetShipMaxSpeed())

	if (Command.CurrentPort != null and Command.CurrentPort != ship.CurrentPort):
		ship.SetCurrentPort(Command.CurrentPort)
		Command.CurrentPort.OnSpotAproached(ship)
