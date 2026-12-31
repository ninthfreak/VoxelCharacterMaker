extends SceneTree

## The guns as a game file of their own, examples/Guns.chargame, to bring in from (File > Bring in items): the ten handheld
## ones (guns.py) and the five large ones (mounted.gd, objects):
##   python3 tools/guns/guns.py /tmp/guns.json
##   godot --headless --path . --script res://tools/guns/make_game.gd -- /tmp/guns.json


func _initialize() -> void:
	var data := JsonIO.read_dict(OS.get_cmdline_user_args()[0])
	var game := GameFile.new()
	for id in data:
		game.add_item(GarmentItem.from_json(String(id), data[id], GarmentItem.HELD))
	var mounted: Script = load("res://tools/guns/mounted.gd")
	for id: String in mounted.ids():
		game.add_item(mounted.new().make(id, game.item("bar")))
	var err := game.save_to("res://examples/Guns.chargame")
	print(err if not err.is_empty() else "%d items" % game.items.size())
	quit(0 if err.is_empty() and not data.is_empty() else 1)
