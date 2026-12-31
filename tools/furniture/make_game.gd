extends SceneTree

## The starter objects as game files of their own, for a game made before a new one started with them (File > Bring in
## items): examples/Furniture.chargame, and examples/Works.chargame (a ladder, a fuel drum, pipes, a pump jack). Their shapes
## are ObjectShape.starter's:
##   godot --headless --path . --script res://tools/furniture/make_game.gd


func _initialize() -> void:
	var files := {"Furniture": ["chair", "door", "window", "window_four_pane"], "Works": StarterWorks.IDS}
	var failed := false
	for name: String in files:
		var game := GameFile.new()
		for id: String in files[name]:
			game.add_item(ObjectShape.starter(id))
		if name == "Works":
			game.add_item(StarterWorks.engine())
		var err := game.save_to("res://examples/%s.chargame" % name)
		failed = failed or not err.is_empty()
		print("%s: %s" % [name, err if not err.is_empty() else "%d items" % game.items.size()])
	quit(1 if failed else 0)
