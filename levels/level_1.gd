extends Node2D

const ROBOT_SCENE := preload("res://units/robot.tscn")
const ROBOT_COST := 2
const FAST_ROBOT_SCENE := preload("res://units/fast_robot.tscn")
const FAST_ROBOT_COST := 1
const MIN_COST := 1 # Cost of the cheapest unit, used to know if the player can still send something

@export var energy_per_round: int = 8 # Energy available at the start of each round
@export var total_rounds: int = 3 # Rounds the player has to destroy every structure

var energy: int = 0
var current_round: int = 0
var game_over: bool = false
var structures_left: int = 0

#Save the nodes that the level with use.
@onready var path: Path2D = $Paths/Path1
@onready var units: Node2D = $Units
@onready var robot_button: Button = $HUD/UnitsBar/RobotButton
@onready var energy_text: Label = $HUD/UnitsBar/EnergyLabel
@onready var round_text: Label = $HUD/UnitsBar/RoundLabel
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
	start_panel.visible = true
	structures_left = get_tree().get_nodes_in_group("structures").size()

## Hides the objective panel so the player can start playing.
func close_start_panel() -> void:
	start_panel.visible = false

## Each frame: checks victory, and ends the round automatically
## when there are no robots left and not enough energy to send another one.
func _process(_delta: float) -> void:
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
	if victory:
		victory_sound.play()
	else:
		defeat_sound.play()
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

#Updates the HUD to show the correct energy value.
func update_hud() -> void:
	energy_text.text = "Energy: %d" % energy
	round_text.text = "Round: %d / %d" % [current_round, total_rounds]
	robot_button.disabled = game_over or energy < ROBOT_COST
	fast_robot_button.disabled = game_over or energy < FAST_ROBOT_COST
	end_round_button.disabled = game_over or count_robots() > 0

func retry() -> void:
	get_tree().reload_current_scene()

func return_to_main_menu() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")
