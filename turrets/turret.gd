extends Area2D

## Turrets script. A turret is an Area2D object that detects when others Area2D object enter and leave it's range.
## What this means is that this area is the reach of the tower, not it's body.


@export var reach: float = 150.0 # Detection radius in pixels
@export var size: float = 80.0 # Size of the square thar represents the turret
@export var color: Color = Color("f28c28") # Color of the square
@export var damage: float = 20.0 # Damage of each shot
@export var fire_rate: float = 1.0 # shots per second
@export var max_health: float = 200.0 # Turret health
@export var splash_radius: float = 0.0 # Area damage radius. 0 = only hits its target
@export var sprite_texture: Texture2D # Image of the turret. If empty, a circle is drawn instead
@export var sprite_angle: float = 90.0 # Degrees to add if the image doesn't face right

var robots_in_range: Array = []
var reload_time: float = 0.0
var flash: float = 0.0
var health: float
var sprite: Sprite2D = null
var stun_time: float = 0.0 # Seconds left stunned. While stunned, the turret doesn't shoot or turn

## As soon as the turret appears, we execute this block.
## The first three lines create the circle of the turret.
## The last two are signals that trigger when robots enter or leave the turret's range
func _ready() -> void:
	add_to_group("structures")
	health = max_health
	var shape := CircleShape2D.new()
	shape.radius = reach
	$CollisionShape2D.shape = shape
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	setup_sprite()


## Each frame this block executes. delta is the time that has passed since the last execution.
## Gets the robot that has been the longest in range and shoots it.
## queue_redraw is called so the line pointing at the robot is shown and to show that the robot is advancing.
func _process(delta: float) -> void:
	if sprite:
		# Darker while stunned
		sprite.modulate = Color(0.5, 0.5, 0.5) if stun_time > 0 else Color.WHITE
	if stun_time > 0:
		stun_time -= delta
		queue_redraw()
		return # Skips aiming and shooting while stunned
	reload_time -= delta
	flash -= delta
	var target := get_target()
	if sprite and target:
		# Turn the turret towards its target
		sprite.rotation = (target.global_position - global_position).angle() + deg_to_rad(sprite_angle)
	if target and reload_time <= 0:
		shoot(target)
	queue_redraw()

##Calls the receive_damage function of the robots, restarts reload time and shows flash for 0,1 seconds
func shoot(target) -> void:
	if splash_radius > 0:
		# Area damage: hits every robot close enough to the target, including the target itself
		for robot: Node2D in get_tree().get_nodes_in_group("robots"):
			if robot.global_position.distance_to(target.global_position) <= splash_radius:
				var hit = robot
				hit.receive_damage(damage)
	else:
		target.receive_damage(damage)
	$ShotSound.play()
	reload_time = 1.0 / fire_rate
	flash = 0.1

## Called by robots when they attack. Reduces health and destroys the turret when it reaches 0.
func receive_damage(amount: float) -> void:
	health -= amount
	if health <= 0:
		queue_free()

## Adds the area2D object that entered the area to the list of robots.
## Only if said object belongs to the "robots" group.
func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("robots"):
		robots_in_range.append(area)

# When the objects leave the turret's range, is removed from the list
func _on_area_exited(area: Area2D) -> void:
	robots_in_range.erase(area)

# Gets the first robot of the list. It's the one that's been the longest in range.
func get_target() -> Area2D:
	for robot in robots_in_range:
		if is_instance_valid(robot):
			return robot
	return null

func setup_sprite() -> void:
	if sprite_texture == null:
		return
	sprite = Sprite2D.new()
	sprite.texture = sprite_texture
	sprite.scale = Vector2.ONE * size / sprite_texture.get_width()
	sprite.show_behind_parent = true
	add_child(sprite)

## Stuns the turret for the given seconds. Used by the stun ability.
func stun(duration: float) -> void:
	stun_time = duration

## Four things are drawn:
## A circle showing the turret's range.
## The rectangle of the turret.
## The line that points to the target, and the flash that shows when the turret shoots
## The healthbar of the turret
func _draw() -> void:
	# Range circle
	draw_arc(Vector2.ZERO, reach, 0, TAU, 64, Color(color, 0.3), 2.0)

	# Shape of the turret, only when there is no image
	if sprite == null:
		draw_rect(Rect2(-size / 2, -size / 2, size, size), color)
		
	# Shot flash, only for a moment after shooting
	var target := get_target()
	if target and flash > 0:
		draw_line(Vector2.ZERO, to_local(target.global_position), Color.WHITE, 4.0)
		if splash_radius > 0:
			draw_arc(to_local(target.global_position), splash_radius, 0, TAU, 32, Color.WHITE, 2.0)

	# Health bar
	var bar_y := -size / 2 - 10
	var health_width: float = size * maxf(health, 0.0) / max_health
	draw_rect(Rect2(-size / 2, bar_y, size, 5), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(-size / 2, bar_y, health_width, 5), Color("7ee081"))
	
	#Stunned
	if stun_time > 0:
		# Dashed ring: 8 short arcs, so it looks different from the robots' shield
		for i in 8:
			var start := i * TAU / 8
			draw_arc(Vector2.ZERO, size / 2 + 8, start, start + TAU / 16, 6, Color("8fd3ff"), 3.0)
