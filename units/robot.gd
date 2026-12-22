extends Area2D

@export var path: Path2D #The path that the robot will follow. Assigned in level_1.gd
@export var speed: float = 100.0 #Pixels per second.
@export var radius: float = 16.0 #Radius of the circle that represents the robot.
@export var color: Color = Color("3fa9f5")
@export var max_health: float = 25.0
@export var attack_range: float = 150.0 # Distance at which the robot stops to attack a structure
@export var attack_damage: float = 20.0 # Damage of each attack
@export var attack_rate: float = 1.0 # Attacks per second
@export var sprite_texture: Texture2D # Image of the robot. If empty, a circle is drawn instead
@export var sprite_angle: float = 0.0 # Degrees to add if the image doesn't face right

var distance: float = 0.0 #How many pixels has the robot traveled since the start.
var health: float
var target = null # Structure the robot is currently attacking
var reload_time: float = 0.0
var flash: float = 0.2
var sprite: Sprite2D = null
var shielded: bool = false # A shield absorbs the next hit completely

# The robot is added to the "robots" group, so turrets can shoot them, but not other turrets.
func _ready() -> void:
	add_to_group("robots")
	health = max_health
	# Place the robot at the start of the path before it is drawn for the first time
	if path:
		global_position = path.to_global(path.curve.sample_baked(0.0))
	setup_sprite()

## Each frame: if the robot has no target, it looks for one.
## If it has a target, it stays still and attacks it. If not, it moves along the path.
func _process(delta: float) -> void:
	if path == null:
		return
	reload_time -= delta
	flash -= delta
	if not is_instance_valid(target):
		target = find_target()
	if target:
		attack()
	else:
		move(delta)
	queue_redraw()

## Each frame the robot avances. If the distance traversed is greater than the length of the path, the robot disappears.
## sample_baked(distance) gives us the point in the path that the robot has reached.
## to_global() converts that point to coordinates in the map. 
func move(delta: float) -> void:
	distance += speed * delta
	var length := path.curve.get_baked_length()
	if distance >= length:
		reach_core()
		return
	var new_position := path.to_global(path.curve.sample_baked(distance))
	if sprite:
		# Turn the image towards the direction of movement
		sprite.rotation = (new_position - global_position).angle() + deg_to_rad(sprite_angle)
	global_position = new_position

## Returns the closest structure (turret or core) inside the attack range, or null if there is none.
func find_target() -> Node2D:
	var closest: Node2D = null
	var closest_distance := attack_range
	for structure: Node2D in get_tree().get_nodes_in_group("structures"):
		var d := global_position.distance_to(structure.global_position)
		if d <= closest_distance:
			closest = structure
			closest_distance = d
	return closest

## Gives the robot a shield that absorbs the next hit. Used by the shield ability.
func give_shield() -> void:
	shielded = true

## Attacks the target when the reload time has finished.
func attack() -> void:
	if reload_time <= 0:
		target.receive_damage(attack_damage)
		$AttackSound.play()
		reload_time = 1.0 / attack_rate
		flash = 0.1

# Substract the damage received to the health of the robot
#redraw it's healthbar and remove the robot if the health is 0
func receive_damage(amount: float) -> void:
	if shielded:
		shielded = false # The shield breaks and the hit does no damage
		return
	health -= amount
	queue_redraw()
	if health <= 0:
		queue_free()

func reach_core() -> void:
	queue_free()

## Creates the sprite from the chosen image, scaled to the size of the robot.
## show_behind_parent makes the health bar and attack line appear over the image.
func setup_sprite() -> void:
	if sprite_texture == null:
		return
	sprite = Sprite2D.new()
	sprite.texture = sprite_texture
	sprite.scale = Vector2.ONE * (radius * 2) / sprite_texture.get_width()
	sprite.show_behind_parent = true
	add_child(sprite)

#Draw the circle of the robot, and the healthbar
func _draw() -> void:
	# Attack line, drawn first so it stays under the robot's circle
	if is_instance_valid(target) and flash > 0:
		draw_dashed_line(Vector2.ZERO, to_local(target.global_position), Color.WHITE, 4.0, 8.0)
	if sprite == null:
		draw_circle(Vector2.ZERO, radius, color)
	var y := -radius - 10
	var health_width : float = radius * 2 * maxf(health, 0) / max_health
	draw_rect(Rect2(-radius, y, radius * 2, 5), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(-radius, y, health_width, 5), Color("7ee081"))
	if shielded:
		draw_arc(Vector2.ZERO, radius + 6, 0, TAU, 32, Color("8fd3ff"), 3.0)
