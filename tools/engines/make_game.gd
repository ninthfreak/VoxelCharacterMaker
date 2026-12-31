extends SceneTree

## Seven engines as a game file of their own, examples/Engines.chargame, to bring in from (File > Bring in items). Make it again
## after a change to what an engine's values are (the file holds only those):
##   godot --headless --path . --script res://tools/engines/make_game.gd

const ENGINES := {
	"small_utility_engine": ["Small utility engine", {"layout": "inline", "cylinders": 1, "bore": 6.5}],
	"big_single": ["Big single", {"layout": "inline", "cylinders": 1, "bore": 10.0, "fuel": "duty"}],
	"inline_four": ["Inline four", {"layout": "inline", "cylinders": 4, "bore": 9.0, "valves": "sohc", "cooling": "water", "feed": "injection", "mount": "bare"}],
	"inline_six": ["Inline six", {"layout": "inline", "cylinders": 6, "bore": 10.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}],
	"flat_four": ["Flat four", {"layout": "flat", "cylinders": 4, "bore": 9.0, "mount": "bare"}],
	"v8": ["V8", {"layout": "vee", "cylinders": 8, "bore": 10.0, "cooling": "water", "mount": "bare"}],
	"v12": ["V12", {"layout": "vee", "cylinders": 12, "bore": 13.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}],
}


func _initialize() -> void:
	var game := GameFile.new()
	for id: String in ENGINES:
		game.add_item(EngineShape.make(id, ENGINES[id][0], ENGINES[id][1]))
	var err := game.save_to("res://examples/Engines.chargame")
	print(err if not err.is_empty() else "%d engines" % game.items.size())
	quit(0 if err.is_empty() else 1)
