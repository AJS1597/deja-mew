extends Control

## Level picker. Levels the player has already started are enabled; the rest
## are shown disabled.

signal level_chosen(index: int)
signal back

@onready var grid: GridContainer = $Center/VBox/Grid


func _ready() -> void:
	$Center/VBox/BackButton.pressed.connect(func() -> void: back.emit())


func refresh(played: Array[int], count: int) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	for index in count:
		var button := Button.new()
		button.text = "Level %d" % (index + 1)
		button.disabled = not played.has(index + 1)
		button.pressed.connect(_on_level_pressed.bind(index))
		grid.add_child(button)


func _on_level_pressed(index: int) -> void:
	level_chosen.emit(index)