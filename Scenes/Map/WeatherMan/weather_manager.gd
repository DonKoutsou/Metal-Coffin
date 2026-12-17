extends ColorRect

class_name WeatherManage

@export var EventHandler : UIEventHandler
@export var WindChangeMinimumTime_Minutes : float = 20.0
@export_file(".tres") var NoiseFile : String
@export var WindSpeedNoise : NoiseTexture2D
#@export var G : Gradient
static var DataTexture : Image
var N : NoiseTexture2D
var windSpeedTexture : Image

const TEXTURE_SIZE : int = 256
const SIZE : Vector2 = Vector2(11000,11000)
const MAX_WIND_SPEED : int = 200

static var Instance : WeatherManage
static var WindDirection : Vector2 = Vector2.RIGHT
static var WindSpeed : float = 50

static var LighAmm : Curve = preload("res://Scenes/Map/WeatherMan/LightCurve.tres")
static var ShipsToUpdate : Array[MapShip]

var Mat : ShaderMaterial
var CurrentCamOffset : Vector2
var LastTimeWindChanged : float
var WindDirectionOffset : int = 1
var rand : Rand
var speedOffset : float

static var M : Mutex #Use mutex to allow texture to be read through thread

static func RegisterShip(Ship : MapShip) -> void:
	ShipsToUpdate.append(Ship)

static func UnregisterShip(Ship : MapShip) -> void:
	ShipsToUpdate.erase(Ship)

static func GetInstance() -> WeatherManage:
	return Instance

func _ready() -> void:
	Mat = material
	M = Mutex.new()
	
	#initialise random
	rand = Rand.NewRand()
	
	#Init wind direction, setting it to random dir
	WindDirection = Vector2.RIGHT.rotated(rand.RandFRange(-2 * PI, 2 * PI))
	WindSpeed = rand.RandFRange(0, MAX_WIND_SPEED)
	
	EventHandler.ForecastToggled.connect(ToggleWeatherMan)
	Instance = self
	LastTimeWindChanged = 0
	WindDirectionOffset = 1
	
	
	windSpeedTexture = WindSpeedNoise.get_image()
	speedOffset = rand.RandFRange(0, windSpeedTexture.get_width())
	
	#Prepare noise
	N = ResourceLoader.load(NoiseFile)
	
	N.noise.offset = Vector3(rand.RandFRange(-10000, 10000), rand.RandFRange(-10000, 10000), 0)

	DataTexture = N.get_image()
	N.changed.connect(NoiseChanged)
	
	await N.changed

func UpdateCameraOffset(CamOffset : Vector2) -> void:
	CurrentCamOffset = CamOffset
	Mat.set_shader_parameter("offset", CurrentCamOffset)

func ToggleWeatherMan(t : bool) -> void:
	visible = t

func Update(delta: float) -> void:
	
	var TimePased = Clock.Instance.TimePassedInMinutes() - LastTimeWindChanged
	if (TimePased > WindChangeMinimumTime_Minutes):
		LastTimeWindChanged = Clock.Instance.TimePassedInMinutes()
		if (rand.RandBool()):
			WindDirectionOffset = -1
		else:
			WindDirectionOffset = 1
			
	#Update wind direction and speed
	var WindRotation = rand.RandFRange(0, 0.01) * WindDirectionOffset
	WindDirection = WindDirection.rotated(WindRotation * (delta * 10))
	
	
	
	speedOffset += delta
	var speedPos = Vector2(wrap(speedOffset, 0, DataTexture.get_width()), 0)
	var speed = windSpeedTexture.get_pixelv(speedPos).r
	WindSpeed = speed * MAX_WIND_SPEED
	
	DTerain.instance.ChangeWindRotation(WindDirection.angle())
	DTerain.instance.ChangeWindSpeed(WindSpeed)
	#Update noise
	#CurrentOffset -= Vector2(WindDirection.x, WindDirection.y) * (delta * 0.01) * (WindSpeed * 0.005)
	#Mat.set_shader_parameter("offset", CurrentOffset + CurrentCamOffset)
	N.noise.offset -= Vector3(WindDirection.x, WindDirection.y, 0) * delta * (WindSpeed * 0.005)
	N.noise.offset += Vector3(0,0,0.5) * delta
	N.noise.fractal_gain = clamp(N.noise.fractal_gain + rand.RandFRange(-0.02, 0.02) * (delta * 0.1), -10, 10)
	N.noise.fractal_lacunarity = clamp(N.noise.fractal_gain + rand.RandFRange(-0.02, 0.02) * (delta * 0.1), 2, 4)
	
	var L = GetLightAmm()
	
	for g in ShipsToUpdate:
		var viz = GetVisibilityInPosition(g.global_position, L)
		var Storm = StormValueInPosition(g.global_position)
		if (g.Friendly()):
			g.UpdateLight(L, viz)
		g.StormValue = Storm
		g.RadarShape.VisualRangePenalty = viz
		g.RadarShape.StormPenalty = Storm
		g.RadarShape.UpdateVizRange()

func OnShipTeleported(ship : MapShip) -> void:
	var L = GetLightAmm()
	var viz = GetVisibilityInPosition(ship.global_position, L)
	var Storm = StormValueInPosition(ship.global_position)
	if (ship.Friendly()):
		ship.UpdateLight(L, viz)
	ship.StormValue = Storm
	ship.RadarShape.VisualRangePenalty = viz
	var stormPenalty = (ship.Altitude / STAT_CONST.MAX_ALT) * Storm
	ship.RadarShape.StormPenalty = stormPenalty
	ship.RadarShape.UpdateVizRange()

func NoiseChanged() -> void:
	M.lock()
	DataTexture = N.get_image()
	DataTexture.resize(TEXTURE_SIZE, TEXTURE_SIZE, Image.INTERPOLATE_NEAREST)
	M.unlock()

static func GetWindVelocity() -> Vector2:
	return WindDirection * (WindSpeed / (MAX_WIND_SPEED / 2.0))

static func GetVisibilityInPosition(pos : Vector2, LightValue : float) -> float:
	var value = Helper.mapvalue(1 - get_color_at_global_position(pos).r, 0.5, LightValue)
	return value

static func StormValueInPosition(pos : Vector2) -> float:
	var value = get_color_at_global_position(pos).r
	return value

static func GetLightAmm() -> float:
	if (!LighAmm):
		return 1
	var t = Clock.GetHours()
	return LighAmm.sample(t)

##Time is value from 0 to 24
static func GetLightAtTime(time : float) -> float:
	return LighAmm.sample(time)

static func get_color_at_global_position(pos: Vector2) -> Color:
	var RoundedPos = Vector2i(pos + (SIZE / 2))

	var Normalisedx = Helper.normalize_value(wrap(RoundedPos.x, 0, SIZE.x * 8), 0, SIZE.x * 8)
	var Normalisedy = Helper.normalize_value(wrap(RoundedPos.y, 0, SIZE.y * 8), 0, SIZE.y * 8)
	
	var PixelCoords = Vector2i(floor(Normalisedx * TEXTURE_SIZE), floor(Normalisedy * TEXTURE_SIZE))
	M.lock()
	var col = DataTexture.get_pixelv(PixelCoords)
	M.unlock()
	
	return col

#raycast finding storm interception value between 2 points
static func GetBiggestStormValue(Origin: Vector2, Target: Vector2) -> float:

	var samples : int = roundi(Vector2(Origin.x, Origin.y).distance_to(Vector2(Target.x, Target.y)) / 20)
	var BiggestStormValue : float = 0.0
	#print(samples)
	for i in range(samples + 1):
		var t := float(i) / float(samples)
		var pos := Origin.lerp(Target, t)
		#DrawPos.append(pos)
		var stormValueAtPos := StormValueInPosition(pos)
		if stormValueAtPos > BiggestStormValue:
			BiggestStormValue = stormValueAtPos
	return BiggestStormValue

func GetSaveData() -> SaveData:
	var Sav = SaveData.new()
	Sav.DataName = "Weather"
	
	var Data = SD_WeatherMan.new()
	Data.WindDirection = WindDirection
	Data.WindSpeed = WindSpeed
	Data.Offset = N.noise.offset
	Data.WindDirectionOffset = WindDirectionOffset
	Data.LastTimeWindChanged = LastTimeWindChanged
	Data.state = rand.GetState()
	Data.speed_offset = speedOffset
	Sav.Datas.append(Data)
	return Sav

func LoadSaveData(Data : SD_WeatherMan) -> void:
	WindDirection = Data.WindDirection
	WindSpeed = Data.WindSpeed
	WindDirectionOffset = Data.WindDirectionOffset
	LastTimeWindChanged = Data.LastTimeWindChanged
	N.noise.offset = Data.Offset
	rand = Rand.NewRand(Data.state)
	speedOffset = Data.speed_offset
	#tx = texture.get_image()
