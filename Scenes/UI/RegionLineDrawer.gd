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
	}

var BorderLines : Array

var BLines : Array[Line2D]
var Labels : Array[Label]

@export_tool_button("Generate Colors") var genNewColors = GenerateRandomColors

func GenerateRandomColors() -> void:
	for region_id in MapSpotCompleteInfo.REGIONS.values():
		var hue := fposmod(float(region_id) * 0.618034, 1.0)
		RegionColors[region_id] = Color.from_hsv(hue, 0.8, 0.95)

@export var ResizeLinesWithZoom : bool = false
const EPSILON := 0.0001

func UpdateCameraZoom(_NewZoom : float) -> void:
	#visible = NewZoom < ShipCamera.ZoomSwitchStage
	#for g in BLines:
		#g.width = 10 / NewZoom
	#for g in Labels:
		##g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		#g.set("theme_override_font_sizes/font_size", 120 / NewZoom)
	pass

var BorderThread : Thread

func _DrawBorders(Spots : Array) -> void:
	if (ResizeLinesWithZoom):
		add_to_group("ZoomAffected")

	for g in get_children():
		g.queue_free()
		
	BorderThread = Thread.new()
	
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
	
	BorderThread.start(_DrawBordersTh.bind(Lines))
	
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
	

func _DrawingEnded() -> void:
	var Hulls : ImageTexture = BorderThread.wait_to_finish()
	RenderingServer.global_shader_parameter_set("RegionVisualData", Hulls)
	#Hulls.get_image().save_png("res://Region.png")
	#for g in Hulls.keys():
		#var points = Hulls[g]
		#if (points.size() == 0):
			#continue
		#
		##var poly = Polygon2D.new()
		##poly.use_parent_material = true
		##poly.polygon = points
		##poly.color = Helper.GetInstance().GetColorForRegion(g)
		##poly.color.a = RegionTrans
		##add_child(poly)
		#
		#var l = Label.new()
		#l.text = MapSpotCompleteInfo.REGIONS.keys()[g]
		#l.add_theme_font_override("font", load("res://MetalEngineBase/Fonts/Caudex-Bold.ttf"))
		#Labels.append(l)
		#add_child(l)
		#l.use_parent_material = true
		#l.set("theme_override_font_sizes/font_size", 1200)
		#var ypos = points[0] + points[0].direction_to(points[points.size() - 1]) * (points[0].distance_to(points[points.size() - 1]) / 2)
		#call_deferred("PositionLabel", l, Vector2(0, ypos.y))
		#l.rotation = Rand.InstanceRandom.RandFRange(-0.1, 0.1)
		#l.add_theme_constant_override("shadow_outline_size", 0)
		#l.add_theme_constant_override("shadow_offset_x", 0)
		#l.add_theme_constant_override("shadow_offset_y", 0)
		#l.add_theme_color_override("font_color", Color(1,1,1))
		##l.modulate.a = RegionTrans
	
	#for region in Hulls.keys():
		#for island : PackedVector2Array in Hulls[region]:
			#var l = Line2D.new()
			#add_child(l)
			#l.use_parent_material = true
			#l.joint_mode = Line2D.LINE_JOINT_ROUND
			##l.default_color = Color(0,0,0,RegionTrans)
			#for p in island:
				#l.add_point(p)
			#l.closed = true
			#BLines.append(l)
	
	var topp : Panel = border.instantiate()
	topp.size = Vector2(ShipCamera.WorldBounds.x + 5500, -ShipCamera.WorldBounds.y + 5250)
	add_child(topp)
	topp.global_position = Vector2(-ShipCamera.WorldBounds.x / 2 - 3000, ShipCamera.WorldBounds.y - 2800)
	
	UpdateCameraZoom(ShipCamera.Instance.zoom.x)

func PositionLabel(L : Label, pos : Vector2) -> void:
	var p = Vector2(pos.x - L.size.x / 2, pos.y - L.size.y / 2)
	L.position = p


func world_to_texture(point: Vector2,width: int,height: int) -> Vector2:
	return Vector2(point.x / 12000.0 * width, -point.y / 12000.0 * height)

func texture_to_world(point: Vector2,width: int,height: int) -> Vector2:
	return Vector2(point.x / width * 12000.0, -point.y / height * 12000.0)

func generate(width: int,height: int,regions: Dictionary,map_boundary: PackedVector2Array,blob_radius: int = 5) -> ImageTexture:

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
				continue

			var point := Vector2(nx + 0.5, ny + 0.5)

			# Stay inside the map.
			if not Geometry2D.is_point_in_polygon(point,map_boundary):
				continue

			# Claim pixel.
			owners[next_index] = owners[current]

			queue.append(next_index)

	# Generate output texture.
	var img := Image.create(
		width,
		height,
		false,
		Image.FORMAT_RGBA8
	)

	img.fill(Color.BLACK)

	# Assign a stable color to each region.
	#var colors := {}
#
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

# Main function.
# regions: Dictionary[int, Array[Vector2]]
# map_boundary: PackedVector2Array
#
# Returns Dictionary[int, Array[PackedVector2Array]]
static func generate_regions(regions: Dictionary[MapSpotCompleteInfo.REGIONS, Array],map_boundary: PackedVector2Array) -> Dictionary[MapSpotCompleteInfo.REGIONS, Array]:

	var result : Dictionary[MapSpotCompleteInfo.REGIONS, Array] = {}

	# Flatten all towns while keeping their region IDs.
	var towns: Array[Vector2] = []
	var town_regions: Array[MapSpotCompleteInfo.REGIONS] = []

	for region_id in regions:
		for town in regions[region_id]:
			towns.append(town)
			town_regions.append(region_id)

	if towns.is_empty():
		return result

	# Triangulate map boundary to support concave maps.
	var indices := Geometry2D.triangulate_polygon(map_boundary)

	if indices.is_empty():
		push_error("Could not triangulate map boundary.")
		return result

	# Create an empty polygon collection for each region.
	var region_polygons : Dictionary[MapSpotCompleteInfo.REGIONS, Array] = {}

	for region_id in regions:
		region_polygons[region_id] = []

	# Generate a Voronoi cell for every town.
	for i in range(towns.size()):

		var region_seed := towns[i]
		var region_id: MapSpotCompleteInfo.REGIONS = town_regions[i]

		# Each cell can consist of multiple pieces because
		# the map boundary can be concave.
		for t in range(0, indices.size(), 3):

			var polygon := PackedVector2Array([
				map_boundary[indices[t]],
				map_boundary[indices[t + 1]],
				map_boundary[indices[t + 2]]
			])

			# Clip against every other town's bisector.
			for j in range(towns.size()):

				if i == j:
					continue

				polygon = _clip_to_voronoi_halfplane(
					polygon,
					region_seed,
					towns[j]
				)

				if polygon.size() < 3:
					break

			if polygon.size() >= 3:
				_add_to_union(
					region_polygons[region_id],
					polygon
				)

	return region_polygons


# Keeps the part of polygon closer to seed_a than seed_b.
static func _clip_to_voronoi_halfplane(polygon: PackedVector2Array,seed_a: Vector2,seed_b: Vector2) -> PackedVector2Array:

	if polygon.is_empty():
		return polygon

	# |x - seed_a|² <= |x - seed_b|²
	# Equivalent to:
	# (seed_b - seed_a).dot(x) <=
	# (|seed_b|² - |seed_a|²) / 2

	var normal := seed_b - seed_a
	var limit := (
		seed_b.length_squared() -
		seed_a.length_squared()
	) * 0.5

	var output := PackedVector2Array()

	for i in range(polygon.size()):

		var current := polygon[i]
		var next := polygon[(i + 1) % polygon.size()]

		var d1 := normal.dot(current) - limit
		var d2 := normal.dot(next) - limit

		var inside1 := d1 <= EPSILON
		var inside2 := d2 <= EPSILON

		if inside1:
			output.append(current)

		# Edge crosses the clipping line.
		if inside1 != inside2:

			var denominator := d1 - d2

			if abs(denominator) > EPSILON:
				var weight := d1 / denominator
				output.append(
					current.lerp(next, weight)
				)

	return output


# Adds a polygon to a region and merges touching polygons.

static func _add_to_union(polygons: Array,new_polygon: PackedVector2Array) -> void:

	var pending := new_polygon
	var changed := true

	while changed:
		changed = false

		for i in range(polygons.size()):

			var existing: PackedVector2Array = polygons[i]

			var merged := Geometry2D.merge_polygons(
				existing,
				pending
			)

			# If the union produces one polygon,
			# the two polygons have been successfully joined.
			if merged.size() == 1:
				pending = merged[0]
				polygons.remove_at(i)

				changed = true
				break

	polygons.append(pending)

















func calculate_convex_hulls(Lines : Dictionary[MapSpotCompleteInfo.REGIONS, Array]) -> Dictionary[MapSpotCompleteInfo.REGIONS, Array]:
	var hulls: Dictionary[MapSpotCompleteInfo.REGIONS, Dictionary] = {
		MapSpotCompleteInfo.REGIONS.MAMDU : {"TopPoints" : [], "BottomPoints" : []},
		MapSpotCompleteInfo.REGIONS.BAKYS : {"TopPoints" : [], "BottomPoints" : []},
		MapSpotCompleteInfo.REGIONS.KIRS : {"TopPoints" : [], "BottomPoints" : []},
	}
	for g in Lines.keys():
		
		var points = Lines[g]
		# Calculate convex hull for the current region
		var hull_points = create_convex_hull(points)
		hulls[g] = hull_points
	
	#for g in hulls.keys().size():
		#var CurrentKey = hulls.keys()[g]
		#var currenthull = hulls[hulls.keys()[g]]
		#currenthull["TopPoints"] = SmoothLine(currenthull["TopPoints"])
		#currenthull["BottomPoints"] = SmoothLine(currenthull["BottomPoints"])
	
	var finalhulls: Dictionary[MapSpotCompleteInfo.REGIONS, Array] = {
		MapSpotCompleteInfo.REGIONS.MAMDU : [],
		MapSpotCompleteInfo.REGIONS.BAKYS : [],
		MapSpotCompleteInfo.REGIONS.KIRS : [],
	}
	
	for g in hulls.keys().size():
		#var CurrentKey = hulls.keys()[g]
		#var NextKey = hulls.keys()[g]
		
		#var CurrentFinalHull : Array
		
		#if (hulls.keys().size() < g + 1):
			#break

		var currenthull = hulls[hulls.keys()[g]]
		var CurrentTopPoints = currenthull["TopPoints"] as Array
		
		#var CurrentBottomPoints = currenthull["BottomPoints"] as Array
		
		#var nexthull = hulls[hulls.keys()[g + 1]]
		#var NextBottomPoints = nexthull["BottomPoints"]

		if (g > 0):
			var prevoushull = hulls[hulls.keys()[g - 1]]
			var previousBottomPoints = prevoushull["BottomPoints"] as Array
			
			for c : Vector2 in CurrentTopPoints:
				var foundpair : bool = false
				for p : Vector2 in previousBottomPoints:
					var dist = abs(c.x - p.x)
					if (dist < 500):
						var midpoint = c + c.direction_to(p) * (c.distance_to(p) / 2)
						
						var previndex = previousBottomPoints.find(p)
						var currentindex = CurrentTopPoints.find(c)
						
						previousBottomPoints.remove_at(previndex)
						previousBottomPoints.insert(previndex, midpoint)
						
						CurrentTopPoints.remove_at(currentindex)
						CurrentTopPoints.insert(currentindex, midpoint)
						
						foundpair = true
						break

				if (!foundpair):
					var newpoint = c
					
					newpoint.y += Rand.InstanceRandom.RandFRange(500, 1000)

					for p : Vector2 in previousBottomPoints:
						if (newpoint.x >= p.x):
							
							var currentindex = CurrentTopPoints.find(c)
							CurrentTopPoints.remove_at(currentindex)
							CurrentTopPoints.insert(currentindex, newpoint)
					
							var previndex = previousBottomPoints.find(p)
							
							#previousBottomPoints.remove_at(previndex)
							previousBottomPoints.insert(previndex, newpoint)
							break
		else:
			for c : Vector2 in CurrentTopPoints:
				var currentindex = CurrentTopPoints.find(c)
				var newpoint = c
				newpoint.y += 3000
				CurrentTopPoints.remove_at(currentindex)
				CurrentTopPoints.insert(currentindex, newpoint)

		
		var CurrentBottomPoints = currenthull["BottomPoints"] as Array
		if (g < hulls.keys().size() - 1):
			var nexthull = hulls[hulls.keys()[g + 1]]
			var NextTopPoints = nexthull["TopPoints"] as Array
			
			for c : Vector2 in CurrentBottomPoints:
				var foundpair : bool = false
				for p : Vector2 in NextTopPoints:
					var dist = abs(c.x - p.x)
					if (dist < 500):
						var midpoint = c + c.direction_to(p) * (c.distance_to(p) / 2)
						
						var nextindex = NextTopPoints.find(p)
						var currentindex = CurrentBottomPoints.find(c)
						
						NextTopPoints.remove_at(nextindex)
						NextTopPoints.insert(nextindex, midpoint)
						
						CurrentBottomPoints.remove_at(currentindex)
						CurrentBottomPoints.insert(currentindex, midpoint)
						
						foundpair = true
						break

				if (!foundpair):
					var newpoint = c
					newpoint.y -= Rand.InstanceRandom.RandFRange(500, 1000)

					for p : Vector2 in NextTopPoints:
						if (newpoint.x <= p.x):
							
							var currentindex = CurrentBottomPoints.find(c)
							CurrentBottomPoints.remove_at(currentindex)
							CurrentBottomPoints.insert(currentindex, newpoint)
					
							var nextindex = NextTopPoints.find(p)
							
							#previousBottomPoints.remove_at(previndex)
							NextTopPoints.insert(nextindex, newpoint)
							break
		else:
			for c : Vector2 in CurrentBottomPoints:
				var currentindex = CurrentBottomPoints.find(c)
				var newpoint = c
				newpoint.y -= 3000
				CurrentBottomPoints.remove_at(currentindex)
				CurrentBottomPoints.insert(currentindex, newpoint)
				
				
	for g in hulls.keys():
		var currenthull = hulls[g]
		var points : Array
		var toppoints = Helper.SmoothLine(currenthull["TopPoints"])
		points.append_array(toppoints)
		BorderLines.append(toppoints)
		var bottompoints = Helper.SmoothLine(currenthull["BottomPoints"])
		points.append_array(bottompoints)
		finalhulls[g] = points
		
	return finalhulls




func create_convex_hull(points: Array) -> Dictionary:
	
	if (points.size() == 0):
		return {"TopPoints" : [], "BottomPoints" : []}
	var Highestpoint = points[0]
	var Lowest = points[0]
	for g : Vector2 in points:
		if (g.y > Highestpoint.y):
			Highestpoint = g
		else: if (g.y < Lowest.y):
			Lowest = g
	
	var ThreasholdTop = Highestpoint.y
	var ThreasholdBottom = Lowest.y
	
	var TopPoints : Array[Vector2]
	var BottomPOints : Array[Vector2]
	
	while (TopPoints.size() < 2 or ThreasholdTop < 125):
		for g in points:
			if (g.y > ThreasholdTop and !TopPoints.has(g)):
				TopPoints.append(g)
		ThreasholdTop += 12
		if (ThreasholdTop > 500):
			break
	
	while (BottomPOints.size() < 2):
		for g in points:
			if (g.y < ThreasholdBottom and !BottomPOints.has(g)):
				BottomPOints.append(g)
		ThreasholdBottom += 12
		if (ThreasholdBottom > 500):
			break
			
	var HullPoints : Dictionary = {"TopPoints" : [], "BottomPoints" : []}
	
	TopPoints.sort_custom(sort_ascending)
	BottomPOints.sort_custom(sort_descending)
	
	#var midpoint = TopPoints[0].y + abs(TopPoints[0].y - BottomPOints[0].y)
	
	TopPoints.insert(0, Vector2(0, TopPoints[0].y))
	#TopPoints.insert(0, Vector2(-9000, midpoint))
	#TopPoints.insert(0, Vector2(-8000, BottomPOints[0].y))
	
	
	TopPoints.append((Vector2(12000, TopPoints[TopPoints.size() - 1].y)))
	#TopPoints.append((Vector2(9000, midpoint)))
	#TopPoints.append((Vector2(8000, BottomPOints[BottomPOints.size() - 1].y)))
	
	BottomPOints.insert(0, Vector2(12000, BottomPOints[BottomPOints.size() - 1].y))
	BottomPOints.append(Vector2(0, BottomPOints[0].y))
	#BottomPOints.append(Vector2(-5000, midpoint))
	
	HullPoints["TopPoints"] = TopPoints
	HullPoints["BottomPoints"] = BottomPOints
	
	return HullPoints
	

func sort_ascending(a : Vector2, b : Vector2):
	if a.x < b.x:
		return true
	return false

func sort_descending(a : Vector2, b : Vector2):
	if a.x > b.x:
		return true
	return false
	
