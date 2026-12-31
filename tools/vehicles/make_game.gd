extends SceneTree

## Five vehicles as a game file of their own, examples/Vehicles.chargame, each with an engine in it, to bring in from (File > Bring in
## items). Make it again after a change to what a vehicle's values are (the file holds only those):
##   godot --headless --path . --script res://tools/vehicles/make_game.gd

const PALETTES := {
	"kei": {"paint": "blue 5", "stripe": "white", "roof": "white", "seat": "blue 2"},
	"ute": {"paint": "brown 2", "stripe": "brown 5", "roof": "brown 2", "seat": "olive 1"},
	"pony": {"paint": "flame 3", "stripe": "warm gray 1", "roof": "flame 3", "seat": "warm gray 1"},
	"muscle": {"paint": "purple 2", "stripe": "warm gray 1", "roof": "warm gray 1", "seat": "warm gray 1"},
	"truck": {"paint": "flame 5", "stripe": "flame 5", "roof": "flame 5", "seat": "brown 1"},
}
const NAMES := {"kei": "Kei car", "ute": "Ute", "pony": "Pony car", "muscle": "Muscle car", "truck": "Truck"}
const ENGINES := {
	"kei_three": ["Kei three", {"layout": "inline", "cylinders": 3, "bore": 6.5, "valves": "sohc", "cooling": "water", "feed": "injection", "mount": "bare"}],
	"ute_four": ["Ute four", {"layout": "inline", "cylinders": 4, "bore": 9.0, "cooling": "water", "feed": "injection", "mount": "bare"}],
	"pony_six": ["Pony six", {"layout": "inline", "cylinders": 6, "bore": 10.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}],
	"muscle_v12": ["Muscle V12", {"layout": "vee", "cylinders": 12, "bore": 14.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}],
	"truck_six": ["Truck six", {"layout": "inline", "cylinders": 6, "bore": 13.0, "cooling": "water", "fuel": "duty", "mount": "bare"}],
}


static func game() -> GameFile:
	var out := GameFile.new()
	for id: String in ENGINES:
		out.add_item(EngineShape.make(id, ENGINES[id][0], ENGINES[id][1]))
	for id: String in NAMES:
		var car := VehicleShape.make(id, NAMES[id], VehicleShape.STOCK[id])
		(car.palettes[GarmentItem.DEFAULT_PALETTE] as Dictionary).merge(PALETTES[id], true)
		car.engines[0]["engine"] = ENGINES.keys()[NAMES.keys().find(id)]
		out.add_item(car)
	return out


func _initialize() -> void:
	var made := game()
	var err := made.save_to("res://examples/Vehicles.chargame")
	print(err if not err.is_empty() else "%d vehicles, %d engines" % [NAMES.size(), ENGINES.size()])
	quit(0 if err.is_empty() else 1)
