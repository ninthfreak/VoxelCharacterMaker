## Pictures of the guns (guns.py), beside a ruler and in people's hands.
##   xvfb-run -a godot --path . --script res://tools/guns/pictures.gd -- OUT_FOLDER WHAT ITEMS.json [BODY GUNS]
## WHAT: g, b or u (every gun, from the left, the right, below), s BODY (every gun about game size), or h BODY GUN,GUN (in the hands).
extends SceneTree
var vp: SubViewport; var cam: Camera3D; var held: Node3D; var g: GameFile; var out := ""; var items: Dictionary
const ALL := [["small_pistol", "Small pistol", -0.95, 1.12], ["standard_pistol", "Standard pistol", -0.1, 1.12], ["grandpas_pistol", "Grandpa's pistol", 0.8, 1.12],
	["standard_rifle", "Standard rifle", -0.55, 0.74], ["standard_rifle_side_lever", "Rifle, side lever", 0.85, 0.74],
	["grandpas_rifle", "Grandpa's rifle", -0.55, 0.34], ["shotgun", "Shotgun", 0.85, 0.34],
	["long_range_rifle", "Long-range rifle", -0.4, -0.12], ["bar", "BAR", 0.95, -0.12], ["raider_bundle_gun", "Raider bundle gun", 0.2, -0.68],
	["pipe_rifle", "Pipe rifle", -0.95, -0.68], ["pipe_handgun", "Pipe handgun", 0.95, -0.68]]
func _initialize() -> void: go.call_deferred()
func box(at: Vector3, size: Vector3, hex: String) -> void:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; m.mesh = b; held.add_child(m); m.position = at
	var q := StandardMaterial3D.new(); q.albedo_color = Color.html(hex); q.roughness = 1.0; m.material_override = q
func words(t: String, at: Vector3, px := 0.0007, big := 48) -> void:
	var l := Label3D.new(); l.text = t; l.font_size = big; l.pixel_size = px; l.modulate = Color.BLACK; l.outline_size = 0; l.position = at; l.no_depth_test = true; held.add_child(l)
func scene(w: int, h: int) -> void:
	if held: held.free()
	held = Node3D.new(); vp.add_child(held); vp.size = Vector2i(w, h)
## A gun on its own, its muzzle toward screen left, seen from its left side.
func gun(id: String, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	var it: GarmentItem = g.items[id]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in HeldItemShape.polygons(it, {}):
		var f: PackedFloat64Array = q["pts"]; var v: Array[Vector3] = []
		for k in f.size() / 3: v.append(Vector3(-f[3*k+2], -f[3*k], f[3*k+1]) / 24.0)       # muzzle to -x, up is -x of the item, its left side to the viewer
		st.set_color(GameColors.color(it.palettes["default"][it.parts[q["part"]]["role"]]))
		var n := (v[1] - v[0]).cross(v[2] - v[0]).normalized()
		for i in range(1, v.size() - 1):
			for p in [v[0], v[i+1], v[i]]: st.set_normal(n); st.add_vertex(p)
	var m := MeshInstance3D.new(); m.mesh = st.commit(); var q := StandardMaterial3D.new(); q.vertex_color_use_as_albedo = true; q.vertex_color_is_srgb = true; q.roughness = 1.0; q.cull_mode = BaseMaterial3D.CULL_BACK
	m.material_override = q; var holder := Node3D.new(); held.add_child(holder); holder.position = at; holder.rotation_degrees = turn; holder.add_child(m)
func person(who: String, body: String, item: String, at: Vector3, yaw: float, way: String) -> GameCharacter:
	var c := GameCharacter.new(); held.add_child(c); c.blinks = false; c.setup(g, who); c.definition.body_id = body; c.wear(c.definition.worn)
	c.position = at; c.rotation_degrees.y = yaw
	if way == "over": c.shoulder(true, "R")
	c.hold(item, "R")
	if way == "aim": c.aim(true)
	FigureBuilder.finish(); print(body, " ", item, " ", way, " ", c.figure.warnings); return c
func shot(name: String) -> void:
	for k in 5: await process_frame
	vp.get_texture().get_image().save_png(out + "/" + name + ".png")
func ruler(x0: float, y: float, cm: int) -> void:
	for k in cm / 10: box(Vector3(x0 + 0.05 + 0.1 * k, y, 0), Vector3(0.1, 0.012, 0.01), "#202428" if k % 2 == 0 else "#f4f4f4")
	for k in range(0, cm / 10 + 1, 2): words(str(k * 10) if k < cm / 10 else "%d cm" % (k * 10), Vector3(x0 + 0.1 * k, y - 0.024, 0.01), 0.0005)
func go() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; var only: String = a[1]
	g = GameFile.create_default(); items = JSON.parse_string(FileAccess.get_file_as_string(a[2]))
	for id in items: g.items[id] = GarmentItem.from_json(id, items[id], GarmentItem.HELD)
	vp = SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_8X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var we := WorldEnvironment.new(); var env := Environment.new(); we.environment = env; env.background_mode = Environment.BG_COLOR; env.background_color = Color8(186,194,206); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.55; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42,-28,0); sun.light_energy = 1.0; vp.add_child(sun)
	cam = Camera3D.new(); vp.add_child(cam); cam.position = Vector3(0,0,5)
	# Side on, from the left; from the right and above; from the left and below.
	for v in [["g", "guns", Vector3.ZERO], ["b", "guns_right", Vector3(22, 150, 0)], ["u", "guns_under", Vector3(-30, 28, 0)]]:
		if not v[0] in only: continue
		scene(2200, 2000); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.64
		for r in ALL:
			gun(r[0], Vector3(r[2], r[3], 0), v[2])
			if r[0] == "raider_bundle_gun": words(r[1], Vector3(-0.45, r[3], 0), 0.0012); continue
			words(r[1], Vector3(r[2] - 0.12, r[3] + (0.13 if r[0] != "long_range_rifle" else 0.17), 0), 0.0012)
		if v[0] == "g": ruler(-1.35, -1.22, 120); ruler(0.1, -1.22, 100)
		await shot(v[1])
	# In the hands: WHAT "h", then BODY and the guns' names: a row a gun, each hold side by side.
	if "h" in only:
		var guns := a[4].split(","); var who: String = "farmer" if a[3].begins_with("male") else "villager"
		scene(2200, 960 * guns.size()); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.0 * guns.size(); cam.position = Vector3(0, 0.84 - 1.0 * (guns.size() - 1), 5)
		for r in guns.size():
			var holds: Array = [["","one",240,"Carried"],["","aim",268,"Aimed"],["","aim",205,"Aimed"]] if "pistol" in guns[r] else [["","two",192,"Carried"],["","over",215,"Over the shoulder"],["","aim",268,"Aimed"],["","aim",205,"Aimed"]]
			for i in holds.size():
				var x := -1.65 + 1.1 * i; words(holds[i][3], Vector3(x, -0.09 - 2.0 * r, 0), 0.0014)
				person(who, a[3], guns[r] + holds[i][0], Vector3(x, -2.0 * r, 0), holds[i][2], holds[i][1])
			words(items[guns[r]]["name"], Vector3(0, 1.72 - 2.0 * r, 0), 0.0018)
		await shot("hands_%s_%s" % [a[3], guns[0]])
	# About game size: a person some 200 pixels tall, every gun carried and aimed (a pistol: carried, and aimed).
	if "s" in only:
		scene(1800, 560); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 560.0 / 118.0; cam.position = Vector3(0, -0.28, 5)
		for i in ALL.size():
			var id: String = ALL[i][0]; var x := -6.1 + 3.05 * (i % 5); var y := -2.3 * (i / 5)
			var short := "pistol" in id
			person("farmer" if a[3].begins_with("male") else "villager", a[3], id, Vector3(x - 0.75, y, 0), 240 if short else 192, "one" if short else "two")
			person("farmer" if a[3].begins_with("male") else "villager", a[3], id, Vector3(x + 0.55, y, 0), 268, "aim")
			words(ALL[i][1], Vector3(x, y - 0.14, 0), 0.0032)
		await shot("game_size_" + a[3])
	quit()
