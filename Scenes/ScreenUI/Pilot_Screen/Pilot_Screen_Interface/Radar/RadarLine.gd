@tool
extends Control

class_name RadarLine

@export var rad : float = 20:
	set(value):
		rad = value
		queue_redraw()

@export var line_th : float = 2:
	set(value):
		line_th = value
		queue_redraw()

var dots : Dictionary[Vector2, float] = {}

var currentRange = 90;
var currentAngle = 0;

func _draw() -> void:
	DrawRuller()

func Update(contacts : Dictionary[Vector2, float], delta : float) -> void:
	var mat : ShaderMaterial = get_child(0).material
	currentAngle = wrap(currentAngle + (delta * 100.0), 0, 360)
	mat.set_shader_parameter("angle", wrap(currentAngle + 180, 0, 360))
	
	var currentAngleRounded = snapped(currentAngle, 2)
	
	for g in contacts:
		
		var pointAngle = wrap(snapped(rad_to_deg(Vector2.ZERO.angle_to_point(g)), 2), 0 , 360)
		
		if (is_equal_approx(pointAngle, currentAngleRounded)):
			var RDsign = contacts[g]
			var localPos = (g * rad) + size / 2.0
			var norm = RDsign / STAT_CONST.GetStatMaxValue(STAT_CONST.STATS.RADAR_SIGNATURE)
			dots[localPos] = norm * 2 + 0.2 
			
			var added = norm * 20 - 20 
			RadioSpeaker.GetInstance().PlaySound(RadioSpeaker.RadioSound.BEEP, -10 + added)
	
	var keys = dots.keys()
	for index in range(dots.size() - 1, -1, -1):
		var key = keys[index]
		dots[key] -= delta / 8.0
		if (dots[key] <= 0):
			dots.erase(key)
		
	queue_redraw()

func DrawRuller() -> void:
	

	for g in 3:
		draw_circle(size/2.0, rad / 3 * (g + 1), Color(1, 1, 1, 0.5), false, line_th, true)

	var Next = rotation_degrees
	var Num = 90

	var Lines : PackedVector2Array

	for g in 12: 
		var LineStartPos = Vector2(rad / 3,0).rotated(deg_to_rad(Next)) + size/2.0
		Lines.append(LineStartPos)
		var LineEndPos = Vector2(rad,0).rotated(deg_to_rad(Next)) + size/2.0
		Lines.append(LineEndPos)
		
		Next -= 30
		var Text = "{0}".format([Num])
		Num = wrap(Num - 30, 0, 360)
		#if (vizrange > 110):

		
		if (Text.length() == 0):
			continue
		var TextSize = roundi(rad / 20)
		if (TextSize <= 0):
			continue
		var StringSize = ThemeDB.fallback_font.get_string_size(Text, HORIZONTAL_ALIGNMENT_CENTER, -1, TextSize) / 2
		StringSize.y *= -0.5
		var StringOffset = LineStartPos.direction_to(LineEndPos) * TextSize
		#draw_string(ThemeDB.fallback_font, LineEndPos - StringSize + StringOffset + Vector2(5,5), Text, HORIZONTAL_ALIGNMENT_CENTER, -1, TextSize, Color(0,0,0))
		draw_string(ThemeDB.fallback_font, LineEndPos - StringSize + StringOffset, Text, HORIZONTAL_ALIGNMENT_CENTER, -1, TextSize)
		
	draw_multiline(Lines, Color(1, 1, 1, 0.5), line_th, true)
		#if Num == 0:
			#Num = 360
	var tex : Texture2D = load("res://Assets/UIPiecies/Light.png")
	#var s : Vector2 = tex.get_size() / 2.0
	# var center = size / 2
	for g in dots:
		#var l = (g - center).length()
		var rectSize = Vector2.ONE * (dots[g] * 12)
		var r : Rect2 = Rect2(g - (rectSize / 2.0), rectSize)
		draw_texture_rect(tex, r, false, Color(10.0 , 10.0, 10.0, dots[g] * 0.1))
		#draw_texture(tex, g - s, Color(10.0 , 10.0, 10.0, dots[g] * 0.1))
		#draw_arc(center, l , center.angle_to_point(g) - (dots[g] * 0.1), center.angle_to_point(g) + (dots[g] * 0.1), 6, Color(10.0 , 0.322, 0.0, dots[g]), dots[g], true)
		#draw_circle(g, dots[g], Color(1,1,1,dots[g]), true)
	
	
