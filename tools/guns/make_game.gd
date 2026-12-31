extends SceneTree

## The guns as a game file of their own, examples/Guns.chargame, to bring in from (File > Bring in items): the twelve handheld
## ones (guns.py) and the large ones, objects (mounted.gd, five; cannons.gd, three and the air BAR's charging pod):
##   python3 tools/guns/guns.py /tmp/guns.json
##   godot --headless --path . --script res://tools/guns/make_game.gd -- /tmp/guns.json


func _initialize() -> void:
	var data := JsonIO.read_dict(OS.get_cmdline_user_args()[0])
	var game := GameFile.new()
	for id in data:
		game.add_item(GarmentItem.from_json(String(id), data[id], GarmentItem.HELD))
	for made_by: Script in [load("res://tools/guns/mounted.gd"), load("res://tools/guns/cannons.gd")]:
		for id: String in made_by.ids():
			game.add_item(made_by.new().make(id, game.item("bar")))
	var err := game.save_to("res://examples/Guns.chargame")
	print(err if not err.is_empty() else "%d items" % game.items.size())
	quit(0 if err.is_empty() and not data.is_empty() else 1)
