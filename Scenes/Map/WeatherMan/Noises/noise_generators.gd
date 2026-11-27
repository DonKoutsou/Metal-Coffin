@tool
extends TextureRect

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

@export_group("Topography")



@export_tool_button("Generate Topology Texture") var TopologyRegenAction = GenerateTopologyTexture
@export_group("Weather")
@export var WeatherDataNoise : NoiseTexture2D
@export var WeatherDataNoiseSize : int = 512
@export var WeatherVisualNoise : NoiseTexture2D
@export var WeatherVisualNoiseSize : int = 1024
@export_tool_button("Generate Weather Texture") var WeatherRegenAction = RegenWeatherNoiseTexture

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

func GenerateTopologyTexture() -> void:
	var TopoVisual = ImageGradient(ColorGrad, Vector2(TopoVisualNoiseSize, TopoVisualNoiseSize))
	TopoVisual.clear_mipmaps()
	TopoVisual.resize(TopoVisualNoiseSize, TopoVisualNoiseSize, Image.INTERPOLATE_BILINEAR)
	TopoVisual.convert(Image.FORMAT_RGBA8)
	TopoVisual.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual.png")
	
	var TopoData = ImageGradient(DataGrad, Vector2(TopoVisualDataNoiseSize, TopoVisualDataNoiseSize))
	TopoData.resize(TopoVisualDataNoiseSize, TopoVisualDataNoiseSize, Image.INTERPOLATE_BILINEAR)
	TopoData.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual_Data.png")
	TopoData.resize(TopoDataNoiseSize, TopoDataNoiseSize ,Image.INTERPOLATE_NEAREST)
	TopoData.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Data.png")
	
	var MaskT = ImageGradient(MaskGrad, Vector2(MaskSize, MaskSize))
	MaskT.clear_mipmaps()
	MaskT.resize(MaskSize, MaskSize, Image.INTERPOLATE_BILINEAR)
	MaskT.convert(Image.FORMAT_RGBA8)
	MaskT.save_png("res://Scenes/Map/WeatherMan/Noises/Ground/TEX_GroundVisualNoiseMask.png")

func ImageGradient(grad : Gradient, s : Vector2) -> Image:
	var width = s.x
	var height = s.y

	var result = Image.create(
		width, height, false, Image.FORMAT_RGBA8
	)
	
	var originalHeight = NoiseText.get_image()
	originalHeight.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
	var highFreqDetails = HFNoiseText.get_image()
	highFreqDetails.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
	var seaImage = SeaMask.get_image()
	seaImage.resize(width, height, Image.INTERPOLATE_BILINEAR)
	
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

	return result

func Desaturate(col : Color) -> float:
	return (col.r + col.g + col.b) / 3.0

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
