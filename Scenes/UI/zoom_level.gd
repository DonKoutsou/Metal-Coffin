extends Control

class_name ZoomLvevel

@export var Steps : int = 20
@export var Text : Label
@export var MaxStep : float = 10.0

const NUMBER_OFFSET : int = 10
var TEXT_COLOR : Color = Color(100, 0.764, 0.081)

var CurrentZoom : float = 0.5
var triDZoom : float = 1.0
var Working : bool = true


func UpdateCameraZoom(NewZoom : float) -> void:
	if (Working):
		CurrentZoom = NewZoom
		queue_redraw()

func UpdateTriDCameraZoom(NewZoom : float) -> void:
	if (Working):
		triDZoom = NewZoom
		queue_redraw()

func Toggle(t) -> void:
	Working = t
	visible = t

func zoom_to_ui(zoom_value: float) -> float:
	var t = (log(zoom_value / ShipCamera.MinZoom) / log(ShipCamera.MaxZoom / ShipCamera.MinZoom))
	return lerp(ShipCamera.MinZoom, ShipCamera.MaxZoom, t)

func TriD_zoom_to_ui(zoom_value : float) -> float:
	var t = (log(zoom_value / 10.0) / log(75.0 / 10.0))
	return lerp(10, 75, t)

func _draw() -> void:
	TEXT_COLOR = ColorManager.GetCurrentColor()
	#Size of UI element
	var ContainerSize = size.y
	var Z
	#Normalised value of current zoom
	if (Map.IsTriD):
		var z = TriD_zoom_to_ui(DTerain.instance.zoom)
		
		Z = Helper.normalize_value(z, 10, 75)
	else:
		var z = zoom_to_ui(CurrentZoom)
		Z = Helper.normalize_value(z, ShipCamera.MinZoom, ShipCamera.MaxZoom)

	#Text sting
	var T = "{0}".format([snapped(Z * MaxStep, 0.1)])
	Text.text = T

	#Based on the size of the container we figure out how much distance each step has from each other
	var StepSize = ContainerSize / Steps
	
	#Find out which step we are currently on and its position
	var CurrentStep = Z * Steps
	var CurrentStepPosition = StepSize * CurrentStep
	
	#Find the midpoint of the container
	var MidPoint = (ContainerSize / 2.0)
	
	#Find how much the elements should be offsetted so that the current step is in the middle
	var Offset = CurrentStepPosition - MidPoint
	
	#Find the inclement at wich the zoom ammount will change
	var ZoomPerStep = MaxStep / Steps
	#Find the value of the middle step
	var MidZoom = snapped(ZoomPerStep * (Steps / 2.0), 0.10)
	
	var Lines : PackedVector2Array
	var Lines2 : PackedVector2Array
	
	#Start from top and calculate the steps
	for g in range(-Steps - 1, Steps + 1):
		
		#Calculate the position
		var UpOffset = MidPoint + Offset + (StepSize * g)
		
		#If position is out of screen continue
		if (UpOffset < 0 or UpOffset > ContainerSize):
			continue
			
		#Calculate the positions of the line and the text
		var LineStartPos = Vector2(30 + NUMBER_OFFSET, UpOffset)
		var LineEndPos = Vector2(40 + NUMBER_OFFSET, UpOffset)
		var TextPos = Vector2(15 + NUMBER_OFFSET, UpOffset)
		
		#Figue out the  number and turn it into a string
		var StepZoom = snapped(MidZoom - (ZoomPerStep * g), 0.1)
		var ZoomStr = "{0}".format([StepZoom])
		
		#Whole numbers with no decimals are shown as bigger
		if (ZoomStr.contains(".0")):
			
			TextPos += Vector2(0,6)
			if (abs(TextPos.y - ContainerSize/2) > 15):
				draw_string(get_theme_default_font(), TextPos, ZoomStr.replace(".0", ""),HORIZONTAL_ALIGNMENT_CENTER, -1, 12, TEXT_COLOR)
			
			#draw_line(LineStartPos, LineEndPos, TEXT_COLOR, 3)
			Lines2.append(LineStartPos)
			Lines2.append(LineEndPos)
		else:
			
			TextPos += Vector2(0,3)
			if (abs(TextPos.y - ContainerSize/2) > 15):
				draw_string(get_theme_default_font(), TextPos, ZoomStr,HORIZONTAL_ALIGNMENT_CENTER, -1, 8, TEXT_COLOR)
			
			#draw_line(LineStartPos, LineEndPos, TEXT_COLOR, 1)
			Lines.append(LineStartPos)
			Lines.append(LineEndPos)
			
	draw_multiline(Lines, TEXT_COLOR, 1, true)
	draw_multiline(Lines2, TEXT_COLOR, 3, true)
	#draw_multiline(Lines2, TEXT_COLOR, 1, true)
