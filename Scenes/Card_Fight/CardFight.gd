extends Control

class_name Card_Fight
#/////////////////////////////////////////////////////////////
 #██████  █████  ██████  ██████      ███████ ██  ██████  ██   ██ ████████ 
#██      ██   ██ ██   ██ ██   ██     ██      ██ ██       ██   ██    ██    
#██      ███████ ██████  ██   ██     █████   ██ ██   ███ ███████    ██    
#██      ██   ██ ██   ██ ██   ██     ██      ██ ██    ██ ██   ██    ██    
 #██████ ██   ██ ██   ██ ██████      ██      ██  ██████  ██   ██    ██    
#/////////////////////////////////////////////////////////////
#When a player fleet comed in contact with an enemy one a turn based fight takes place
#Player has acces to weapons present in the current fleet that is fighting
#Each turn player select the actions of his ships and then based on speed each ship doese their actions
#Any atack can have a counter, so a barrage from the machine guns can be "blocked" from an enemy doing evasive manuvers
#/////////////////////////////////////////////////////////////
@export var CardScene : PackedScene
@export_file var ShipVizScene : String
@export var DamageFloater : PackedScene
#Animation of the atack
@export_file("*.tscn") var ActionAnimFile : String
#Scene that shows the stats of the fight
@export_file("*.tscn") var EndSceneFile : String
@export_file("*.tscn") var ShipInfoSceneFile : String
@export_file("*.tscn") var AcrionDeclarationScene : String
@export var CardPlecementSound : AudioStream
@export var RemoveCardSound : AudioStream
@export var CloudGr : Gradient
@export_group("Plecement Referances")
#Once card is selected to play from player its placed here
@export var SelectedCardPlecement : Control
#Animation of used cards will be placed here
@export var AnimationPlecement : Control
#Container for Enemy ship UI
@export var EnemyShipVisualPlecement : Control
#Container for Player ship UI
@export var PlayerShipVisualPlecement : Control
#UI for selecting a target
@export var TargetSelect : CardFightTargetSelection
#UI for selecting a card to discard
@export var CardSelect : CardFightDiscardSelection

@export var SlotVisual : ShipSlotVisualiser
@export var SlotVisualDesc : RichTextLabel
@export var SlotVisualParent : Control
@export var SlotVisualEffectParent : Control
#UI for action declaration
@export var cloudRect : ColorRect
@export var CloudNoise : FastNoiseLite
#Showing size of player fleet
@export var PlayerFleetSizeLabel : Label
#Showing size of enemy fleet
@export var EnemyFleetSizeLabel : Label
#UI showing the name of whoever's turn it is
@export var CurrentPlayerLabel : Label
@export_group("FightSettings")
@export var StartingCardAmm : int = 5
@export var MaxCardsInHand : int = 10
@export var MaxCombatants : int = 5
@export var TurnEnergy : int = 10
@export_group("Event Handlers")
@export var UIEventH : UIEventHandler

var FightLoc : Vector2

var ExternalUI : ExternalCardFightUI

#Stats kept to show at the end screen
var DamageDone : float = 0
var DamageGot : float = 0
var DamageNeg : float = 0
var FundsToWin : int = 0

#All ships are placed here based on their Speed stat, Once the turn starts this array is used for the turns
var ShipTurns : Array[BattleShipStats]
var CurrentTurn : int = 0

#Combatants are ships fighting atm, ships from reserves will be pulled to fill combatants when they are less than MaxCombatants
var OriginalTeam : Array[BattleShipStats]
var PlayerReserves : Array[BattleShipStats]
var PlayerCombatants : Array[BattleShipStats]
var PlayerCasualties : Array[BattleShipStats]

var OriginalEnemyTeam : Array[BattleShipStats]
var EnemyReserves : Array[BattleShipStats]
var EnemyCombatants : Array[BattleShipStats]
var EnemyCasualties : Array[BattleShipStats]



var WindAdvantage : float = 0
var ActualWindDir : Vector2 = Vector2.RIGHT


#Level 1 
#Level 2 
#Level 3 Interference causes each ship to start with less energy
#Level 4 A card can be randomly charged making it cost more sometimes increasing their effects
#Level 5 Every turn a ship get's electrocuted, having reserves increases chance

var stormLevel : int = 0
#List of all UI for each ship combatants, they are created once a ship is added from reserves to combatants
#var ShipsViz : Dictionary[BattleShipStats, CardFightShipViz2]

#Once a ship pickes a move its saved here and this list is used to perform the action on the action perform phase
var ActionList = CardFightActionList.new()
var PassiveList = CardfightPassiveList.new()

#States
var SelectingTarget : bool = false
var EnemyPickingMove : bool = false
var PlayerPerformingMove : bool = false
var PickingMoves : bool = false
var CurrentPhase : CardFightPhase
var Shuffling : bool = false
var GameOver : bool = false
var ShipInspect : bool = false
var SurenderResponse : bool = false

signal NewTurnStarted
signal PlayerActionPickingEnded
signal EnemyActionPickedEnded

static var LOG_ENEMY_LOGIC : bool = false

##Energy stored when player manually discards card.
var StoredEnergy : int = 0

var CurrentCardShown : Card

var ShipBeingReplaced : Array[CardFightShipViz2]
signal ShipReplecementFinished

enum CardFightPhase{
	ACTION_PICK,
	ACTION_PERFORM,
}

static var TurnType = CardFightTurnType.SET

enum CardFightTurnType{
	SET,
	TURN,
}

signal CardFightEnded(Survivors : Array[BattleShipStats], won : bool, wonFunds : int)
signal CardFightDestroyed()
##----------------------------------------------------------------------##
func _ready() -> void:
	CurrentPlayerLabel.visible = false
	
	ExternalUI = ExternalCardFightUI.GetInstacne()
	ExternalUI.RegisterFight(self)
	ExternalUI.OnDeckPressed.connect(_on_deck_button_pressed)
	ExternalUI.OnEndTurnPressed.connect(PlayerActionSelectionEnded)
	ExternalUI.OnShipFallbackPressed.connect(_on_switch_ship_pressed)
	ExternalUI.OnPullReserves.connect(_on_pull_reserves_pressed)
	ExternalUI.OnCardHovered.connect(_on_card_hovered)
	ExternalUI.OnCardOverShip.connect(_on_card_hovered_over_ship)
	
	ExternalUI.GetEnergyBar().Init(TurnEnergy)
	ExternalUI.GetReserveBar().Init(0)
	
	MusicManager.GetInstance().SwitchMusic(true)
	var light = WeatherManage.GetLightAmm()
	$PointLight2D.energy = max(0.8, light)
	if (light <= 0.75):
		$PointLight2D.color = Color(0.83, 1.0, 1.0, 1.0)
	else:
		$PointLight2D.color = Color(1,1,1)
	
	PlayerActionPickingEnded.connect(CurrentPlayerTurnEnded)
	EnemyActionPickedEnded.connect(CurrentEnemyTurnEnded)
	
	for g in PlayerReserves:
		OriginalTeam.append(g.GetCopy())
	for g in EnemyReserves:
		OriginalEnemyTeam.append(g.GetCopy())
	
	CreateDecks()
	
	var EnReservesAmm : int = EnemyReserves.size()
	for g in min(MaxCombatants, EnReservesAmm):
		var NewCombatant = EnemyReserves.pop_front()
		EnemyCombatants.append(NewCombatant)
		EnemyReserves.erase(NewCombatant)
		CreateShipVisuals(NewCombatant, false)
		PassiveList.AddShip(NewCombatant)
		
	var PlReservesAmm : int = PlayerReserves.size()
	for g in min(MaxCombatants, PlReservesAmm):
		var NewCombatant = PlayerReserves.pop_front()
		PlayerCombatants.append(NewCombatant)
		PlayerReserves.erase(NewCombatant)
		CreateShipVisuals(NewCombatant, true)
		PassiveList.AddShip(NewCombatant)

	ShipTurns.append_array(EnemyCombatants)
	ShipTurns.append_array(PlayerCombatants)

	UpdateFleetSizeAmmount()
	ExternalUI.HideInfo()

	Helper.CallLater(StartFight, 2)
	
	if (WeatherManage.Instance != null):
		var storm = WeatherManage.StormValueInPosition(FightLoc)
		var cov = Helper.mapvalue(storm, 0.63, 0.35)
		CloudGr.set_offset(1 ,cov)
		stormLevel = roundi(storm * 5)
		$PanelContainer/Label.text = "Storm Level : {0}".format([stormLevel])
		#$PanelContainer/HBoxContainer/ProgressBar.value = stormLevel
	else:
		var storm = randf()
		var cov = Helper.mapvalue(storm, 0.63, 0.35)
		CloudGr.set_offset(1 ,cov)
		stormLevel = roundi(storm * 5)
		$PanelContainer/Label.text = "Storm Level : {0}".format([stormLevel])
		WindAdvantage = randf_range(-1, 1)
	
	
func SetGroundOffset(offset : Vector2) -> void:
	var Mat : ShaderMaterial = $Ground.material
	Mat.set_shader_parameter("offset" ,offset / 3000)
##----------------------------------------------------------------------##
func _exit_tree() -> void:
	MusicManager.GetInstance().SwitchMusic(false)
	for g in PlayerCombatants:
		g.MandatoryTarget = null
	for g in PlayerReserves:
		g.MandatoryTarget = null
	for g in EnemyCombatants:
		g.MandatoryTarget = null
	for g in EnemyReserves:
		g.MandatoryTarget = null
		
##----------------------------------------------------------------------##
var CloudOffset = Vector2.ZERO

func _process(delta: float) -> void:
	#print_orphan_nodes()
	CloudOffset += ActualWindDir * delta * 0.01
	cloudRect.material.set_shader_parameter("Offset", CloudOffset)
	CloudNoise.offset.z += 0.01
##----------------------------------------------------------------------##
func StartFight() -> void:
	IntroDeclarationFinished()
	#Declaration("Fight Start", 1.5).ActionDeclarationFinished.connect(IntroDeclarationFinished)
	
##----------------------------------------------------------------------##
func Declaration(text : String, duration : float = 1.5) -> ActionDeclarationUI:
	var declaration : PackedScene = ResourceLoader.load(AcrionDeclarationScene)
	var act : ActionDeclarationUI = declaration.instantiate()
	add_child(act)
	act.DoActionDeclaration(text, duration)
	act.position = size / 2.0 - act.size / 2.0
	return act

##----------------------------------------------------------------------##
func IntroDeclarationFinished() -> void:
	#ActionDeclaration.ActionDeclarationFinished.disconnect(IntroDeclarationFinished)
	ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT)
	
	if (WindAdvantage > 0):
		Declaration("Favorable Winds", 1.5).ActionDeclarationFinished.connect(WindDeclarationFinished)
		for g in PlayerCombatants:
			g.PermaBuffSpeed(1 + g.WindPenalty)
			g.ShipViz.DoFloater("Speed +", Color(0.483, 1.0, 0.381))
		for g in PlayerReserves:
			g.PermaBuffSpeed(1 + g.WindPenalty)
		
		for g in EnemyCombatants:
			g.PermaDeBuffSpeed(g.WindPenalty)
			g.ShipViz.DoFloater("Speed -", Color(1.0, 0.0, 0.163))
		for g in EnemyReserves:
			g.PermaDeBuffSpeed(g.WindPenalty)
			
	else: if (WindAdvantage < 0):
		Declaration("Crosswind", 1.5).ActionDeclarationFinished.connect(WindDeclarationFinished)
		for g in PlayerCombatants:
			g.PermaDeBuffSpeed(g.WindPenalty)
			g.ShipViz.DoFloater("Speed -", Color(1.0, 0.0, 0.163))
		for g in PlayerReserves:
			g.PermaDeBuffSpeed(g.WindPenalty)
		
		for g in EnemyCombatants:
			g.PermaBuffSpeed(1 + g.WindPenalty)
			g.ShipViz.DoFloater("Speed +", Color(0.483, 1.0, 0.381))
		for g in EnemyReserves:
			g.PermaBuffSpeed(1 + g.WindPenalty)
	else:
		call_deferred("WindDeclarationFinished")

func WindDeclarationFinished() -> void:
	ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_WIND)
	#if (stormLevel > 0):
		#Declaration("Storm Level : {0}".format([stormLevel]), 2).ActionDeclarationFinished.connect(StormDeclarationFinished)
	#else:
	call_deferred("RunTurn")
	
func StormDeclarationFinished() -> void:
	ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_STORM)
	call_deferred("RunTurn")
	
##----------------------------------------------------------------------##
func ReplaceShip(Ship : BattleShipStats, TurnPosition : int, Friendly : bool) -> void:
	ActionList.RemoveShip(Ship)
	#Save the ships index in the turns array so that we can add this ship on same position
	var Position = ShipTurns.find(Ship)
	ShipTurns.erase(Ship)
	
	var NewCombatant : BattleShipStats
	
	if (Friendly and PlayerReserves.size() > 0):
		NewCombatant = PlayerReserves.pop_front()
		PlayerCombatants.append(NewCombatant)
		PlayerReserves.erase(NewCombatant)

		ShipTurns.insert(TurnPosition, NewCombatant)

	else: if (!Friendly and EnemyReserves.size() > 0):
		
		NewCombatant = EnemyReserves.pop_front()
		EnemyCombatants.append(NewCombatant)
		EnemyReserves.erase(NewCombatant)
		
		ShipTurns.insert(TurnPosition, NewCombatant)
	
	var NewVisuals 
	if (NewCombatant != null):
		NewVisuals = CreateShipVisuals(NewCombatant, Friendly)
		NewVisuals.visible = false
	else: if (CurrentTurn > Position):
		CurrentTurn -= 1
		
	#Play the dead animation on the ShipViz
	var Viz = Ship.ShipViz
	Viz.Fell.connect(ShipFell.bind(Viz))
	ShipBeingReplaced.append(Viz)
	Viz.Destroy()
	ShipReplecementFinished.emit()
	ShipBeingReplaced.erase(Viz)
	
	
	NewTurnStarted.disconnect(Viz.OnNewTurnStarted)
	
	if (NewVisuals != null):
		NewVisuals.visible = true
			
	UpdateFleetSizeAmmount()

func ShipFell(vis : CardFightShipViz2) -> void:
	vis.reparent($DeadShipLoc)

##----------------------------------------------------------------------##
func OnShuffling(t : bool) -> void:
	Shuffling = t
	var Performer = GetCurrentShip()
	if (t and Performer.Friendly):
		PopUpManager.GetInstance().DoFadeNotif("Shuffling Deck")

func TurnStarted(Performer : BattleShipStats) -> void:
	var data : Dictionary = {
			"actionType" : Card_Passive.ActionType.TURN_START,
			"Friendly" : GetShipsTeam(Performer),
			"Enemy" : GetShipEnemyTeam(Performer),
			"Performer" : Performer,
		}
		
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)

func TurnEnded(Performer : BattleShipStats) -> void:
	var data : Dictionary = {
			"actionType" : Card_Passive.ActionType.TURN_END,
			"Friendly" : GetShipsTeam(Performer),
			"Enemy" : GetShipEnemyTeam(Performer),
			"Performer" : Performer,
		}
		
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)

##----------------------------------------------------------------------##
##Called at the start of the game to create all the decks for all ships
func CreateDecks() -> void:
	#Create the deck
	var Ships : Array[BattleShipStats]
	Ships.append_array(PlayerReserves)
	Ships.append_array(EnemyReserves)
	
	for g in Ships:
		var D = Deck.NewDeck(g)

		if (IsShipFriendly(g)):
			D.DiscardChanged.connect(DiscardPileChanged)
			D.PileChanged.connect(DeckPileChanged)
		
		D.Shuffling.connect(OnShuffling)
		D.OnCardDrawn.connect(CardDrawn)
		D.OnCardExhausted.connect(CardExhausted)
		
		D.OnCardDiscarded.connect(CardDiscarded)
		D.MultiCardDrawn.connect(MultiCardDrawn)
		D.MultiSpecificDrawn.connect(MultiSpcificCardDrawn)
		



func FireTicked(Ship : BattleShipStats) -> void:
	var data : Dictionary = {
		"actionType" : Card_Passive.ActionType.FIRE_TICK,
		"Friendly" : GetShipsTeam(Ship),
		"Enemy" : GetShipEnemyTeam(Ship),
		"Receiver" : Ship,
	}
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)

func CardPlayed(Ship : BattleShipStats, C : CardStats) -> void:
	var data : Dictionary = {
		"actionType" : Card_Passive.ActionType.CARD_PLAYED,
		"Friendly" : GetShipsTeam(Ship),
		"Enemy" : GetShipEnemyTeam(Ship),
		"Performer" : Ship,
		"Receiver" : Ship,
		"Card" : C
	}
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	var data2 : Dictionary = {
		"actionType" : Card_Passive.ActionType.CARD_TYPE_IN_ROW_PLAYED,
		"Friendly" : GetShipsTeam(Ship),
		"Enemy" : GetShipEnemyTeam(Ship),
		"Performer" : Ship,
		"Card" : C
	}
	var AnimData2 = PassiveList.OnActionPerformed(data2)
	if (AnimData2.size() > 0):
		for g in AnimData2:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	

##----------------------------------------------------------------------##
func CardDrawn(C : CardStats, Manually : bool) -> void:
	var Performer = GetCurrentShip()
	var data : Dictionary = {
		"actionType" : Card_Passive.ActionType.CARD_DRAWN,
		"Friendly" : GetShipsTeam(Performer),
		"Enemy" : GetShipEnemyTeam(Performer),
		"Performer" : Performer,
		"Receiver" : Performer,
		"ManualDraw" : Manually,
	}
	
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	if (!Performer.Friendly):
		PlaceCardInEnemyHand(Performer, C)

	else:
		var c = CardScene.instantiate() as Card
		c.SetCardBattleStats(Performer, C)
		
		var Placed = await PlaceCardInPlayerHand(Performer, c)
		
		if (!Placed):
			c.queue_free()

func CardExhausted(_C : CardStats, _Manual : bool) -> void:
	var Performer = GetCurrentShip()
	if (Performer.Friendly):
		PopUpManager.GetInstance().DoFadeNotif("Card Exhausted")

##----------------------------------------------------------------------##
func CardDiscarded(C : CardStats, Manually : bool) -> void:
	var Performer = GetCurrentShip()
	if (Performer.Friendly):
		PopUpManager.GetInstance().DoFadeNotif("Card Discarded")
		
	var data : Dictionary = {
		"actionType" : Card_Passive.ActionType.CARD_DISCARDED,
		"Friendly" : GetShipsTeam(Performer),
		"Enemy" : GetShipEnemyTeam(Performer),
		"Performer" : Performer,
		"Receiver" : Performer,
		"ManualDraw" : Manually,
	}
	
	var AnimData = PassiveList.OnActionPerformed(data)
	if (AnimData.size() > 0):
		for g in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	#if (Manually):
		#StoredEnergy += 1
		#if (StoredEnergy == 2):
			#StoredEnergy = 0
			#Performer.SetEnergy(Performer.Energy + 1)
			#PopUpManager.GetInstance().DoFadeNotif("Card recycled")
	
	HandleDiscardModules(Performer, C)

##----------------------------------------------------------------------##
func MultiSpcificCardDrawn(DrawnCards : Array[CardStats]) -> void:
	var Performer = GetCurrentShip()
	if (DrawnCards.size() == 0):
		return
	for card in DrawnCards:
		var data : Dictionary = {
			"actionType" : Card_Passive.ActionType.CARD_DRAWN,
			"Friendly" : GetShipsTeam(Performer),
			"Enemy" : GetShipEnemyTeam(Performer),
			"Performer" : Performer,
			"Receiver" : Performer,
			"ManualDraw" : false,
		}
		var AnimData = PassiveList.OnActionPerformed(data)
		if (AnimData.size() > 0):
			for g in AnimData:
				HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	if (IsShipFriendly(Performer)):
		CardSelect.SetCardsPick(Performer, DrawnCards)
		SelectingTarget = true
		var Picked = await CardSelect.CardSelected
		SelectingTarget = false
		Performer.deck.DrawSpecific(DrawnCards[Picked])
	else:
		var randomIndex : int = Rand.InstanceRandom.RandIRange(0, DrawnCards.size() - 1)
		Performer.deck.DrawSpecific(DrawnCards[randomIndex])
		
##----------------------------------------------------------------------##
func MultiCardDrawn(DrawnCards : Array[CardStats], discardAmm : int) -> void:
	var CardsToDiscard : Array[CardStats] = []
	var Performer = GetCurrentShip()
	
	for card in DrawnCards:
		var data : Dictionary = {
			"actionType" : Card_Passive.ActionType.CARD_DRAWN,
			"Friendly" : GetShipsTeam(Performer),
			"Enemy" : GetShipEnemyTeam(Performer),
			"Performer" : Performer,
			"Receiver" : Performer,
			"ManualDraw" : false,
		}
		var AnimData = PassiveList.OnActionPerformed(data)
		if (AnimData.size() > 0):
			for g in AnimData:
				HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	if (IsShipFriendly(Performer)):
		while CardsToDiscard.size() < discardAmm:
			CardSelect.SetCardsDiscard(Performer, DrawnCards)
			SelectingTarget = true
			var ToDiscard : int = await CardSelect.CardSelected
			SelectingTarget = false
			var Ca = DrawnCards[ToDiscard]
			DrawnCards.erase(Ca)
			CardsToDiscard.append(Ca)
			Performer.deck.DiscardCard(Ca)
			HandleDiscardModules(Performer, Ca)
		for g in DrawnCards:
			var c = CardScene.instantiate() as Card
			c.SetCardBattleStats(Performer, g)
			
			var Placed = await PlaceCardInPlayerHand(Performer, c)
			
			await Helper.wait(0.2)
			ExternalUI.DeckUI.OnCardDrawn()
			
			if (!Placed):
				c.queue_free()
	else:
		while CardsToDiscard.size() < discardAmm:
			var randomIndex : int = Rand.InstanceRandom.RandIRange(0, DrawnCards.size() - 1)
			var ToDiscard = DrawnCards[randomIndex]
			DrawnCards.remove_at(randomIndex)
			CardsToDiscard.append(ToDiscard)
			Performer.deck.DiscardCard(ToDiscard)
			HandleDiscardModules(Performer, ToDiscard)
		
		for g in DrawnCards:
			PlaceCardInEnemyHand(Performer, g)

	
##----------------------------------------------------------------------##
func DiscardPileChanged(t : bool) -> void:
	if (t):
		ExternalUI.DiscardPile.OnCardDiscarded()
	else:
		ExternalUI.DiscardPile.OnCardRemoved()
##----------------------------------------------------------------------##
func DeckPileChanged(t : bool) -> void:
	if (t):
		ExternalUI.DeckUI.OnCardAdded(ExternalUI.DiscardPile.global_position)
	else:
		ExternalUI.DeckUI.OnCardDrawn()
##----------------------------------------------------------------------##
static func speed_comparator(a, b):
	if a.GetSpeed() > b.GetSpeed():
		return true  # -1 means 'a' should appear before 'b'
	elif a.GetSpeed()< b.GetSpeed():
		return false  # 1 means 'b' should appear before 'a'
	return true
##----------------------------------------------------------------------##
func ShipVizPressed(Ship : BattleShipStats) -> void:
	var CardFightShipInfoScene : PackedScene = ResourceLoader.load(ShipInfoSceneFile)
	var Scene = CardFightShipInfoScene.instantiate() as CardFightShipInfo
	Scene.SetUpShip(Ship)
	add_child(Scene)
##----------------------------------------------------------------------##
#/////////////////////////////////////////////////
#██████  ██   ██  █████  ███████ ███████ ███████ 
#██   ██ ██   ██ ██   ██ ██      ██      ██      
#██████  ███████ ███████ ███████ █████   ███████ 
#██      ██   ██ ██   ██      ██ ██           ██ 
#██      ██   ██ ██   ██ ███████ ███████ ███████ 
#/////////////////////////////////////////////////



##----------------------------------------------------------------------##
func RunTurn() -> void:
	if (GameOver):
		return
	if (TurnType == CardFightTurnType.SET):
		Declaration("Pick Phase", 1.5).ActionDeclarationFinished.connect(PickPhase)
	else: if (TurnType == CardFightTurnType.TURN):
		Declaration("Enemy Pick Phase", 1.5).ActionDeclarationFinished.connect(PickPhase)
		
##----------------------------------------------------------------------##
func PickPhase() -> void:
	if (GameOver):
		return
	CurrentPhase = CardFightPhase.ACTION_PICK
	CurrentTurn = 0
	
	NewTurnStarted.emit()
	
	ProgressBuffsForCurrentShip()
	
##----------------------------------------------------------------------##
func ProgressBuffsForCurrentShip() -> void:
	if (GameOver):
		return
	if (CurrentTurn < ShipTurns.size()):
		var CurrentShip = GetCurrentShip()
		var viz = CurrentShip.ShipViz
		var ExpiredBuffs = CurrentShip.UpdateBuffs()
		CurrentTurn = CurrentTurn + 1
		
		if (ExpiredBuffs.size() > 0):
			var d : Floater
			for g in ExpiredBuffs:
				d = DamageFloater.instantiate()
				d.modulate = Color(1,0,0,1)
				d.text = g + " +\nExpired"
				add_child(d)
				d.global_position = (viz.global_position + (viz.size / 2)) - d.size / 2
			d.Ended.connect(ProgressBuffsForCurrentShip)
		else:
			ProgressBuffsForCurrentShip()
		
		UpdateShipStats(CurrentShip)
	else:
		PickPhaseStart()
		
##----------------------------------------------------------------------##
func PickPhaseStart() -> void:
	if (GameOver):
		return
	CurrentTurn = 0
	
	if (TurnType == CardFightTurnType.SET):
		ShipTurns.sort_custom(speed_comparator)
	#ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_ACTION_PICK)

	CurrentPlayerLabel.visible = true
	
	StartCurrentShipsPickTurn()
	
##----------------------------------------------------------------------##
func StartCurrentShipsPickTurn() -> void:
	if (GameOver):
		return

	if (CurrentTurn < ShipTurns.size()):
		var Ship = GetCurrentShip()
		CurrentPlayerLabel.text = "{0} picking".format([Ship.Name])
		Declaration(Ship.Name + "'s turn", 1.5).ActionDeclarationFinished.connect(RunShipsTurn.bind(Ship))
		
		EnemyPickingMove = !IsShipFriendly(Ship)
	else:
		StartActionPerform()
		
##----------------------------------------------------------------------##
func RunShipsTurn(Ship : BattleShipStats) -> void:
	if (GameOver):
		return

	var viz = Ship.ShipViz
	viz.Enable()
	TurnStarted(Ship)
	
	ActionList.AddShip(Ship)
	if (IsShipFriendly(Ship)):
		if (Ship.deck.GetCardAmm() == 0):
			Ship.deck.ShuffleDiscardedIntoDeck();
			if (Ship.deck.GetCardAmm() == 0):
				PopUpManager.GetInstance().DoFadeNotif("{0}'s deck is empty. Turn skipped".format([Ship.Name]))
				PickingMoves = false
				PlayerActionPickingEnded.emit()
				return
		#ExternalUI.ToggleEnergyVisibility(true)
		ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_ENERGY)

		ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_RESERVES)
		
		RestartCards()
		
		PickingMoves = true
	else:
		if (Ship.deck.GetCardAmm() == 0):
			PopUpManager.GetInstance().DoFadeNotif("{0}'s deck is empty. Turn skipped".format([Ship.Name]))
			EnemyActionPickedEnded.emit()
			return
		EnemyPickingMove = true
		await Ship.deck.DrawCard()
		EnemyActionSelection(Ship)

##----------------------------------------------------------------------##
func OnCardDiscarded(C : Card, manually : bool = false) -> bool:
	if (GameOver or SurenderResponse):
		return false
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		return false
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		return false
	if (Shuffling):
		PopUpManager.GetInstance().DoFadeNotif("Shuffling in progress")
		return false
	if (manually and !C.CStats.CanManuallyDiscard):
		PopUpManager.GetInstance().DoFadeNotif("Card can't be manually discarded")
		return false
		
	var Ship = GetCurrentShip()
	
	Ship.deck.Hand.erase(C.CStats)
	Ship.deck.DiscardCard(C.CStats, manually)
	ExternalUI.UpdateCardsInHandAmm(Ship.deck.Hand.size(), MaxCardsInHand)
	return true
	
##----------------------------------------------------------------------##
func OnCardSelected(C : Card, target : BattleShipStats = null) -> bool:
	if (GameOver or SurenderResponse or ShipInspect):
		return false
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		return false
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		return false
	if (Shuffling):
		PopUpManager.GetInstance().DoFadeNotif("Shuffling in progress")
		return false
	if (!PickingMoves):
		return false
	
	if (TurnType == CardFightTurnType.TURN and PlayerPerformingMove):
		PopUpManager.GetInstance().DoFadeNotif("Already performing move")
		return false
	
	var Ship = GetCurrentShip()
	
	if (!C.CStats.CanBePlayedBy(Ship)):
		PopUpManager.GetInstance().DoFadeNotif("Ship is blocked from using\n{0} cards".format([CardStats.CardType.keys()[C.CStats.Type]]))
		return false
	
	var Cost = C.GetCost()
	if (C.CStats.Burned):
		Cost = 0
	
	if (Ship.Energy < Cost):
		ExternalUI.GetEnergyBar().NotifyNotEnough()
		PopUpManager.GetInstance().DoFadeNotif("Not enough energy")
		return false
	
	if (target != null and !IsTargetValid(C.CStats, Ship, target)):
		PopUpManager.GetInstance().DoFadeNotif("Invalid Target")
		return false
	
	if (C.CStats.Type == CardStats.CardType.OFFENSIVE and Ship.MandatoryTarget):
		target = Ship.MandatoryTarget
	
	PlayerPerformingMove = true
	
	Ship.SetEnergy(Ship.Energy - Cost)
	print("{0} has been removed from {1}'s hand.".format([C.CStats.GetCardName(), Ship.Name]))
	Ship.deck.Hand.erase(C.CStats)
	
	var pos = C.global_position
	var parent = C.get_parent()
	parent.remove_child(C)
	parent.queue_free()
	add_child(C)
	C.global_position = pos
	C.KillCard(0.5, true)
	
	#BurnSound()
		#S.volume_db = -10
	
	ExternalUI.UpdateCardsInHandAmm(Ship.deck.Hand.size(), MaxCardsInHand)
	
	var card = C.CStats
	if (!await HandleModules(Ship, C.CStats, target)):
		return false
	
	CardPlayed(Ship, card)
	
	PlayerPerformingMove = false
	if (Ship.deck.Hand.size() == 0 and Ship.Energy == 0 and Ship.EnergyReserves == 0):
		PlayerActionSelectionEnded()
	
	#else: if (Ship.deck.Hand.size() > 0 and Ship.Energy == 0):
		#ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_CARD_RECYCLE)
		#TODO add tutorial for discarding cards

	
	return true

##----------------------------------------------------------------------##
func CheckIfToDraw(Ship : BattleShipStats, Acts : Array[CardStats]) -> Array[CardStats]:
	if (Acts.size() == 0 and Ship.Energy > 0 and Ship.deck.Hand.size() < MaxCardsInHand):
		print("{0} draws a card".format([Ship.Name]))
		Ship.Energy -= 1
		await Ship.deck.DrawCard()
		Acts.clear()
		return Ship.deck.Hand.duplicate()
	return Acts

##----------------------------------------------------------------------##
#Function used by enemies to pick moves
func EnemyActionSelection(Ship : BattleShipStats) -> void:
	#Add the energy to the current ship
	
	var outNumberedBonus : float = max(0, PlayerCombatants.size() - EnemyCombatants.size())
	if (outNumberedBonus > 0):
		PopUpManager.GetInstance().DoFadeNotif("Ship outnumbered\nBonus Energy Provided")
	#since max fleet ammount is 3 this number can't be more than 2, and since we normalise it we
	var finalTurnEnergy : int = TurnEnergy + roundi(TurnEnergy * outNumberedBonus)
	
	#TODO maybe find a better way to use reserves for enemies instead of using them at the start
	Ship.Energy = finalTurnEnergy + Ship.EnergyReserves
	Ship.EnergyReserves = 0
	#Store the fire extinguish to always use it at the end. We want to avoid having enemy extinguish fires and then start them again
	var endTurnActions : Array[CardStats]
	
	var AvailableActions = Ship.deck.Hand.duplicate()
	#Print ships actions
	var Actions = ""
	for g : CardStats in AvailableActions:
		Actions += g.GetCardName() + ", "
	print("{0}'s hand : {1}".format([Ship.Name, Actions]))
	
	var actionLog : PackedStringArray
	
	while (AvailableActions.size() > 0 and !GameOver):
		var randomActionIndex : int = Rand.InstanceRandom.RandIRange(0, AvailableActions.size() -1)
		var Action : CardStats = AvailableActions[randomActionIndex]
		 
		var ActionCost = Action.Energy
		if (Action.Burned):
			ActionCost = 0
			
		actionLog.append("{0} tries to player card {1}".format([Ship.Name, Action.GetCardName()]))
		AvailableActions.erase(Action)
		
		if (Action.CanBePlayedBy(Ship) and CheckConditions(Action, ActionCost, Ship, endTurnActions)): #Check if can be played
			Ship.Energy -= ActionCost
			Ship.deck.Hand.erase(Action)
			
			if (Action.ForceUseAtEnd):
				endTurnActions.append(Action)
				Ship.deck.DiscardPile.append(Action)
			else:
				actionLog.append("{0} uses {1}".format([Ship.Name, Action.GetCardName()]))
				var SelectedAction : CardStats = Action.duplicate()
				
				if (SelectedAction.Type == CardStats.CardType.OFFENSIVE and Ship.MandatoryTarget):
					await HandleModules(Ship, SelectedAction, Ship.MandatoryTarget)
				else:
					await HandleModules(Ship, SelectedAction)
					
				CardPlayed(Ship, SelectedAction)
		
		AvailableActions = await CheckIfToDraw(Ship, AvailableActions)
	
	for g in endTurnActions:
		await HandleModules(Ship, g)
		CardPlayed(Ship, g)
		
	actionLog.append("{0} ended their turn with {1} exess energy".format([Ship.Name, Ship.Energy]))
	if (LOG_ENEMY_LOGIC):
		print(actionLog)
		
	EnemyActionPickedEnded.emit()

##----------------------------------------------------------------------##
func CheckConditions(Action : CardStats, Cost : int, Ship : BattleShipStats, endTurnActions : Array[CardStats] ) -> bool:
	var conditionCheck : bool = true
	var conditionFailReason : String = ""
	
	if (Cost > Ship.Energy):
		conditionFailReason = "Reason : not enough energy"
		conditionCheck = false
	else: if (Action.UseConditions.has(CardStats.CardUseCondition.ON_FIRE) and !Ship.IsOnFire):
		conditionFailReason = "not on fire"
		conditionCheck = false
	##NO SOLO
	else: if (Action.UseConditions.has(CardStats.CardUseCondition.NO_SOLO) and EnemyCombatants.size() == 1):
		conditionFailReason = "Is alone"
		conditionCheck = false
	##ENERGY DEPENDANT
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENERGY_DEPENDANT) and Ship.Energy == 0):
		conditionFailReason = "card is energy dependant and user has no energy"
		conditionCheck = false
	##RESERVE DEPENDANT
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.RESERVE_DEPENDANT) and Ship.EnergyReserves == 0):
		conditionFailReason = "no Reserves"
		conditionCheck = false
	##ENOUGH TURNS
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENOUGH_TURNS_PASSED) and CurrentTurn > ShipTurns.size() / 2.0):
		conditionFailReason = ""
		conditionCheck = false
	##HAS DEBUFF
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.HAS_DEBUFF) and !Ship.HasDebuff()):
		conditionFailReason = "No Debuffs"
		conditionCheck = false
	##ENOUGH HP
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENOUGH_HP) and (Ship.CurrentHull / Ship.Hull) * 100 < 10):
		conditionFailReason = "Not enough HP"
		conditionCheck = false
	##ENOUGH DEF
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENOUGH_DEF) and Ship.GetDef() <= 0):
		conditionFailReason = "Not enough Deffence"
		conditionCheck = false
	##ENOUGH FP
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENOUGH_FP) and Ship.GetFirePower() <= 0):
		conditionFailReason = "Not enough Firepower"
		conditionCheck = false
	##ENOUGH SPEED
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.ENOUGHT_SPEED) and Ship.GetSpeed() <= 0):
		conditionFailReason = "Not enough speed"
		conditionCheck = false
	##NOT_LAST
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.NOT_LAST) and CurrentTurn == ShipTurns.size() - 1):
		conditionFailReason = "Is playing last"
		conditionCheck = false
	##TEAM ENOUGH FP // At least one ship with non zero firepower
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.TEAM_ENOUGH_FP) and !TeamHasFP(GetShipsTeam(Ship))):
		conditionFailReason = "No team member with non zero Firepower"
		conditionCheck = false
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.NO_DUPLICATES) and (ActionList.ShipHasAction(Ship, Action) or ActionIn(endTurnActions, Action))):
		conditionFailReason = "can't play multiple of this card in same turn"
		conditionCheck = false
	else : if (Action.UseConditions.has(CardStats.CardUseCondition.DAMAGED_PARTS) and !Ship.HasDamagedParts()):
		conditionFailReason = "No damaged parts"
		conditionCheck = false
		
	if (!conditionCheck):
		print("{0} | CANT PLAY {1} | Reason : {2}".format([Ship.Name, Action.GetCardName(), conditionFailReason]))
	return conditionCheck

func ActionIn(endTurnActions : Array[CardStats], action : CardStats) -> bool:
	for g in endTurnActions:
		if (g.GetCardName() == action.GetCardName()):
			return true
	return false

##----------------------------------------------------------------------##
func TeamHasFP(team : Array[BattleShipStats]) -> bool:
	for g in team:
		if (g.GetFirePower() > 0):
			return true
	return false

##----------------------------------------------------------------------##
func PlayerActionSelectionEnded() -> void:
	if (GameOver or SurenderResponse):
		return
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		return
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		return
	if (CurrentPhase != CardFightPhase.ACTION_PICK):
		PopUpManager.GetInstance().DoFadeNotif("Can't perform outside of Action Pick phase")
		return
	if (!PickingMoves):
		return
	
	PickingMoves = false
	var ship = GetCurrentShip()
	ExternalUI.ToggleHandInput(false)
	
	var en = ship.Energy
	ship.SetEnergy(0)
	ship.SetReserves(ship.EnergyReserves + en)
	
	var cardsToDiscard = ExternalUI.GetPlayerCardPlecement().get_children()
	if (cardsToDiscard.size() > 0):
		if (cardsToDiscard.size() > 1): 
			ExternalUI.MergeCardsInHand()
			await Helper.wait(0.25)

		for g in range(cardsToDiscard.size() - 1, -1, -1):
			var card : Card = cardsToDiscard[g]
			ExternalUI.InsertCardToDiscard(card, false, false, 0.55)
			#await Helper.wait(0.1)
			if (is_instance_valid(card.CStats.OnLeftOnHandModule)):
				await HandleOnLeftOnHandModules(ship, card.CStats)
			#ship.deck.DiscardCard(g.CStats)
		await Helper.wait(1.0)
		ExternalUI.RestoreHand()
		
	ExternalUI.ToggleHandInput(true)
	
	ship.deck.Hand.clear()
	#GetShipViz(ShipTurns[CurrentTurn]).Dissable()
	PlayerActionPickingEnded.emit()
	
##----------------------------------------------------------------------##
func CurrentEnemyTurnEnded() -> void:
	var Ship = GetCurrentShip()
	var viz = Ship.ShipViz
	viz.Dissable()
	viz.OnActionsPerformed()
	EnemyPickingMove = false
	StoredEnergy = 0
	CurrentTurn = CurrentTurn + 1
	TurnEnded(Ship)
	
	if (TurnType == CardFightTurnType.TURN):
		var playerNext = IsShipFriendly(ShipTurns[CurrentTurn])
		if (playerNext):
			Declaration("Player Perform Phase", 1.5).ActionDeclarationFinished.connect(StartCurrentShipsPickTurn)
		else:
			StartCurrentShipsPickTurn()
	else:
		StartCurrentShipsPickTurn()
		
##----------------------------------------------------------------------##
func CurrentPlayerTurnEnded() -> void:
	ClearCards()

	ExternalUI.HideInfo()
	var Ship = GetCurrentShip()
	var viz = Ship.ShipViz
	viz.Dissable()
	viz.OnActionsPerformed()
	
	CurrentTurn = CurrentTurn + 1
	TurnEnded(Ship)
	StartCurrentShipsPickTurn()
	
##----------------------------------------------------------------------##
func StartActionPerform() -> void:
	CurrentPlayerLabel.visible = false
	ClearCards()
	ExternalUI.HideInfo()
	CurrentPhase = CardFightPhase.ACTION_PERFORM
	
	DoShipFireDamage()
	#if (TurnType == CardFightTurnType.SET):
		#Declaration("Perform Phase", 1.5).ActionDeclarationFinished.connect(ActionPerformPhase)
	#else: if (TurnType == CardFightTurnType.TURN):
		#Declaration("Enemy Perform Phase", 1.5).ActionDeclarationFinished.connect(ActionPerformPhase)

##----------------------------------------------------------------------##
#func ActionPerformPhase() -> void:
	#ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_ENEMY_ACTION_PERFORM)
	#
	#CurrentPlayerLabel.visible = true
	#CurrentTurn = 0
	#
	#StartCurrentShipsPerformTurn()
	
##----------------------------------------------------------------------##
#func StartCurrentShipsPerformTurn() -> void:
	#if (GameOver):
		#return
	#
	#if (CurrentTurn < ShipTurns.size()):
		#var Ship = GetCurrentShip()
		#
		#if (TurnType == CardFightTurnType.SET):
			#CurrentPlayerLabel.text = "{0} performing actions".format([Ship.Name])
			#PerformActions(Ship)
		#else:
			#if (!IsShipFriendly(Ship)):
				#CurrentPlayerLabel.text = "{0} performing actions".format([Ship.Name])
				#PerformActions(Ship)
			#else:
				#CurrentTurn = CurrentTurn + 1
				#StartCurrentShipsPerformTurn()
		#return
		#
	#CurrentPlayerLabel.visible = false
	#
	#CurrentTurn = 0
	#
	#DoShipFireDamage()
	
##----------------------------------------------------------------------##
func DoShipFireDamage() -> void:
	#Itterate through all ships
	for Ship in ShipTurns:
		var viz = Ship.ShipViz
		#If ship is on file do damage
		if (Ship.IsOnFire):
			
			#Do damage floater
			var d = DamageFloater.instantiate() as Floater
			if (Ship.IsSeverelyBurnt()):
				d.text = "Severe\nFire Damage"
			else:
				d.text = "Fire Damage"
			d.modulate = Color(1,0,0,1)
			viz.add_child(d)
			d.global_position = (viz.global_position + (viz.size / 2)) - d.size / 2
			
			#Make sure that the game is not over, if it is, break out of the loop
			Ship.DamageShip(Ship.GetFireDamage(), false, false, true)
			if (GameOver):
				break
			
			FireTicked(Ship)
			#Wait for damage floaer if not finished
			if (d != null):
				await d.Ended
			
			#Store this turn's fire damage
			Ship.TurnsOnFire += 1
			

	FireDamageFinished()
	
##----------------------------------------------------------------------##
func FireDamageFinished() -> void:
	if (GameOver):
		return
	RefundUnusedCards()
	ActionList.Clear()
	
	call_deferred("RunTurn")

##----------------------------------------------------------------------##
#Refunds cards that consume inventory items if the card wasnt used in the end
func RefundUnusedCards() -> void:
	for Ship in PlayerCombatants:
		var Acts = ActionList.GetShipsActions(Ship)
		for z in Acts:
			var ShipAction = z as CardFightAction
			#if (!ShipAction.Action.ShouldConsume()):
				#continue
			RefundCardToShip(ShipAction.Action, Ship)
			Ship.ShipViz.ActionRemoved(ResourceLoader.load(ShipAction.Action.txFile))
	for Ship in EnemyCombatants:
		if (Ship == null):
			continue
		var Acts = ActionList.GetShipsActions(Ship)
		for z in Acts:
			var ShipAction = z as CardFightAction
			#if (!ShipAction.Action.ShouldConsume()):
				#continue
			RefundCardToShip(ShipAction.Action, Ship)
			Ship.ShipViz.ActionRemoved(ResourceLoader.load(ShipAction.Action.txFile))
			
##----------------------------------------------------------------------##
func RefundCardToShip(C : CardStats, Ship : BattleShipStats):
	print("{0} got refunded a {1} card for not using it.".format([Ship.Name, C.GetCardName()]))
	Ship.deck.DiscardPile.append(C)
	C.EnergyReduction = 0
	Ship.deck.DiscardChanged.emit(true)
	#HandleDiscardModules(Ship, C)
	
##----------------------------------------------------------------------##
func RestartCards() -> void:
	ClearCards()
	
	var currentship = GetCurrentShip()
	
	#for each outnumbered ammount we add energy
	#this function is used only for player so we dont need to check if friendly
	#cap it at 0 so that we don't remove energy when you are part of bigger fleet
	var outNumberedBonus : float = max(0, EnemyCombatants.size() - PlayerCombatants.size())
	if (outNumberedBonus > 0):
		PopUpManager.GetInstance().DoFadeNotif("Ship outnumbered\nBonus Energy Provided")
		ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_OUTNUMER_BONUS)
	
	var currentTurnEnergy = TurnEnergy
	#if (stormLevel > 4):
		#currentTurnEnergy -= 1
	#since max fleet ammount is 3 this number can't be more than 2, and since we normalise it we
	var finalTurnEnergy = currentTurnEnergy + outNumberedBonus
	
	ExternalUI.GetEnergyBar().ChangeSegmentAmm(finalTurnEnergy)
	ExternalUI.GetReserveBar().ChangeSegmentAmm(currentship.EnergyReserves)
	
	currentship.SetEnergy(finalTurnEnergy)
	currentship.SetReserves(currentship.EnergyReserves)
	UpdateHandCards()
	
	ExternalUI.DiscardPile.UpdateDiscardPileAmmount(currentship.deck.DiscardPile.size())
	ExternalUI.DeckUI.UpdateDeckPileAmmount(currentship.deck.DeckPile.size())
	#GetShipViz(ShipTurns[CurrentTurn]).Enable()
	
	var cardsToPick = StartingCardAmm
	#if (stormLevel > 3):
		#cardsToPick -= 1
		
	for g in cardsToPick:
		await HandleDrawCard(currentship)
		await Helper.wait(0.1)

##----------------------------------------------------------------------##
# CALLED AT THE END. SHOWS ENDSCREEN WITH DATA COLLECTED AND WAITS FOR PLAYER 
func OnFightEnded(Won : bool) -> void:
	SlotVisualParent.visible = false
	
	var EndScene : PackedScene = ResourceLoader.load(EndSceneFile)
	var End = EndScene.instantiate() as CardFightEndScene
	var FrCombatants : Array[BattleShipStats]
	FrCombatants.append_array(PlayerCombatants)
	FrCombatants.append_array(PlayerReserves)
	FrCombatants.append_array(PlayerCasualties)
	
	var EnCombatants : Array[BattleShipStats]
	EnCombatants.append_array(EnemyCombatants)
	EnCombatants.append_array(EnemyReserves)
	EnCombatants.append_array(EnemyCasualties)
	
	var Data = BattleReportData.new()
	Data.SetData(Won, Clock.GetDateTimeString(), FundsToWin, DamageDone, DamageGot, DamageNeg, FrCombatants, EnCombatants, PlayerCasualties, EnemyCasualties, FightLoc)
	
	End.SetData(Data)
	add_child(End)

	var Survivors : Array[BattleShipStats]
	RefundUnusedCards()
	for g in PlayerCombatants:
		Survivors.append(g)
		g.MandatoryTarget = null
		if (g.ShipViz):
			g.ShipViz.queue_free()
	for g in PlayerCasualties:
		g.MandatoryTarget = null
		if (g.ShipViz):
			g.ShipViz.queue_free()
	for g in PlayerReserves:
		Survivors.append(g)
		g.MandatoryTarget = null
		
	for g in EnemyCombatants:
		Survivors.append(g)
		g.MandatoryTarget = null
		if (g.ShipViz):
			g.ShipViz.queue_free()
	for g in EnemyReserves:
		Survivors.append(g)
		g.MandatoryTarget = null
	for g in EnemyCasualties:
		g.MandatoryTarget = null
		if (g.ShipViz):
			g.ShipViz.queue_free()
	
	for g in Survivors:
		g.Cards.clear()
		g.Cards = g.deck.GetCardList()
	
	ExternalUI.TogglePlayerCardPlacement(false)
	ClearCards()
	
	var won = EnemyCombatants.size() + EnemyReserves.size() < PlayerCombatants.size() + PlayerReserves.size()
	End.ContinuePressed.connect(OnContinuePressed.bind(Survivors, won))
	End.RestartPressed.connect(OnRestartPressed)

func OnContinuePressed(Survivors : Array[BattleShipStats], won) -> void:
	CardFightEnded.emit(Survivors, won, FundsToWin)
	CardFightDestroyed.emit()

func OnRestartPressed() -> void:
	ExternalUI.TogglePlayerCardPlacement(true)
	GameOver = false
	FundsToWin = 0
	
	PlayerReserves.clear()
	for g in OriginalTeam:
		PlayerReserves.append(g.GetCopy())
	EnemyReserves.clear()
	for g in OriginalEnemyTeam:
		EnemyReserves.append(g.GetCopy())
		
	PlayerCasualties.clear()
	EnemyCasualties.clear()
	PlayerCombatants.clear()
	EnemyCombatants.clear()
	ShipTurns.clear()
	ActionList.Clear()
	PassiveList.Clear()
	
	CreateDecks()
	
	var EnReservesAmm : int = EnemyReserves.size()
	for g in min(MaxCombatants, EnReservesAmm):
		var NewCombatant = EnemyReserves.pop_front()
		EnemyCombatants.append(NewCombatant)
		EnemyReserves.erase(NewCombatant)
		CreateShipVisuals(NewCombatant, false)
		PassiveList.AddShip(NewCombatant)
		
	var PlReservesAmm : int = PlayerReserves.size()
	for g in min(MaxCombatants, PlReservesAmm):
		var NewCombatant = PlayerReserves.pop_front()
		PlayerCombatants.append(NewCombatant)
		PlayerReserves.erase(NewCombatant)
		CreateShipVisuals(NewCombatant, true)
		PassiveList.AddShip(NewCombatant)

	ShipTurns.append_array(EnemyCombatants)
	ShipTurns.append_array(PlayerCombatants)

	UpdateFleetSizeAmmount()
	ExternalUI.HideInfo()

	Helper.CallLater(StartFight, 2)

##----------------------------------------------------------------------##
#/////////////////////////////////////////////////////////////////////
#██   ██  █████  ███    ██ ██████  ██      ███████ ██████  ███████ 
#██   ██ ██   ██ ████   ██ ██   ██ ██      ██      ██   ██ ██      
#███████ ███████ ██ ██  ██ ██   ██ ██      █████   ██████  ███████ 
#██   ██ ██   ██ ██  ██ ██ ██   ██ ██      ██      ██   ██      ██ 
#██   ██ ██   ██ ██   ████ ██████  ███████ ███████ ██   ██ ███████ 
#/////////////////////////////////////////////////////////////////////
##----------------------------------------------------------------------##
func HandleDiscardModules(Performer : BattleShipStats, C : CardStats) -> void:
	var AnimData : Array[AnimationData]
	for Mod in C.OnDiscardModules.size():
		var Data : AnimationData
		
		var targets = await HandleTargets(C.OnDiscardModules[Mod], Performer)
		Data = HandleModule(Performer, C ,C.OnDiscardModules[Mod], targets)
		
		if (Mod < C.OnDiscardModules.size() - 1):
			await Helper.wait(0.2)
			
		if (Data != null):
			AnimData.append(Data)
		
	if (AnimData.size() > 0):
		await DoCardAnim(C, AnimData, Performer, Performer.Friendly)

##----------------------------------------------------------------------##
func HandleOnLeftOnHandModules(Performer : BattleShipStats, C : CardStats) -> void:
	var AnimData : Array[AnimationData]
	var Mod = C.OnLeftOnHandModule

	var Data : AnimationData
	
	var targets = await HandleTargets(Mod, Performer)
	Data = HandleModule(Performer, C ,Mod, targets)
		
	if (Data != null):
		AnimData.append(Data)
		
	if (AnimData.size() > 0):
		await DoCardAnim(C, AnimData, Performer, Performer.Friendly)

##----------------------------------------------------------------------##
func HandleModules(Performer : BattleShipStats, C : CardStats, targetOverride : BattleShipStats = null) -> bool:
	if (C.Burned):
		Performer.deck.DiscardCard(C)
	else:
		if (C.ShouldConsume()):
			for g : CardStats in Performer.Cards:
				if (g.IsSame(C)):
					Performer.Cards.erase(g)
					break
					
		else: if (C.ShouldExhaust()):
			Performer.deck.ExhaustCard(C)
		else:
			Performer.deck.DiscardCard(C)
			HandleDiscardModules(Performer, C)

	var AnimData : Array[AnimationData]
	for ModIndex in C.OnUseModules.size():
		var Mod = C.OnUseModules[ModIndex]
		
		var targets : Array[BattleShipStats] = [] 
		if (targetOverride != null and !Mod.AOE):
			targets.append(targetOverride)
		else:
			targets = await HandleTargets(Mod, Performer)
		
		if (Mod is OffensiveCardModule):
			if (Mod is EnergyOffensiveCardModule):
				var NewMod = Mod.duplicate()
				NewMod.StoredEnergy = Performer.Energy
				Performer.SetEnergy(0)
				AnimData.append_array(HandleOffensiveModule(Performer, C ,NewMod, targets, true))
			else:
				AnimData.append_array(HandleOffensiveModule(Performer, C ,Mod, targets, true))
				
		else: if (Mod is CounterCardModule or Mod is DamageReductionCardModule or Mod is InterceptModule):
			var ShipAction = CardFightAction.new()
			ShipAction.Action = C
			ShipAction.Targets = targets
			Performer.ShipViz.ActionPicked(C, ShipAction.Targets)
			ActionList.AddAction(Performer, ShipAction)
			if (!Performer.Friendly):
				DoCardSelectAnimation(C, Performer, Performer.ShipViz)
				await Helper.wait(0.6)
			
		else:
			var Data : AnimationData = HandleModule(Performer, C ,Mod, targets)
			if (Data != null):
				AnimData.append(Data)
			#if not on last module add small wait time to add spacing between their execution
		if (ModIndex < C.OnUseModules.size() - 1):
			await Helper.wait(0.2)

	if (C.Passive != null):
		PassiveList.AddPassive(Performer, C)
		Performer.ShipViz.PassiveAdded(C)
		AnimData.append(DeffensiveAnimationData.new())
	
	if (AnimData.size() > 0):
		await DoCardAnim(C, AnimData, Performer, Performer.Friendly)
		
	Performer.ShipViz.PlayAnim(C.PlayAnimation)
	
	return true

##----------------------------------------------------------------------##
func HandlePassiveModules(Performer : BattleShipStats, C : CardStats, targets : Array[BattleShipStats]) -> void:
	if (C.Passive.Module is OffensiveCardModule):
		if (C.Passive.Module is EnergyOffensiveCardModule):
			var NewMod = C.Passive.Module.duplicate()
			NewMod.StoredEnergy = Performer.Energy
			Performer.SetEnergy(0)
			C.Passive.Module = NewMod

		var data = HandleOffensiveModule(Performer, C ,C.Passive.Module, targets, false)
		if (data):
			DoCardAnim(C, data, Performer, Performer.Friendly)
	else:
		var Mod = C.Passive.Module
		var Data : AnimationData
		
		Data = HandleModule(Performer, C ,Mod, targets)

		if (Data != null):
			DoCardAnim(C, [Data], Performer, Performer.Friendly)

##----------------------------------------------------------------------##
##Handles offensive logic, checks for enemy counter cards and plays offensive animation
func HandleOffensiveModule(Performer : BattleShipStats, Action : CardStats , Mod : OffensiveCardModule, TargetShips : Array[BattleShipStats], direct : bool) -> Array[AnimationData]:
	var AnimData : Array[AnimationData]
	var Friendly = IsShipFriendly(Performer)

	var AtackType = Mod.AtackType
	
	if (!Mod.AOE):
		var EnemyTeam : Array[BattleShipStats] = GetShipEnemyTeam(Performer)
		for enemy : BattleShipStats in EnemyTeam:
			if enemy in TargetShips: #we dont want to intercept atack that already is comming to us
				continue
			for Act : CardFightAction in ActionList.GetShipsActions(enemy):
				var found : bool = false
				for mod in Act.Action.OnUseModules:
					if (mod is InterceptModule):
						TargetShips.clear()
						TargetShips.append(enemy)
						var TargetViz = enemy.ShipViz
						
						
						TargetViz.ActionRemoved(ResourceLoader.load(Act.Action.txFile))
						ActionList.RemoveActionFromShip(enemy, Act.Action)
						enemy.deck.DiscardCard(Act.Action)
						PopUpManager.GetInstance().DoFadeNotif("Attack Intercepted")
						found = true
						break
				if (found):
					break
	
	#List containing targets and a bool saying if target has def
	var TargetList : Dictionary[BattleShipStats, Dictionary]
	
	for g in TargetShips:
		var Counter : CardStats
		var CounterMod : CardModule
		
		for Act : CardFightAction in ActionList.GetShipsActions(g):
			for mod in Act.Action.OnUseModules:
				if (mod is CounterCardModule or mod is DamageReductionCardModule):
					#check if this card can counter the current attack
					if (mod.CounterType == AtackType or mod.CounterType == OffensiveCardModule.AtackTypes.ANY_ATACK):
						Counter = Act.Action
						CounterMod = mod
						break
			if (Counter):
				break
			
		var Data : Dictionary = {
			"Def" : Counter,
			"DefMod" : CounterMod,
			"Viz" : g.ShipViz.ShipIcon
		}
		TargetList[g] = Data
	
	#remove attack action from UI, only relevany for enemies
	Performer.ShipViz.ActionRemoved(ResourceLoader.load(Action.txFile))
	
	var AtackData = OffensiveAnimationData.NewData(Mod, Performer.ShipViz.ShipIcon, TargetList)
	AnimData.append(AtackData)
	
	var DamageCallables : Array[Callable]
	
	var AtackConnected = false
	
	for g in TargetList:
		var currentConnected : bool = false
		var Def = TargetList[g]["Def"] as CardStats
		
		if (Def):
			
			var TargetViz = g.ShipViz
			
			TargetViz.ActionRemoved(ResourceLoader.load(Def.txFile))
			ActionList.RemoveActionFromShip(g, Def)
			if (Def.ShouldConsume()):
				pass
			else: if (Def.ShouldExhaust()):
				g.deck.ExhaustCard(Def)
			else:
				g.deck.DiscardCard(Def)
				HandleDiscardModules(Performer, Def)
				
			if (!Friendly):
				DamageNeg += Mod.GetFinalDamage(Performer, Action.GetTier())
				
			var CounterMod : CardModule = TargetList[g]["DefMod"]
			
			if (CounterMod is DamageReductionCardModule):
				var tar : Array[BattleShipStats]
				if (CounterMod.OnSuccesfullDeffenceModulesUseSelf):
					tar.append(g)
				else:
					tar.append(Performer)
				var DamageReduction = Mod.GetFinalDamage(Performer,Action.GetTier()) * CounterMod.GetReductionPercent(Def.GetTier())
				var c = Callable.create(g, "DamageShip").bind(Mod.GetFinalDamage(Performer,Action.GetTier()) - DamageReduction, direct, Mod.CauseFile, Mod.SkipShield, Performer)
				DamageCallables.append(c)
				for SDefMod in CounterMod.OnSuccesfullDeffenceModules:
					AnimData.append(HandleModule(g, Def, SDefMod, tar))
				AtackConnected = true
				currentConnected = true
	
			else: if (CounterMod is CounterCardModule):
				var tar : Array[BattleShipStats]
				if (CounterMod.OnSuccesfullDeffenceModulesUseSelf):
					tar.append(g)
				else:
					tar.append(Performer)
				for SDefMod in CounterMod.OnSuccesfullDeffenceModules:
					AnimData.append(HandleModule(g, Def, SDefMod, tar))
					
			else:
				var c = Callable.create(g, "DamageShip").bind(Mod.GetFinalDamage(Performer,Action.GetTier()), direct, Mod.CauseFile, Mod.SkipShield, Performer)
				DamageCallables.append(c)
		else:
			AtackConnected = true
			currentConnected = true
			var c = Callable.create(g, "DamageShip").bind(Mod.GetFinalDamage(Performer,Action.GetTier()), direct, Mod.CauseFile, Mod.SkipShield, Performer)
			DamageCallables.append(c)
		
		if (currentConnected):
			var attackData = HandleModule(Performer, Action, Mod, TargetList.keys())
			if (attackData):
				AnimData.append(attackData)
			#Apply effects based on if card was connected or not
			if (Mod.forEachHit):
				for SAtMod in Mod.OnSuccesfullAtackModules:
					AnimData.append(HandleModule(Performer, Action, SAtMod, TargetList.keys()))
		else: if (Mod.forEachMis):
			for SAtMod in Mod.OnUnSuccesfullAtackModules:
				AnimData.append(HandleModule(Performer, Action, SAtMod, TargetList.keys()))
	
	#Apply effects based on if card was connected or not
	if (!Mod.forEachHit and AtackConnected):
		for SAtMod in Mod.OnSuccesfullAtackModules:
			AnimData.append(HandleModule(Performer, Action, SAtMod, TargetList.keys()))
	else: if (!Mod.forEachMis and !AtackConnected):
		for SAtMod in Mod.OnUnSuccesfullAtackModules:
			AnimData.append(HandleModule(Performer, Action, SAtMod, TargetList.keys()))
		
	for SAtMod in Mod.OnAtackModules:
		AnimData.append(HandleModule(Performer, Action, SAtMod, TargetList.keys()))

	AtackData.Callables = DamageCallables

	var ExpiredBuffs = Performer.UpdateAttackBuffs()
	var viz = Performer.ShipViz.ShipIcon
	if (ExpiredBuffs.size() > 0):
		var d : Floater
		for g in ExpiredBuffs:
			d = DamageFloater.instantiate()
			d.modulate = Color(1,0,0,1)
			d.text = g + " +\nExpired"
			add_child(d)
			d.global_position = (viz.global_position + (viz.size / 2)) - d.size / 2
	
	return AnimData
	#await DoCardAnim(Action, AnimData, Performer, Friendly)
	
##----------------------------------------------------------------------##
func HandleModule(Performer : BattleShipStats, C : CardStats, Mod : CardModule, Targets : Array[BattleShipStats] = []) -> AnimationData:
	var AnimData : AnimationData = Mod.Handle(Performer, C, Targets)
	return AnimData
	
##----------------------------------------------------------------------##
##Checks if card can be used on selected targets.
##Here we set rules for target picking
func IsTargetValid(card : CardStats, User : BattleShipStats, target : BattleShipStats = null) -> bool:
	for Mod in card.OnUseModules:
		
		if (Mod is DeffenceCardModule):
			if (!Mod.NeedsTargetSelect()):
				continue
				
			if (!Mod.SelfUse and target == User):
				return false
			if (Mod.SelfUse and target != User and !Mod.CanBeUsedOnOther and !Mod.AOE):
				return false
			if (!IsShipFriendly(target)):
				return false
		else: if (Mod is OffensiveCardModule):
			if (IsShipFriendly(target)):
				return false
	
	if (card.Passive != null):
		if (User != target):
			return false
	
	return true

##----------------------------------------------------------------------##
func HandleTargets(Mod : CardModule, User : BattleShipStats, _targetOverride : BattleShipStats = null) -> Array[BattleShipStats]:
	var Targets : Array[BattleShipStats]
	if (!Mod.NeedsTargetSelect()):
		return Targets
		
	var Friendly = IsShipFriendly(User)
	# we handle deffensive target picking a bit differently
	if (Mod is DeffenceCardModule):
		var Team = GetShipsTeam(User)
		if (!Mod.SelfUse):
			Team.erase(User)
		#If aoe pick all team either if enemy of player
		if (Mod.AOE):
			for g in Team:
				Targets.append(g)
		else: if Team.size() == 1:
			Targets.append(Team[0])
			
		#If can be used on others prompt player to choose, or if enemy pick randomly
		else: if Mod.CanBeUsedOnOther:
			if (Friendly):
				if (Team.size() > 0):
					ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_TARGET_PICKING)
					
				TargetSelect.SetEnemies(Team)
				SelectingTarget = true
				var Target = await TargetSelect.EnemySelected
				if (Target != null):
					Targets.append(Target)
				SelectingTarget = false
			else:
				if (Mod is BuffModule):
					Targets.append(GetTargetWithBiggestStat(Team, Mod.StatToBuff))
				else:
					var randomTargetIndex : int = Rand.InstanceRandom.RandIRange(0, Team.size() - 1)
					Targets.append(Team[randomTargetIndex])
		#if nothing of the above counts pick the user as the target
		else:
			Targets = [User]
	else:
		var EnemyTeam = GetShipEnemyTeam(User)
		#If aoe pick all enemy team either if enemy of player
		if (Mod.AOE):
			for g in EnemyTeam:
				Targets.append(g)
		#If there is only 1 
		else: if EnemyTeam.size() == 1:
			Targets.append(EnemyTeam[0])
		else:
			if (Friendly):
				if (EnemyTeam.size() > 0):
					ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_TARGET_PICKING)

				TargetSelect.SetEnemies(EnemyTeam)
				SelectingTarget = true
				var Target = await TargetSelect.EnemySelected
				if (Target != null):
					Targets.append(Target)
				SelectingTarget = false
			else:
				var t = GetBestTargetForAtack(EnemyTeam, Mod)
				if (t):
					Targets.append(t)
	
	return Targets
	
##----------------------------------------------------------------------##
func GetBestTargetForAtack(Candidates : Array[BattleShipStats], attack : CardModule) -> BattleShipStats:
	if (Candidates.size() == 0):
		return null
	#find the ship with bigger firepower
	var biggestAttack : float = 0
	for g in Candidates:
		var fp = g.GetFirePower()
		if (biggestAttack < fp):
			biggestAttack = fp
	
	#calculate weights
	var points_list : PackedFloat32Array
	for g in Candidates:
		var remainingHealthNormalised = (g.	Hull - g.CurrentHull) / g.Hull
		var threatLevel = g.GetFirePower() / biggestAttack
		var points = (g.DefDebuff * 10) + threatLevel + remainingHealthNormalised
		if (attack is OffensiveCardModule):
			var AtackType = attack.AtackType
			for Act : CardFightAction in ActionList.GetShipsActions(g):
				for mod in Act.Action.OnUseModules:
					if (mod is CounterCardModule or mod is DamageReductionCardModule):
						#check if this card can counter the current attack
						if (mod.CounterType == AtackType or mod.CounterType == OffensiveCardModule.AtackTypes.ANY_ATACK):
							points *= 0.5
							break
						
		points_list.append(max(0.2, points))
	
	var pickedIndex = Rand.InstanceRandom.RandWeighted(points_list)

	return Candidates[pickedIndex]
	
##----------------------------------------------------------------------##
func GetTargetWithBiggestStat(Candidates : Array[BattleShipStats], St : CardModule.Stat) -> BattleShipStats:
	var CurrentBiggestStat: float = 0
	var CurrentTarget : BattleShipStats
	
	for g in Candidates:
		var Stat : float = g.GetStat(St)

		if (CurrentBiggestStat < Stat):
			CurrentTarget = g
			CurrentBiggestStat = Stat
	
	return CurrentTarget
	
##----------------------------------------------------------------------##
func HandleDrawCard(Performer : BattleShipStats, ConsumeEnergy : bool = false) -> bool:
	if (Performer.deck.isShuffling):
		PopUpManager.GetInstance().DoFadeNotif("Shuffling in progress")
		return false
	
	if (!await Performer.deck.DrawCard(ConsumeEnergy)):
		return false
	
	if (ConsumeEnergy):
		Performer.SetEnergy(Performer.Energy - 1)
	
	#if (Performer.Energy == 0):
		#ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_CARD_RECYCLE)

		#TODO add tutorial for discarding cards

	return true
	
##----------------------------------------------------------------------##
#//////////////////////////////////////////////////////////////////////
#██   ██ ████   ██ ██ ████  ████ ██   ██    ██    ██ ██    ██ ████   ██ 
#███████ ██ ██  ██ ██ ██ ████ ██ ███████    ██    ██ ██    ██ ██ ██  ██ 
#██   ██ ██  ██ ██ ██ ██  ██  ██ ██   ██    ██    ██ ██    ██ ██  ██ ██ 
#██   ██ ██   ████ ██ ██      ██ ██   ██    ██    ██  ██████  ██   ████
#//////////////////////////////////////////////////////////////////////
##----------------------------------------------------------------------##
func BurnSound() -> void:
	#print("Burn")
	var S = DeletableSoundGlobal.new()
	S.stream = RemoveCardSound
	S.autoplay = true
	add_child(S)

##----------------------------------------------------------------------##
func DoCardAnim(Action : CardStats, Data : Array[AnimationData], Performer : BattleShipStats, FriendShip : bool) -> void:
	#print("Starting Def Anim")
	var ActionAnim : PackedScene = ResourceLoader.load(ActionAnimFile)
	var anim = ActionAnim.instantiate() as CardOffensiveAnimation
	AnimationPlecement.add_child(anim)
	AnimationPlecement.move_child(anim, 1)
	#anim.AtackCardDestroyed.connect(BurnSound)
	#anim.DeffenceCardDestroyed.connect(BurnSound)
	anim.DoAnimation(Action, Data, Performer, FriendShip)
	
	var allCallables : Array[Callable] = []
	if (!Action.Burned):
		for g in Data:
			allCallables.append_array(g.Callables)
	
	anim.Connected.connect(DoNextCall.bind(allCallables))
	
	await anim.AnimationFinished
	#finished anim")
	#anim.visible = false
	#anim.queue_free()

func DoNextCall(calls : Array[Callable]) -> void:
	var c = calls.pop_front()
	if (c):
		c.call()

##----------------------------------------------------------------------##
func DoCardSelectAnimation(Action : CardStats, Performer : BattleShipStats, User : Control) -> void:
	var ActionAnim : PackedScene = ResourceLoader.load(ActionAnimFile)
	var anim = ActionAnim.instantiate() as CardOffensiveAnimation
	AnimationPlecement.add_child(anim)
	AnimationPlecement.move_child(anim, 1)
	anim.DoSelection(Action, Performer, User)
	
	var S = DeletableSoundGlobal.new()
	S.stream = CardPlecementSound
	S.autoplay = true
	S.pitch_scale = randf_range(0.8, 1.2)
	#S.bus = "MapSounds"
	add_child(S)
	#S.volume_db = - 20
	
	await(anim.AnimationFinished)
	anim.queue_free()
	
##----------------------------------------------------------------------##
func DoCardDrawAnimation(User : Control) -> void:
	var ActionAnim : PackedScene = ResourceLoader.load(ActionAnimFile)
	var anim = ActionAnim.instantiate() as CardOffensiveAnimation
	AnimationPlecement.add_child(anim)
	AnimationPlecement.move_child(anim, 1)
	anim.DoDraw(User)
	
	var S = DeletableSoundGlobal.new()
	S.stream = CardPlecementSound
	S.autoplay = true
	S.pitch_scale = randf_range(0.8, 1.2)
	#S.bus = "MapSounds"
	add_child(S)
	#S.volume_db = - 20
	
	await(anim.AnimationFinished)
##----------------------------------------------------------------------##
func DoCardPlecementAnimation(User : BattleShipStats, C : Card, OriginalPos : Vector2) -> void:
	var c = CardScene.instantiate() as Card

	c.SetCardBattleStats(User, C.CStats)
	#c.UpdateBattleStats(User)
	#if (C.CStats.ener)
	if (C.CStats.IsEnergyDependant()):
		C.isStatic = true
	add_child(c)
	c.global_position = OriginalPos
	var S = DeletableSoundGlobal.new()
	S.stream = CardPlecementSound
	S.autoplay = true
	S.pitch_scale = randf_range(0.8, 1.2)
	add_child(S)
	#S.volume_db = - 20
	var PlecementTw = create_tween()
	PlecementTw.set_ease(Tween.EASE_OUT)
	PlecementTw.set_trans(Tween.TRANS_QUAD)
	var pos = C.global_position
	PlecementTw.tween_property(c, "global_position", C.global_position, 0.4)
	var parent = C.get_parent()
	parent.remove_child(C)
	await PlecementTw.finished
	c.queue_free()
	
	parent.add_child(C)
	C.global_position = pos
	
##----------------------------------------------------------------------##
#////////////////////////////////////////////////////////////////////////////
 #██████  ███████ ████████ ████████ ███████ ██████  ███████ 
#██       ██         ██       ██    ██      ██   ██ ██      
#██   ███ █████      ██       ██    █████   ██████  ███████ 
#██    ██ ██         ██       ██    ██      ██   ██      ██ 
 #██████  ███████    ██       ██    ███████ ██   ██ ███████ 
#////////////////////////////////////////////////////////////////////////////
#Usefull getters
##----------------------------------------------------------------------##
func GetCurrentShip() -> BattleShipStats:
	if (ShipTurns.size() - 1 < CurrentTurn):
		return null
	return ShipTurns[CurrentTurn]
	
##----------------------------------------------------------------------##
func GetShipsTeam(Ship : BattleShipStats) -> Array[BattleShipStats]:
	var Team : Array[BattleShipStats]
	if (IsShipFriendly(Ship)):
		for g in PlayerCombatants:
			Team.append(g)
	else:
		for g in EnemyCombatants:
			Team.append(g)
	return Team
	
##----------------------------------------------------------------------##
func GetShipEnemyTeam(Ship : BattleShipStats) -> Array[BattleShipStats]:
	var Team : Array[BattleShipStats]
	if (IsShipFriendly(Ship)):
		for g in EnemyCombatants:
			Team.append(g)
	else:
		for g in PlayerCombatants:
			Team.append(g)
	return Team
	
##----------------------------------------------------------------------##
func GetFightingUnitAmmount(Ships : Array[BattleShipStats]) -> int:
	var CombatantAmmount = 0
	for g in Ships:
		if (g == null):
			continue
		if (!g.Convoy and g.GetFirePower() > 0):
			CombatantAmmount += 1
	
	return CombatantAmmount
	
##----------------------------------------------------------------------##
func IsShipFriendly(Ship : BattleShipStats) -> bool:
	return Ship.Friendly
	
##----------------------------------------------------------------------##
#////////////////////////////////////////////////////////////////////////////
#███████ ████████  █████  ████████     ███    ███  █████  ███    ██ ██ ██████  ██    ██ ██       █████  ████████ ██  ██████  ███    ██ 
#██         ██    ██   ██    ██        ████  ████ ██   ██ ████   ██ ██ ██   ██ ██    ██ ██      ██   ██    ██    ██ ██    ██ ████   ██ 
#███████    ██    ███████    ██        ██ ████ ██ ███████ ██ ██  ██ ██ ██████  ██    ██ ██      ███████    ██    ██ ██    ██ ██ ██  ██ 
	 #██    ██    ██   ██    ██        ██  ██  ██ ██   ██ ██  ██ ██ ██ ██      ██    ██ ██      ██   ██    ██    ██ ██    ██ ██  ██ ██ 
#███████    ██    ██   ██    ██        ██      ██ ██   ██ ██   ████ ██ ██       ██████  ███████ ██   ██    ██    ██  ██████  ██   ████ 
#////////////////////////////////////////////////////////////////////////////
##----------------------------------------------------------------------##
func ShipDamaged(amm : float, shieldAmm : float, Instigator : BattleShipStats, direct : bool, Ship : BattleShipStats) -> void:
	if (Ship.IsDestroyed):
		return
		
	if (IsShipFriendly(Ship)):
		if (Ship.CurrentHull < 40):
			ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_SHIPLOSS)
	
		DamageGot += amm
		if (amm > 0):
			UIEventH.OnControlledShipDamaged(amm)
	else:
		DamageDone += amm
	
	var Data : Dictionary = {
		"actionType" : Card_Passive.ActionType.DAMAGED,
		"Receiver" : Ship,
		"Performer" : Instigator,
 		"Friendly" : GetShipsTeam(Ship),
		"Enemy" : GetShipEnemyTeam(Ship),
		"Damage": amm,
		"ShieldDamage" : shieldAmm,
		"Direct" : direct,
	}
	
	var AnimData = PassiveList.OnActionPerformed(Data)
	if (AnimData.size() > 0):
		for g : PassiveAnimationData in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
	
	if (Ship.GetCurrentHull() <= 0):
		ShipDestroyed(Ship)

##----------------------------------------------------------------------##
func ShipSetOnFire(Instigator : BattleShipStats, Ship : BattleShipStats) -> void:
	var Data : Dictionary = {
		"actionType" : Card_Passive.ActionType.FIRE_CAUSED,
		"Receiver" : Ship,
		"Performer" : Instigator,
 		"Friendly" : GetShipsTeam(Ship),
		"Enemy" : GetShipEnemyTeam(Ship),
	}
	var AnimData = PassiveList.OnActionPerformed(Data)
	if (AnimData.size() > 0):
		for g : PassiveAnimationData in AnimData:
			HandlePassiveModules(g.Performer, g.OriginalCard, g.Targets)
			
##----------------------------------------------------------------------##
# RETURN TRUE IF FIGHT IS OVER
func ShipDestroyed(Ship : BattleShipStats) -> bool:
	var Friendly = IsShipFriendly(Ship)
	Ship.MandatoryTarget = null
	Ship.IsDestroyed = true
	
	if (!Friendly):
		var minFunds = min(2000, Ship.Funds) #If ships is supposed to reward nothing, eg missiles
		FundsToWin += snappedi(Rand.InstanceRandom.RandIRange(minFunds, roundi(Ship.Funds * 0.5)), 1000)
	
	var TurnPosition = ShipTurns.find(Ship)

	if (Friendly):
		PlayerCombatants.erase(Ship)
		PlayerCasualties.append(Ship)
	else:
		EnemyCombatants.erase(Ship)
		EnemyCasualties.append(Ship)
	
	var EnemiesAlive = GetFightingUnitAmmount(EnemyCombatants) > 0 or GetFightingUnitAmmount(EnemyReserves) > 0
	var PlayerAlive = GetFightingUnitAmmount(PlayerCombatants) > 0 or GetFightingUnitAmmount(PlayerReserves) > 0
	
	ReplaceShip(Ship, TurnPosition, Friendly)
	
	if (!EnemiesAlive and EnemyCombatants.size() + EnemyReserves.size() > 0):
		SurenderResponse = true
		var res = await PopUpManager.GetInstance().DoConfirm("The enemy has offered to surender. Do you accept?", "Accept", "Decline").Sign
		SurenderResponse = false
		if (res):
			for g in EnemyCombatants:
				FundsToWin += roundi(g.Funds * g.GetRemainingHullNormalised())
			EnemyCasualties.append_array(EnemyCombatants)
			EnemyCombatants.clear()
			
			for g in EnemyReserves:
				FundsToWin += roundi(g.Funds * g.GetRemainingHullNormalised())
			EnemyCasualties.append_array(EnemyReserves)
			EnemyReserves.clear()
			
			GameOver = true
			call_deferred("OnFightEnded", PlayerAlive)
			return true
		
	GameOver = !EnemiesAlive or !PlayerAlive
	
	if (GameOver):
		await Helper.wait(3)
		call_deferred("OnFightEnded", PlayerAlive)
		return true
		
	return false

##----------------------------------------------------------------------##
func RemoveShip(Ship : BattleShipStats) -> void:
	var ShipViz = Ship.ShipViz
	ShipViz.ShipDestroyed()
	
	ActionList.RemoveShip(Ship)

	ShipTurns.erase(Ship)
	PlayerCombatants.erase(Ship)
	EnemyCombatants.erase(Ship)
	
##----------------------------------------------------------------------##
#////////////////////////////////////////////////////////////////////////////
#██    ██ ██ 
#██    ██ ██ 
#██    ██ ██ 
#██    ██ ██ 
 #██████  ██ 
#////////////////////////////////////////////////////////////////////////////

##----------------------------------------------------------------------##
func CreateShipVisuals(BattleS : BattleShipStats, Friendly : bool) -> CardFightShipViz2:
	var VizScene : PackedScene = ResourceLoader.load(ShipVizScene)
	var ShipVisuals = VizScene.instantiate() as CardFightShipViz2
	
	ShipVisuals.Hovered.connect(ShipVisualHovered.bind(BattleS))
	ShipVisuals.Unhovered.connect(ShipVisualUnHovered.bind(BattleS))
	ShipVisuals.Clicked.connect(ShipVisualClicked.bind(BattleS))
	ShipVisuals.ActionHovered.connect(ShipActionHovered)
	ShipVisuals.ActionUnhovered.connect(ShipActionUnhovered)
	
	ShipVisuals.SetStats(BattleS, Friendly)
	ShipVisuals.position.x = get_viewport_rect().size.x / 2.0
	if (Friendly):
		PlayerShipVisualPlecement.add_child(ShipVisuals)
		BattleS.EnergyChanged.connect(EnergyUpdated)
		BattleS.ReservesChanged.connect(ReservesUpdated)
	else :
		EnemyShipVisualPlecement.add_child(ShipVisuals)
	
	BattleS.ShipDamaged.connect(ShipDamaged.bind(BattleS))
	BattleS.ShipSetOnFire.connect(ShipSetOnFire.bind(BattleS))
	BattleS.PassivesCleansed.connect(PassiveList.ClearShipPassives.bind(BattleS))
	BattleS.PassivesCleansed.connect(ShipVisuals.ClearPassives)
	BattleS.StatsBuffed.connect(UpdateShipStats.bind(BattleS))
	BattleS.CardsBuffed.connect(UpdateShipStats.bind(BattleS))
	BattleS.ShipViz = ShipVisuals

	NewTurnStarted.connect(ShipVisuals.OnNewTurnStarted)
	
	return ShipVisuals

func ShipVisualClicked(ship : BattleShipStats) -> void:
	SlotVisual.cam.zoom = Vector2(0.5, 0.5)
	SlotVisual.ZoomUpdated()
	SlotVisual.ConfigureSlotsFromBattleStats(ship)
	SlotVisualParent.visible = true
	SlotVisual.grab_focus()
	SlotVisualDesc.text = ship.GetStatText()
	ShipInspect = true
	
	var effects : Array[TextureRect] = ship.ShipViz.GetEffects()
	for g in effects:
		SlotVisualEffectParent.add_child(g)
	

func _on_close_visualiser_pressed() -> void:
	SlotVisualParent.visible = false
	ShipInspect = false
	for g in SlotVisualEffectParent.get_children():
		g.queue_free()
	
func ShipVisualHovered(ship : BattleShipStats) -> void:
	ExternalUI.ShipHovered(ship)

##----------------------------------------------------------------------##
func ShipActionHovered(Ship : BattleShipStats, C : CardStats, Targets : Array[BattleShipStats] = []) -> void:
	if (ExternalCardFightUI.HOLDING_CARD):
		return

	var targetlocs : Array[Vector2] = []
	for g in Targets:
		var n = g.ShipViz
		var pos = n.ShipIcon.global_position
		targetlocs.append(pos)
	
	if (CurrentCardShown != null):
		CurrentCardShown.queue_free()
	
	CurrentCardShown = CardScene.instantiate()
	CurrentCardShown.SetCardBattleStats(Ship ,C)
	CurrentCardShown.Dissable(true)
	CurrentCardShown.TargetLocs = targetlocs
	CurrentCardShown.ShowToolTip()
	CurrentCardShown.z_index = 11
	AnimationPlecement.add_child(CurrentCardShown)
	
	CurrentCardShown.isStatic = true

##----------------------------------------------------------------------##
func ShipActionUnhovered() -> void:
	if (CurrentCardShown == null):
		return
	CurrentCardShown.queue_free()

##----------------------------------------------------------------------##
func ShipVisualUnHovered(ship : BattleShipStats) -> void:
	ExternalUI.ShipUnhovered(ship)
	
##----------------------------------------------------------------------##
func UpdateHandCards() -> void:
	
	ExternalUI.ClearHand()
	
	var CurrentShip = GetCurrentShip()
	
	for ran in CurrentShip.deck.Hand:
		var c = CardScene.instantiate() as Card

		ExternalUI.AddCardToHand(c)
		c.SetCardBattleStats(CurrentShip, ran)
		#call_deferred("DoCardPlecementAnimation", c, ExternalUI.GetDeckkPile().global_position)
	
	ExternalUI.UpdateCardsInHandAmm(CurrentShip.deck.Hand.size(), MaxCardsInHand)
##----------------------------------------------------------------------##
func UpdateCardDescriptions():
	var Cards = get_tree().get_nodes_in_group("Card")
	for g : Card in Cards:
		if (g.isStatic):
			continue
		g.UpdateBattleStats(GetCurrentShip())
##----------------------------------------------------------------------##
func UpdateShipStats(BattleS : BattleShipStats) -> void:
	if (ShipTurns.find(BattleS) == CurrentTurn):
		UpdateCardDescriptions()
##----------------------------------------------------------------------##
func EnergyUpdated(Ship : BattleShipStats, energyAdded : int) -> void:
	var OldEnergy = Ship.Energy - energyAdded
	#var RoundedEnergy = roundi(NewEnergy)
	#Ship.Energy = RoundedEnergy
	if (GetCurrentShip() == Ship):
		ExternalUI.ToggleCanDraw(Ship.Energy > 0)
		ExternalUI.GetEnergyBar().UpdateAmmount(OldEnergy, Ship.Energy)
		if (Ship.Energy > ExternalUI.GetEnergyBar().GetSegmentAmm()):
			ExternalUI.GetEnergyBar().ChangeSegmentAmm(Ship.Energy)
	
		UpdateCardDescriptions()
##----------------------------------------------------------------------##
func ReservesUpdated(Ship : BattleShipStats, reservesAdded : int) -> void:
	var OldEnergy = Ship.EnergyReserves - reservesAdded
	if (GetCurrentShip() == Ship):
		ExternalUI.GetReserveBar().UpdateAmmount(OldEnergy, Ship.EnergyReserves)
		if (Ship.EnergyReserves > ExternalUI.GetReserveBar().GetSegmentAmm()):
			ExternalUI.GetReserveBar().ChangeSegmentAmm(Ship.EnergyReserves)
	
		UpdateCardDescriptions()
##----------------------------------------------------------------------##
func UpdateFleetSizeAmmount() -> void:
	PlayerFleetSizeLabel.text = "Fleet Size\n{0}".format([PlayerReserves.size() + PlayerCombatants.size()])
	EnemyFleetSizeLabel.text = "Fleet Size\n{0}".format([EnemyReserves.size() + EnemyCombatants.size()])
##----------------------------------------------------------------------##
func ClearCards() -> void:
	ExternalUI.ClearHand()
	for g in SelectedCardPlecement.get_children():
		g.free()
##----------------------------------------------------------------------##
var HandCountTween : Tween
func NotifyFullHand() -> void:
	PopUpManager.GetInstance().DoFadeNotif("Hand is full")
	if (HandCountTween and HandCountTween.is_running()):
		HandCountTween.kill()
	
	HandCountTween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC).set_parallel(true)
	#HandCountTween.tween_property(HandAmmountLabel,"scale", Vector2(1.2, 1.2), 0.55)
	
	HandCountTween.finished.connect(NotifyFullHandStage2)
##----------------------------------------------------------------------##
func NotifyFullHandStage2() -> void:
	HandCountTween.kill()
	
	HandCountTween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_parallel(true)
##----------------------------------------------------------------------##
func _on_deck_button_pressed() -> void:
	if (GameOver or SurenderResponse):
		ExternalUI.CardDrawFail()
		return
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		ExternalUI.CardDrawFail()
		return
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		ExternalUI.CardDrawFail()
		return
	if (CurrentPhase != CardFightPhase.ACTION_PICK):
		PopUpManager.GetInstance().DoFadeNotif("Can't perform outside of Action Pick phase")
		ExternalUI.CardDrawFail()
		return
	if (!PickingMoves):
		ExternalUI.CardDrawFail()
		return
	
	var Ship = GetCurrentShip()

	var Energy = Ship.Energy
	
	if (Energy < 1):
		ExternalUI.GetEnergyBar().NotifyNotEnough()
		ExternalUI.CardDrawFail()
		PopUpManager.GetInstance().DoFadeNotif("Not enough energy")
		return

	await HandleDrawCard(Ship, true)
	
func _on_card_hovered(t : bool, C : Card) -> void:
	if (C.CStats.Type == CardStats.CardType.OFFENSIVE):
		var dmg : float = 0
		var user = GetCurrentShip()
		
		var selfDMG : float = 0
		if (t):
			for g in C.CStats.OnUseModules:
				if (g is OffensiveCardModule):
					dmg += g.GetFinalDamage(user ,C.CStats.GetTier())
					for d in g.OnSuccesfullAtackModules:
						if (d is RecoilDamageModule):
							selfDMG += d.GetRecoilAmmount(g.GetFinalDamage(user ,C.CStats.GetTier()))
				
		
		user.ShipViz.ToggleShowTempDamage(t, selfDMG, user)
		
		var enemyTeam = GetShipEnemyTeam(user)
		for g in enemyTeam:
			g.ShipViz.ToggleShowTempDamage(t, dmg, g)

func _on_card_hovered_over_ship(t : bool, C : Card, s : BattleShipStats) -> void:
	if (C.CStats.Type == CardStats.CardType.OFFENSIVE):
		var dmg : float = 0
		var user = GetCurrentShip()
		
		var selfDMG : float = 0
		if (t):
			for g in C.CStats.OnUseModules:
				if (g is OffensiveCardModule):
					dmg += g.GetFinalDamage(user ,C.CStats.GetTier())
					for d in g.OnSuccesfullAtackModules:
						if (d is RecoilDamageModule):
							selfDMG += d.GetRecoilAmmount(g.GetFinalDamage(user ,C.CStats.GetTier()))
				
		
		user.ShipViz.ToggleShowTempDamage(t, selfDMG, user)
		s.ShipViz.ToggleShowTempDamage(t, dmg, s)
		
##----------------------------------------------------------------------##
func _on_pull_reserves_pressed() -> void:
	if (GameOver or SurenderResponse):
		return
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		return
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		return
	if (CurrentPhase != CardFightPhase.ACTION_PICK):
		PopUpManager.GetInstance().DoFadeNotif("Can't perform outside of Action Pick phase")
		return
	if (!PickingMoves):
		return
		
	var currentship = GetCurrentShip()
	var Reserv = currentship.EnergyReserves
	currentship.EnergyReserves = 0
	currentship.SetEnergy(currentship.Energy + Reserv)
	currentship.SetReserves(0)
##----------------------------------------------------------------------##
func _on_switch_ship_pressed() -> void:
	if (GameOver or SurenderResponse or ShipInspect):
		return
	if (SelectingTarget):
		PopUpManager.GetInstance().DoFadeNotif("Finish selecting target")
		return
	if (EnemyPickingMove):
		PopUpManager.GetInstance().DoFadeNotif("Enemy is selecting their moves")
		return
	if (CurrentPhase != CardFightPhase.ACTION_PICK):
		PopUpManager.GetInstance().DoFadeNotif("Can't perform outside of Action Pick phase")
		return
	if (!PickingMoves):
		return
	if (PlayerReserves.size() == 0):
		PopUpManager.GetInstance().DoFadeNotif("No available ships to switch too")
		return
	var CurrentShip = GetCurrentShip()

	TargetSelect.SetEnemies(PlayerReserves, true)
	SelectingTarget = true
	var NewCombatant = await TargetSelect.EnemySelected
	SelectingTarget = false
	
	if (NewCombatant == null):
		return
	
	var ShipViz = CurrentShip.ShipViz
	await ShipViz.ShipDestroyed()
	
	ShipViz.get_parent().remove_child(ShipViz)
	add_child(ShipViz)
	
	PlayerCombatants.erase(CurrentShip)
	PlayerReserves.append(CurrentShip)
	
	ActionList.RemoveShip(CurrentShip)
	
	PlayerCombatants.append(NewCombatant)
	PlayerReserves.erase(NewCombatant)
	
	var Spot = ShipTurns.find(CurrentShip)
	ShipTurns.remove_at(Spot)
	ShipTurns.insert(Spot, NewCombatant)
	if (TurnType == CardFightTurnType.SET):
		ShipTurns.sort_custom(speed_comparator)
	CreateShipVisuals(NewCombatant, true)
	#CreateDecks()
	
	PlayerActionSelectionEnded()
	
##----------------------------------------------------------------------##
func PlaceCardInPlayerHand(Performer : BattleShipStats,C : Card) -> bool:
	var CanPlace : bool = false

	if (Performer.deck.Hand.size() < MaxCardsInHand):
		CanPlace = true
			
	#print("{0} removed from {1}'s deck".format([C.CStats.CardName, Performer.Name]))
	#PlDeck.DeckPile.erase(C.CStats)
	
	if (CanPlace):
		print("{0} added to {1}'s hand".format([C.CStats.GetCardName(), Performer.Name]))
		Performer.deck.Hand.append(C.CStats)
		ExternalUI.OnCardDrawn(C)

	else:
		ExternalUI.ToggleHandInput(false)
		
		var Hand : Array[CardStats]
		Hand = Performer.deck.Hand.duplicate()
		
		Hand.append(C.CStats)
		
		CardSelect.SetCardsDiscard(Performer, Hand)
		SelectingTarget = true
		ActionTracker.OnActionCompleted(ActionTracker.Action.CARD_FIGHT_HAND_LIMIT, [MaxCardsInHand])
		
		var ToDiscard : int = await CardSelect.CardSelected
		SelectingTarget = false

		if (ToDiscard == MaxCardsInHand):
			Performer.deck.DiscardCard(C.CStats)
			HandleDiscardModules(Performer, C.CStats)
			ExternalUI.ToggleHandInput(true)
			return false
		
		Performer.deck.Hand.append(C.CStats)
		
		#var Plecement = PlayerCardPlecement.get_child(ToDiscard)
		var Discarded : Card = ExternalUI.GetPlayerCardPlecement().get_child(ToDiscard)
		await ExternalUI.InsertCardToDiscard(Discarded)
		Performer.deck.DiscardCard(Discarded.CStats)
		HandleDiscardModules(Performer, Discarded.CStats)
		#Discarded.get_parent().queue_free()
		ExternalUI.OnCardDrawn(C)
		Performer.deck.Hand.erase(Discarded.CStats)
		
		ExternalUI.ToggleHandInput(true)
	
	C.call_deferred("UpdateBattleStats", Performer)
	ExternalUI.UpdateCardsInHandAmm(Performer.deck.Hand.size(), MaxCardsInHand)
	return true
	
##----------------------------------------------------------------------##
func PlaceCardInEnemyHand(Performer : BattleShipStats, C : CardStats) -> bool:
	var CanPlace : bool = false

	var CardsInHand : int = Performer.deck.Hand.size()

	if (CardsInHand < MaxCardsInHand):
		CanPlace = true

	if (CanPlace):
		Performer.deck.Hand.append(C)
		print("{0} has been added to {1}'s hand pile.".format([C.GetCardName(), Performer.Name]))
	else:
		Performer.deck.Hand.append(C)
		var randomIndex = Rand.InstanceRandom.RandIRange(0, Performer.deck.Hand.size() - 1)
		var ToDiscard = Performer.deck.Hand[randomIndex]
		Performer.deck.Hand.remove_at(randomIndex)
		print("{0} has been added to {1}'s discard pile.".format([ToDiscard.GetCardName(), Performer.Name]))
		Performer.deck.DiscardPile.append(ToDiscard)

	return true
##----------------------------------------------------------------------##
#////////////////////////////////////////////////////////////////////////////////////////////////
#██████   █████  ███    ██ ██████   ██████  ███    ███     ███████ ██  ██████  ██   ██ ████████ 
#██   ██ ██   ██ ████   ██ ██   ██ ██    ██ ████  ████     ██      ██ ██       ██   ██    ██    
#██████  ███████ ██ ██  ██ ██   ██ ██    ██ ██ ████ ██     █████   ██ ██   ███ ███████    ██    
#██   ██ ██   ██ ██  ██ ██ ██   ██ ██    ██ ██  ██  ██     ██      ██ ██    ██ ██   ██    ██    
#██   ██ ██   ██ ██   ████ ██████   ██████  ██      ██     ██      ██  ██████  ██   ██    ██    
#////////////////////////////////////////////////////////////////////////////////////////////////

##----------------------------------------------------------------------##
func InitRandomFight(ShipAmm : int) -> void:
	if (PlayerReserves.size() == 0):
		for g in ShipAmm:
			var battleStats : BattleShipStats = load(GetRandomCaptain(false)).GetBattleStats()
			battleStats.Friendly = true
			PlayerReserves.append(battleStats)
	if (EnemyReserves.size() == 0):
		for g in ShipAmm:
			var battleStats : BattleShipStats = load(GetRandomCaptain(true)).GetBattleStats()
			battleStats.Friendly = false
			EnemyReserves.append(battleStats)

##----------------------------------------------------------------------##
func GetRandomCaptain(IsEnemy : bool) -> String:
	var Cpts
	if (!IsEnemy):
		Cpts = ["res://Resources/Captains/PlayerCaptains/Craden.tres", "res://Resources/Captains/PlayerCaptains/Amol.tres", "res://Resources/Captains/PlayerCaptains/Baron.tres", "res://Resources/Captains/PlayerCaptains/Corkan.tres", "res://Resources/Captains/PlayerCaptains/Dimitry.tres", "res://Resources/Captains/PlayerCaptains/Elena.tres", "res://Resources/Captains/PlayerCaptains/Gilian.tres", "res://Resources/Captains/PlayerCaptains/Jor.tres"]
	else:
		Cpts = ["res://Resources/Captains/EnemyCaptains/EnemyFireship1.tres", "res://Resources/Captains/EnemyCaptains/EnemyFireship2.tres", "res://Resources/Captains/EnemyCaptains/EnemyFireship3.tres", "res://Resources/Captains/EnemyCaptains/EnemyFireship4.tres", "res://Resources/Captains/EnemyCaptains/EnemyMissileCarrier1.tres", "res://Resources/Captains/EnemyCaptains/EnemyMissileCarrier2.tres", "res://Resources/Captains/EnemyCaptains/EnemyMissileCarrier3.tres", "res://Resources/Captains/EnemyCaptains/EnemyMissileCarrier4.tres", "res://Resources/Captains/EnemyCaptains/EnemyRadarShip1.tres", "res://Resources/Captains/EnemyCaptains/EnemyRadarShip2.tres", "res://Resources/Captains/EnemyCaptains/EnemyRadarShip3.tres", "res://Resources/Captains/EnemyCaptains/EnemyRadarShip4.tres", "res://Resources/Captains/EnemyCaptains/EnemyTanker1.tres", "res://Resources/Captains/EnemyCaptains/EnemyTanker2.tres", "res://Resources/Captains/EnemyCaptains/EnemyTanker3.tres", "res://Resources/Captains/EnemyCaptains/EnemyTanker4.tres", "res://Resources/Captains/EnemyCaptains/LandEnemyFireship1.tres", "res://Resources/Captains/EnemyCaptains/LandEnemyFireship2.tres"]
	return Cpts.pick_random()
	
##----------------------------------------------------------------------##
func GetRandomShipIcon() -> String:
	var Icons = ["res://Assets/Spaceship/Spaceship_top_2_Main Camera.png", "res://Assets/Spaceship/Spaceship_top_Main Camera.png", "res://Assets/Spaceship/Tanker2.png", "res://Assets/Spaceship/Tanker.png", "res://Assets/Spaceship/Convoy.png", "res://Assets/Spaceship/Scarab.png", "res://Assets/Spaceship/Ship3_001.png", "res://Assets/Spaceship/Ship4_001.png", "res://Assets/Spaceship/ShipElena2.png", "res://Assets/Spaceship/ShipElena.png"]
	return Icons.pick_random()
##----------------------------------------------------------------------##
#////////////////////////////////////////////////////////////////////////////////////////////////
