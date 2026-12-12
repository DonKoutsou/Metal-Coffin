extends Control

class_name WorkShop

@export var ShipButtonsParent : Control
@export var DescriptorPlace : Control
@export var WorkshopItemUI : PackedScene
@export var ItemDescriptorScene : PackedScene
@export var InventoryBoxScene : PackedScene
@export var StatComp : PackedScene
@export var ItemParent : Control
@export var ItemCat : Control
@export var ShipStats : CaptainStatContainer
@export var Descr : ItemDescriptor

var CurrentShip : MapShip
var CurrentShipIndex : int = -1

var WorkShopMerch : Dictionary[String, int]
var WorkshopDescriptor : ItemDescriptor
var HasUpgradeBuff : bool = false
var HasRapairBuff : bool = false

signal WorkshopClosed
signal ShipSold(Ship : MapShip)

var AvailableShips : Array[MapShip]

func _ready() -> void:
	UISoundMan.Instance.Refresh()

func _physics_process(_delta: float) -> void:
	#Going through and seeing wich Merch is closer to middle of screen and connect UI Descriptor to it
	var midpoint = get_viewport_rect().size/2
	var Closest : Control
	var Dist : float = 99999999999999
	for g : Control in ItemParent.get_children():
		if (g is not WorkShopItem):
			continue
		var NewDest = (g.global_position + (g.size / 2)).distance_squared_to(midpoint)
		if (NewDest < Dist):
			Dist = NewDest
			Closest = g
	if (Closest == null):
		return
	if (Descr.DescribedItem != Closest.It):
		var arr : Array[MapShip] = []
		Descr.SetMerchData(Closest.It, arr, true)

func Init(Ships : Array[MapShip], HasUpgrade : bool, HasRepair : bool, Merch : Dictionary[String, int]) -> void:
	HasUpgradeBuff = HasUpgrade
	HasRapairBuff = HasRepair
	WorkShopMerch = Merch
	
	AvailableShips = Ships
	RefreshCaptains()
	var b : Button = ShipButtonsParent.get_child(0)
	b.set_pressed_no_signal(true)
	
	ShipStats.ShowStats()

func RefreshCaptains() -> void:
	for g in ShipButtonsParent.get_children():
		g.queue_free()
		
	for g in AvailableShips.size():
		var b = Button.new()
		ShipButtonsParent.add_child(b)
		b.text = AvailableShips[g].Cpt.GetCaptainName()
		b.pressed.connect(OnShipSelected.bind(g))
		b.toggle_mode = true
		
	OnShipSelected(0)

func OnShipSelected(ShipIndex : int) -> void:
	if (ShipIndex == CurrentShipIndex):
		var b : Button = ShipButtonsParent.get_child(ShipIndex)
		b.set_pressed_no_signal(true)
		return
	else:
		var b : Button = ShipButtonsParent.get_child(CurrentShipIndex)
		b.set_pressed_no_signal(false)
		
	CloseDescriptor()
	
	CurrentShip = AvailableShips[ShipIndex]
	CurrentShipIndex = ShipIndex
	
	ShipStats.SetCaptain(CurrentShip.Cpt)
	#ShipStats.ShowStats()
	


func GetTypeOfBox(Box : Inventory_Box_Res) -> ShipPart.ShipPartType:
	for g in Box._ParentInventory.boxes:
		if (Box._ParentInventory.boxes[g].has(Box)):
			return g
	return ShipPart.ShipPartType.INVENTORY

func ItemSelected(Box : Inventory_Box_Res, _inv : CharacterInventory) -> void:
	
	if (WorkshopDescriptor != null):
		DescriptorPlace.remove_child(WorkshopDescriptor)
		WorkshopDescriptor.queue_free()
		if (WorkshopDescriptor.DescribedContainer == Box):
			ShipStats.get_parent().visible = true
			return
	
	WorkshopDescriptor= ItemDescriptorScene.instantiate() as ItemDescriptor
	WorkshopDescriptor.ToggleClosable(true)
	WorkshopDescriptor.Closed.connect(CloseDescriptor)
	WorkshopDescriptor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ShipStats.get_parent().visible = false
	WorkshopDescriptor.DescribedContainer = Box
	if (Box.IsEmpty()):
		WorkshopDescriptor.SetEmptyShopData(GetTypeOfBox(Box))
		WorkshopDescriptor.ItemAdd.connect(AddItem)
	else:
		WorkshopDescriptor.SetWorkShopData(Box, HasUpgradeBuff, CurrentShip.Cpt)
		WorkshopDescriptor.ItemAdd.connect(AddItem)
		WorkshopDescriptor.ItemRemove.connect(RemoveItem)
		WorkshopDescriptor.ItemUpgraded.connect(UpgradeItem)
		WorkshopDescriptor.ItemUpgradeCancel.connect(CancelUpgrade)
		WorkshopDescriptor.ItemInstallCanceled.connect(CancelInstall)
		
		#Descriptor.connect("ItemDropped", OwnerInventory.RemoveItemFromBox)
		#Descriptor.connect("ItemTransf", ItemTranfer)
	DescriptorPlace.add_child(WorkshopDescriptor)
	DescriptorPlace.move_child(WorkshopDescriptor, 0)
	#WorkshopDescriptor.set_physics_process(false)

func UpdateDescriptor(Box : Inventory_Box_Res) -> void:
	if (WorkshopDescriptor != null):
		WorkshopDescriptor.SetWorkShopData(Box, HasUpgradeBuff, CurrentShip.Cpt)

func CloseDescriptor() -> void:
	#var descriptors = get_tree().get_nodes_in_group("ItemDescriptor")
	if (WorkshopDescriptor != null):
		WorkshopDescriptor.queue_free()
	ShipStats.get_parent().visible = true

func RemoveItem(Box : Inventory_Box_Res) -> void:
	var Cost = Box.GetContainedItem().Cost
	var It = Box.GetContainedItem()
	Map.GetInstance().GetScreenUi().TownUi.CoinsReceived(roundi(Cost / 1000.0))
	var PLWallet = World.GetInstance().PlayerWallet
	PLWallet.AddFunds(Cost)
	PopUpManager.GetInstance().DoFadeNotif("{0} removed from\n{1}'s ship".format([It.GetItemName(), CurrentShip.Cpt.GetCaptainName()]))
	CurrentShip.Cpt.GetCharacterInventory().RemoveItemFromBox(Box)

	CloseDescriptor()
	
	if (WorkShopMerch.has(It.resource_path)):
		WorkShopMerch[It.resource_path] += 1
	else:
		WorkShopMerch[It.resource_path] = 1

func AddItem(Box : Inventory_Box_Res) -> void:
	var Type = GetTypeOfBox(Box)
	
	var c1 = Control.new()
	c1.custom_minimum_size.y = 200
	ItemParent.add_child(c1)
	c1.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var Amm : int = 0
	for itFile in WorkShopMerch:
		var amm : int = WorkShopMerch[itFile]
		
		if (amm == 0):
			continue
			
		var It : ShipPart = ResourceLoader.load(itFile)
		if (Type == It.PartType):
			var B = WorkshopItemUI.instantiate() as WorkShopItem
			B.Init(It, amm)
			B.OnItemBought.connect(ItemToAddSelected.bind(It, Box))
			ItemParent.add_child(B)
			Amm += 1
	
	if (Amm == 0):
		PopUpManager.GetInstance().DoFadeNotif("No available parts for slot found")
		for g in ItemParent.get_children():
			g.queue_free()
		return
	PopUpManager.GetInstance().DoFadeNotif("{0} combatible parts found".format([Amm]))
	ItemCat.visible = true
	ShipStats.visible = false
	CloseDescriptor()
	var c2 = Control.new()
	c2.custom_minimum_size.y = 200
	ItemParent.add_child(c2)
	c2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
func ItemToAddSelected(it : Item, Box : Inventory_Box_Res) -> void:
	var OriginalItem : ShipPart = it

	
	var OriginalCap = CurrentShip.Cpt
	var OriginalInv = OriginalCap._CharInv
	
	if (OriginalInv._ItemBeingUpgraded != null):
		PopUpManager.GetInstance().DoFadeNotif("Ship is already upgrading a part")
		#print("Ship is already upgrading a part. Wait for it to finish first.")
		return
	if (OriginalInv._ItemBeingEquipped != null):
		PopUpManager.GetInstance().DoFadeNotif("Ship having a part equipped to it")
		#print("Ship is already upgrading a part. Wait for it to finish first.")
		return

	var Cost = it.Cost

	var PLWallet = World.GetInstance().PlayerWallet
	
	if (PLWallet.Funds < Cost):
		PopUpManager.GetInstance().DoFadeNotif("Cant pay for item")
		return
	
	var NewCap = OriginalCap.duplicate(true) as Captain
	
	var NewStats : Array[ShipStat]
	for g :ShipStat in OriginalCap.CaptainStats:
		var new = g.duplicate(true)
		new.StatShipPartBuff.clear()
		new.StatShipPartPenalty = 0
		NewStats.append(new)
	
	var itemDisposition : Dictionary[DispositionManager.Dispositions, float] = {
		DispositionManager.Dispositions.KINETIC : 0.0,
		DispositionManager.Dispositions.ELECTRICAL : 0.0,
		DispositionManager.Dispositions.THERMAL : 0.0,
		DispositionManager.Dispositions.MAGNETIC : 0.0,
		DispositionManager.Dispositions.RADIANT : 0.0,
		DispositionManager.Dispositions.NUCLEAR : 0.0,
	}
	
	NewCap.CaptainStats = NewStats
	NewCap.itemDisposition = itemDisposition
	
	var NewInv = CharacterInventory.newInv(NewCap, false)
	NewCap.RegisterInventory(NewInv)
	NewInv.ClearInventory()

	for g in OriginalInv._InventoryContents:
		for amm in OriginalInv._InventoryContents[g]:
			NewInv.AddItem(g)

	NewInv.AddItem(OriginalItem)

	var StatC = StatComp.instantiate() as StatComperator
	add_child(StatC)
	StatC.SetCaptainsToCompare(OriginalCap, NewCap)
	
	
	var Resault = await StatC.TradeFinished
	StatC.queue_free()
	
	if (!Resault):
		
		return
	
	WorkShopMerch[it.resource_path] -= 1
	
	PLWallet.AddFunds(-Cost)
	Map.GetInstance().GetScreenUi().TownUi.DropCoins(roundi(Cost / 100.0))
	
	ItemCat.visible = false
	ShipStats.visible = true
	for g in ItemParent.get_children():
		g.queue_free()
	
	var box = CurrentShip.Cpt.GetCharacterInventory().StartEquip(Box, it)
	var placeholder = PlaceHolderItem.new()
	placeholder.ContainedItem = it
	CurrentShip.Cpt.GetCharacterInventory().AddItemToBox(placeholder, box)
	
	PopUpManager.GetInstance().DoFadeNotif("{0} Added".format([it.GetItemName()]))
	CloseDescriptor()


func CancelInstall(Box : Inventory_Box_Res) -> void:
	var Inv = CurrentShip.Cpt.GetCharacterInventory()
	Inv.CancelInstall()
	var placeholderItem : PlaceHolderItem = Box._ContainedItem
	var Cost = placeholderItem.ContainedItem.Cost
	
	Map.GetInstance().GetScreenUi().TownUi.CoinsReceived(roundi(Cost / 1000.0))
	var PLWallet = World.GetInstance().PlayerWallet
	PLWallet.AddFunds(Cost)
	PopUpManager.GetInstance().DoFadeNotif("{0} removed from {1}'s ship")
	Inv.RemoveItem(placeholderItem)

	CloseDescriptor()

	if (WorkShopMerch.has(placeholderItem.ContainedItem.resource_path)):
		WorkShopMerch[placeholderItem.ContainedItem.resource_path] += 1
	else:
		WorkShopMerch[placeholderItem.ContainedItem.resource_path] = 1
		

func CancelUpgrade(Box : Inventory_Box_Res) -> void:
	var Inv = CurrentShip.Cpt.GetCharacterInventory()
	Inv.CancelUpgrade()
	
	var OriginalItem : ShipPart = Box.GetContainedItem()
	var UpgradedItem : ShipPart = OriginalItem.UpgradeVersion
	var Cost = UpgradedItem.Cost - OriginalItem.Cost
	var PLWallet = World.GetInstance().PlayerWallet
	PLWallet.AddFunds(Cost / 2.0)
	Map.GetInstance().GetScreenUi().TownUi.CoinsReceived(roundi(Cost / 100.0))
	PopUpManager.GetInstance().DoFadeNotif("Upgrade canceled\nPartial Refund Of Cost")
	UpdateDescriptor(Box)

func UpgradeItem(Box : Inventory_Box_Res) -> void:
	
	var OriginalItem : ShipPart = Box.GetContainedItem()
	var UpgradedItem : ShipPart = OriginalItem.UpgradeVersion
	
	var OriginalCap = CurrentShip.Cpt
	
	var OriginalInv = OriginalCap._CharInv
	if (OriginalInv._ItemBeingUpgraded != null):
		PopUpManager.GetInstance().DoFadeNotif("Ship is already upgrading a part")
		#print("Ship is already upgrading a part. Wait for it to finish first.")
		return
	if (OriginalInv._ItemBeingEquipped != null):
		PopUpManager.GetInstance().DoFadeNotif("Ship having a part equipped to it")
		#print("Ship is already upgrading a part. Wait for it to finish first.")
		return

	var Cost = UpgradedItem.Cost - OriginalItem.Cost
	if (HasUpgradeBuff):
		Cost *= 0.75
	var PLWallet = World.GetInstance().PlayerWallet
	if (PLWallet.Funds < Cost):
		PopUpManager.GetInstance().DoFadeNotif("Cant pay for upgrade")
		return
	
	var NewCap = OriginalCap.duplicate(true) as Captain
	
	var NewStats : Array[ShipStat]
	for g :ShipStat in OriginalCap.CaptainStats:
		var new = g.duplicate(true)
		new.StatShipPartBuff.clear()
		new.StatShipPartPenalty = 0
		NewStats.append(new)
	
	var itemDisposition : Dictionary[DispositionManager.Dispositions, float] = {
		DispositionManager.Dispositions.KINETIC : 0.0,
		DispositionManager.Dispositions.ELECTRICAL : 0.0,
		DispositionManager.Dispositions.THERMAL : 0.0,
		DispositionManager.Dispositions.MAGNETIC : 0.0,
		DispositionManager.Dispositions.RADIANT : 0.0,
		DispositionManager.Dispositions.NUCLEAR : 0.0,
	}
	
	NewCap.CaptainStats = NewStats
	NewCap.itemDisposition = itemDisposition
	
	var NewInv = CharacterInventory.newInv(NewCap, false)
	NewCap.RegisterInventory(NewInv)
	NewInv.ClearInventory()

	for g in OriginalInv._InventoryContents:
		for amm in OriginalInv._InventoryContents[g]:
			NewInv.AddItem(g)

	NewInv.RemoveItem(OriginalItem)
	NewInv.AddItem(UpgradedItem)
	
	var StatC = StatComp.instantiate() as StatComperator
	add_child(StatC)
	StatC.SetCaptainsToCompare(OriginalCap, NewCap)
	
	
	var Resault = await StatC.TradeFinished
	
	StatC.queue_free()
	NewInv.queue_free()
	if (!Resault):
		
		return
	
	PLWallet.AddFunds(-Cost)
	Map.GetInstance().GetScreenUi().TownUi.DropCoins(roundi(Cost / 100))
	
	PopUpManager.GetInstance().DoFadeNotif("{0} upgrade initiated".format([OriginalItem.GetItemName()]))
	
	var Inv = CurrentShip.Cpt.GetCharacterInventory()
	
	var box = Inv.GetBoxContainingItem(Box._ContainedItem)
	CurrentShip.Cpt.GetCharacterInventory().StartUpgrade(box)
	UpdateDescriptor(Box)

func _on_button_pressed() -> void:
	WorkshopClosed.emit()
	queue_free()


func _on_cancel_button_pressed() -> void:
	ItemCat.visible = false
	ShipStats.visible = true
	for g in ItemParent.get_children():
		g.queue_free()

func _on_sell_pressed() -> void:
	#if (CurrentShip is PlayerShip):
		#PopUpManager.GetInstance().DoFadeNotif("Flagship can't be sold")
		#return
	var s = PopUpManager.GetInstance().DoConfirm("Sell ship for {0} drahma?".format([CurrentShip.Cpt.GetValue()]), "Yes", "No", null)
	s.Sign.connect(SellConfirmed)

func SellConfirmed(t : bool) -> void:
	if (!t):
		return
	var PLWallet = World.GetInstance().PlayerWallet
	PLWallet.AddFunds(CurrentShip.GetValue())
	ShipSold.emit(CurrentShip)
	AvailableShips.erase(CurrentShip)
	RefreshCaptains()
	


func _on_stats_button_pressed() -> void:
	ShipStats.ShowStats()


func _on_deck_button_pressed() -> void:
	ShipStats.ShowDeck()

func _on_distr_pressed() -> void:
	ShipStats.ShowDisposition()

func _on_inventory_button_pressed() -> void:
	ShipStats.ShowInvetory()
	ShipStats.ShipInventory.SetBoxedSelectable()
	ShipStats.ShipInventory.KeepBoxesActive = true


func _on_spraw_button_pressed() -> void:
	ShipStats.ShipPaintShop()

func _on_repair_button_pressed() -> void:
	ShipStats.ShowRepair(HasRapairBuff)
