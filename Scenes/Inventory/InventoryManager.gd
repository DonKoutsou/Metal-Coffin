extends Control

class_name InventoryManager

@export_group("Scenes")
@export var CharInvScene : PackedScene
@export var ItemDescriptorScene : PackedScene
@export var ItemTransferScene : PackedScene
@export var ItemNotifScene : PackedScene
@export_file("*.tscn") var CaptainStatScene : String
@export_group("Nodes")
@export var CharacterPlace : Control
@export var DescriptorPlace : Control
@export var CaptainStatsPlace : Control
@export var CaptainParent : Control
@export var hideButton : Button

@export_group("Event Handlers")
@export var MissileDockEventH : MissileDockEventHandler
@export var DroneDockEventH : DroneDockEventHandler
@export var ControlledEventH : ShipControllerEventHandler
@export var PlayerWallet : Wallet


var controller : MapShip
var CaptainStats : CaptainStatContainer

var _CharacterInventories : Dictionary
var SimPaused : bool = false
#var SimSpeed : float = 1

var CurrentDesc : ItemDescriptor

signal InventoryToggled(t : bool)
signal InventoryForceClosed()

static var Instance : InventoryManager

static func GetInstance() -> InventoryManager:
	return Instance

#-------------------------------------------------------
func _ready() -> void:
	MissileDockEventH.connect("MissileLaunched", OnMissileLaunched)
	DroneDockEventH.connect("DroneAdded", OnDroneAdded)
	DroneDockEventH.DroneDocked.connect(OnDroneDocked)
	DroneDockEventH.DroneUndocked.connect(OnDroneUnDocked)
	ControlledEventH.OnControlledShipChanged.connect(ControllerChanged)
	SimulationManager.GetInstance().SimulationToggled.connect(OnSimulationPaused)
	controller = ControlledEventH.CurrentControlled
	
	Instance = self

#-------------------------------------------------------
func ControllerChanged(NewController : MapShip) -> void:
	#if (controller == NewController):
		#return
	controller = NewController
	var squad : Array[Captain] = NewController.GetSquadCaptains()
	squad.append(NewController.Cpt)
	
	if (CaptainStats != null):
		InspectCharacter(squad[0])
		CaptainStats.ShowStats()
		
	for g in _CharacterInventories:
		var inv : CharacterInventory = _CharacterInventories[g]
		inv.visible = g in squad

#-------------------------------------------------------
##Returns the first character inventory that matches the provided name. Not case sensitive
func GetCharacterInventoryByName(CharName : String) -> CharacterInventory:
	for g in _CharacterInventories:
		if (g.GetCaptainName().to_lower() == CharName.to_lower()):
			return _CharacterInventories[g]
	return null

#-------------------------------------------------------
##Checks all of fleet member's inventories and removes the first occurance of provided item
func RemoveItemFromFleet(It : Item, Command : MapShip) -> void:
	var Captains : Array[Captain] = []
	Captains.append(Command.Cpt)
	for g in Command.GetDock().GetDockedShips():
		Captains.append(g.Cpt)
	
	for g in Captains:
		var Inv = g.GetCharacterInventory()
		if (Inv.RemoveItem(It)):
			return

#-------------------------------------------------------
##Check if the item can be placed anywhere in the fleet
func FleetHasSpace(It : Item, Command : MapShip) -> bool:
	var Captains : Array[Captain] = []
	Captains.append(Command.Cpt)
	for g in Command.GetDock().GetDockedShips():
		Captains.append(g.Cpt)
	for g in Captains:
		var Inv = g.GetCharacterInventory()
		if (Inv.HasSpaceForItem(It)):
			return true
	return false

#-------------------------------------------------------
##Checks each member of the fleet and adds it to the first member with space
func AddItemToFleet(It : Item, Command : MapShip) -> void:
	var Captains : Array[Captain] = []
	Captains.append(Command.Cpt)
	for g in Command.GetDock().GetDockedShips():
		Captains.append(g.Cpt)
	
	for g in Captains:
		var Inv = g.GetCharacterInventory()
		if (Inv.HasSpaceForItem(It)):
			Inv.AddItem(It)
			return

#-------------------------------------------------------
##Returns an array containing all the items the fleet has
func GetAllItemsInFleet(Command : MapShip) -> Array[Item]:
	var Captains : Array[Captain] = []
	Captains.append(Command.Cpt)
	for g in Command.GetDock().GetDockedShips():
		Captains.append(g.Cpt)
	
	var Items : Array[Item] = []
	
	for g in Captains:
		var InvContents = g.GetCharacterInventory().GetInventoryContents()
		for It in InvContents.keys():
			for Am in InvContents[It]:
				Items.append(It)
	
	return Items

#-------------------------------------------------------
func OnSimulationPaused(t : bool) -> void:
	SimPaused = t
	for g in _CharacterInventories.values():
		g.SimPaused = t
	
#-------------------------------------------------------
func BoxSelected(Box : Inventory_Box_Res, OwnerInventory : CharacterInventory) -> void:
	var descriptors = get_tree().get_nodes_in_group("ItemDescriptor")
	if (descriptors.size() > 0):
		var desc = descriptors[0] as ItemDescriptor
		DescriptorPlace.remove_child(desc)
		desc.queue_free()
		if (desc.DescribedContainer == Box):
			CaptainStatsPlace.visible = true
			return
	
	CurrentDesc = ItemDescriptorScene.instantiate() as ItemDescriptor
	CurrentDesc.ToggleClosable(true)
	CurrentDesc.Closed.connect(RemoveDescriptor)
	DescriptorPlace.add_child(CurrentDesc)
	DescriptorPlace.move_child(CurrentDesc, 0)
	CaptainStatsPlace.visible = false

	var HasUp : bool = false
	if (controller.CurrentPort):
		HasUp = controller.CurrentPort.HasUpgrade()
	CurrentDesc.SetData(Box, false, Box.GetContainedItem().CanTransfer, false, false, true, HasUp)
	CurrentDesc.ItemUpgraded.connect(OwnerInventory.UpgradeItem)
	CurrentDesc.ItemDropped.connect(OwnerInventory.RemoveItemFromBox)
	CurrentDesc.ItemTransf.connect(ItemTranfer)
	CurrentDesc.ItemUpgradeCancel.connect(CancelUpgrade.bind(OwnerInventory))

#-------------------------------------------------------
func RemoveDescriptor() -> void:
	CaptainStatsPlace.visible = true
	CurrentDesc.queue_free()

#-------------------------------------------------------
func ItemUpdgrade(Box : Inventory_Box_Res, OwnerInventory : CharacterInventory) -> void:
	OwnerInventory.StartUpgrade(Box)

#-------------------------------------------------------
func CancelUpgrade(Box : Inventory_Box_Res, OwnerInventory : CharacterInventory) -> void:
	OwnerInventory.CancelUpgrade()
	var OriginalItem : ShipPart = Box.GetContainedItem()
	var UpgradedItem : ShipPart = OriginalItem.UpgradeVersion
	var Cost = UpgradedItem.Cost
	PlayerWallet.AddFunds(Cost / 2.0)
	PopUpManager.GetInstance().DoFadeNotif("Upgrade canceled\nPartial Refund Of Cost")
	CurrentDesc.SetData(Box, false, Box.GetContainedItem().CanTransfer, false, false, true, false)

#-------------------------------------------------------
func CancelUpgrades(Cha : Captain) -> void:
	if (_CharacterInventories.has(Cha)):
		var CharInv = _CharacterInventories[Cha] as CharacterInventory
		CharInv.CancelUpgrade()
	
#-------------------------------------------------------
func FlushInventory() -> void:
	for g in _CharacterInventories.values():
		var Inv = g as CharacterInventory
		for z in Inv._GetInventoryBoxes():
			for i in z._ContentAmmout:
				Inv.RemoveItemFromBox(z)
		Inv.queue_free()
	_CharacterInventories.clear()

#-------------------------------------------------------
func ItemTranfer(Box : Inventory_Box_Res) -> void:
	var Cpt = GetBoxOwner(Box)
	var OwnerInventory = _CharacterInventories[Cpt] as CharacterInventory
	
	var It = Box.GetContainedItem()

	if (It is ShipPart and controller.CurrentPort != null and !controller.Landed()):
		PopUpManager.GetInstance().DoFadeNotif("Land ship to city\nto be able to tranfer ship parts")
		return
	
	var fleet = controller.GetFleet()
	fleet.append(controller)
	var fleetCaptains : Array[Captain]
	for g in fleet:
		fleetCaptains.append(g.Cpt)
	var AvailableCaptains : Array[Captain]
	for g : Captain in _CharacterInventories.keys():
		if (g == Cpt):
			continue
		if (!fleetCaptains.has(g)):
			continue
		var inv = _CharacterInventories[g]
		if (inv.HasSpaceForItem(It)):
			AvailableCaptains.append(g)
	if (AvailableCaptains.size() == 0):
		PopUpManager.GetInstance().DoFadeNotif("No characters to transfer too")
		return
	var Transfer = ItemTransferScene.instantiate() as ItemTransfer
	add_child(Transfer)
	Transfer.SetTransferData(AvailableCaptains, Box._ContentAmmout, It)
	var amm = await Transfer.CharacterSelected
	var SelectedChar = Transfer.SelectedCpt
	if (SelectedChar == null):
		return
	var SelectedCharInventory = _CharacterInventories[SelectedChar] as CharacterInventory
	for i in amm:
		SelectedCharInventory.AddItem(It)
		OwnerInventory.RemoveItemFromBox(Box)
	PopUpManager.GetInstance().DoFadeNotif("Transfered {2}x\nof {0} to \n{1}'s inventory".format([It.ItemName, SelectedChar.GetCaptainName(), amm]))

#-------------------------------------------------------
func GetBoxOwner(Box : Inventory_Box_Res) -> Captain:
	for g in _CharacterInventories.keys():
		if (_CharacterInventories[g] == Box.GetParentInventory()):
			return g
	return null



#-------------------------------------------------------
func UpgradeFinished(from : Item, to : Item, Owner : Captain) -> void:
	PopUpManager.GetInstance().DoFadeNotif("{0}'s {1}\nhas succsfully been upgraded to\n{2}".format([Owner.CaptainName, from.ItemName, to.ItemName]), null, 8)

#-------------------------------------------------------
func EquipFinished(it : Item, Owner : Captain) -> void:
	PopUpManager.GetInstance().DoFadeNotif("{0}'s {1}\nhas succsfully been Installed".format([Owner.CaptainName, it.GetItemName()]), null, 8)

#-------------------------------------------------------
func AddCharacter(Cha : Captain) -> void:
	var CharInv = CharInvScene.instantiate() as CharacterInventory
	CharInv.inventoryOwner = Cha
	Cha.RegisterInventory(CharInv)
	CharInv.InitialiseInventory(Cha)
	_CharacterInventories[Cha] = CharInv
	CharInv.UpgradeFinished.connect(UpgradeFinished.bind(Cha))
	CharInv.EquipFinished.connect(EquipFinished.bind(Cha))
	
	CharacterPlace.add_child(CharInv)
	
	CharInv.BoxSelected.connect(BoxSelected)
	CharInv.ItemUpgrade.connect(ItemUpdgrade)
	CharInv.OnItemAdded.connect(OnItemAdded.bind(Cha))
	CharInv.OnItemRemoved.connect(OnItemRemoved.bind(Cha))
	
	CharInv.OnCharacterInspectionPressed.connect(InspectCharacter.bind(Cha))

	for g in Cha.StartingItems:
		if (g is ShipPart):
			var Part = g.duplicate(true) as ShipPart
			for Up in Part.Upgrades:
				Up.CurrentValue = Up.UpgradeAmmount
			CharInv.AddItem(Part)
		else:
			CharInv.AddItem(g)
			
	UISoundMan.GetInstance().Refresh()

#-------------------------------------------------------
func OnCharacterRemoved(Cha : Captain) -> void:
	Cha.Repair_Parts = 0
	Cha.TempName = ""
	var Inv = _CharacterInventories[Cha] as CharacterInventory
	Inv.queue_free()
	_CharacterInventories.erase(Cha)

#-------------------------------------------------------
func LoadCharacter(Data : SD_CharacterInventory) -> void:
	var CharInv : CharacterInventory
	
	var Cha = Data.Cpt
	
	if (_CharacterInventories.has(Cha)):
		CharInv = _CharacterInventories[Cha]
	else:
		CharInv = CharInvScene.instantiate() as CharacterInventory
		Cha.RegisterInventory(CharInv)
		CharInv.InitialiseInventory(Cha)
		_CharacterInventories[Cha] = CharInv
		CharacterPlace.add_child(CharInv)
	
		CharInv.BoxSelected.connect(BoxSelected)
		CharInv.ItemUpgrade.connect(ItemUpdgrade)
		CharInv.OnItemAdded.connect(OnItemAdded.bind(Cha))
		CharInv.OnItemRemoved.connect(OnItemRemoved.bind(Cha))
		CharInv.OnCharacterInspectionPressed.connect(InspectCharacter.bind(Cha))
		#CharInv.OnCharacterDispositionInspectionPressed.connect(InspectCharacterDisposition.bind(Cha))
		#CharInv.OnCharacterDeckInspectionPressed.connect(InspectCharacterDeck.bind(Cha))
		
	Cha._CharInv = CharInv
	CharInv.inventoryOwner = Cha
	CharInv.ClearInventory()


	for g in Data.Items:
		for z in g.Ammount:
			if (g.ItemType is ShipPart):
				var Part = g.ItemType.duplicate(true) as ShipPart
				#for Up in Part.Upgrades:
					#Up.CurrentValue = Up.UpgradeAmmount
				CharInv.AddItem(Part)
			else:
				CharInv.AddItem(g.ItemType)
	
	if (Data.ItemBeingUpgraded != null):
		CharInv.ReStartUpgrade(CharInv.GetBoxContainingItem(Data.ItemBeingUpgraded), Data.UpgradeTime)
	
	if (Data.ItemBeingEquipped != null):
		CharInv.ReStartEquip(Data.ItemBeingEquipped, Data.EquipTime)

#-------------------------------------------------------
func OnDroneDocked(_Dr : MapShip, Target : MapShip) -> void:
	if (Target == controller):
		ControllerChanged(Target)

#-------------------------------------------------------
func OnDroneUnDocked(_Dr : MapShip, Target : MapShip) -> void:
	if (Target == controller):
		ControllerChanged(Target)

#-------------------------------------------------------
func OnDroneAdded(Dr : MapShip, _Target : MapShip):
	AddCharacter(Dr.Cpt)

#-------------------------------------------------------
func OnMissileLaunched(Mis : Array[MissileItem], _Target : MapShip, _User : MapShip):
	for g in Mis:
		RemoveItemFromFleet(g, _User)
#-------------------------------------------------------
func OnItemAdded(It : Item, Owner : Captain) -> void:
	if (It is MissileItem):
		MissileDockEventH.OnMissileAdded(It, Owner)
	if (CaptainStats != null):
		CaptainStats.UpdateValues()
	
#-------------------------------------------------------
func OnItemRemoved(It : Item, Owner : Captain) -> void:
	if (It is MissileItem):
		MissileDockEventH.OnMissileRemoved(It, Owner)
	CloseDescriptor()
	if (CaptainStats != null):
		CaptainStats.UpdateValues()

#-------------------------------------------------------
func InspectCharacter(Cha : Captain) -> void:
	CloseDescriptor()
	CaptainStats.SetCaptain(Cha)
	
#-------------------------------------------------------
func ShowStats() -> void:
	CaptainStats.ShowStats()
#-------------------------------------------------------
func ShowDeck() -> void:
	CaptainStats.ShowDeck()
	ActionTracker.OnActionCompleted(ActionTracker.Action.DECK)

#-------------------------------------------------------
func ShowInventory() -> void:
	CaptainStats.ShowInvetory()
	
#-------------------------------------------------------
func ShowDisposition() -> void:
	CaptainStats.ShowDisposition()
	ActionTracker.OnActionCompleted(ActionTracker.Action.DISPOSITION)

#-------------------------------------------------------
func CloseDescriptor() -> void:
	var descriptors = get_tree().get_nodes_in_group("ItemDescriptor")
	if (descriptors.size() > 0):
		DescriptorPlace.remove_child(descriptors[0])
		descriptors[0].queue_free()
	
	CaptainStatsPlace.visible = true

#-------------------------------------------------------
func GenerateCaptainSaveData(Cpt: Captain, Inv : CharacterInventory) -> SD_CharacterInventory:
	var Data = SD_CharacterInventory.new()
	Data.Cpt = Cpt
	Data.Fuel = Cpt.GetStatCurrentValue(STAT_CONST.STATS.FUEL_TANK, false)
	Data.Hull = Cpt.GetStatCurrentValue(STAT_CONST.STATS.HULL, false)
	if (Inv._ItemBeingUpgraded != null):
		Data.ItemBeingUpgraded = Inv._ItemBeingUpgraded.GetContainedItem()
		Data.UpgradeTime = Inv._UpgradeTime
	if (Inv._ItemBeingEquipped != null):
		Data._ItemBeingEquipped = Inv._ItemBeingEquipped
		Data.EquipTime = Inv._EquipTime
	var Contents = Inv.GetInventoryContents()
	for g in Contents.keys():
		var Ic = ItemContainer.new()
		Ic.ItemType = g
		Ic.Ammount = Contents[g]
		Data.Items.append(Ic)
	return Data
	
#-------------------------------------------------------
func GetSaveData() ->SaveData:
	var dat = SaveData.new()
	dat.DataName = "InventoryContents"
	var Datas : Array[Resource] = []
	for g in _CharacterInventories.keys():
		Datas.append(GenerateCaptainSaveData(g, _CharacterInventories[g]))
	dat.Datas = Datas
	return dat
	
#-------------------------------------------------------
func LoadSaveData(Data : SaveData) -> void:
	#FlushInventory()
	for g in Data.Datas:
		var dat = g as SD_CharacterInventory
		#call_deferred("LoadCharacter", dat.Cpt, dat.Items)
		LoadCharacter(dat)
		dat.Cpt.LoadStats(dat.Fuel, dat.Hull)

#-------------------------------------------------------
var ToggleTween : Tween

func CloseInventory() -> void:
	InventoryForceClosed.emit()
	ToggleInventory(false)

func ToggleInventory(t : bool) -> void:
	if (is_instance_valid(ToggleTween)):
		ToggleTween.kill()
	visible = t
	InventoryToggled.emit(t)
	$AudioStreamPlayer.play()
	ToggleTween = create_tween()
	if (t):
		var statsScene : PackedScene = load(CaptainStatScene)
		CaptainStats = statsScene.instantiate()
		CaptainStatsPlace.add_child(CaptainStats)
		if (CaptainStats.CurrentlyShownCaptain == null):
			CaptainStats.SetCaptain(controller.Cpt)
			CaptainStats.ShowStats()
		else:
			CaptainStats.UpdateValues()
		CaptainStats.InventoryBoxSelected.connect(BoxSelected)
		size = Vector2(size.x, 0)
		ToggleTween.set_ease(Tween.EASE_OUT)
		ToggleTween.set_trans(Tween.TRANS_QUAD)
		var s = get_viewport_rect().size.y
		#print(global_position.y)
		ToggleTween.tween_property(self, "size", Vector2(size.x, s - get_parent().global_position.y), 0.15)
		await ToggleTween.finished
		#ActionTracker.OnActionCompleted(ActionTracker.Action.INVENTORY_OPEN)
		
	else:
		CaptainStats.queue_free()
		#print(global_position.y)
		visible = !visible
		ToggleTween.set_ease(Tween.EASE_OUT)
		ToggleTween.set_trans(Tween.TRANS_QUAD)
		ToggleTween.tween_property(self, "size", Vector2(size.x, 0), 0.15)
		await ToggleTween.finished
		visible = !visible


func _on_button_pressed() -> void:
	CloseInventory()

var hideTW : Tween
var state : bool = true
func _on_hide_pressed() -> void:
	if (hideTW):
		hideTW.kill()

	hideTW = create_tween()
	if (state):
		CaptainParent.get_child(0).visible = false
		hideTW.set_ease(Tween.EASE_IN)
		hideTW.set_trans(Tween.TRANS_BACK)
		hideTW.tween_property(CaptainParent, "custom_minimum_size", Vector2(0,0), 0.2)
		hideButton.text = "<"
	else:
		hideTW.set_ease(Tween.EASE_OUT)
		hideTW.set_trans(Tween.TRANS_BACK)
		hideTW.tween_property(CaptainParent, "custom_minimum_size", Vector2(220,0), 0.2)
		hideTW.finished.connect(CaptainParent.get_child(0).show)
		hideButton.text = ">"
	
	state = !state
