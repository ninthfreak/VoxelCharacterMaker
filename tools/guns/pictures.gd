## Pictures of the guns (guns.py), beside a ruler and in people's hands.
##   xvfb-run -a godot --path . --script res://tools/guns/pictures.gd -- OUT_FOLDER WHAT ITEMS.json [BODY]
## WHAT: any of g (beside a ruler), b (every side), r (the rifle in the hands), p (the pistols in the hands).
extends SceneTree
var vp: SubViewport; var cam: Camera3D; var held: Node3D; var g: GameFile; var out := ""; var items: Dictionary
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
	if "g" in only:
		scene(1800, 1350); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.08; cam.position.y = -0.06
		words("A. Pistol, 29 cm tube", Vector3(-0.41, 0.44, 0), 0.0006); words("B. Pistol, 20 cm tube", Vector3(0.3, 0.44, 0), 0.0006); words("Rifle", Vector3(-0.56, 0.0, 0), 0.0006)
		gun("pistol_long", Vector3(-0.24, 0.33, 0)); gun("pistol_short", Vector3(0.40, 0.33, 0)); ruler(-0.6, 0.12, 40); ruler(0.08, 0.12, 40)
		gun("rifle", Vector3(0.19, -0.08, 0)); ruler(-0.6, -0.225, 120); gun("rifle", Vector3(0.2, -0.36, 0), Vector3(22, 32, 0)); await shot("guns")
	if "b" in only:                                             # the other side, bigger, for a look at every part
		scene(1800, 1500); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 0.95
		gun("pistol_long", Vector3(-0.25, 0.3, 0), Vector3(20, 145, 0)); gun("pistol_short", Vector3(0.3, 0.3, 0), Vector3(20, 145, 0))
		gun("pistol_long", Vector3(-0.2, 0.05, 0), Vector3(-35, 30, 0)); gun("pistol_short", Vector3(0.4, 0.05, 0), Vector3(-35, 30, 0))
		gun("rifle", Vector3(-0.2, -0.17, 0), Vector3(20, 150, 0)); gun("rifle", Vector3(0.2, -0.36, 0), Vector3(-30, 25, 0)); await shot("guns_back")
	for set in [["r", "rifle", [["rifle","two",192,"Carried"],["rifle","over",215,"Over the shoulder"],["rifle","aim",268,"Aimed"],["rifle","aim",205,"Aimed"]]], ["p", "pistol", [["pistol_long","one",240,"A, arm down"],["pistol_long_up","one",268,"A, pointed"],["pistol_short_up","one",268,"B, pointed"],["pistol_long_up","one",205,"A, pointed"]]]]:
		if not set[0] in only: continue
		for b in [["male_heavy", "farmer"], ["female_short", "villager"]]:
			if a.size() > 3 and a[3] != b[0]: continue
			scene(2200, 960); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.0; cam.position = Vector3(0, 0.84, 5)
			for i in 4:
				var x: float = -1.65 + 1.1 * i; words(set[2][i][3], Vector3(x, -0.09, 0), 0.0014)
				person(b[1], b[0], set[2][i][0], Vector3(x, 0, 0), set[2][i][2], set[2][i][1])
			await shot(set[1] + "_" + b[0])
	quit()
