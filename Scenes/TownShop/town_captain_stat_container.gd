extends CaptainStatContainer

class_name Town_Captain_Stat_Container

@export_file("*.tscn") var RepairScene : String

var RepairShop : RepairUI


func SetCaptain(Cha : Captain) -> void:
	if (CurrentlyShownCaptain == Cha):
		return
	
	if (RepairShop):
		RepairShop.SetStats(Cha)
		
	super(Cha)

func ShowRepair(HasRapairBuff : bool) -> void:
	if (RepairShop):
		return
	
	var repairScene : PackedScene = load(RepairScene)
	RepairShop = repairScene.instantiate()
	RepairShop.hasRepair = HasRapairBuff
	RepairShop.SetStats(CurrentlyShownCaptain)
	$PanelContainer.add_child(RepairShop)
	transitionToPanel(RepairShop)
