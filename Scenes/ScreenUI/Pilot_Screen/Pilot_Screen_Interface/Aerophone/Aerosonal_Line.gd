extends Control

class_name  AeroSonarLine
@export var OffsetAmmount : float
@export var Radius : float = 1.0
@export var CircleDivisions : int = 3
@export var N : NoiseTexture2D
@export var Col : Color = Color(1,0,0)

var ContactGr : Image
var CurrentStormValue : float = 0.0
var NoiseImage : Image
var NoiseOffset : float = 0.0
var Offset = 0.0

signal Found(Str : float)

func _ready() -> void:
	NoiseImage = N.get_image()
	N.changed.connect(NoiseChanged)

func NoiseChanged() -> void:
	NoiseImage = N.get_image()

func _physics_process(delta: float) -> void:
	Offset = wrap(Offset + (delta * 10), 0, 2)
	queue_redraw()

func Update(Gr : Image, StormValue : float) -> void:
	CurrentStormValue = StormValue
	ContactGr = Gr

func GetPointInCircle(Point : int, num_points : int = 20) -> Vector2:
	var angle = float(Point) / float(num_points) * PI * 2.0
	return Vector2(cos(angle), sin(angle))

var LastPoint : Vector2

func _draw() -> void:
	var PointAmm = snappedi(size.x, 100)
	var MidPoint = size / 2

	var CurrentOffset = roundi(Offset)
	
	var BiggestFind : float = 0
	
	#stored lines that will be drawn all together in the end
	var lines : PackedVector2Array
	
	
	for g in range(0, PointAmm):
		#we normalise the current point
		var m = Helper.normalize_value(g, 0, PointAmm)
		
		var pointX = cos(m * (PI * 2)) * Radius
		var pointY = sin(m * (PI * 2)) * Radius
		var dir = Vector2(pointX, pointY).normalized()
		#sample a noise value
		var x = wrap(pointX + 0.5 + NoiseOffset, 0, NoiseImage.get_width())
		var y = wrap(pointY + 0.5 + NoiseOffset, 0, NoiseImage.get_height())
		var NoiseValue = Helper.mapvalue(NoiseImage.get_pixelv(Vector2i(x, y)).r, -1 , 1)
		
		#var NoiseUvX = wrap((m * NoiseImage.get_width()) + NoiseOffset, 0 , NoiseImage.get_width())
		#var NoiseValue = NoiseImage.get_pixelv(Vector2i(NoiseUvX, 0)).r
		
		#add 0.5 to it to reverse it, for some reason angles are opposite
		var samplepos = wrap(m + 0.5, 0, 1)
		#Map is  within the gradient range, gradient is from 0.3, to 0.7
		var MappedSamplePos = Helper.mapvalue(samplepos, 0.3, 0.7)
		#Sample texture, multiply normalised value with texture width to get pixel
		var pixelCoords = Vector2i(roundi(MappedSamplePos * ContactGr.get_width()), 0)
		var amm : float = ContactGr.get_pixelv(pixelCoords).r * 4
		
		var point_Amm_f = float(PointAmm)
		var mapped_value = 1 + ((g - 1) / point_Amm_f) / float(point_Amm_f)
		var roundedmapped = roundi(mapped_value)
		
		var stormnoiseValue = (1- CurrentStormValue) * NoiseValue 
		var magnitude = amm - (mapped_value - roundedmapped + NoiseValue + stormnoiseValue)

		var Dif : float = 0
		var Height = Radius + (amm * NoiseValue)
		
		if (CurrentOffset == 0):
			Dif = clamp(OffsetAmmount * (magnitude + 1), 0, AeroSonar.MAX_GAIN)
			Height += Dif
		else : if (CurrentOffset == 2):
			Dif = clamp(OffsetAmmount * (magnitude + 1), 0, AeroSonar.MAX_GAIN)
			Height -= Dif
			
		if (Dif > BiggestFind and amm > 0):
			BiggestFind = Dif

		var NewPoint = Vector2(pointX, pointY) + MidPoint
		var offset = dir * Height

		lines.append(LastPoint)
		lines.append(NewPoint + offset)
		LastPoint = NewPoint + offset
		
		CurrentOffset = wrap(CurrentOffset + 1, 0, 3)
		
		var angle = wrap(roundi(rad_to_deg(dir.angle())) + 90, - 180, 180)
		
		if (angle % 45 == 0):
			var t = var_to_str(angle)
			var stringsize = get_theme_default_font().get_string_size(t,HORIZONTAL_ALIGNMENT_FILL, -1, 7)
			var PointP = NewPoint - -dir * Radius / 3 - Vector2(stringsize.x / 2, -3)
			draw_string(get_theme_default_font(), PointP, t, HORIZONTAL_ALIGNMENT_FILL, -1, 7, Col)

	for g in range(1, CircleDivisions + 1):
		var r = Radius * 2 / CircleDivisions
		r *= g
		draw_circle(MidPoint, r + 10, Col, false)
	
	NoiseOffset = wrap(NoiseOffset + 0.5, -100, 100)
	
	draw_multiline(lines, Col)
	
	if (BiggestFind > 3 and BiggestFind > OffsetAmmount):
		Found.emit(BiggestFind)
