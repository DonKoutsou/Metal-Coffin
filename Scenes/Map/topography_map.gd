extends ColorRect

class_name TopographyMap
##Class containing the terain information of the world


##Resolution of the texture used to recover data from
const GROUND_TEXTURE_RESOLUTION : int = 512
##Size of map
const SIZE : Vector2 = Vector2(12000,12000)
##Data texture
@export var DataTextureFile : Texture2D

static var HeightData : PackedByteArray
static var clutterData : PackedByteArray
static var Mat : ShaderMaterial

static func SetData(data : Texture2D) -> void:
	RenderingServer.global_shader_parameter_set("TopographyVisualData", data)
	var DataTexture = data.get_image()
	if (DataTexture.is_compressed()):
		DataTexture.decompress()
	DataTexture.resize(GROUND_TEXTURE_RESOLUTION, GROUND_TEXTURE_RESOLUTION, Image.INTERPOLATE_BILINEAR)
	DataTexture.clear_mipmaps()
#	DataTexture.convert(Image.FORMAT_RG8)
	HeightData = DataTexture.get_data()

static func GetSizeModif() -> float:
	return SIZE.x / 8000

func ToggleRegions(t : bool) -> void:
	var mat : ShaderMaterial = material
	if (t):
		mat.set_shader_parameter("RegionVis", 1.0)
	else:
		mat.set_shader_parameter("RegionVis", 0.0)

#-----------------------------------------------------------------------------------------------------------------
func _ready() -> void:
	var DataTexture = DataTextureFile.get_image()
	if (DataTexture.is_compressed()):
		DataTexture.decompress()
		
	DataTexture.resize(GROUND_TEXTURE_RESOLUTION, GROUND_TEXTURE_RESOLUTION, Image.INTERPOLATE_BILINEAR)
	DataTexture.clear_mipmaps()
#	DataTexture.convert(Image.FORMAT_RG8)
	HeightData = DataTexture.get_data()
	Mat = material

#-----------------------------------------------------------------------------------------------------------------
func ChangeOffset(NewOffset : Vector2) -> void:
	Mat.set_shader_parameter("offset", NewOffset)

#-----------------------------------------------------------------------------------------------------------------
static func GetWindProtection(Pos : Vector2, Height : float) -> float:
	var WindPos = Pos + (-WeatherManage.WindDirection * 500)
	var traceData : TraceData = Trace(WindPos, Height + 200, Pos, Height)
	
	if (!traceData.Collided):
		return 1
		
	var heightDifference := traceData.CollisionHeight - Height
	var horizontalDistance := traceData.CollisionPos.distance_to(Pos)

	if heightDifference <= 0.0:
		return 1.0

	var blockAngle := rad_to_deg(atan2(heightDifference, horizontalDistance))

	return 1.0 - clampf(blockAngle / 80.0, 0.0, 1.0)

#-----------------------------------------------------------------------------------------------------------------
static func GetWindAtPos(Pos : Vector2, Height : float) ->  float:
	var prot = GetWindProtection(Pos, Height)
	var HeightModifier = 0.3 + 0.7 * (Height / STAT_CONST.MAX_ALT)
	var WindVel = WeatherManage.WindSpeed
	return (WindVel * HeightModifier) * prot

#-----------------------------------------------------------------------------------------------------------------
static func GetTurbelance(Pos : Vector2) -> float:
	var Grad : Vector2 = GetGradientAtGlobalPosition(Pos)
	var Facing : float = Grad.dot(WeatherManage.WindDirection)
	var Turbelance = max(0, (WeatherManage.WindSpeed * Grad.length()) * Facing)
	return Turbelance

#-----------------------------------------------------------------------------------------------------------------
static func GetGradientAtGlobalPosition(pos : Vector2) -> Vector2:
	var RoundedPos = Vector2i(pos)
	
	var Offsets : PackedVector2Array = [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0,2)]
	var Altitudes : PackedFloat64Array
	for g in Offsets:
		var Normalisedx = Helper.normalize_value(wrap(RoundedPos.x, 0, SIZE.x), 0, SIZE.x)
		var Normalisedy = Helper.normalize_value(wrap(RoundedPos.y, 0, SIZE.y), 0, SIZE.y)
		var WrapedX = wrap((Normalisedx * GROUND_TEXTURE_RESOLUTION) + g.x, 0, GROUND_TEXTURE_RESOLUTION)
		var WrapedY = wrap((Normalisedy * GROUND_TEXTURE_RESOLUTION) + g.y, 0, GROUND_TEXTURE_RESOLUTION)
		var PixelCoords = Vector2i(WrapedX, WrapedY)
		
		var coords = (PixelCoords.y * GROUND_TEXTURE_RESOLUTION + PixelCoords.x) * 2
		var Alt = HeightData[coords] / 255.0
		#Bring to -1/1 range
		var RangedAlt = (Alt - 0.5) * 2.0
		Altitudes.append(RangedAlt)
	
	var Grad : Vector2 = Vector2(Altitudes[1] - Altitudes[0], Altitudes[3] - Altitudes[2])
	#CachedPixels[WrapedPos] = Alt
	return Grad

#-----------------------------------------------------------------------------------------------------------------
static func GetAltitudeAtGlobalPosition(pos: Vector2, include_clutter : bool = false) -> float:
	var cell_size := (SIZE.x) / GROUND_TEXTURE_RESOLUTION

	var pixel := Vector2i(
		floori(pos.x / cell_size),
		floori(pos.y / cell_size)
	)

	return GetAltitudeAtPixel(pixel, include_clutter)

#-----------------------------------------------------------------------------------------------------------------
static func GetAltitudeAtPixel(pixel: Vector2i, include_clutter : bool) -> float:
	var x := posmod(pixel.x, GROUND_TEXTURE_RESOLUTION)
	var y := posmod(pixel.y, GROUND_TEXTURE_RESOLUTION)

	var coords = (y * GROUND_TEXTURE_RESOLUTION + x) * 2
	var alt := HeightData[coords] / 255.0
	if (include_clutter):
		var clutteralt := HeightData[coords + 1] / 255.0
		alt = max(alt, clutteralt)

	var ranged_alt := (alt - 0.5) * 2.0
	ranged_alt = Helper.mapf(ranged_alt, -0.4, 1, 0, 1)

	return ranged_alt * STAT_CONST.MAX_ALT

#-----------------------------------------------------------------------------------------------------------------
##runs a trace to check the line of sight, positions in global
#static func Trace(radar_pos: Vector2,radar_height: float,ship_pos: Vector2,ship_height: float) -> TraceData:
	##figure out the ammount of samples based on distance
	#var samples : int = roundi(Vector2(radar_pos.x, radar_pos.y).distance_to(Vector2(ship_pos.x, ship_pos.y)) / 20)
	##get the height dif of the 2 points
	#var HeightDif : float = ship_height - radar_height
	#
	##check each sample pos
	#for i in range(samples + 1):
		#var t := float(i) / float(samples)
		##get sample pos
		#var pos := radar_pos.lerp(ship_pos, t)
		##sample the height of the position
		#var terrain_height := GetAltitudeAtGlobalPosition(pos)
		##calculate height trace will have at sample pos
		#var expected_height : float = radar_height + (HeightDif / samples) * i
		##check for collision
		#if terrain_height > expected_height:
			#return TraceData.NewData(true, pos, terrain_height)
	#return TraceData.NewData(false, ship_pos, ship_height)
static func Trace(radar_pos: Vector2,radar_height: float,ship_pos: Vector2,ship_height: float) -> TraceData:

	var cell_size := SIZE.x / GROUND_TEXTURE_RESOLUTION

	# Convert positions to continuous pixel coordinates
	var start := radar_pos / cell_size
	var end := ship_pos / cell_size
	var dir := end - start

	# Starting pixel
	var cell := Vector2i(floori(start.x),floori(start.y))

	# Direction of traversal
	var step_x := int(signf(dir.x))
	var step_y := int(signf(dir.y))

	# How much t changes when crossing a full pixel
	var t_delta_x := INF
	var t_delta_y := INF

	# t at the next pixel boundary
	var t_max_x := INF
	var t_max_y := INF

	if dir.x != 0.0:
		t_delta_x = absf(1.0 / dir.x)
		var boundary_x := float(cell.x)

		if step_x > 0:
			boundary_x += 1.0

		t_max_x = (boundary_x - start.x) / dir.x

	if dir.y != 0.0:
		t_delta_y = absf(1.0 / dir.y)
		var boundary_y := float(cell.y)

		if step_y > 0:
			boundary_y += 1.0

		t_max_y = (boundary_y - start.y) / dir.y

	var trace_enter := 0.0
	var height_dif := ship_height - radar_height

	while trace_enter < 1.0:

		# Calculate where the trace exits this pixel
		var trace_exit := minf(minf(t_max_x, t_max_y),1.0)

		# Ignore cells touched over zero distance
		if trace_exit > trace_enter:
			var terrain_height := GetAltitudeAtPixel(cell, false)

			var enter_height := lerpf(radar_height, ship_height, trace_enter)

			var exit_height := lerpf(radar_height, ship_height, trace_exit)

			# Trace enters the pixel below terrain
			if terrain_height > enter_height:
				return TraceData.NewData(true,radar_pos.lerp(ship_pos, trace_enter),terrain_height)

			# Trace descends into terrain inside the pixel
			if terrain_height > exit_height:
				var t_hit := ((terrain_height - radar_height)/ height_dif)

				return TraceData.NewData(true,radar_pos.lerp(ship_pos, t_hit),terrain_height)

		# Reached the destination
		if trace_exit >= 1.0:
			break

		# Move to the next pixel
		if t_max_x < t_max_y:
			cell.x += step_x
			t_max_x += t_delta_x

		elif t_max_y < t_max_x:
			cell.y += step_y
			t_max_y += t_delta_y

		else:
			# Crossed a pixel corner
			cell.x += step_x
			cell.y += step_y

			t_max_x += t_delta_x
			t_max_y += t_delta_y

		trace_enter = trace_exit

	# Check the destination pixel itself
	var final_height := GetAltitudeAtGlobalPosition(ship_pos)

	if final_height > ship_height:
		return TraceData.NewData(true, ship_pos, final_height)

	return TraceData.NewData(false, ship_pos, ship_height)

#DRAWING USED FOR DEBUG
#var DrawPos : Array[Vector2]

#func _draw() -> void:
	#for g in DrawPos:
		#draw_circle(g - global_position, 10, Color(1,0,0), true)
