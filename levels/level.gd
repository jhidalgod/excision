extends Node2D

const ROBOT_SCENE := preload("res://units/robot.tscn")
const ROBOT_COST := 2
const FAST_ROBOT_SCENE := preload("res://units/fast_robot.tscn")
const FAST_ROBOT_COST := 1
const MIN_COST := 1 # Cost of the cheapest unit, used to know if the player can still send something
const SHIELD_COST := 2
const STUN_COST := 3
const STUN_RADIUS := 120.0
const STUN_DURATION := 3.0

@export var energy_per_round: int = 8 # Energy available at the start of each round
@export var total_rounds: int = 3 # Rounds the player has to destroy every structure
@export var show_instructions: bool = true # Shows the objective panel when the level starts
@export_file("*.tscn") var next_level: String = "" # Scene loaded after winning. Empty in the last level

var energy: int = 0
var current_round: int = 0
var game_over: bool = false
var structures_left: int = 0
var shield_used: bool = false # The shield can only be used once per level
var stun_used: bool = false # The stun can only be used once per level
var aiming_stun: bool = false # True while the player is choosing where to cast the stun

#Save the nodes that the level with use.
@onready var path: Path2D = $Paths/Path1
@onready var units: Node2D = $Units
@onready var robot_button: Button = $HUD/UnitsBar/RobotButton
@onready var energy_text: Label = $HUD/TopBar/EnergyLabel
@onready var round_text: Label = $HUD/TopBar/RoundLabel
@onready var end_round_button: Button = $HUD/UnitsBar/EndRoundButton
@onready var menu_button: Button = $HUD/UnitsBar/MenuButton
@onready var end_panel: PanelContainer = $HUD/EndPanel
@onready var result_text: Label = $HUD/EndPanel/Content/ResultLabel
@onready var retry_button: Button = $HUD/EndPanel/Content/RetryButton
@onready var end_menu_button: Button = $HUD/EndPanel/Content/EndMenuButton
@onready var start_panel: PanelContainer = $HUD/StartPanel
@onready var start_button: Button = $HUD/StartPanel/Content/StartButton
@onready var destroyed_sound: AudioStreamPlayer = $DestroyedSound
@onready var victory_sound: AudioStreamPlayer = $VictorySound
@onready var defeat_sound: AudioStreamPlayer = $DefeatSound
@onready var fast_robot_button: Button = $HUD/UnitsBar/FastRobotButton
@onready var next_button: Button = $HUD/EndPanel/Content/NextButton
@onready var shield_button: Button = $HUD/UnitsBar/ShieldButton
@onready var stun_button: Button = $HUD/UnitsBar/StunButton
@onready var aim_preview: Node2D = $AimPreview

#Connects the buttons to the signals
func _ready() -> void:
	robot_button.pressed.connect(send_unit.bind(ROBOT_SCENE, ROBOT_COST))
	fast_robot_button.pressed.connect(send_unit.bind(FAST_ROBOT_SCENE, FAST_ROBOT_COST))
	end_round_button.pressed.connect(end_round)
	menu_button.pressed.connect(return_to_main_menu)
	retry_button.pressed.connect(retry)
	end_menu_button.pressed.connect(return_to_main_menu)
	end_panel.visible = false
	start_round()
	start_button.pressed.connect(close_start_panel)
	start_panel.visible = show_instructions
	structures_left = get_tree().get_nodes_in_group("structures").size()
	next_button.pressed.connect(go_to_next_level)
	next_button.visible = false
	shield_button.pressed.connect(use_shield)
	stun_button.pressed.connect(start_stun_aiming)
	aim_preview.draw.connect(draw_aim_preview)
	
## Hides the objective panel so the player can start playing.
func close_start_panel() -> void:
	start_panel.visible = false

## Each frame: checks victory, and ends the round automatically
## when there are no robots left and not enough energy to send another one.
func _process(_delta: float) -> void:
	aim_preview.queue_redraw() # So the aiming circle follows the mouse
	if game_over:
		return
	var structures := get_tree().get_nodes_in_group("structures").size()
	if structures < structures_left:
		destroyed_sound.play()
	structures_left = structures
	if structures == 0:
		finish_game(true)
		return
	if count_robots() == 0 and energy < MIN_COST:
		end_round()
	update_hud()

## Starts a new round and fully recharges the energy.
func start_round() -> void:
	current_round += 1
	energy = energy_per_round
	update_hud()

## Ends the current round. If it was the last one, the player loses.
func end_round() -> void:
	if game_over:
		return
	if current_round >= total_rounds:
		finish_game(false)
	else:
		start_round()

## Shows the end panel with the result and disables the game buttons.
func finish_game(victory: bool) -> void:
	game_over = true
	result_text.text = "Victory!" if victory else "Defeat"
	end_panel.visible = true
	# The next level button only appears after a victory, and only if there is a next level
	next_button.visible = victory and next_level != ""
	if victory:
		victory_sound.play()
	else:
		defeat_sound.play()
	aiming_stun = false
	update_hud()

## Sends a unit of the given type if there's enough energy.
## Used by every unit button, each one with its own scene and cost.
func send_unit(scene: PackedScene, cost: int) -> void:
	if game_over or energy < cost:
		return
	energy -= cost
	var robot := scene.instantiate()
	robot.path = path
	units.add_child(robot)
	update_hud()

func count_robots() -> int:
	return get_tree().get_nodes_in_group("robots").size()

## Shield ability: every robot currently on the map gets a one-hit shield.
func use_shield() -> void:
	if game_over or shield_used or energy < SHIELD_COST or count_robots() == 0:
		return
	shield_used = true
	energy -= SHIELD_COST
	for robot in get_tree().get_nodes_in_group("robots"):
		robot.give_shield()
	update_hud()

#Updates the HUD to show the correct energy value.
func update_hud() -> void:
	energy_text.text = "Energy: %d" % energy
	round_text.text = "Round: %d / %d" % [current_round, total_rounds]
	robot_button.disabled = game_over or energy < ROBOT_COST
	fast_robot_button.disabled = game_over or energy < FAST_ROBOT_COST
	end_round_button.disabled = game_over or count_robots() > 0
	shield_button.disabled = game_over or shield_used or energy < SHIELD_COST or count_robots() == 0
	stun_button.disabled = game_over or stun_used or energy < STUN_COST
	
## Stun ability, step 1: the player starts choosing where to cast it.
func start_stun_aiming() -> void:
	if game_over or stun_used or energy < STUN_COST:
		return
	aiming_stun = true

## Stun ability, step 2: left click casts the stun, right click cancels.
## _unhandled_input only receives clicks that no button has used,
## so clicking on the bottom bar doesn't cast the stun.
func _unhandled_input(event: InputEvent) -> void:
	if not aiming_stun:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			cast_stun(get_global_mouse_position())
		aiming_stun = false

## Stuns every turret inside the circle. The core has no stun() function, so it's skipped.
func cast_stun(target_position: Vector2) -> void:
	stun_used = true
	energy -= STUN_COST
	for structure in get_tree().get_nodes_in_group("structures"):
		if structure.has_method("stun") and structure.global_position.distance_to(target_position) <= STUN_RADIUS:
			structure.stun(STUN_DURATION)
	update_hud()

## Draws the aiming circle under the mouse while the player is choosing.
func draw_aim_preview() -> void:
	if aiming_stun:
		aim_preview.draw_arc(aim_preview.get_local_mouse_position(), STUN_RADIUS, 0, TAU, 48, Color("8fd3ff"), 2.0)
	
func retry() -> void:
	get_tree().reload_current_scene()

func go_to_next_level() -> void:
	get_tree().change_scene_to_file(next_level)

func return_to_main_menu() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")
