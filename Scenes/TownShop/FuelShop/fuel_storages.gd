extends PanelContainer

class_name TownFuelStorages

@export var FuelPriceLabel : Label
@export var CurrentFuelLabel : Label
@export var FuelBar : ProgressBar
@export var FuelAddedBar : ProgressBar
@export var PlayerWallet : Wallet
@export var rangeLabel : Label
@export var refuelTimeLabel : Label

var FuelPricePerTon : float

var PlFuel : float = 0
var PlMaxFuel : float = 0
var PlayerBoughtFuel : float = 0

var Spot : MapSpot
var Spots : Dictionary[MapSpot, Vector2]
var Ships : Array[MapShip]

var SpentFunds : int = 0

signal FuelTransactionFinished(BoughtFuel : float)

#---------------------------------------------------
func _draw() -> void:
	#Update UI
	var fuel_range = _update_fuel_range()
	_update_refuel_time()
	
	var font = load("res://MetalEngineBase/Fonts/DOTMBold.TTF") as Font
	
	var Lines : PackedVector2Array
	
	#Draw each spot and store their connecting lines
	for g in Spots:
		if (!g.SpotType.VisibleOnStart and !g.Seen):
			continue
		for z in Spots:
			if (g.NeighboringCities.has(z.GetSpotName())):
				Lines.append(Spots[g])
				Lines.append(Spots[z])

		draw_circle(Spots[g], 2, Color(1,1,1), true) #Draw circle representing city
		
		var SpotString = g.GetSpotName()
		var textpos = Spots[g]
		textpos.y -= 10
		textpos.x -= (SpotString.length() / 2.0) * 15.0
		
		draw_string(font, textpos, SpotString, HORIZONTAL_ALIGNMENT_CENTER, -1, 16,  Color(1, 1,1))
		
		var offset = 20
		for service in g.PossibleServices:
			var icon = MapSpotCompleteInfo.SERVICE_ICONS[service]
			if (service == MapSpotCompleteInfo.SERVICES.FUEL):
				draw_texture_rect(load(icon), Rect2(Vector2(textpos.x - offset, textpos.y - 14), Vector2(16,16)), false, Color("a29752"))
			else:
				draw_texture_rect(load(icon), Rect2(Vector2(textpos.x - offset, textpos.y - 14), Vector2(16,16)), false)
			offset += 20
	
	draw_circle(get_viewport_rect().size / 2.0, fuel_range / 7.0, Color("4db3e9ff"), false, 4) #Draw fuel range
	draw_multiline(Lines, Color(1, 1, 1, 0.1), 3, true) #Draw city connecting lines

#---------------------------------------------------
func Init(BoughtFuel : float, FuelPrice : float, LandedShips : Array[MapShip], Pos : MapSpot) -> void:
	#Init values
	Spot = Pos
	Ships = LandedShips
	PlayerBoughtFuel = BoughtFuel
	FuelPricePerTon = FuelPrice
	SetFuelData(LandedShips)
	
	#Get spots that are close to us to visualise on the map
	var CenterSpot = Pos.global_position
	var SpotsInRange = MapHelper.GetSpotsCloserThan(Pos.global_position, 64000000)
	Spots[Pos] = get_viewport_rect().size / 2
	for g in SpotsInRange:
		if (g == Pos):
			continue
		var Spotpos = g.global_position - CenterSpot
		Spots[g] = (get_viewport_rect().size / 2) + (Spotpos / 5)
	
	#Update UI
	var WindAngle = WeatherManage.WindDirection.angle()
	var wd = Helper.AngleToDirectionShort(WindAngle)
	$Label.text = "Wind Dir = {0}".format([wd])
	
	
	CurrentFuelLabel.text = var_to_str(roundi(PlFuel + BoughtFuel))
	FuelBar.max_value = PlMaxFuel
	FuelAddedBar.max_value = PlMaxFuel
	FuelBar.value = min(PlFuel, PlFuel + PlayerBoughtFuel)
	FuelAddedBar.value = PlFuel + BoughtFuel
	FuelPriceLabel.text = var_to_str(FuelPricePerTon)
	
	queue_redraw()

#---------------------------------------------------
func SetFuelData(ShipsToSet : Array[MapShip]):
	for g in ShipsToSet:
		PlMaxFuel += g.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK)
		PlFuel += g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)

#---------------------------------------------------
func _update_refuel_time() -> void:
	var unsatisfiedShips : Dictionary[MapShip, float]
	for g in Ships:
		unsatisfiedShips[g] = 0.0
		
	var excessFuel : float = PlayerBoughtFuel
	while (!is_equal_approx(excessFuel, 0) and unsatisfiedShips.size() > 1):
		var deservedFuel = excessFuel / unsatisfiedShips.size()
		for g in unsatisfiedShips:
			var maxfuelcap = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_TANK)
			var currentfuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK) + unsatisfiedShips[g]
			var neededFuel = maxfuelcap - currentfuel

			if (neededFuel < deservedFuel):
				excessFuel -= neededFuel
				unsatisfiedShips.erase(g)
				break
			else:
				unsatisfiedShips[g] += deservedFuel
				excessFuel -= deservedFuel
			
	var biggestFuel = unsatisfiedShips.values()[0] + excessFuel
	var FuelPerTic = STAT_CONST.REFUEL_TICK
	if (Spot.HasFuel()):
		FuelPerTic *= 2
	
	var refuel_Time = max(0, biggestFuel / FuelPerTic / 6)
	refuelTimeLabel.text = "Refuel Time : {0}".format([Clock.MinutesToHours(refuel_Time)])

#---------------------------------------------------
func _update_fuel_range() -> float:
	var fleetsize = Ships.size()
	var total_fuel = PlayerBoughtFuel
	var inverse_ef_sum : float = 0
	
	# Group ships fuel and efficiency calculations
	for g in Ships:
		var ship_fuel = g.Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK)
		var ship_efficiency = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.FUEL_EFFICIENCY)
		var ship_weight = g.Cpt.GetStatFinalValue(STAT_CONST.STATS.WEIGHT)
		total_fuel += ship_fuel
		inverse_ef_sum += 1.0 / ((ship_efficiency / pow(ship_weight, 0.5)) * 10)
		

	var effective_efficiency = fleetsize / inverse_ef_sum
	# Calculate average efficiency for the group
	var fuel_range = total_fuel * effective_efficiency / fleetsize
	rangeLabel.text = "Fleet Range : {0}km".format([roundi(fuel_range)])
	return fuel_range
		
#---------------------------------------------------
func _update_fuel_bar(AddedFuel : float):
	if (AddedFuel * FuelPricePerTon > PlayerWallet.Funds):
		AddedFuel = PlayerWallet.Funds / FuelPricePerTon
	var NewPlFuel = PlFuel + PlayerBoughtFuel + AddedFuel
	if (NewPlFuel < 0):
		AddedFuel = 0 - (PlFuel + PlayerBoughtFuel)
		NewPlFuel = 0
	if (NewPlFuel > PlMaxFuel):
		AddedFuel = PlMaxFuel - (PlFuel + PlayerBoughtFuel)
		NewPlFuel = PlMaxFuel
		
	PlayerBoughtFuel += AddedFuel
	
	var MoneySpent = AddedFuel * FuelPricePerTon
	if (MoneySpent > 0):
		SpentFunds += roundi(AddedFuel * FuelPricePerTon)
		if (SpentFunds > 1000):
			Map.GetInstance().GetScreenUi().TownUi.DropCoins(roundi(SpentFunds / 1000.0))
			SpentFunds = 0
	else:
		SpentFunds += roundi(AddedFuel * FuelPricePerTon)
		var z = roundi(SpentFunds/1000.0)
		if (z < -1):
			Map.GetInstance().GetScreenUi().TownUi.CoinsReceived(abs(z))
			SpentFunds = 0

	PlayerWallet.AddFunds(-MoneySpent)
	if (MoneySpent > 0):
		if (!$AudioStreamPlayer.playing):
			$AudioStreamPlayer.play()
		AchievementManager.GetInstance().IncrementStatFloat("FUELAM", MoneySpent)

	FuelBar.value = min(PlFuel, PlFuel + PlayerBoughtFuel)
	FuelAddedBar.value = PlFuel + PlayerBoughtFuel
	CurrentFuelLabel.text = var_to_str(roundi(PlFuel + PlayerBoughtFuel))
	
	queue_redraw()

#---------------------------------------------------
func FuelBar_gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseMotion and Input.is_action_pressed("Click") or event is InputEventScreenDrag):
		
		var bar_width = FuelBar.size.x
		var max_value = FuelBar.max_value

		var progress_per_pixel = max_value / bar_width

		var AddedFuel = roundi(event.relative.x * progress_per_pixel)
		_update_fuel_bar(AddedFuel)

#---------------------------------------------------
func _on_leave_fuel_storage_pressed() -> void:
	FuelTransactionFinished.emit(PlayerBoughtFuel)
	queue_free()

#---------------------------------------------------
var sizeTw : Tween
func _on_progress_bar_mouse_entered() -> void:
	if (sizeTw != null):
		sizeTw.kill()
	sizeTw = create_tween()
	sizeTw.set_ease(Tween.EASE_OUT)
	sizeTw.set_trans(Tween.TRANS_BACK)
	sizeTw.tween_property(FuelBar, "offset_transform_scale", Vector2(1.05, 1.05), 0.15)

#---------------------------------------------------
func _on_progress_bar_mouse_exited() -> void:
	if (sizeTw != null):
		sizeTw.kill()
	sizeTw = create_tween()
	sizeTw.set_ease(Tween.EASE_OUT)
	sizeTw.set_trans(Tween.TRANS_BACK)
	sizeTw.tween_property(FuelBar, "offset_transform_scale", Vector2.ONE, 0.15)
