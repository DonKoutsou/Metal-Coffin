@tool
extends Node2D

class_name RegionLineDrawer

@export var RegionTrans : float = 0.05
@export var border : PackedScene
@export var RegionColors : Dictionary[MapSpotCompleteInfo.REGIONS, Color] = {
		MapSpotCompleteInfo.REGIONS.MAMDU : Color(1,0,0),
		MapSpotCompleteInfo.REGIONS.BAKYS : Color(0,1,0),
		MapSpotCompleteInfo.REGIONS.KIRS : Color(0,0,1),
		MapSpotCompleteInfo.REGIONS.ZAV : Color(0.933, 1.0, 0.0, 1.0),
		MapSpotCompleteInfo.REGIONS.BORDER : Color(0.688, 0.292, 0.924, 1.0),
	}



@export_tool_button("Generate Colors") var genNewColors = GenerateRandomColors



@export var ResizeLinesWithZoom : bool = false


var BorderLines : Array

var BLines : Array[Line2D]
var Labels : Array[Label]

var BorderThread : Thread

#-----------------------------------------------------------------------------
func UpdateCameraZoom(_NewZoom : float) -> void:
	#visible = NewZoom < ShipCamera.ZoomSwitchStage
	#for g in BLines:
		#g.width = 10 / NewZoom
	#for g in Labels:
		##g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		#g.set("theme_override_font_sizes/font_size", 120 / NewZoom)
	pass

#-----------------------------------------------------------------------------
func GenerateRandomColors() -> void:
	for region_id in MapSpotCompleteInfo.REGIONS.values():
		var hue := fposmod(float(region_id) * 0.618034, 1.0)
		RegionColors[region_id] = Color.from_hsv(hue, 0.8, 0.95)

#-----------------------------------------------------------------------------
func _DrawBorders(Spots : Array) -> void:
	#if (ResizeLinesWithZoom):
		#add_to_group("ZoomAffected")

	var Lines : Dictionary[MapSpotCompleteInfo.REGIONS, Array] = {
		MapSpotCompleteInfo.REGIONS.MAMDU : [],
		MapSpotCompleteInfo.REGIONS.BAKYS : [],
		MapSpotCompleteInfo.REGIONS.KIRS : [],
		MapSpotCompleteInfo.REGIONS.ZAV : [],
	}
	
	var Regions : Dictionary[MapSpotCompleteInfo.REGIONS, Array] = {
		MapSpotCompleteInfo.REGIONS.MAMDU : [],
		MapSpotCompleteInfo.REGIONS.BAKYS : [],
		MapSpotCompleteInfo.REGIONS.KIRS : [],
		MapSpotCompleteInfo.REGIONS.ZAV : [],
	}
	
	for g in Spots:
		Regions[g.Region].append(g)
	
	for Region in Regions.keys():
		var Line : Array[Vector2]
		for Spot in Regions[Region]:
			Line.append(Spot.global_position)
		
		Lines[Region] = Line
	
	BorderThread = Thread.new()
	BorderThread.start(_DrawBordersTh.bind(Lines))
	
#-----------------------------------------------------------------------------
func _DrawBordersTh(Lines : Dictionary[MapSpotCompleteInfo.REGIONS, Array]) -> ImageTexture:
	
	var map_boundary := PackedVector2Array([
		Vector2(0, 0),
		Vector2(12000, 0),
		Vector2(12000, -12000),
		Vector2(0, -12000)
	])
	
	var texture_boundary := PackedVector2Array()

	for point in map_boundary:
		texture_boundary.append(world_to_texture(point,1024,1024))
	
	var Hulls : ImageTexture = generate(1024, 1024,Lines, texture_boundary)

	call_deferred("_DrawingEnded")
	
	return Hulls

#-----------------------------------------------------------------------------
func _DrawingEnded() -> void:
	var Hulls : ImageTexture = BorderThread.wait_to_finish()
	RenderingServer.global_shader_parameter_set("RegionVisualData", Hulls)
	#Hulls.get_image().save_png("res://Regions.png")
	UpdateCameraZoom(ShipCamera.Instance.zoom.x)

#-----------------------------------------------------------------------------
func PositionLabel(L : Label, pos : Vector2) -> void:
	var p = Vector2(pos.x - L.size.x / 2, pos.y - L.size.y / 2)
	L.position = p

#-----------------------------------------------------------------------------
func world_to_texture(point: Vector2,width: int,height: int) -> Vector2:
	return Vector2(point.x / 12000.0 * width, -point.y / 12000.0 * height)

#-----------------------------------------------------------------------------
func texture_to_world(point: Vector2,width: int,height: int) -> Vector2:
	return Vector2(point.x / width * 12000.0, -point.y / height * 12000.0)

#-----------------------------------------------------------------------------
##Creates a texture by placing a color blob on each cities location based on their region
##Each blob slowly expands until it collides with another color
##Its repeated until the full texture space if filled
func generate(width: int, height: int, regions: Dictionary, map_boundary: PackedVector2Array, blob_radius: int = 5) -> ImageTexture:

	var total := width * height

	# -1 means unclaimed.
	var owners := PackedInt32Array()
	owners.resize(total)
	owners.fill(-1)

	# Distance to the closest initial town blob.
	var distances := PackedFloat32Array()
	distances.resize(total)
	distances.fill(INF)

	# Store town seeds.
	var towns: Array[Vector2] = []
	var town_regions: Array[int] = []

	for region_id in regions:
		for town in regions[region_id]:
			towns.append(world_to_texture(town, width, height))
			town_regions.append(region_id)

	# Create initial blobs.
	for i in range(towns.size()):

		var center := towns[i]
		var region_id := town_regions[i]

		var min_x := maxi(0, int(center.x) - blob_radius)
		var max_x := mini(width - 1, int(center.x) + blob_radius)

		var min_y := maxi(0, int(center.y) - blob_radius)
		var max_y := mini(height - 1, int(center.y) + blob_radius)

		for y in range(min_y, max_y + 1):
			for x in range(min_x, max_x + 1):

				var point := Vector2(x + 0.5, y + 0.5)

				if point.distance_squared_to(center) > blob_radius * blob_radius:
					continue

				if not Geometry2D.is_point_in_polygon(
					point,
					map_boundary
				):
					continue

				var index := y * width + x
				var dist := point.distance_squared_to(center)

				# If starting blobs overlap, closest town wins.
				if dist < distances[index]:
					distances[index] = dist
					owners[index] = region_id

	# Initialize expansion queue with all starting pixels.
	var queue: Array[int] = []

	for i in range(total):
		if owners[i] != -1:
			queue.append(i)

	# Multi-source expansion.
	var head := 0

	var directions := [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1)
	]

	while head < queue.size():

		var current := queue[head]
		head += 1

		var x : int = current % width
		var y : int = floor(current / float(width))

		for direction in directions:

			var nx = x + direction.x
			var ny = y + direction.y

			if nx < 0 or nx >= width:
				continue

			if ny < 0 or ny >= height:
				continue

			var next_index = ny * width + nx

			# Already claimed.
			if owners[next_index] != -1:
				#Use this to draw a 1 pixel border
				#if (owners[next_index] != 4 and owners[next_index] != owners[current]):
					#owners[current] = 4
				continue

			var point := Vector2(nx + 0.5, ny + 0.5)

			# Stay inside the map.
			if not Geometry2D.is_point_in_polygon(point,map_boundary):
				continue

			# Claim pixel.
			owners[next_index] = owners[current]

			queue.append(next_index)

	# Create final image.
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)

	# Assign a stable color to each region.
	#var colors := {}
	#for region_id in regions:
		#var hue := fposmod(float(region_id) * 0.618034, 1.0)
		#colors[region_id] = Color.from_hsv(hue, 0.8, 0.95)

	for i in range(total):

		var region_id := owners[i]

		if region_id == -1:
			continue

		var x : int = i % width
		var y : int = floor(i / float(width))

		img.set_pixel(
			x,
			y,
			RegionColors[region_id]
		)
	
	img.flip_y()
	return ImageTexture.create_from_image(img)
