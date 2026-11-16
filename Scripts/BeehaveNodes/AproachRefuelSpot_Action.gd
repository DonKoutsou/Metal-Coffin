@tool
extends ActionLeaf

class_name AproachRefuelSpotAction

func tick(actor: Node, _blackboard: Blackboard) -> int:
	var MainShip = actor as HostileShip
	
	#if (Ship.Docked):
		#var CommandPos = Ship.Command.global_position
		#var CommandDestinationPos = Ship.Command.RefuelSpot.global_position
		#if (CommandPos.distance_to(CommandDestinationPos) > 1):
			#return RUNNING
		#return SUCCESS
	
	var Pos = MainShip.global_position
	var SimulationSpeed = SimulationManager.SimSpeed()
	var TickRate = _blackboard.get_value("TickRate")
	var DestinationPos = MainShip.RefuelSpot.global_position
	
	if (Pos.distance_squared_to(DestinationPos) > 100):
		if (MainShip.Altitude != STAT_CONST.MAX_ALT):
			MainShip._HandleLanding(SimulationSpeed * TickRate * 0.04)
			MainShip.UpdateTargetAltitude(STAT_CONST.MAX_ALT)
			#return RUNNING
			
		for g in MainShip.GetDock().GetDockedShips():
			var Ship = g as HostileShip
			
			var dronefuel = (MainShip.GetShipSpeed() / 10 / Ship.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_EFFICIENCY)) * SimulationSpeed * TickRate
			if (Ship.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK) > dronefuel):
				Ship.Cpt.ConsumeResource(STAT_CONST.STATS.FUEL_TANK, dronefuel)
			else : if (MainShip.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK) >= dronefuel):
				MainShip.Cpt.ConsumeResource(STAT_CONST.STATS.FUEL_TANK, dronefuel)
		
		var ftoconsume = MainShip.GetShipSpeed() / 10 / MainShip.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_EFFICIENCY) * SimulationSpeed * TickRate
		if (MainShip.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK) > ftoconsume):
			MainShip.Cpt.ConsumeResource(STAT_CONST.STATS.FUEL_TANK, ftoconsume)
		else: if (MainShip.GetDock().DronesHaveFuel(ftoconsume)):
			MainShip.GetDock().SyphonFuelFromDrones(ftoconsume)
			
		MainShip.SetSpeed(MainShip.GetShipMaxSpeed())
		#var SimulationSpeed = Ship.SimulationSpeed
		var offset = MainShip.GetShipSpeedVec() * TickRate 
		MainShip.LastRecordedOffset = offset
		MainShip.global_position += offset * SimulationSpeed
		MainShip.ShipLookAt(DestinationPos)
		return RUNNING
	else: if (!MainShip.Landed()):
		MainShip.LastRecordedOffset = Vector2.ZERO
		MainShip.SetSpeed(0)
		
		MainShip._HandleLanding(SimulationSpeed * TickRate * 0.04)
		MainShip.UpdateTargetAltitude(-100)
		return RUNNING

	MainShip.LastRecordedOffset = Vector2.ZERO
	MainShip.SetSpeed(0)
		
	return SUCCESS
