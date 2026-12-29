extends Node3D

const TILE := 2.0

var tiles := {}
var items := []
var bag := {"Kayu": 0, "Plastik": 0, "Daun": 0}
var hunger := 100.0
var thirst := 100.0
var spawn_wait := 0.0
var clock := 0.0

var player: Node3D
var limbs := []
var camera: Camera3D
var yaw := 0.0
var pitch := 0.7
var hud: Label
var base: Panel
var knob: Panel
var buttons := {}
var joy_id := -1
var look_id := -1
var joy := Vector2.ZERO

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd6ee")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfe8ff")
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color("#9fd6ee")
	env.fog_density = 0.012
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	make_sea()
	for x in range(-1, 2):
		for z in range(-1, 2):
			add_tile(Vector2i(x, z))
	make_player()
	camera = Camera3D.new()
	add_child(camera)
	make_ui()

func make_sea() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
void vertex() {
	float a = VERTEX.x * 0.8 + TIME * 1.5;
	float b = VERTEX.z * 0.6 + TIME;
	VERTEX.y += sin(a) * 0.07 + cos(b) * 0.07;
	NORMAL = normalize(vec3(-cos(a) * 0.1, 1.0, sin(b) * 0.08));
}
void fragment() {
	ALBEDO = vec3(0.01, 0.22, 0.35);
	ROUGHNESS = 0.3;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = mat
	sea.position.y = -0.3
	add_child(sea)

func part(parent: Node, shape: Mesh, color: String, pos: Vector3) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	var m := MeshInstance3D.new()
	m.mesh = shape
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

func box(parent: Node, size: Vector3, color: String, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return part(parent, b, color, pos)

func tube(parent: Node, radius: float, length: float, color: String, pos: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	return part(parent, c, color, pos)

func ball(parent: Node, radius: float, color: String, pos: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2
	return part(parent, s, color, pos)

func add_tile(cell: Vector2i) -> void:
	tiles[cell] = true
	var pos := Vector3(cell.x * TILE, -0.25, cell.y * TILE)
	for i in 4:
		var color := "#8a5a2e" if i % 2 == 0 else "#7a4c26"
		var log_mesh := tube(self, 0.25, 2.0, color, pos + Vector3(-0.75 + i * 0.5, 0, 0))
		log_mesh.rotation_degrees.x = 90
	for z in [-0.6, 0.6]:
		box(self, Vector3(2.0, 0.08, 0.18), "#c9a46a", pos + Vector3(0, 0.25, z))

func make_player() -> void:
	player = Node3D.new()
	player.position.y = 0.04
	add_child(player)
	box(player, Vector3(0.5, 0.6, 0.3), "#d9534f", Vector3(0, 0.95, 0))
	ball(player, 0.24, "#f0c69b", Vector3(0, 1.5, 0))
	ball(player, 0.23, "#3a2718", Vector3(0, 1.6, -0.06))
	for x in [-0.09, 0.09]:
		ball(player, 0.035, "#1b1b1b", Vector3(x, 1.52, 0.23))
	for data in [[-0.14, 0.65, 0.65, "#2f4b7c", 1.0], [0.14, 0.65, 0.65, "#2f4b7c", -1.0], [-0.34, 1.2, 0.55, "#f0c69b", -1.0], [0.34, 1.2, 0.55, "#f0c69b", 1.0]]:
		var joint := Node3D.new()
		joint.position = Vector3(data[0], data[1], 0)
		player.add_child(joint)
		box(joint, Vector3(0.18, data[2], 0.18), data[3], Vector3(0, -data[2] / 2.0, 0))
		limbs.append([joint, data[4]])

func spawn_item() -> void:
	var kind: String = bag.keys().pick_random()
	var node := Node3D.new()
	add_child(node)
	if kind == "Kayu":
		var wood := tube(node, 0.16, 1.0, "#b07a43", Vector3.ZERO)
		wood.rotation_degrees.z = 90
	elif kind == "Plastik":
		var bottle := tube(node, 0.17, 0.55, "#dff6ff", Vector3.ZERO)
		bottle.rotation_degrees.z = 90
		var cap := tube(node, 0.08, 0.15, "#2a7de1", Vector3(0.34, 0, 0))
		cap.rotation_degrees.z = 90
	else:
		for i in 3:
			var leaf := ball(node, 0.28, "#3fae49", Vector3.ZERO)
			leaf.scale = Vector3(1.5, 0.12, 0.6)
			leaf.rotation_degrees.y = i * 60
	node.position = Vector3(-18, -0.15, player.position.z + randf_range(-6.0, 6.0))
	node.rotation.y = randf() * TAU
	items.append({"node": node, "kind": kind})

func panel(size: Vector2, color: Color, text := "") -> Panel:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(size.y / 2))
	var p := Panel.new()
	p.size = size
	p.add_theme_stylebox_override("panel", style)
	var l := Label.new()
	l.text = text
	l.size = size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	p.add_child(l)
	return p

func make_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(20, 15)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_constant_override("outline_size", 6)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.add_child(hud)
	base = panel(Vector2(160, 160), Color(0, 0, 0, 0.3))
	knob = panel(Vector2(70, 70), Color(1, 1, 1, 0.7))
	ui.add_child(base)
	ui.add_child(knob)
	for n in ["AMBIL", "BANGUN", "MAKAN"]:
		buttons[n] = panel(Vector2(130, 90), Color(0, 0, 0, 0.5), n)
		ui.add_child(buttons[n])
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var s := get_viewport().get_visible_rect().size
	base.position = Vector2(50, s.y - 200)
	knob.position = base.position + Vector2(45, 45)
	buttons["AMBIL"].position = s - Vector2(170, 130)
	buttons["BANGUN"].position = s - Vector2(320, 130)
	buttons["MAKAN"].position = s - Vector2(170, 240)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			for n in buttons:
				if buttons[n].get_rect().has_point(event.position):
					press(n)
					return
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.4:
				joy_id = event.index
				move_joy(event.position)
			else:
				look_id = event.index
		elif event.index == joy_id:
			joy_id = -1
			joy = Vector2.ZERO
			knob.position = base.position + Vector2(45, 45)
		elif event.index == look_id:
			look_id = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_id:
			move_joy(event.position)
		elif event.index == look_id:
			yaw -= event.relative.x * 0.006
			pitch = clampf(pitch + event.relative.y * 0.004, 0.25, 1.3)

func move_joy(at: Vector2) -> void:
	var c := base.position + Vector2(80, 80)
	var v := (at - c).limit_length(80)
	joy = v / 80.0
	knob.position = c + v - Vector2(35, 35)

func press(n: String) -> void:
	if n == "AMBIL":
		for item in items.duplicate():
			if item.node.position.distance_to(player.position) < 3.0:
				bag[item.kind] += 1
				item.node.queue_free()
				items.erase(item)
	elif n == "BANGUN" and bag["Kayu"] >= 4 and bag["Plastik"] >= 2:
		var best := Vector2i.ZERO
		var near := INF
		for c in tiles:
			for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var at: Vector2i = c + d
				var dist := Vector2(at * TILE).distance_to(Vector2(player.position.x, player.position.z))
				if not tiles.has(at) and dist < near:
					best = at
					near = dist
		add_tile(best)
		bag["Kayu"] -= 4
		bag["Plastik"] -= 2
	elif n == "MAKAN" and bag["Daun"] >= 2:
		bag["Daun"] -= 2
		hunger = minf(100.0, hunger + 25)
		thirst = minf(100.0, thirst + 15)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / TILE), roundi(p.z / TILE))

func _process(delta: float) -> void:
	var move := Vector3(joy.x, 0, joy.y).rotated(Vector3.UP, yaw)
	var step := move * 3.5 * delta
	for axis in [Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		if tiles.has(cell_of(player.position + axis)):
			player.position += axis
	if move.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(move.x, move.z), 10.0 * delta)
		clock += delta * 9.0
	else:
		clock = 0.0
	for limb in limbs:
		limb[0].rotation.x = sin(clock) * 0.6 * limb[1]
	var offset := Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * 8.0
	camera.position = player.position + offset
	camera.look_at(player.position + Vector3(0, 0.8, 0))
	spawn_wait -= delta
	if spawn_wait <= 0.0:
		spawn_wait = 1.2
		spawn_item()
	for item in items.duplicate():
		item.node.position.x += 2.0 * delta
		item.node.position.y = -0.2 + sin(Time.get_ticks_msec() * 0.003 + item.node.position.x) * 0.07
		if item.node.position.x > 20.0:
			item.node.queue_free()
			items.erase(item)
	hunger = maxf(0.0, hunger - delta * 0.12)
	thirst = maxf(0.0, thirst - delta * 0.20)
	hud.text = "Kayu: %d  Plastik: %d  Daun: %d\nLapar: %d  Haus: %d\nBangun: 4 kayu + 2 plastik | Makan: 2 daun" % [bag["Kayu"], bag["Plastik"], bag["Daun"], int(hunger), int(thirst)]
