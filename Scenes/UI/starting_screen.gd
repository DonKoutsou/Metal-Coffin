extends Node

class_name StartingScreen

@export var StartingMenuScene : String = "res://Scenes/starting_menu.tscn"
@export var DitherShader : ShaderMaterial
@export_file("*.tscn") var scenesToShow : Array[String]
@export_file("*.tscn") var StudioAnim : String
@export_file("*.tscn") var GameScene : String = "res://Scenes/World.tscn"
@export_file("*.tscn") var IntroGameScene : String = "res://Scenes/IntroWorld.tscn"
@export_file("*.tscn") var CageFightGameScene : String = "res://Scenes/CageFightWorld.tscn"

var StMenu : StartingMenu
var Wor : World

const MAIN_APP_ID = "3551150"
const PLAYTEST_APP_ID = "3679430"
const DEMO_APP_ID = "3679120"

const APPID = DEMO_APP_ID

static var mainSubviewPort : SubViewport

 #Called when the node enters the scene tree for the first time.
#-----------------------------------------------------------------------------------
static func GetBaseDataLoc() -> String:
	if OS.get_name() == "Windows":
		return OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("My Games").path_join("MetalCoffin")
	return ProjectSettings.globalize_path("user://")

static func GetModLoc() -> String:
	return GetBaseDataLoc().path_join("Mods")

static func GetSaveLoc() -> String:
	return GetBaseDataLoc().path_join("Save")


func _init() -> void:
	if OS.has_feature("steam"):
		OS.set_environment("SteamAppId", APPID)
		OS.set_environment("SteamGameId", APPID)

const DIR_ERROR = 'ERROR: Failed to create directory "%s". Error code %s.'

# This is only needed for potential solution 1.
func try_to_create_dir(path):
	if not DirAccess.dir_exists_absolute(path):
		var error_code = DirAccess.make_dir_absolute(path)
		if error_code != OK:
			printerr(DIR_ERROR % [path, error_code])
		else:
			print("Mods Directory Created")
	else:
		print("Mods Directory Found")


func check_game_data_dir() -> void:
	var base_dir: String = ""
	
	if OS.get_name() == "Windows":
		var documents_path: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if not documents_path.is_empty():
			base_dir = documents_path.path_join("My Games").path_join("MetalCoffin")
	else:
		# Linux / SteamOS / macOS: use user:// (always writable inside Steam Runtime & Steam Deck)
		base_dir = ProjectSettings.globalize_path("user://")
	
	# Create base, Save, and Mods directories safely without chaining DirAccess.open()
	var save_dir: String = base_dir.path_join("Save")
	var mods_dir: String = base_dir.path_join("Mods")
	
	if DirAccess.make_dir_recursive_absolute(save_dir) != OK:
		push_error("Failed to create Save directory at: " + save_dir)
	if DirAccess.make_dir_recursive_absolute(mods_dir) != OK:
		push_error("Failed to create Mods directory at: " + mods_dir)
	
#-----------------------------------------------------------------------------------
func _ready() -> void:
	mainSubviewPort = $SubViewportContainer/SubViewport
	check_game_data_dir()
	
	var modDir : DirAccess = DirAccess.open(GetModLoc())
	modDir.list_dir_begin()
	var file_name = modDir.get_next()
	while file_name != "":
		var l = ProjectSettings.load_resource_pack(GetModLoc() + "/" + file_name)
		if (l):
			CommandLine.AddText("Loaded mod: {0}".format([file_name.get_file()]))
		else:
			CommandLine.AddErr("Failed to load mod: {0}".format([file_name.get_file()]))
		
		file_name = modDir.get_next()
	
	if OS.has_feature("steam"):
		Steam.steamInit()
		
		var init_response: Dictionary = Steam.steamInitEx(int(APPID)) # Or steamInitEx() with no args if relying on SteamAppId
		print("Steam init response: ", init_response)
		
		var IsRunning = Steam.isSteamRunning()
		
		if (!IsRunning):
			CommandLine.AddErr("Steam Is Not Running")
		else:
			CommandLine.AddText("Steam Is Running")
			var ID = Steam.getSteamID()
			var n = Steam.getFriendPersonaName(ID)
			CommandLine.AddText("Username : " + str(n))
			AchievementManager.GetInstance().SteamRunning = true
			CommandLine.AddText("Achievement Tracking Enabled")
			
			load_all_workshop_mods()
			CommandLine.AddText("Loaded Workshop Mods")

	Saved_Settings.LoadSavedSettings()
	get_viewport().disable_3d = true
	TranslationServer.set_locale("english")
	
	get_tree().root.size_changed.connect(on_viewport_size_changed)
	
	await Start()

func on_viewport_size_changed():
	RenderingServer.global_shader_parameter_set("screen_size", get_tree().root.size)
#	var mat : ShaderMaterial = $SubViewportContainer.material
	#var s = get_tree().root.size / 2.0
#	mat.set_shader_parameter("DitherRes", s)

func load_all_workshop_mods() -> void:
	var subscribed_ids = Steam.getSubscribedItems()

	for mod_id in subscribed_ids:
		var info: Dictionary = Steam.getItemInstallInfo(mod_id)

		# Skip mods that aren't installed yet.
		if not info.get("ret", false):
			continue

		var mod_dir: String = info.get("folder", "")
		if mod_dir.is_empty():
			continue

		# Find PCK files in this mod's folder.
		var dir := DirAccess.open(mod_dir)
		if dir == null:
			continue

		dir.list_dir_begin()
		var file_name := dir.get_next()

		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".pck"):
				var pck_path := mod_dir.path_join(file_name)

				if ProjectSettings.load_resource_pack(pck_path):
					CommandLine.AddText("Loaded mod: {0}".format([file_name]))
				else:
					CommandLine.AddErr("Failed to load mod: {0}".format([pck_path]))

			file_name = dir.get_next()

		dir.list_dir_end()

#-----------------------------------------------------------------------------------
func Start() -> void:

	for g in scenesToShow:
		var sc : PackedScene = load(g)
		var introScene : IntroScene = sc.instantiate()
		$SubViewportContainer/SubViewport.add_child(introScene)
		await introScene.Finished

	await SpawnMenu()

#-----------------------------------------------------------------------------------
func SpawnMenu() -> void:
	var Menu = await Helper.LoadThreaded(StartingMenuScene).Sign
	StMenu = Menu.instantiate() as StartingMenu
	$SubViewportContainer/SubViewport.add_child(StMenu)
	StMenu.connect("GameStart", StartGame)
	StMenu.connect("PrologueStart", StartPrologue)
	StMenu.connect("DelSave", DelSave)
	StMenu.FightStart.connect(StartCageFight)
	UISoundMan.GetInstance().Refresh()

#-----------------------------------------------------------------------------------
func StartPrologue(Load : bool, SkipStory : bool = false, customSeed : int = -1) -> void:
	if (customSeed == -1):
		Rand.customSeed = randi()
	else:
		Rand.customSeed = customSeed
	
	var wScene = await Helper.LoadThreaded(IntroGameScene).Sign
	Wor = wScene.instantiate() as World
	if (Load):
		var LoadResault = SaveLoadManager.GetInstance().Load(Wor)
		if (!LoadResault["Succsess"]):
			PopupManager.DoFadeNotif(LoadResault["Reason"], StMenu.GetVp())
			return
	
	$SubViewportContainer/SubViewport.add_child(Wor)
	Wor.SkipStory = SkipStory
	
	await Wor.WorldSpawnTransitionFinished
	StMenu.queue_free()
	#$ColorRect.visible = false
	#$PanelContainer.visible = false
	Wor.connect("WRLD_OnGameEnded", OnGameEnded)

#-----------------------------------------------------------------------------------
func StartCageFight() -> void:
	var FightScene = await Helper.LoadThreaded(CageFightGameScene).Sign
	var fight = FightScene.instantiate() as CageFightWorld

	$SubViewportContainer/SubViewport.add_child(fight)
	await fight.FightTransitionFinished
	StMenu.queue_free()
	#$ColorRect.visible = false
	#$PanelContainer.visible = false
	fight.FightEnded.connect(FightEnded.bind(fight))

#-----------------------------------------------------------------------------------
func StartGame(Load : bool, _SkipStory : bool = false, customSeed : int = -1) -> void:
	#TODO enable on full release
	#if (!ActionTracker.GetInstance().DidPrologue()):
		#PopupManager.DoFadeNotif("Prologue needs to be completed\nbefore moving to the campaign", StMenu.GetVp())
		#return
	
	if (!OS.is_debug_build()):
		PopupManager.DoFadeNotif("Not available on Demo", StMenu.GetVp())
		return
	
	if (customSeed == -1):
		Rand.customSeed = randi()
	else:
		Rand.customSeed = customSeed
	
	var WorldScene = await Helper.LoadThreaded(GameScene).Sign
	Wor = WorldScene.instantiate() as World

	if (Load):
		var LoadResault = SaveLoadManager.GetInstance().Load(Wor)
		if (!LoadResault["Succsess"]):
			PopupManager.DoFadeNotif(LoadResault["Reason"], StMenu.GetVp())
			return
	
	$SubViewportContainer/SubViewport.add_child(Wor)
	await Wor.WorldSpawnTransitionFinished
	StMenu.queue_free()
	#$ColorRect.visible = false
	#$PanelContainer.visible = false
	Wor.WRLD_OnGameEnded.connect(OnGameEnded)

#-----------------------------------------------------------------------------------
func DelSave() -> void:
	PopUpManager.GetInstance().DoFadeNotif("Saves have been nuked", StMenu.GetVp())
	SaveLoadManager.GetInstance().DeleteSave()
	#ActionTracker.GetInstance().DeleteSave()

#-----------------------------------------------------------------------------------
func FightEnded(Fight : CageFightWorld) -> void:
	get_tree().paused = false
	Fight.queue_free()
	await SpawnMenu()

#-----------------------------------------------------------------------------------
func OnGameEnded() -> void:
	get_tree().paused = false
	Wor.TerminateWorld()
	Wor.queue_free()
	await SpawnMenu()

#-----------------------------------------------------------------------------------
func _exit_tree() -> void:
	Saved_Settings.UpdateSavedSettings()
