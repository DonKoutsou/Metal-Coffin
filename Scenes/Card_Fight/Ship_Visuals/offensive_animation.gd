extends Control

class_name CardOffensiveAnimation

signal AtackCardDestroyed(CardPos : Vector2)
signal DeffenceCardDestroyed(CardPos : Vector2)
signal Connected
signal AnimationFinished

@export var CardScene : PackedScene
@export var DamageFloater : PackedScene

@export_file("*.tscn") var AtackVisualFile : String
@export_file("*.tscn") var DefVisualFile : String
@export_file("*.tscn") var CardVisualFile : String
@export_file("*.tscn") var ShieldVisualFile : String
@export_file("*.tscn") var FlameVisualFile : String
@export_file("*.tscn") var FlameExtVisualFile : String
@export_file("*.tscn") var EnergyVisualFile : String
@export_file("*.tscn") var BuffVisualFile : String
@export_file("*.tscn") var DebuffVisualFile : String
@export_file("*.tscn") var RepairVisualFile : String

var Fin : bool = false

var DamageReductionCard : Card


func DoAnimation(AnimationCard : CardStats, Data : Array[AnimationData],Performer : BattleShipStats, FriendShip : bool) -> void:

	var card = CardScene.instantiate() as Card
	card.Dissable(true)
	
	card.SetCardBattleStats(Performer, AnimationCard)
	$HBoxContainer.add_child(card)

	card.show_behind_parent = true
	card.modulate = Color(1,1,1,0)

	var DefCardTween = create_tween()
	DefCardTween.tween_property(card, "modulate", Color(1,1,1,1), 0.4)
	
	var Null : bool = false
	var Called : bool = false
	if (!AnimationCard.Burned):
		for AnimData in Data:
			var Mod = AnimData.Mod

			if (AnimData is OffensiveAnimationData):
				var DeffenceList = AnimData.DeffenceList
				for g in DeffenceList.values().size():
					var Def = DeffenceList.values()[g]["Def"] as CardStats
					var DefMod = DeffenceList.values()[g]["DefMod"] as CardModule
					var Viz = DeffenceList.values()[g]["Viz"] as Sprite2D
					var DefC
					if (Def != null):
						
						var DefCard = CardScene.instantiate() as Card
						DefCard.Dissable(true)
						#var Opts2 : Array[CardOption] = []
						
						DefCard.SetCardBattleStats(DeffenceList.keys()[g], Def)
						add_child(DefCard)
						if (!FriendShip):
							var pos = Vector2(Viz.global_position.x - (DefCard.size.x / 2) + 25, Viz.global_position.y - (DefCard.size.y / 2))
							DefCard.global_position = pos
						else:
							var pos = Vector2(Viz.global_position.x - (DefCard.size.x / 2) - 25, Viz.global_position.y - (DefCard.size.y / 2))
							DefCard.global_position = pos
						#DefC.size_flags_horizontal = Control.SIZE_EXPAND
						DefCard.show_behind_parent = true
						DefCard.modulate = Color(1,1,1,0)
						
						var tw2 = create_tween()
						tw2.tween_property(DefCard, "modulate", Color(1,1,1,1), 0.2)

						if (DefMod is CounterCardModule):
							DefC = DefCard
						else:
							DamageReductionCard = DefCard
					
					if (Mod is OffensiveCardModule):
						call_deferred("SpawnVisual", Viz, AnimData.instigator, DefC, "")
						Called = true
					else : if (Mod is RecoilDamageModule):
						call_deferred("SpawnVisual", Viz, card, DefC, "Recoil")
						Called = true
					
			if (AnimData is DeffensiveAnimationData):

				var TargetShips = AnimData.Targets

				if (Mod is BuffModule):
					var BuffText = "{0} +".format([CardModule.Stat.keys()[Mod.StatToBuff]])
					var col = CardModule.GetColorForStat(Mod.StatToBuff)
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, BuffVisualFile, col)
						Called = true
				
				else: if (Mod is BuffNextAttackModule):
					var BuffText = "Firepower +"
					var col = CardModule.GetColorForStat(CardModule.Stat.FIREPOWER)
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, BuffVisualFile, col)
						Called = true
				
				else: if (Mod is NullCardModule):
					Null = true
				
				else: if (Mod is ShieldCardModule or Mod is MaxShieldCardModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Shield +", ShieldVisualFile, Color(0.56, 0.765, 1.0, 1.0))
						Called = true
						
				else : if (Mod is FireExtinguishModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Fire\nExtinguished", FlameExtVisualFile, Color(1,1,1))
						Called = true
						
				else : if (Mod is CleanseDebuffModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Debuffs\nCleansed", ShieldVisualFile, Color(0.56, 0.765, 1.0, 1.0))
						Called = true
				
				else : if (Mod is LoseBuffSelfModule):
					var BuffText = "{0}\nRemoved".format([CardModule.Stat.keys()[Mod.StatToStrip]])
					var col = CardModule.GetColorForStat(Mod.StatToStrip)
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, DebuffVisualFile, col)
						Called = true
				
				else : if (Mod is CauseFireModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Fire", FlameVisualFile, Color(1.0, 0.356, 0.16, 1.0))
						Called = true
				
				else : if (Mod is ResupplyModule or Mod is ReserveConversionModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Energy +", EnergyVisualFile, Color("ffd500"))
						Called = true

				else : if (Mod is ReserveModule or Mod is MaxReserveModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Energy\nReserve +", EnergyVisualFile, Color("ffd500"))
						Called = true
						
				else : if (Mod is HandCardEnergyReduceModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Cost -", EnergyVisualFile, Color("ffd500"))
						Called = true
						
				else : if (Mod is InterceptModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Interceptor", ShieldVisualFile, Color(0.56, 0.765, 1.0, 1.0))
						Called = true
						
				else : if (Mod is DeBuffEnemyModule or Mod is DeBuffSelfModule):
					var BuffText = "{0} -".format([CardModule.Stat.keys()[Mod.StatToDeBuff]])
					var col = CardModule.GetColorForStat(Mod.StatToDeBuff)
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, DebuffVisualFile, col)
						Called = true
				
				else : if (Mod is TemporaryRepairsModule):
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, "Temporary\nRepair", RepairVisualFile, Color("ffd500"))
						Called = true
				
				else : if (Mod is BlockCardTypeModule):
					var BuffText = "{0} Cards\nBlocked".format([CardStats.CardType.keys()[Mod.type]])
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, FlameVisualFile, Color(1.0, 0.356, 0.16, 1.0))
						Called = true
				
				else : if (Mod is TauntEnemyToSelfModule):
					var BuffText = "Taunted"
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, FlameVisualFile, Color(1.0, 0.356, 0.16, 1.0))
						Called = true
						
				else : if (Mod is BurnEnemyCardModule):
					var BuffText = "Cards Burned"
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, FlameVisualFile, Color(1.0, 0.356, 0.16, 1.0))
						Called = true
				
				else : if (Mod is CardInjectCardModule):
					var BuffText = "Cards\nInjected"
					for Ship in TargetShips:
						call_deferred("SpawnDefVisual", Ship, card, BuffText, CardVisualFile, Color(1,1,1))
						Called = true
				
				else : if (Mod is StackDamageCardModule):
					var col = CardModule.GetColorForStat(CardModule.Stat.FIREPOWER)
					call_deferred("SpawnDefVisual", card, card, "Damage +", BuffVisualFile, col)
					Called = true
					
				else: if (Mod is DeffenceCardModule):
					call_deferred("SpawnDefVisual", card, card, "WIP!!!!", ShieldVisualFile, Color(1,1,1))
				
			if (Data.size() > 1):
				await Helper.wait(0.2)
			
		card.KillCard(0.5, false)
		AtackCardDestroyed.emit()
		if (Data.size() == 0 or Null or !Called):
			card.CardKilled.connect(AnimEnded)
	else:
		card.KillCard(0.5, false)
		AtackCardDestroyed.emit()
		card.CardKilled.connect(AnimEnded)
		#AnimEnded()

#-----------------------------------------------------------------------------------
func SpawnVisual(Target : Node, AttackOrigin : Node, DeffenceCard : Card, FloaterText : String) -> void:
	var attackOriginPosition : Vector2
	if (AttackOrigin is Control):
		attackOriginPosition = AttackOrigin.global_position + (AttackOrigin.size / 2)

	else:if (AttackOrigin is Node2D):
		attackOriginPosition = AttackOrigin.global_position
		
	var AtackVisual : PackedScene = ResourceLoader.load(AtackVisualFile)
	var Visual = AtackVisual.instantiate() as CardProjectile
	if (DeffenceCard != null):
		Visual.Target = DeffenceCard
	else:
		Visual.Target = Target
	Visual.SpawnPos = attackOriginPosition
	add_child(Visual)
	
	Visual.connect("Reached", TweenEnded.bind(Target , DeffenceCard, FloaterText))

#-----------------------------------------------------------------------------------
func SpawnDefVisual(Target : Node, DefCard : Card, FloaterText : String, visualFile : String, col : Color) -> void:
	var visualScene : PackedScene = ResourceLoader.load(visualFile)
	var Visual = visualScene.instantiate() as CardProjectile
	Visual.Target = Target
	Visual.SpawnPos = DefCard.global_position + (DefCard.size / 2)
	add_child(Visual)

	Visual.connect("Reached", BuffTweenEnded.bind(Target, FloaterText, col))

#-----------------------------------------------------------------------------------
func TweenEnded(Target : Node, DeffenceCard : Card, FloaterText : String) -> void:
	Connected.emit()
	if (DeffenceCard == null):
		var d = DamageFloater.instantiate()
		d.modulate = Color(1,0,0,1)
		d.text = FloaterText
		d.connect("Ended", queue_free)
		add_child(d)
		d.global_position = (Target.global_position) - d.size / 2.

		if (DamageReductionCard != null):
			DamageReductionCard.KillCard(0.5, false)
			DeffenceCardDestroyed.emit()
		AnimEnded()
	else :
		var d = DamageFloater.instantiate()
		d.text = "Blocked"
		d.modulate = Color(1,1,1,1)
		
		d.connect("Ended", queue_free)
		add_child(d)
		d.global_position = (DeffenceCard.global_position + (DeffenceCard.size / 2)) - d.size / 2
		DeffenceCard.KillCard(0.5, false)
		DeffenceCardDestroyed.emit()
		var DefVisual : PackedScene = ResourceLoader.load(DefVisualFile)
		var ShieldEff = DefVisual.instantiate() as BurstParticleGroup2D
		add_child(ShieldEff)
		ShieldEff.global_position = (DeffenceCard.global_position + (DeffenceCard.size / 2))
		ShieldEff.burst()
		AnimEnded()

#-----------------------------------------------------------------------------------
func BuffTweenEnded(target : Node, FloaterText : String, col : Color) -> void:
	Connected.emit()
	var DFloater = DamageFloater.instantiate() as Floater
	DFloater.text = FloaterText
	DFloater.modulate = col
	add_child(DFloater)
	DFloater.global_position = (target.global_position) - DFloater.size / 2
	AnimEnded()
	DFloater.Ended.connect(queue_free)

#-----------------------------------------------------------------------------------
func DoSelection(C : CardStats, Performer : BattleShipStats, User : Control) -> void:
	var DeffenceCard = CardScene.instantiate() as Card
	DeffenceCard.Dissable(true)
	
	DeffenceCard.SetCardBattleStats(Performer, C)
	add_child(DeffenceCard)
	
	var pos = Vector2(User.global_position.x - 200, User.global_position.y - (DeffenceCard.size.y / 2))
	DeffenceCard.global_position = pos

	DeffenceCard.show_behind_parent = true
	DeffenceCard.modulate = Color(1,1,1,0)

	var DefCardTween = create_tween()
	DefCardTween.tween_property(DeffenceCard, "modulate", Color(1,1,1,1), 0.3)
	
	var UpTween = create_tween()
	UpTween.set_ease(Tween.EASE_OUT)
	UpTween.set_trans(Tween.TRANS_BACK)
	UpTween.tween_property(DeffenceCard, "position", Vector2(pos.x, pos.y - 10), 0.3)
	await UpTween.finished
	
	var DownTween = create_tween()
	DownTween.set_ease(Tween.EASE_OUT)
	DownTween.set_trans(Tween.TRANS_BACK)
	DownTween.tween_property(DeffenceCard, "position", pos, 0.2)
	await DownTween.finished
	
	AnimationFinished.emit()
	Fin = true
	queue_free()

#-----------------------------------------------------------------------------------
##Animation only used by enemies when drawing card
func DoDraw(User : Control) -> void:
	var DeffenceCard = CardScene.instantiate() as Card
	DeffenceCard.Dissable(true)
	
	DeffenceCard.Flip()
	add_child(DeffenceCard)
	
	var pos = Vector2(User.global_position.x - 200, User.global_position.y - (User.size.y / 2))
	DeffenceCard.global_position = pos

	DeffenceCard.show_behind_parent = true
	DeffenceCard.modulate = Color(1,1,1,0)

	var DefCardTween = create_tween()
	DefCardTween.tween_property(DeffenceCard, "modulate", Color(1,1,1,1), 0.2)
	
	var UpTween = create_tween()
	UpTween.set_ease(Tween.EASE_OUT)
	UpTween.set_trans(Tween.TRANS_BACK)
	UpTween.tween_property(DeffenceCard, "position", Vector2(pos.x, pos.y - 10), 0.3)
	await UpTween.finished
	
	var DownTween = create_tween()
	DownTween.set_ease(Tween.EASE_OUT)
	DownTween.set_trans(Tween.TRANS_BACK)
	DownTween.tween_property(DeffenceCard, "position", pos, 0.3)
	await DownTween.finished
	
	AnimationFinished.emit()
	Fin = true
	queue_free()

#-----------------------------------------------------------------------------------
var Finished : bool = false

func AnimEnded() -> void:
	if (Finished):
		#print("Tried to finish but already finished")
		return
	Finished = true
	Fin = true
	AnimationFinished.emit()
	#queue_free()
	#print("Animation Finised Emitted")
	
