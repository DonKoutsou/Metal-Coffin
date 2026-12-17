@tool
extends ColorRect

@export var NoiseText : NoiseTexture2D
@export var HFNoiseText : NoiseTexture2D
@export var NoiseSize : int = 1024
@export var SeaMask : Texture2D

@export_group("Map Color")
@export var TopoVisualNoiseSize : int = 1024
@export var ColorGrad : Gradient
@export_group("Mask")
@export var MaskSize : int = 256
@export var MaskGrad : Gradient
@export_group("Data")
@export var TopoDataNoiseSize : int = 256
@export var TopoVisualDataNoiseSize : int = 256
@export var DataGrad : Gradient
@export var FullRangeDataGrad : Gradient
@export_group("Topography")

@export_tool_button("Generate Topology Texture") var TopologyRegenAction = GenerateTopologyTexture
@export_group("Weather")
@export var WeatherDataNoise : NoiseTexture2D
@export var WeatherDataNoiseSize : int = 512
@export var WeatherVisualNoise : NoiseTexture2D
@export var WeatherVisualNoiseSize : int = 1024
@export_tool_button("Generate Weather Texture") var WeatherRegenAction = RegenWeatherNoiseTexture

@export_group("Mandatory Spot COnfiguration")
@export var conf : MandatorySpots
@export var SpotParent : Node2D
@export_tool_button("Configure Mandatory Spots") var ConfigureSpotsAction = ConfigureSpots

func ConfigureSpots() -> void:
	var m : MandatorySpots = MandatorySpots.new()
	var sp : PackedVector2Array = []
	m.Spots = sp
	for g : Node2D in SpotParent.get_children():
		var pos = (g.position / size) * (TopographyMap.SIZE * 4.0)
		sp.append(pos)
	
	ResourceSaver.save(m, "res://Scenes/Map/MandatorySpots.tres")
	conf = ResourceLoader.load("res://Scenes/Map/MandatorySpots.tres")
	
func RegenWeatherNoiseTexture() -> void:
	var WeatherData = WeatherDataNoise.get_image()
	WeatherData.resize(WeatherDataNoiseSize, WeatherDataNoiseSize ,Image.INTERPOLATE_NEAREST)
	WeatherData.clear_mipmaps()
	#WeatherData.convert(Image.FORMAT_RGBA8)
	#var WeatherDataError = WeatherData.save_png("res://Noises/Weather/TEX_WeatherDataNoise.png")
	#print("Saving Weather Noise Data Map Resault : {0}".format([WeatherDataError]))
	ResourceSaver.save(WeatherData, "res://Scenes/Map/WeatherMan/Noises/Weather/TEX_WeatherDataNoise.tres")
	
	var WeatherVisual = WeatherVisualNoise.get_image()
	WeatherVisual.resize(WeatherVisualNoiseSize, WeatherVisualNoiseSize ,Image.INTERPOLATE_NEAREST)
	WeatherVisual.clear_mipmaps()
	#WeatherVisual.convert(Image.FORMAT_RGBA8)
	#var WeatherVisualError = WeatherVisual.save_png("res://Noises/Weather/TEX_WeatherVisualNoise.png")
	#print("Saving Weather Noise Visual Map Resault : {0}".format([WeatherVisualError]))
	ResourceSaver.save(ImageTexture.create_from_image(WeatherVisual), "res://Scenes/Map/WeatherMan/Noises/Weather/TEX_WeatherVisualNoise.tres")

var mut : Mutex
var threads : Array[Thread] = []
func GenerateTopologyTexture() -> void:
	if (!threads.is_empty()):
		return
	
	print("---------- Starting Generating Map Data ----------")
	mut = Mutex.new()
	#var maskth = Thread.new()
	#threads.append(maskth)
	#var maskSaveLoc : String = "res://Scenes/Map/WeatherMan/Noises/Ground/TEX_GroundVisualNoiseMask.png"
	#maskth.start(GenerateTopologyTextureTH.bind(maskth, MaskGrad, Vector2(MaskSize, MaskSize), maskSaveLoc))
	
	#var visualTH = Thread.new()
	#threads.append(visualTH)
	#var visualSaveLoc = "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual.png"
	#visualTH.start(GenerateTopologyTextureTH.bind(visualTH, ColorGrad, Vector2(TopoVisualNoiseSize, TopoVisualNoiseSize), visualSaveLoc, Image.FORMAT_RGBA8, true))
	#
	#var dataTH = Thread.new()
	#threads.append(dataTH)
	#var dataSaveLoc = "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual_Data.png"
	#dataTH.start(GenerateTopologyTextureTH.bind(dataTH, DataGrad, Vector2(TopoVisualDataNoiseSize, TopoVisualDataNoiseSize), dataSaveLoc, Image.FORMAT_RF))
	#
	#var data2TH = Thread.new()
	#threads.append(data2TH)
	#var data2SaveLoc = "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Data.png"
	#data2TH.start(GenerateTopologyTextureTH.bind(data2TH, DataGrad, Vector2(TopoDataNoiseSize, TopoDataNoiseSize), data2SaveLoc, Image.FORMAT_RF))
	#
	#var fullRangeDataTh = Thread.new()
	#threads.append(fullRangeDataTh)
	#var fullRangeSaveLoc = "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Full_Data.png"
	#fullRangeDataTh.start(GenerateTopologyTextureTH.bind(fullRangeDataTh, FullRangeDataGrad, Vector2(TopoDataNoiseSize, TopoDataNoiseSize), fullRangeSaveLoc, Image.FORMAT_RF))
	#
	var fullRangeData2Th = Thread.new()
	threads.append(fullRangeData2Th)
	var fullRange2SaveLoc = "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Full_Visual_Data"
	fullRangeData2Th.start(GenerateTopologyTextureTH.bind(fullRangeData2Th, FullRangeDataGrad, Vector2(TopoVisualDataNoiseSize, TopoVisualDataNoiseSize), fullRange2SaveLoc, Image.FORMAT_RF, true))
	
func GenerateTopologyTextureTH(th : Thread, gradient : Gradient,  s : Vector2, saveLoc : String, format : Image.Format = Image.FORMAT_RGBA8, drawProgress : bool = false) -> void:
	var im = ImageGradient(gradient, s, drawProgress)
	im.clear_mipmaps()
	im.resize(s.x, s.y, Image.INTERPOLATE_BILINEAR)
	im.convert(format)
	im.save_png(saveLoc + ".png")
	#im.save_exr(saveLoc + ".exr")
	print("Topology Texture Saved in : {0}".format([saveLoc]))

	call_deferred("GenerationFinished", th, saveLoc, drawProgress)
	
func GenerationFinished(th : Thread, saveLoc : String, drawProgress : bool) -> void:
	th.wait_to_finish()
	threads.erase(th)
	if (threads.is_empty()):
		mut = null
		EditorInterface.get_resource_filesystem().scan_sources();
		print("---------- Generating Map Data Finished ----------")
	#if (drawProgress):
		#var mat : ShaderMaterial = material
		#mat.set_shader_parameter("shader_parameter/heightData", load(saveLoc))

	
func ImageGradient(grad : Gradient, s : Vector2, drawProgress : bool = false) -> Image:
	var width = s.x
	var height = s.y
	
	mut.lock()
	var originalHeight = NoiseText.get_image().duplicate()
	originalHeight.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
	var result = originalHeight.duplicate()
	result.resize(width, height, Image.INTERPOLATE_BILINEAR)
	result.convert(Image.FORMAT_RGBA8)
	result.clear_mipmaps()
	
	var highFreqDetails = HFNoiseText.get_image().duplicate()
	highFreqDetails.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
	var seaImage = SeaMask.get_image().duplicate()
	seaImage.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
	mut.unlock()
	
	var p : int = 0
	
	for y in range(height):
		for x in range(width):
			
			var seaMaskCol = seaImage.get_pixelv(Vector2i(x, y))
			var seavalue = Desaturate(seaMaskCol)
			
			var originalCol = originalHeight.get_pixelv(Vector2i(x, y))
			var originalVal = Desaturate(originalCol)
			
			var highFreqCol = highFreqDetails.get_pixelv(Vector2i(x, y))
			var highFreqVal = min(Desaturate(highFreqCol) - 0.5, 0) #bring it to the -0.5 to 0.5 range and then cap it so we either get 0 or less
			highFreqVal *= 1 - seavalue #Make high detail stronger to the sea
			
			var finalVal = (originalVal + highFreqVal) * seavalue
			
			var gradValue = grad.sample(1.0 - finalVal)

			result.set_pixel(x, y, gradValue)
		
		p += 1
		if p > 20:
			p = 0
			#if (drawProgress):
				#call_deferred("TextureUpdated", result)
				
	#if (drawProgress):
		#result = generate_rivers(result, originalHeight, highFreqDetails, seaImage, 50)
	
	return result

#func TextureUpdated(t : Image) -> void:
	#var mat : ShaderMaterial = material
	#mat.set_shader_parameter("shader_parameter/heightData", ImageTexture.create_from_image(t))
	#queue_redraw()

func Desaturate(col : Color) -> float:
	return (col.r + col.g + col.b) / 3.0

func generate_rivers(map: Image, heightData : Image, highFreqData : Image, seaMask : Image,river_count: int = 50) -> Image:

	var result := map.duplicate() as Image
	var width := map.get_width()
	var height := map.get_height()
	var river_color := Color("709eab")
	
	var smooth := heightData.duplicate() as Image

	smooth.resize(
		maxi(1, width),
		maxi(1, height),
		Image.INTERPOLATE_BILINEAR
	)
	
	var highF := highFreqData.duplicate() as Image
	
	var smoothSea := seaMask.duplicate() as Image

	smoothSea.resize(
		maxi(1, width),
		maxi(1, height),
		Image.INTERPOLATE_BILINEAR
	)
	
	var riverMap = Image.create(width, height, false, Image.FORMAT_RGBA8)
	riverMap.fill(Color(0,0,0,0))
	
	for r in range(river_count):

		# Find a high-elevation starting point.
		var pos := Vector2i(
			randi_range(1, width - 2),
			randi_range(1, height - 2)
		)
		var seaVal = Desaturate(smoothSea.get_pixelv(pos))
		
		var highFreqVal = min(Desaturate(highF.get_pixelv(pos)) - 0.5, 0) #bring it to the -0.5 to 0.5 range and then cap it so we either get 0 or less
		highFreqVal *= 1 - seaVal #Make high detail stronger to the sea
		
		var H = (Desaturate(smooth.get_pixelv(pos)) + highFreqVal) *  seaVal
		
		if H < 0.6:
			continue

		var seaPos = FindClosestSea(smooth, smoothSea ,pos)
		var line = GetLineConnectingPoints(pos, seaPos)
		
		Helper.DrawPathOnImage(riverMap, line, 5, river_color, river_color, Vector2.ZERO, width, true)
		call_deferred("TextureUpdated", riverMap)
		
	for y in range(height):
		for x in range(width):
			var pos : Vector2i = Vector2i(x, y)
			var riverP = riverMap.get_pixelv(pos)
			if (riverP.a == 0):
				continue
				
			var seaVal = Desaturate(smoothSea.get_pixelv(pos))
		
			var highFreqVal = min(Desaturate(highF.get_pixelv(pos)) - 0.5, 0) #bring it to the -0.5 to 0.5 range and then cap it so we either get 0 or less
			highFreqVal *= 1 - seaVal #Make high detail stronger to the sea
			
			var h = (Desaturate(smooth.get_pixelv(pos)) + highFreqVal) *  seaVal
			if (h > 0.3):
				var prevPixel = result.get_pixelv(pos)
				result.set_pixelv(pos, prevPixel.lerp(riverP, riverP.a))
	
	return result

func GetLineConnectingPoints(p1 : Vector2, p2 : Vector2) -> Array:
	var max_offset = 100.0
	var max_offset_change = 10.0
	
	var globalPos1 = p1
	var globalPos2 = p2
	
	var Line : Array = [globalPos1, globalPos2]
	var point1 = Line[0]
	var point2 = Line[1]
	Line.remove_at(1)

	var dir = point1.direction_to(point2)
	var perpendicular = dir.orthogonal()

	var dist = point1.distance_to(point2)
	var pointamm = maxi(1, roundi(dist / 6.0))
	var offsetperpoint = dist / pointamm

	var previous_offset = 0.0

	for g in range(1, pointamm):
		var forward_offset = dir * (offsetperpoint * g)

		# Generate offset relative to previous point
		var offset_change = randf_range(
			-max_offset_change,
			max_offset_change
		)

		var current_offset = clampf(
			previous_offset + offset_change,
			-max_offset,
			max_offset
		)

		var sideways_offset = perpendicular * current_offset

		Line.append(point1 + forward_offset + sideways_offset)

		previous_offset = current_offset

	Line.append(point2)
	return Line


func FindClosestSea(im : Image, seaMask : Image, pos : Vector2i) -> Vector2i:
	var closestDist : float = INF
	var closestPos : Vector2i = Vector2i.ZERO
	
	var height : int = im.get_height()
	var width : int = im.get_width()
	
	for y in range(height):
		for x in range(width):
			var h = Desaturate(im.get_pixel(x, y)) * Desaturate(seaMask.get_pixel(x, y))
			if (h > 0.2):
				continue
			var dist = Vector2(x, y).distance_squared_to(pos)
			if (dist < closestDist):
				closestDist = dist
				closestPos = Vector2i(x, y)
	
	return closestPos

func ApplySea(image1: Image) -> Image:
	var width = image1.get_width()
	var height = image1.get_height()

	var result = Image.create(
		width, height, false, Image.FORMAT_RGBA8
	)
	
	var seaImage = SeaMask.get_image()
	seaImage.resize(width, height)

	for y in range(height):
		for x in range(width):
			var c = image1.get_pixel(x, y)
			var sea = seaImage.get_pixel(x, y)

			var color = Color(
				c.r * sea.r,
				c.g * sea.g,
				c.b * sea.b,
				c.a * sea.a
			)

			result.set_pixel(x, y, color)

	return result
