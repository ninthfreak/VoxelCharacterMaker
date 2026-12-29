class_name TestPutOn
extends RefCounted

## One thing put on or taken off a character in the game (GameCharacter.put_on, take_off, set_mask, set_glasses): the
## same as somebody dressed that way from the start, in the middle of a walk, at once or worked out on another thread.

## [body type, build]: the feminine average and the heavy masculine body.
const BODIES := [[0, 50], [100, 100]]


static func run(t: TestReport) -> void:
	var game := _game()
	for body in BODIES:
		_walking(t, game, body)
	_replaced(t, game)
	_masks(t, game)
	_quickly(t, game)
	_refused(t, game)


static func _game() -> GameFile:
	var game := GameFile.create_default()
	TestLater._pole(game)
	for id in ["test_hat", "test_cap"]:
		var hat := GarmentItem.create(id, id, "hat")
		hat.made_of_parts = true
		hat.parts.append(HeldItemShape.new_part("spin", "main"))
		game.add_item(hat)
	return game


## The traveler, on a body, with what it wears set out, walking with a pole in both hands.
static func _walker(game: GameFile, body: Array, worn: Array, change: Callable = Callable()) -> GameCharacter:
	var def := game.character("traveler")
	def.body_type = body[0]
	def.body_build = body[1]
	def.worn = worn
	if change.is_valid():
		change.call(def)
	var who := TestLater._somebody()
	who.setup(game, "traveler")
	who.hold("test_pole")
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.3)
	return who


static func _worn(ids: Array) -> Array:
	return ids.map(func(id: String) -> Dictionary: return {"item": id, "palette": "default"})


static func _walking(t: TestReport, game: GameFile, body: Array) -> void:
	t.group("put on, take off: in the middle of a walk, body type %d, build %d" % body)
	var who := _walker(game, body, _worn(["trousers", "tunic"]))
	var saved := game.character("traveler").to_json()
	var bones := who.rig.skeleton
	var now := ["trousers", "tunic"]
	for step in [["cloak", true], ["boots", true], ["test_hat", true], ["cloak", false], ["boots", false], ["test_hat", false]]:
		var id: String = step[0]
		var on: bool = step[1]
		if on:
			now.append(id)
		else:
			now.erase(id)
		for later in [false, true]:
			if later:                                # back as it was, and once more on another thread
				if on:
					who.take_off(id)
				else:
					who.put_on(id)
			var hand := _hand(who)
			var told := [0]
			var count := func() -> void: told[0] += 1
			who.built.connect(count)
			var done: bool = who.call(("put_on" if on else "take_off") + ("_later" if later else ""), id)
			FigureBuilder.finish()
			who.built.disconnect(count)
			var fresh := _walker(game, body, _worn(now))
			game.character("traveler").worn = _worn(["trousers", "tunic"])
			t.check(done and told[0] == 1 and who.is_wearing(id) == on and TestLater._alike(who, fresh)
				and is_same(bones, who.rig.skeleton) and absf(who.animator.time - 0.3) < 1e-4
				and who.animator.is_playing() and who.held_in("R") == "test_pole" and _hand(who).distance_to(hand) < 0.002,
				"%s %s%s: as dressed so from the start, the walk where it was, the pole still held" % [
				id, "put on" if on else "taken off", " later" if later else ""], "hand moved %.4f" % _hand(who).distance_to(hand))
			fresh.free()
	t.check(game.character("traveler").to_json() == saved, "the saved character is not changed")
	who.free()


static func _hand(who: GameCharacter) -> Vector3:
	return who.rig.skeleton.get_bone_global_pose(who.rig.skeleton.find_bone("hand_R")).origin


static func _replaced(t: TestReport, game: GameFile) -> void:
	t.group("put on: what takes the place of what")
	var who := _walker(game, BODIES[0], _worn(["trousers", "shirt"]))
	who.put_on("tunic", "rust")
	t.check(who.is_wearing("shirt") and who.is_wearing("tunic"), "a tunic goes over the shirt, which stays on")
	var order := who.definition.worn.map(func(e: Dictionary) -> String: return e["item"])
	who.put_on("shirt")
	var built := [0]
	who.built.connect(func() -> void: built[0] += 1)
	who.put_on("tunic", "rust")
	who.put_on_later("tunic", "rust")
	t.check(built[0] == 0 and not who.waiting, "put on again as it is: nothing is built")
	who.put_on("tunic")
	t.check(built[0] == 1 and who.definition.worn.map(func(e: Dictionary) -> String: return e["item"]) == order
		and who.definition.worn[2]["palette"] == game.item("tunic").first_palette(), "in another palette: only that changes")
	who.put_on("test_hat")
	who.put_on("test_cap")
	t.check(who.is_wearing("test_cap") and not who.is_wearing("test_hat"), "a hat takes the place of a hat")
	who.free()


static func _masks(t: TestReport, game: GameFile) -> void:
	t.group("masks and glasses put on and taken off")
	for bangs in [false, true]:
		var hair := func(d: CharacterDef) -> void:
			d.set_hair({"top": "short", "sides": "short", "back": "short", "front": "bangs" if bangs else "none"})
			d.mask = "none"
			d.glasses = "none"
		var worn := _worn(["trousers", "tunic", "boots"])
		var who := _walker(game, BODIES[0], worn, hair)
		var dressed := who._dressed
		for step in [["set_mask", "full_face", "hockey"], ["set_mask", "gas", ""], ["set_mask", "none", ""],
				["set_glasses", "round", {"lenses": "tinted", "lens": "green 3"}], ["set_glasses", "none", {}]]:
			for later in [false, true]:
				if later:                            # off, and once more on another thread
					who.set_mask("none")
					who.set_glasses("none")
					who.set_expression("blink")
					who.set_expression("neutral")
				var done: bool = who.call(step[0] + ("_later" if later else ""), step[1], step[2])
				FigureBuilder.finish()
				var fresh := _walker(game, BODIES[0], worn, func(d: CharacterDef) -> void:
					hair.call(d)
					if step[0] == "set_mask":
						d.mask = step[1]
						d.mask_texture = "hockey"
					else:
						d.glasses = step[1]
						d.glasses_lenses = "tinted"
						d.glasses_lens = "green 3")
				t.check(done and TestLater._alike(who, fresh) and not who.waiting, "%s %s%s%s: as with it from the start" % [
					step[0], step[1], " later" if later else "", ", over bangs" if bangs else ""])
				who.set_expression("angry", "frown")
				fresh.set_expression("angry", "frown")
				t.check(TestLater._alike(who, fresh), "and with another face")
				who.set_expression("neutral", "neutral")
				fresh.free()
			if not bangs and step == ["set_mask", "gas", ""]:
				dressed = who._dressed
				who.set_mask("none")
				t.check(is_same(dressed, who._dressed), "with no bangs its clothes are not dressed again for it")
		who.free()
	var def := game.character("traveler")
	def.mask = "none"
	def.glasses = "none"


## Many changes before the first is there.
static func _quickly(t: TestReport, game: GameFile) -> void:
	t.group("put on, take off: many at once")
	var who := _walker(game, BODIES[1], _worn(["trousers", "tunic"]))
	who.put_on_later("cloak")
	FigureBuilder._land(FigureBuilder._running[0])   # worked out, and not yet shown
	who.set_glasses_later("square")
	who.put_on_later("boots")
	who.take_off_later("cloak")
	who.set_mask_later("full_face", "plain", "red 2")
	who.put_on_later("test_hat")
	who.release()
	who.hold("test_pole")
	var asked := who.is_wearing("test_hat") and not who.is_wearing("cloak")
	FigureBuilder.finish()
	var fresh := _walker(game, BODIES[1], _worn(["trousers", "tunic", "boots", "test_hat"]), func(d: CharacterDef) -> void:
		d.glasses = "square"
		d.mask = "full_face"
		d.mask_texture = "plain"
		d.mask_color = "red 2")
	fresh.release()
	fresh.hold("test_pole")
	t.check(asked and TestLater._alike(who, fresh) and FigureBuilder.left() == 0, "eight changes: the last of each is what it wears")
	who.put_on_later("cloak")
	who.take_off("boots")
	fresh.wear(_worn(["trousers", "tunic", "test_hat", "cloak"]))
	t.check(not who.waiting and TestLater._alike(who, fresh), "one now, with another still on its way: both at once")
	FigureBuilder.finish()
	who.put_on_later("boots")
	who.put_on("boots")
	t.check(not who.waiting and TestLater._drawn(who) != TestLater._drawn(fresh), "asked for later and then now: it is on now")
	FigureBuilder.finish()
	who.setup_later(game, "elder")                   # somebody else, and a cloak for them
	who.put_on_later("boots")
	who.put_on_later("test_cap")
	FigureBuilder.finish()
	t.check(who.definition.id == "elder" and who.is_wearing("test_cap") and who.figure.warnings.is_empty()
		and who.figure.polygons.any(func(p: Dictionary) -> bool: return p["by"] == "test_cap"),
		"somebody else on the way: it is they who wear it")
	who.free()
	fresh.free()


static func _refused(t: TestReport, game: GameFile) -> void:
	t.group("put on, take off: what cannot be")
	var nobody := GameCharacter.new()
	var who := _walker(game, BODIES[0], _worn(["trousers", "tunic"]))
	var before := who.definition.to_json()
	var mesh := who.rig.mesh_instance.mesh
	t.check(not nobody.put_on("cloak") and not nobody.take_off("cloak") and not nobody.set_mask("gas")
		and not nobody.set_glasses("round") and not nobody.is_wearing("cloak"), "a character not set up wears nothing")
	t.check(not who.put_on("no such thing") and not who.put_on("test_pole") and not who.put_on("cube")
		and not who.put_on("car") and not who.take_off("cloak") and not who.set_mask("bucket")
		and not who.set_mask("full_face", "no such texture") and not who.set_mask("full_face", "", "no such color")
		and not who.set_glasses("round", {"lens": "no such color"}) and not who.set_glasses("round", {"size": "big"})
		and who.definition.to_json() == before and is_same(mesh, who.rig.mesh_instance.mesh),
		"nothing there, a held item, a block, an object, what it does not wear, no such mask or glasses: nothing changes")
	who.free()
	nobody.free()
