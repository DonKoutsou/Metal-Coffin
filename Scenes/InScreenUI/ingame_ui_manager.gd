extends CanvasLayer
class_name Ingame_UIManager

@export var _Inventory : InventoryManager
@export var _MapMarkerEditor : MapMarkerEditor
@export var PopupPlecement : Control
@export var EventHandler : UIEventHandler
@export var UnderstatUI : Control
@export var OverStatUI : Control
@export var MousePointer : InScreenCursor
@export var AltitudeLabel : AltitudeText
@export var Screen : Control
@export var ZoomUI : ZoomLvevel
@export var AltitudeUI : AltitudeLvevel
#@export var TUI : TeamUI

@export_group("Scenes")
@export_file("*.tscn") var PauseMenuSceneFile : String
@export_file("*.tscn") var DialogueSceneFile : String

var PauseContainer : PauseMenu

static var Instance :Ingame_UIManager
static var DoingDialogue : bool

static func GetInstance() -> Ingame_UIManager:
	return Instance

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Instance = self
	
	Helper.PopupPlacement = PopupPlecement
	EventHandler.PausePressed.connect(Pause)
	
	EventHandler.InventoryToggled.connect(GetInventory().ToggleInventory)
	GetInventory().InventoryForceClosed.connect(EventHandler.OnInventoryForceClosed)
	
	GetInventory().InventoryToggled.connect(EventHandler.OnScreenUIToggled)
	EventHandler.DrawLinePressed.connect(_MapMarkerEditor._on_drone_button_pressed)
	EventHandler.DrawTextPressed.connect(_MapMarkerEditor._OnTextButtonPressed)
	EventHandler.MarkerEditorYRangeChanged.connect(_MapMarkerEditor._on_y_gas_range_changed)
	EventHandler.MarkerEditorXRangeChanged.connect(_MapMarkerEditor._on_x_gas_range_changed)
	EventHandler.MarkerEditorToggled.connect(_MapMarkerEditor.ToggleVisibilidy)
	_MapMarkerEditor.CustomOffset.connect(EventHandler.OnMapMarkerCustomOffset)
	EventHandler.TopoPressed.connect(TopologyTriggered)
	EventHandler.ZoomToggled.connect(ToggleZoomUI)
	EventHandler.AltToggled.connect(ToggleAltitudeUI)
	#EventHandler.TeamToggled.connect(ToggleTeamUI)
	_MapMarkerEditor.visible = false
	
	
	ToggleScreenGlitches(SettingsPanel.GetGlitch())

func ThreeDViewToggled(_t : bool) -> void:
	Glitch()
	ZoomUI.queue_redraw()

func Glitch() -> void:
	var mat = Screen.material as ShaderMaterial
	var tw = create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BOUNCE)
	#tw.tween_property(mat, "shader_parameter/static_chromatic_aberration", 0.05, 0.4)
	tw.tween_property(mat, "shader_parameter/scanlines_speed", 5.0, 0.2)
	mat.set_shader_parameter("skip", 10.0)
	mat.set_shader_parameter("color_offset_multiplier", 0.1)
	tw.finished.connect(GlitchOver)

func GlitchOver() -> void:
	var mat = Screen.material as ShaderMaterial
	var tw = create_tween()
	tw.tween_property(mat, "shader_parameter/color_offset_multiplier", 0.003, 0.2)
	tw.set_parallel(true)
	#tw.tween_property(mat, "shader_parameter/static_chromatic_aberration", 0.001, 0.2)
	tw.tween_property(mat, "shader_parameter/scanlines_speed", 0.4, 0.2)
	tw.tween_property(mat, "shader_parameter/skip", 0.01, 0.2)

func TopologyTriggered(_t : bool) -> void:
	pass
	#AltitudeLabel.get_parent().visible = t

func ToggleZoomUI(t : bool) -> void:
	ZoomUI.Toggle(t)
	AltitudeUI.Toggle(t)
	ZoomUI.get_parent().visible = t

func ToggleAltitudeUI(t : bool) -> void:
	AltitudeUI.Toggle(t)

#func ToggleTeamUI(t : bool) -> void:
	#TUI.Toggle(t)

func ToggleScreenGlitches(t : bool) -> void:
	var mat = Screen.material as ShaderMaterial
	var ImageFlicker = 0
	var Skip = 0
	if (t):
		ImageFlicker = 0.05
		Skip = 0.01
		
	mat.set_shader_parameter("image_flicker", ImageFlicker)
	mat.set_shader_parameter("skip", Skip)


func AddUI(Scene : Node, UnderUI : bool = true, OverUI : bool = false) -> void:
	if (UnderUI):
		UnderstatUI.add_child(Scene)
	else: if (OverUI):
		OverStatUI.add_child(Scene)
	else:
		add_child(Scene)


func PlayDiag(Diags : Array[String], Avatar : Texture, TalkerName : String, StopInput : bool = false):
	var DiagplScene = ResourceLoader.load(DialogueSceneFile)
	var diag = DiagplScene.instantiate() as DialoguePlayer
	if (StopInput):
		diag.mouse_filter = Control.MOUSE_FILTER_STOP
	AddUI(diag, true)
	diag.PlayDialogue(Diags, Avatar, TalkerName)


func CallbackDiag (Diags : Array[String], Avatar : Texture, TalkerName : String, Callback : Callable, StopInput : bool = false):
	var DiagplScene = ResourceLoader.load(DialogueSceneFile)
	var diag = DiagplScene.instantiate() as DialoguePlayer
	if (StopInput):
		diag.mouse_filter = Control.MOUSE_FILTER_STOP
	AddUI(diag, true)
	diag.PlayDialogue(Diags, Avatar, TalkerName)
	diag.Callback = Callback
	DoingDialogue = true
	diag.DialoguePlayed.connect(DialogueEnded)

func DialogueEnded() -> void:
	DoingDialogue = false

func GetInventory() -> InventoryManager:
	return _Inventory

	
func GetMapMarkerEditor() -> MapMarkerEditor:
	return _MapMarkerEditor


func Pause() -> void:
	var paused = get_tree().paused
	get_tree().paused = !paused
	if (PauseContainer != null):
		PauseContainer.queue_free()
	else:
		var PauseMenuScene = ResourceLoader.load(PauseMenuSceneFile)
		PauseContainer = PauseMenuScene.instantiate()
		AddUI(PauseContainer, false, true)


func On_Game_Lost_Button_Pressed() -> void:
	World.GetInstance().EndGame()


func ToggleCrtEffect(T : bool) -> void:
	Screen.visible = T

const FullSize = Vector2(1200.0, 640.0)

func SetScreenRes(Res : Vector2) -> void:
	Screen.material.set_shader_parameter("res", Res)
	var w = (Res / FullSize) * Vector2(20,14)
	Screen.material.set_shader_parameter("warp", clamp(w, Vector2(10,10), Vector2(20,14)))
