extends SceneTree

## The ten guns as a game file of their own, examples/Guns.chargame, to bring in from (File > Bring in items):
##   python3 tools/guns/guns.py /tmp/guns.json
##   godot --headless --path . --script res://tools/guns/make_game.gd -- /tmp/guns.json


func _initialize() -> void:
	var data := JsonIO.read_dict(OS.get_cmdline_user_args()[0])
	var game := GameFile.new()
	for id in data:
		game.add_item(GarmentItem.from_json(String(id), data[id], GarmentItem.HELD))
	var err := game.save_to("res://examples/Guns.chargame")
	print(err if not err.is_empty() else "%d items" % game.items.size())
	quit(0 if err.is_empty() and not data.is_empty() else 1)
