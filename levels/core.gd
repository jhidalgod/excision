extends Node2D

## The AI core. The main enemy structure; it doesn't attack, it only has health.

@export var max_health: float = 500.0
@export var size: float = 64.0
@export var color: Color = Color("f28c28")
@export var sprite_texture: Texture2D # Image of the turret. If empty, a square is drawn instead

var health: float
var sprite: Sprite2D = null

func _ready() -> void:
	add_to_group("structures")
	health = max_health
	setup_sprite()

func receive_damage(amount: float) -> void:
	health -= amount
	queue_redraw()
	if health <= 0:
		queue_free()

func setup_sprite() -> void:
	if sprite_texture == null:
		return
	sprite = Sprite2D.new()
	sprite.texture = sprite_texture
	sprite.scale = Vector2.ONE * size / sprite_texture.get_width()
	sprite.show_behind_parent = true
	add_child(sprite)

func _draw() -> void:
	if sprite == null:
		draw_rect(Rect2(-size / 2, -size / 2, size, size), color)
	var bar_y := -size / 2 - 10
	var health_width: float = size * maxf(health, 0.0) / max_health
	draw_rect(Rect2(-size / 2, bar_y, size, 5), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(-size / 2, bar_y, health_width, 5), Color("7ee081"))
