@tool
extends TextureRect

@export var NoiseSize : int = 1024
@export var SeaMask : Texture2D
@export_group("Ground")
@export var GroundVisualNoise : NoiseTexture2D
@export var GroundVisualNoiseMask : NoiseTexture2D
@export_tool_button("Generate Ground Visual Textures") var GroundRegenAction = GenerateGroundVisualTexture
@export_group("Topography")
@export var TopographyVisualNoise : NoiseTexture2D
@export var TopoVisualNoiseSize : int = 1024
@export var TopographyVisualNoise2 : NoiseTexture2D
@export var TopographyDataNoise : NoiseTexture2D
@export var TopoDataNoiseSize : int = 256
@export var TopoDataNoiseTerainSize : int = 256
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
	var TopoVisual = TopographyVisualNoise.get_image()
	TopoVisual.resize(TopoVisualNoiseSize, TopoVisualNoiseSize ,Image.INTERPOLATE_NEAREST)
	TopoVisual.clear_mipmaps()
	#ResourceSaver.save(ImageTexture.create_from_image(TopoVisual), "res://Noises/Topography/TEX_Topo_Noise_Visual.tres")
	TopoVisual.convert(Image.FORMAT_RGBA8)
	TopoVisual.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual.png")
	
	var TopoVisual2 = TopographyVisualNoise2.get_image()
	TopoVisual2.resize(TopoVisualNoiseSize, TopoVisualNoiseSize ,Image.INTERPOLATE_NEAREST)
	TopoVisual2.clear_mipmaps()
	#ResourceSaver.save(ImageTexture.create_from_image(TopoVisual), "res://Noises/Topography/TEX_Topo_Noise_Visual.tres")
	TopoVisual2.convert(Image.FORMAT_RGBA8)
	TopoVisual2.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual2.png")
	
	var TopoData = TopographyDataNoise.get_image()
	TopoData.resize(TopoDataNoiseTerainSize, TopoDataNoiseTerainSize ,Image.INTERPOLATE_NEAREST)
	TopoData.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Visual_Data.png")
	TopoData.resize(TopoDataNoiseSize, TopoDataNoiseSize ,Image.INTERPOLATE_NEAREST)
	#TopoData.clear_mipmaps()
	#TopoData.convert(Image.FORMAT_RGBA8)
	#var TopoDataError = TopoData.save_png("res://Noises/Topography/TEX_Topo_Noise_Data.png")
	#print("Saving Topology Noise Data Map Resault : {0}".format([TopoDataError]))
	TopoData.save_png("res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Data.png")
	ResourceSaver.save(TopoData, "res://Scenes/Map/WeatherMan/Noises/Topography/TEX_Topo_Noise_Data.tres")

func GenerateGroundVisualTexture() -> void:
	var GroundVisual = GroundVisualNoise.get_image()
	GroundVisual.resize(NoiseSize, NoiseSize ,Image.INTERPOLATE_NEAREST)
	GroundVisual.clear_mipmaps()
	GroundVisual.convert(Image.FORMAT_RGBA8)
	var GroundVisualError = GroundVisual.save_png("res://Scenes/Map/WeatherMan/Noises/Ground/TEX_GroundVisualNoise.png")
	print("Saving Ground Noise Visual Map Resault : {0}".format([GroundVisualError]))
	ResourceSaver.save(ImageTexture.create_from_image(GroundVisual), "res://Scenes/Map/WeatherMan/Noises/Ground/TEX_GroundVisualNoise.tres")
	
	var MaskT = GroundVisualNoiseMask.get_image()
	MaskT.resize(NoiseSize, NoiseSize ,Image.INTERPOLATE_NEAREST)
	MaskT.clear_mipmaps()
	MaskT.convert(Image.FORMAT_RGBA8)
	var GroundMaskError = MaskT.save_png("res://Scenes/Map/WeatherMan/Noises/Ground/TEX_GroundVisualNoiseMask.png")
	print("Saving Ground Noise Mask Map Resault : {0}".format([GroundMaskError]))
	#ResourceSaver.save(ImageTexture.create_from_image(MaskT), "res://Noises/Ground/TEX_GroundVisualNoiseMask.tres",ResourceSaver.FLAG_NONE)

func multiply_images(image1: Image, image2: Image) -> Image:
	var width = image1.get_width()
	var height = image1.get_height()

	assert(
		width == image2.get_width() and
		height == image2.get_height(),
        "Images must have the same dimensions!"
	)

	var result = Image.create(
		width, height, false, Image.FORMAT_RGBA8
	)

	for y in range(height):
		for x in range(width):
			var c1 = image1.get_pixel(x, y)
			var c2 = image2.get_pixel(x, y)

			var color = Color(
				c1.r * c2.r,
				c1.g * c2.g,
				c1.b * c2.b,
				c1.a * c2.a
			)

			result.set_pixel(x, y, color)

	return result
