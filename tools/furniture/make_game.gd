extends SceneTree

## The starter furniture as a game file of its own, examples/Furniture.chargame, for a game made before a new one started
## with it (File > Bring in items). Its shapes are ObjectShape.starter's:
##   godot --headless --path . --script res://tools/furniture/make_game.gd


func _initialize() -> void:
	var game := GameFile.new()
	for id in ["chair", "door", "window", "window_four_pane"]:
		game.add_item(ObjectShape.starter(id))
	var err := game.save_to("res://examples/Furniture.chargame")
	print(err if not err.is_empty() else "%d items" % game.items.size())
	quit(0 if err.is_empty() else 1)
