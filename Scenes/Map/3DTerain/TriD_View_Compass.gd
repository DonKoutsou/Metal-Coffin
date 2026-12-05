@tool
extends Panel

class_name TriDViewCompass

var currentViewDir : float

func _draw() -> void:
	var lines : PackedVector2Array
	var thickLines : PackedVector2Array
	
	var s = get_viewport_rect().size.x * 4
	var startPos = -get_viewport_rect().size.x - get_viewport_rect().size.x / 2
	var normRot : float = (currentViewDir + PI) / (PI * 2)
	var currentPos = startPos + (normRot * s)
	
	var div = 4.5
	var lineAmm : int = roundi(360.0 / div)
	
	var offset = s / lineAmm
	
	var f : Font = get_theme_default_font()
	var lineStartingPos : float = 45
	var lineSize : float = 20

	for g in lineAmm:
		var pos = wrap(currentPos + (offset * g), startPos, startPos + s)
		var num = roundi(g * div)
		if (num % 45 == 0):
			thickLines.append(Vector2(pos, lineStartingPos))
			thickLines.append(Vector2(pos, lineStartingPos + lineSize))
			
			var text = Helper.AngleToDirectionShort(deg_to_rad(wrap(num - 90, 0, 360)))
			var stringSize = f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
			
			draw_string(f, Vector2(pos + 1.0 - stringSize.x /2.0, lineStartingPos + lineSize + 15), text,HORIZONTAL_ALIGNMENT_CENTER, -1, 16, ColorManager.GetCurrentColor())
		else:
			lines.append(Vector2(pos, lineStartingPos))
			lines.append(Vector2(pos, lineStartingPos + lineSize))
				
			var text = var_to_str(num)
			var stringSize = f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 8)
			
			draw_string(f, Vector2(pos + 1.0 - stringSize.x /2.0, lineStartingPos + lineSize + 10), text,HORIZONTAL_ALIGNMENT_CENTER, -1, 8, ColorManager.GetCurrentColor())
		

		
	draw_multiline(thickLines, ColorManager.GetCurrentColor(), 4)
	draw_multiline(lines, ColorManager.GetCurrentColor())
