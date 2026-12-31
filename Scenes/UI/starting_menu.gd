extends CanvasLayer

class_name StartingMenu

@export_file() var CreditsScene : String
@export var LoadPrologueLight : Light
@export var LoadLight : Light
@export var HintDialogue : Control
@export var Settings : Control
@export var NormalUI : Control
@export var VersionLabel : Label
@export var cloudNoise : FastNoiseLite


var SpawnedCredits : Credits

var Selecting : bool
static var instance : StartingMenu

signal GameStart(Load : bool, SkipStory : bool)
signal PrologueStart(Load : bool, SkipStory : bool)
signal FightStart()
signal DelSave

signal ShowTutorial(i : int)

func _ready() -> void:
	instance = self
	HintDialogue.visible = false
	Settings.visible = false
	$CanvasModulate.color = Color(0,0,0,1)
	$AlarmLight2.energy = 0
	$PointLight2D.energy = 0
	#Black.color = Color(0,0,0,1)
	var tw = create_tween()
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_EXPO)
	tw.tween_property($CanvasModulate, "color", Color("0e0e0eff"), 2)
	tw.set_parallel(true)
	tw.tween_property($PointLight2D, "energy", 1, 2)
	tw.tween_property($AlarmLight2, "energy", 2, 2)
	
	call_deferred("DoLights")
	if (ProjectSettings.get_setting("application/config/demo")):
		VersionLabel.text = "Demo Version v{0}".format([ProjectSettings.get_setting("application/config/version_fin")])
	else:
		VersionLabel.text = "Version v{0}".format([ProjectSettings.get_setting("application/config/version_fin")])

	#LoopAmp()

var CloudOffset = Vector2.ZERO
func _physics_process(_delta: float) -> void:
	var cloudmat = $SubViewportContainer/SubViewport/Clouds.material as ShaderMaterial
	CloudOffset += Vector2(-0.0001, 0.0001)
	cloudNoise.offset.z += 0.01
	cloudmat.set_shader_parameter("Offset", CloudOffset)
	
	var shadowmat : ShaderMaterial = $SubViewportContainer/SubViewport/Clouds/TextureRect4.material
	shadowmat.set_shader_parameter("Offset", CloudOffset)

func DoLights() -> void:
	var HasPro = await SaveLoadManager.SaveExists(SaveLoadManager.GetSaveLoc() + "/PrologueSavedGame.tres")
	var HasCamp = await SaveLoadManager.SaveExists(SaveLoadManager.GetSaveLoc() + "user://SavedGame.tres")
	LoadPrologueLight.ToggleNoAnim(true, HasPro)
	LoadLight.ToggleNoAnim(true, HasCamp)

func _on_play_pressed() -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	GameStart.emit(false)

func _on_exit_pressed() -> void:
	get_tree().quit()

func _on_load_pressed() -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	GameStart.emit(true)


func On_Credits_Pressed() -> void:
	if (Selecting):
		return
	
	if (SpawnedCredits != null):
		SpawnedCredits.queue_free()
		NormalUI.visible = true
		Settings.visible = false
	else:
		var cr : PackedScene = load(CreditsScene)
		SpawnedCredits = cr.instantiate()
		$SubViewportContainer/SubViewport/CanvasLayer.add_child(SpawnedCredits)
		SpawnedCredits.OnButtonPressed.connect(On_Credits_Pressed)
		NormalUI.visible = false
		Settings.visible = false

func _on_settings_pressed() -> void:
	var t = !Settings.visible
	
	Settings.visible = t
	if (SpawnedCredits != null):
		SpawnedCredits.queue_free()
	NormalUI.visible = !t
	if (!t):
		Saved_Settings.UpdateSavedSettings()


func _on_prologue_pressed() -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	PrologueStart.emit(false)
	

func _on_button_pressed() -> void:
	if (Selecting):
		return
		
	DelSave.emit()
	LoadPrologueLight.ToggleNoAnim(true, false)
	LoadLight.ToggleNoAnim(true, false)


func _on_load_prologue_pressed() -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	ActionTracker.GetInstance().Load()
	PrologueStart.emit(true)

func ChooseTutorial() -> bool:
	var c = get_tree().get_nodes_in_group("Credits")
	if (c.size() > 0):
		c[0].queue_free()
	
	Selecting = true
	HintDialogue.visible = true
	var t = await ShowTutorial
	
	Selecting = false
	HintDialogue.visible = false
	if (t == 2):
		return false
	ActionTracker.ShowTutorials = t == 1
	ActionTracker.GetInstance().CompletedActions.clear()
	
	
	
	
	return true

func GetVp() -> SubViewport:
	return $SubViewportContainer/SubViewport

func _on_dont_show_tutorial_pressed() -> void:
	ShowTutorial.emit(0)


func _on_show_tutorial_pressed() -> void:
	ShowTutorial.emit(1)


func _on_fight_pressed() -> void:
	if (Selecting):
		return
	var Run = await ChooseTutorial()
	if (!Run):
		return
	FightStart.emit()
	


func _on_cancel_pressed() -> void:
	ShowTutorial.emit(2)
	


func _on_command_line_start_campaign(SkipStory: bool, customSeed : int) -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	GameStart.emit(false, SkipStory, customSeed)


func _on_command_line_start_prologue(SkipStory: bool, customSeed : int) -> void:
	if (Selecting):
		return
		
	var Run = await ChooseTutorial()
	if (!Run):
		return
	PrologueStart.emit(false, SkipStory, customSeed)


#func MouseIn() -> void:
	#$SubViewportContainer/SubViewport/InScreenMouse.MouseIn()
#
#func MouseOut() -> void:
	#$SubViewportContainer/SubViewport/InScreenMouse.MouseOut().


func _on_chain_toggled() -> void:
	%AlarmLight2.visible = !%AlarmLight2.visible
