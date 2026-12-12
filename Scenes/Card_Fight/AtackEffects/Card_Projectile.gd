extends Node2D

class_name CardProjectile
## Speed of the missile
@export var speed = 200
## Adjust this value for more or less curvature
@export var base_curve_intensity = 0.1
## Wiggle amplitude and speed
@export var wiggle_amplitude = 5.0
@export var wiggle_frequency = 3.0

##Impact sound
@export var ExplosionSound : AudioStream
##Impact projectile
@export var endParticle : PackedScene

##Launch sound
@export var FireSound : AudioStream
##Launch particle
@export var startParticle : PackedScene

@export_group("Nodes")
@export var SoundNode : AudioStreamPlayer2D
@export var Trail : TrailLine
@export var destination : Node2D

signal Finished
signal Reached

var Target : Node
var Going = false
var SpawnPos : Vector2 = Vector2.ZERO
var counter : float = 0
var randStart : float

func _ready() -> void:
	global_position = SpawnPos

	Trail.Init()
	
	Going = true
	
	#SoundNode.pitch_scale = randf_range(0.8, 1.2)
	
	var S = DeletableSound.new()
	S.stream = FireSound
	add_child(S)
	#S.attenuation = SoundNode.attenuation
	S.volume_db = -5
	S.play()
	S.bus = "Sounds"
	S.pitch_scale = randf_range(0.8, 1.2)
	
	set_process(false)
	
	#Spawn launch particle and wait for it to finish
	var initialParticle : BurstParticleGroup2D = startParticle.instantiate()
	add_child(initialParticle)
	initialParticle.burst()
	await initialParticle.Finished
	initialParticle.queue_free()
	SoundNode.play()
	var pos = Target.global_position
	if (Target is Control): #if control center it
		pos += Target.size / 2
	
	#destination.position.y = speed
	look_at(pos)
	rotation += randf_range(-0.4, 0.4)
	randStart = randf_range(-10, 10)
	set_process(true)

func _process(delta: float) -> void:
	if (!Going or Target == null):
		return
	
	counter += delta
	
	var pos = Target.global_position
	if (Target is Control):
		pos += Target.size / 2
	
	var direction = (pos) - global_position
	var distance = direction.length()
	
	# Only adjust if the missile is more than a tiny distance from the target
	if distance > 1:
		# Normalize the direction
		direction = direction.normalized()

		# Compute the angle towards the mouse
		var target_angle = direction.angle()
		
		# Get the current angle of the missile
		var current_angle = rotation

		# Reduce curve intensity as the missile gets closer
		var curve_intensity = base_curve_intensity
		if distance < 100:
			curve_intensity = base_curve_intensity * (distance / 100)
		
		# Interpolate angle for smooth turning
		current_angle = lerp_angle(current_angle, target_angle, curve_intensity * delta * 80)

		# Add wiggling effect
		current_angle += sin((Time.get_ticks_msec() + randStart) * wiggle_frequency) * deg_to_rad(wiggle_amplitude) * min(1, (distance / 100))

		# Update rotation
		rotation = current_angle

		# Move the missile forward
		
		position += Vector2(cos(rotation), sin(rotation)) * speed * delta * 80
	
	if (global_position.distance_squared_to(pos) < 1000 or counter > 0.2):
		global_position = pos
		var EndingParticle : BurstParticleGroup2D = endParticle.instantiate()
		add_child(EndingParticle)
		EndingParticle.global_position = global_position
		EndingParticle.global_rotation = 0
		EndingParticle.burst()
		Trail.free()
		Going = false
		Reached.emit()
		SoundNode.stop()
		var S = DeletableSoundGlobal.new()
		S.stream = ExplosionSound
		get_parent().get_parent().add_child(S)
		S.play()
		S.bus = "Sounds"
		S.volume_db = 5
		S.pitch_scale = randf_range(0.8, 1.2)
		await EndingParticle.Finished
		queue_free()
		Finished.emit()
	else:
		Trail.Update(delta)
