extends Node2D

const BASE_ROOM_SIZE := Vector2(480.0, 270.0)
const INNER_LEFT := 48
const INNER_RIGHT := 432
const INNER_TOP := 64
const INNER_BOTTOM := 224
const DOOR_TOP := 128
const DOOR_BOTTOM := 160

const LAMP_COLORS: Array[Color] = [
	Color("ff5a5a"),
	Color("ffe066"),
	Color("6dff8a"),
	Color("6ab8ff"),
]

const PALETTE: Dictionary = {
	"snow": Color("b5c4e8"),
	"snow_l": Color("d6e1fa"),
	"snow_d": Color("8e9fc7"),
	"shadow": Color(0.14, 0.18, 0.4, 0.32),
	"fir": Color("276340"),
	"fir_l": Color("388253"),
	"fir_d": Color("183f2e"),
	"trunk": Color("523526"),
	"wood": Color("7d5133"),
	"wood_d": Color("543622"),
	"frost": Color("96add4"),
	"frost_d": Color("6e84b3"),
	"red": Color("d43f3a"),
	"gold": Color("f0c235"),
	"blue": Color("4492eb"),
	"green": Color("52cc6d"),
	"orange": Color("eb7d26"),
	"yellow": Color("f5d56e"),
	"coal": Color("181822"),
	"iron": Color("343444"),
	"warm": Color("ffa640"),
	"win": Color("f5c969"),
	"frame": Color("36261f"),
	"brick": Color("7d4235"),
	"door": Color("522e22"),
	"path": Color("a3927a"),
	"path_d": Color("877762"),
	"path_e": Color("7d6e5a"),
	"stone": Color("8793b3"),
	"stone_d": Color("616d91"),
	"ice": Color("8bbce8"),
	"ice_l": Color("bfdcf5"),
	"ice_d": Color("5f8ec4"),
	"rock": Color("7a839c"),
	"rock_d": Color("565e78"),
	"wall1": Color("7d5133"),
	"wall2": Color("547d70"),
	"wall3": Color("967a54"),
	"wall4": Color("804742"),
	"roof1": Color("40507a"),
	"roof2": Color("914040"),
	"roof3": Color("514170"),
	"roof4": Color("275c40"),
	"deer": Color("7d593a"),
	"deer_l": Color("b8966e"),
	"deer_d": Color("543a24"),
	"sack": Color("9e7b50"),
	"log": Color("6e4229"),
	"white": Color("dce3f5"),
	"awn_g": Color("339655"),
	"awn_b": Color("3872bd"),
	"boards": Color("aebfe0"),
}

const EXPANDED_COORDS: Array[Vector2i] = [
	Vector2i(0, 0),
	Vector2i(0, -1), Vector2i(0, -2), Vector2i(-1, -1), Vector2i(1, -1),
	Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(1, 1),
	Vector2i(-1, 0), Vector2i(-2, 0), Vector2i(-2, -1), Vector2i(-2, 1),
	Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, -1), Vector2i(2, 1),
]

var _ground: RectCanvas
var _ysort: Node2D
var _fire_layer: RectCanvas
var _blinkers: Array[LightLayer] = []
var _blink_lights: Array[PointLight2D] = []
var _ticks: int = 0
var _light_phase: int = 0
var _light_tex: GradientTexture2D
var _rng := RandomNumberGenerator.new()
var _player_ref: Node2D
var _tracked_props: Array[Dictionary] = []
var _path_rects: Array[Rect2] = []


func _process(_delta: float) -> void:
	if _player_ref == null or _tracked_props.is_empty():
		return
	var s := 1152.0 / BASE_ROOM_SIZE.x
	var room_origin: Vector2 = get_parent().global_position if get_parent() != null else Vector2.ZERO
	var p_local: Vector2 = (_player_ref.global_position - room_origin) / s

	for item in _tracked_props:
		var prop: RectCanvas = item["node"]
		if not is_instance_valid(prop):
			continue
		var bx: float = item["base_x"]
		var by: float = item["base_y"]
		var ch: float = item["crown_h"]
		var cw: float = item["crown_w"]

		if p_local.y < by:
			prop.z_index = 5
			var behind_crown: bool = ch > 0.0 and abs(p_local.x - bx) <= cw and p_local.y >= (by - ch) and p_local.y < by
			var target_alpha := 0.55 if behind_crown else 1.0
			prop.modulate.a = lerpf(prop.modulate.a, target_alpha, 0.25)
		else:
			prop.z_index = 0
			prop.modulate.a = lerpf(prop.modulate.a, 1.0, 0.25)


func build_theme_for_room(room_node: Node2D, coords: Vector2i, _room_count: int = 4) -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_rng.seed = 1000 + abs(coords.x) * 97 + abs(coords.y) * 193
	_path_rects.clear()
	_tracked_props.clear()
	_blinkers.clear()
	_blink_lights.clear()
	_build_light_texture()

	var root := Node2D.new()
	root.name = "WinterDecor"
	root.scale = Vector2(1152.0 / BASE_ROOM_SIZE.x, 648.0 / BASE_ROOM_SIZE.y)
	room_node.add_child(root)

	var tint := CanvasModulate.new()
	tint.color = Color(0.62, 0.68, 0.9)
	root.add_child(tint)

	_ground = RectCanvas.new()
	root.add_child(_ground)

	_ysort = Node2D.new()
	_ysort.y_sort_enabled = true
	root.add_child(_ysort)

	var rooms_root := room_node.get_parent()
	if rooms_root != null and rooms_root.get_parent() != null:
		_player_ref = rooms_root.get_parent().get_node_or_null("Player") as Node2D

	var theme_index: int = _resolve_theme_index(coords)
	_build_floor(theme_index, coords)

	match theme_index:
		0:
			_build_square(root, coords)
		1:
			_build_forest(root, coords)
		2:
			_build_rink(root, coords)
		3:
			_build_workshop(root, coords)

	_build_door_lamps(root, coords)
	_collect_blinkers()
	_setup_snow(root)

	var timer := Timer.new()
	timer.wait_time = 0.2
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	root.add_child(timer)


func _resolve_theme_index(coords: Vector2i) -> int:
	if coords == Vector2i(0, 0):
		return 0
	if coords in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(-1, -1), Vector2i(1, -1)]:
		return 1
	if coords in [Vector2i(0, -1), Vector2i(0, -2), Vector2i(-2, -1), Vector2i(2, -1), Vector2i(3, 0)]:
		return 3
	if coords in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(2, 0)]:
		return 2
	return posmod(coords.x + coords.y, 4)


func _has_coord(coords: Vector2i) -> bool:
	return coords in EXPANDED_COORDS


func _is_on_path(x: float, y: float, pad_x: float = 14.0, pad_y: float = 10.0) -> bool:
	var test_rect := Rect2(x - pad_x, y - pad_y, pad_x * 2.0, pad_y * 2.0)
	for r in _path_rects:
		if r.intersects(test_rect):
			return true
	return false


func _build_light_texture() -> void:
	if _light_tex != null:
		return
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_light_tex = tex


func _add_light(parent: Node, pos: Vector2, scale_val: float, col: Color, energy: float = 0.5) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = _light_tex
	light.texture_scale = scale_val
	light.color = col
	light.energy = energy
	light.position = pos
	parent.add_child(light)
	return light


func _flicker_light(light: PointLight2D, low_val: float, high_val: float) -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(light, "energy", high_val, _rng.randf_range(0.15, 0.3))
	tw.tween_property(light, "energy", low_val, _rng.randf_range(0.2, 0.4))


func _on_tick() -> void:
	_ticks += 1
	if _fire_layer != null and _fire_layer.glow != null:
		_fire_layer.glow.phase = _ticks
		_fire_layer.glow.queue_redraw()
	if _ticks % 3 == 0:
		_light_phase += 1
		for g in _blinkers:
			g.phase = _light_phase
			g.queue_redraw()
		for i in range(_blink_lights.size()):
			_blink_lights[i].color = LAMP_COLORS[(i + _light_phase) % LAMP_COLORS.size()]


func _collect_blinkers() -> void:
	for child in _ysort.get_children():
		if child is RectCanvas and child.glow != null and child.glow.dots.size() > 0:
			_blinkers.append(child.glow)


func _setup_snow(parent: Node) -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(260, 1, 1)
	mat.direction = Vector3(0.2, 1, 0)
	mat.spread = 10.0
	mat.initial_velocity_min = 25.0
	mat.initial_velocity_max = 45.0
	mat.gravity = Vector3.ZERO

	var snow := GPUParticles2D.new()
	snow.texture = ImageTexture.create_from_image(img)
	snow.process_material = mat
	snow.amount = 200
	snow.lifetime = 8.0
	snow.preprocess = 4.0
	snow.position = Vector2(240, 10)
	snow.visibility_rect = Rect2(-260, -20, 520, 300)
	snow.modulate = Color(0.85, 0.9, 1.0, 0.8)
	snow.z_index = 20
	parent.add_child(snow)


func _make_prop(x: int, y: int) -> RectCanvas:
	var prop := RectCanvas.new()
	prop.position = Vector2(x, y)
	_ysort.add_child(prop)
	return prop


func _draw_blob(canvas: RectCanvas, cx: int, cy: int, rx: int, ry: int, col: Color) -> void:
	for dy in range(-ry, ry + 1):
		var ratio := float(dy) / float(ry + 0.5)
		var hw := int(float(rx) * sqrt(maxf(0.0, 1.0 - ratio * ratio)))
		canvas.add_rect(cx - hw, cy + dy, hw * 2 + 1, 1, col)


func _draw_shadow(canvas: RectCanvas, rx: int, ry: int = 0) -> void:
	var shadow_ry := ry if ry > 0 else maxi(2, int(rx / 4.0))
	_draw_blob(canvas, 1, 0, rx, shadow_ry, PALETTE["shadow"])


func _build_floor(theme_index: int, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var rh := int(BASE_ROOM_SIZE.y)
	_ground.add_rect(0, 0, rw, rh, PALETTE["snow_d"])
	_ground.add_rect(INNER_LEFT - 2, INNER_TOP - 2, INNER_RIGHT - INNER_LEFT + 4, INNER_BOTTOM - INNER_TOP + 4, Color("7b8db8"))
	_ground.add_rect(INNER_LEFT, INNER_TOP, INNER_RIGHT - INNER_LEFT, INNER_BOTTOM - INNER_TOP, PALETTE["snow"])

	for i in range(150):
		var col: Color = PALETTE["snow_l"] if i % 2 == 0 else PALETTE["snow_d"]
		_ground.add_rect(_rng.randi_range(INNER_LEFT, INNER_RIGHT - 3), _rng.randi_range(INNER_TOP, INNER_BOTTOM - 2), _rng.randi_range(1, 3), 1, col)

	for _i in range(60):
		_ground.add_rect(_rng.randi_range(0, rw - 3), _rng.randi_range(0, rh - 2), _rng.randi_range(1, 3), 1, PALETTE["snow_l"])

	if theme_index == 0:
		_draw_plaza(168, 112)
	elif theme_index == 1:
		_draw_blob(_ground, 330, 188, 50, 20, PALETTE["ice_d"])
		_draw_blob(_ground, 330, 187, 47, 17, PALETTE["ice"])
		for _i in range(6):
			_ground.add_rect(_rng.randi_range(295, 355), _rng.randi_range(176, 198), _rng.randi_range(4, 9), 1, PALETTE["ice_l"])
		_draw_blob(_ground, 190, 156, 34, 14, PALETTE["path_e"])
		_draw_blob(_ground, 190, 155, 32, 12, PALETTE["path"])
		_draw_blob(_ground, 120, 196, 18, 4, PALETTE["snow_l"])
		_draw_blob(_ground, 410, 120, 14, 3, PALETTE["snow_l"])
		_draw_blob(_ground, 300, 214, 12, 3, PALETTE["snow_l"])
	elif theme_index == 2:
		_draw_rink_floor()
	elif theme_index == 3:
		for _i in range(24):
			var sx := _rng.randi_range(INNER_LEFT + 4, INNER_RIGHT - 8)
			var sy := _rng.randi_range(INNER_TOP + 4, INNER_BOTTOM - 8)
			_ground.add_rect(sx, sy + 1, 3, 1, PALETTE["ice_l"])
			_ground.add_rect(sx + 1, sy, 1, 3, PALETTE["ice_l"])

	if _has_coord(coords + Vector2i(1, 0)):
		_draw_path_h(DOOR_TOP, DOOR_BOTTOM, rw - 48, rw)
	if _has_coord(coords + Vector2i(-1, 0)):
		_draw_path_h(DOOR_TOP, DOOR_BOTTOM, 0, 48)
	if _has_coord(coords + Vector2i(0, -1)) and coords != Vector2i(0, -1):
		_draw_path_v(224, 256, 0, INNER_TOP)
	if _has_coord(coords + Vector2i(0, 1)):
		_draw_path_v(224, 256, INNER_BOTTOM, rh)

	if coords == Vector2i(0, -1):
		_draw_path_v(224, 256, 68, rh)
	elif coords == Vector2i(0, 1):
		_draw_path_v(224, 256, 0, INNER_TOP)
	elif coords in [Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(2, -1), Vector2i(2, 1)]:
		_draw_path_h(DOOR_TOP, DOOR_BOTTOM, 48, rw - 48)


func _draw_plaza(px: int, py: int) -> void:
	_ground.add_rect(px - 2, py - 2, 148, 88, PALETTE["stone_d"])
	for row in range(14):
		var yy := py + row * 6
		var off := 6 if row % 2 == 1 else 0
		if off > 0:
			_ground.add_rect(px, yy, 5, 5, PALETTE["stone"])
		var cx := px + off
		while cx < px + 144:
			var w := mini(11, px + 144 - cx)
			var col: Color = PALETTE["stone"] if _rng.randf() < 0.7 else PALETTE["stone"].lightened(0.1)
			_ground.add_rect(cx, yy, w, 5, col)
			cx += 12
	for _i in range(25):
		_ground.add_rect(_rng.randi_range(px, px + 140), _rng.randi_range(py, py + 80), _rng.randi_range(2, 5), 1, PALETTE["snow_l"])


func _draw_rink_floor() -> void:
	var px := 150
	var py := 96
	var w := 180
	var h := 96
	_ground.add_rect(px - 5, py - 5, w + 10, h + 10, PALETTE["snow_d"])
	_ground.add_rect(px - 3, py - 3, w + 6, h + 6, PALETTE["boards"])
	_ground.add_rect(px, py, w, h, PALETTE["ice"])
	for _i in range(30):
		_ground.add_rect(px + _rng.randi_range(2, w - 24), py + _rng.randi_range(2, h - 4), _rng.randi_range(8, 22), 1, PALETTE["ice_l"])
	for _i in range(18):
		_ground.add_rect(px + _rng.randi_range(2, w - 24), py + _rng.randi_range(2, h - 4), _rng.randi_range(5, 14), 1, PALETTE["ice_d"])
	var cx := px + int(w / 2.0)
	var cy := py + int(h / 2.0)
	_draw_blob(_ground, cx, cy, 24, 15, PALETTE["ice_l"])
	_draw_blob(_ground, cx, cy, 22, 13, PALETTE["ice"])
	_ground.add_rect(cx, py, 1, h, PALETTE["ice_l"])
	_ground.add_rect(cx - 1, cy - 1, 3, 3, PALETTE["red"])


func _draw_path_h(y0: int, y1: int, x0: int, x1: int) -> void:
	_path_rects.append(Rect2(x0, y0 - 4, x1 - x0, y1 - y0 + 8))
	_ground.add_rect(x0, y0 - 2, x1 - x0, y1 - y0 + 4, PALETTE["path_e"])
	_ground.add_rect(x0, y0, x1 - x0, y1 - y0, PALETTE["path"])
	for _i in range(int((x1 - x0) / 5.0)):
		_ground.add_rect(_rng.randi_range(x0, x1 - 3), _rng.randi_range(y0 + 1, y1 - 2), _rng.randi_range(1, 3), 1, PALETTE["path_d"])
	for _i in range(int((x1 - x0) / 14.0)):
		_ground.add_rect(_rng.randi_range(x0, x1 - 3), _rng.randi_range(y0 + 1, y1 - 2), 3, 1, PALETTE["snow_l"])


func _draw_path_v(x0: int, x1: int, y0: int, y1: int) -> void:
	_path_rects.append(Rect2(x0 - 4, y0, x1 - x0 + 8, y1 - y0))
	_ground.add_rect(x0 - 2, y0, x1 - x0 + 4, y1 - y0, PALETTE["path_e"])
	_ground.add_rect(x0, y0, x1 - x0, y1 - y0, PALETTE["path"])
	for _i in range(int((y1 - y0) / 5.0)):
		_ground.add_rect(x0 + _rng.randi_range(1, x1 - x0 - 3), _rng.randi_range(y0, y1 - 2), _rng.randi_range(1, 3), 1, PALETTE["path_d"])
	for _i in range(int((y1 - y0) / 14.0)):
		_ground.add_rect(x0 + _rng.randi_range(1, x1 - x0 - 4), _rng.randi_range(y0, y1 - 2), 3, 1, PALETTE["snow_l"])


func _build_door_lamps(_parent: Node, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	if _has_coord(coords + Vector2i(-1, 0)):
		_make_lamp(20, DOOR_TOP - 8)
		_make_lamp(20, DOOR_BOTTOM + 12)
	if _has_coord(coords + Vector2i(1, 0)):
		_make_lamp(rw - 20, DOOR_TOP - 8)
		_make_lamp(rw - 20, DOOR_BOTTOM + 12)


func _make_fir(x: int, y: int, tiers: int, w: int, deco: bool, glow: bool = false) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, int(w / 2.0))
	var th := maxi(10, int(w / 2.0))
	var step := int(th * 2.0 / 3.0)
	var bulbs: Array[Color] = [PALETTE["red"], PALETTE["gold"], PALETTE["blue"]]
	var y_top := 0
	prop.add_rect(-2, -6, 4, 6, PALETTE["trunk"])
	for t in range(tiers):
		var wb := w - t * int(w / float(tiers + 2))
		var yb := -4 - t * step
		y_top = yb - th
		for i in range(th):
			var hw := maxi(1, int(round(wb / 2.0 * (0.12 + 0.88 * float(i + 1) / float(th)))))
			var yy := y_top + i
			var s := maxi(1, int(hw / 3.0))
			prop.add_rect(-hw, yy, hw * 2, 1, PALETTE["fir"])
			prop.add_rect(-hw, yy, s, 1, PALETTE["fir_l"])
			prop.add_rect(hw - s, yy, s, 1, PALETTE["fir_d"])
			if i < 2:
				prop.add_rect(-hw, yy, hw * 2, 1, PALETTE["snow_l"])
			elif i == th - 1:
				for k in range(-hw, hw - 2, 5):
					prop.add_rect(k, yy, 3, 1, PALETTE["snow_l"])
		for _k in range(3):
			var sy := _rng.randi_range(3, th - 3)
			var sw := maxi(2, int(wb / 2.0 * (0.12 + 0.88 * float(sy + 1) / float(th))) - 1)
			prop.add_rect(_rng.randi_range(-sw, sw - 2), y_top + sy, 2, 1, PALETTE["snow_l"])
		if deco:
			for _k in range(2):
				var by := _rng.randi_range(int(th / 2.0), th - 3)
				var bh := maxi(3, int(wb / 2.0 * (0.12 + 0.88 * float(by + 1) / float(th))))
				prop.add_rect(_rng.randi_range(-bh + 2, bh - 4), y_top + by, 2, 2, bulbs[_rng.randi() % bulbs.size()])
			for k in range(4):
				prop.add_dot(int((float(k) - 1.5) * wb * 0.22) - 1, yb - 5)
	_draw_blob(prop, 0, 0, int(w / 3.0) + 2, 3, PALETTE["snow_l"])
	if deco and tiers >= 3:
		prop.add_emissive(-1, y_top - 6, 3, 7, PALETTE["gold"])
		prop.add_emissive(-3, y_top - 4, 7, 3, PALETTE["gold"])
		prop.add_emissive(-1, y_top - 4, 3, 3, PALETTE["yellow"])
	if glow:
		var light := _add_light(_ysort, Vector2(x, y + y_top / 2.0), w / 28.0, PALETTE["warm"], 0.25)
		_blink_lights.append(light)
	_register_depth_prop(prop, x, y, float(-y_top), w * 0.45)
	return prop


func _make_bush(x: int, y: int, s: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	var ry := int(s * 2.0 / 3.0)
	_draw_shadow(prop, s + 2)
	_draw_blob(prop, 0, -ry, s, ry, PALETTE["fir_d"])
	_draw_blob(prop, -int(s / 4.0), -ry - 1, int(s * 3.0 / 4.0), maxi(1, int(ry * 3.0 / 4.0)), PALETTE["fir"])
	_draw_blob(prop, -int(s / 5.0), -2 * ry + 2, int(s * 2.0 / 3.0), maxi(1, int(ry / 3.0)), PALETTE["snow_l"])
	for _k in range(3):
		prop.add_rect(_rng.randi_range(-int(s / 2.0), int(s / 2.0) - 2), -_rng.randi_range(2, ry), 2, 2, PALETTE["red"])
	if _rng.randf() < 0.5:
		prop.add_dot(_rng.randi_range(-int(s / 2.0), int(s / 2.0) - 2), -_rng.randi_range(3, ry + 1))
	_register_depth_prop(prop, x, y)
	return prop


func _make_tree(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 12)
	prop.add_rect(-2, -18, 4, 18, PALETTE["trunk"])
	prop.add_rect(-7, -23, 3, 2, PALETTE["trunk"])
	prop.add_rect(4, -21, 4, 2, PALETTE["trunk"])
	_draw_blob(prop, 0, -28, 15, 9, PALETTE["frost_d"])
	_draw_blob(prop, -3, -30, 11, 8, PALETTE["frost"])
	_draw_blob(prop, 5, -27, 8, 6, PALETTE["frost"])
	_draw_blob(prop, -2, -36, 8, 3, PALETTE["snow_l"])
	if _rng.randf() < 0.6:
		for _k in range(5):
			prop.add_dot(_rng.randi_range(-12, 10), _rng.randi_range(-33, -22))
	_register_depth_prop(prop, x, y, 36.0, 15.0)
	return prop


func _make_house(x: int, y: int, w: int, wall: Color, roof: Color) -> RectCanvas:
	if _is_on_path(x, y, w * 0.55, 16.0):
		return null
	var prop := _make_prop(x, y)
	var h := 28
	var rh := 18
	var rw := w + 10
	_draw_shadow(prop, int(w / 2.0) + 2, 3)
	prop.add_rect(int(w / 4.0), -h - rh - 8, 8, 14, PALETTE["brick"])
	prop.add_rect(int(w / 4.0) - 1, -h - rh - 10, 10, 3, PALETTE["snow_l"])
	prop.add_rect(-int(w / 2.0), -h, w, h, wall)
	for k in range(-h + 4, -4, 4):
		prop.add_rect(-int(w / 2.0), k, w, 1, wall.darkened(0.18))
	prop.add_rect(-int(w / 2.0), -4, w, 4, wall.darkened(0.4))
	prop.add_rect(-5, -17, 10, 17, PALETTE["door"])
	prop.add_rect(3, -8, 1, 2, PALETTE["gold"])
	_draw_blob(prop, 0, -12, 3, 3, PALETTE["fir"])
	prop.add_rect(-1, -10, 3, 2, PALETTE["red"])
	prop.add_rect(-8, -21, 16, 3, PALETTE["wood_d"])
	prop.add_rect(-8, -22, 16, 2, PALETTE["snow_l"])
	for sx in [-int(w / 2.0) + 9, int(w / 2.0) - 19]:
		prop.add_rect(sx - 1, -23, 12, 12, PALETTE["frame"])
		prop.add_emissive(sx, -22, 4, 4, PALETTE["win"])
		prop.add_emissive(sx + 6, -22, 4, 4, PALETTE["win"])
		prop.add_emissive(sx, -16, 4, 4, PALETTE["win"])
		prop.add_emissive(sx + 6, -16, 4, 4, PALETTE["win"])
		prop.add_rect(sx - 2, -11, 14, 2, PALETTE["snow_l"])
		_add_light(_ysort, Vector2(x + sx + 5, y - 17), 0.8, PALETTE["warm"], 0.25)
	for i in range(rh):
		var inset := int(8.0 * (1.0 - float(i) / float(rh)))
		var yy := -h - rh + i
		var col: Color = roof if i % 4 != 3 else roof.darkened(0.25)
		prop.add_rect(-int(rw / 2.0) + inset, yy, rw - inset * 2, 1, col)
		if i < 5:
			prop.add_rect(-int(rw / 2.0) + inset, yy, rw - inset * 2, 1, PALETTE["snow_l"])
	for k in range(-int(rw / 2.0) + 3, int(rw / 2.0) - 3, 5):
		prop.add_rect(k, -h, 1, 2 + _rng.randi_range(0, 2), PALETTE["ice_l"])
	for k in range(-int(w / 2.0) + 4, int(w / 2.0) - 3, 8):
		prop.add_dot(k, -h + 3)
	_register_depth_prop(prop, x, y, 0.0, float(w))
	return prop


func _make_lamp(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 5)
	prop.add_rect(-1, -22, 2, 22, PALETTE["iron"])
	prop.add_rect(-3, -2, 6, 2, PALETTE["iron"])
	prop.add_rect(-4, -30, 8, 8, PALETTE["iron"])
	prop.add_emissive(-3, -29, 6, 6, PALETTE["yellow"])
	prop.add_rect(-5, -33, 10, 3, PALETTE["snow_l"])
	var light := _add_light(_ysort, Vector2(x, y - 26), 1.3, PALETTE["warm"], 0.3)
	_flicker_light(light, 0.24, 0.36)
	_register_depth_prop(prop, x, y)
	return prop


func _make_snowman(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 10)
	_draw_blob(prop, 0, -6, 9, 7, PALETTE["snow_d"])
	_draw_blob(prop, -1, -7, 8, 6, PALETTE["snow_l"])
	_draw_blob(prop, 0, -16, 6, 5, PALETTE["snow_d"])
	_draw_blob(prop, -1, -17, 5, 4, PALETTE["snow_l"])
	_draw_blob(prop, 0, -24, 5, 5, PALETTE["snow_d"])
	_draw_blob(prop, -1, -25, 4, 4, PALETTE["snow_l"])
	prop.add_rect(-2, -25, 1, 1, PALETTE["coal"])
	prop.add_rect(2, -25, 1, 1, PALETTE["coal"])
	prop.add_rect(0, -23, 4, 1, PALETTE["orange"])
	prop.add_rect(-5, -19, 10, 2, PALETTE["red"])
	prop.add_rect(2, -17, 2, 4, PALETTE["red"])
	prop.add_rect(-4, -30, 8, 1, PALETTE["coal"])
	prop.add_rect(-3, -34, 6, 4, PALETTE["coal"])
	prop.add_rect(0, -15, 1, 1, PALETTE["coal"])
	prop.add_rect(0, -12, 1, 1, PALETTE["coal"])
	prop.add_rect(-12, -18, 5, 1, PALETTE["trunk"])
	prop.add_rect(7, -19, 5, 1, PALETTE["trunk"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_gift(x: int, y: int, col: Color) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 7)
	prop.add_rect(-5, -8, 10, 8, col)
	prop.add_rect(-5, -8, 10, 2, col.lightened(0.2))
	prop.add_rect(-1, -8, 2, 8, PALETTE["gold"])
	prop.add_rect(-5, -5, 10, 2, PALETTE["gold"])
	prop.add_rect(-3, -11, 3, 3, PALETTE["gold"])
	prop.add_rect(1, -11, 3, 3, PALETTE["gold"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_bench(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 13)
	prop.add_rect(-11, -13, 22, 2, PALETTE["snow_l"])
	prop.add_rect(-11, -11, 22, 3, PALETTE["wood"])
	prop.add_rect(-11, -7, 22, 4, PALETTE["wood"])
	prop.add_rect(-9, -8, 18, 1, PALETTE["snow_l"])
	prop.add_rect(-10, -3, 2, 3, PALETTE["wood_d"])
	prop.add_rect(8, -3, 2, 3, PALETTE["wood_d"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_stump(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 9)
	prop.add_rect(-6, -9, 12, 9, PALETTE["trunk"])
	prop.add_rect(-6, -12, 12, 4, PALETTE["wood"])
	prop.add_rect(-3, -11, 6, 1, PALETTE["wood_d"])
	prop.add_rect(-7, -14, 14, 3, PALETTE["snow_l"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_rock(x: int, y: int, s: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, s + 3)
	_draw_blob(prop, 0, -int(s / 2.0), s, int(s / 2.0) + 1, PALETTE["rock_d"])
	_draw_blob(prop, -1, -int(s / 2.0) - 1, s - 1, int(s / 2.0), PALETTE["rock"])
	_draw_blob(prop, -1, -s, s - 2, 2, PALETTE["snow_l"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_campfire(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 14, 4)
	for k in range(8):
		var ang := k * TAU / 8.0
		prop.add_rect(int(cos(ang) * 10.0) - 1, int(sin(ang) * 5.0) - 2, 3, 3, PALETTE["rock"])
	prop.add_rect(-7, -4, 14, 3, PALETTE["trunk"])
	prop.add_rect(-5, -7, 10, 3, PALETTE["wood_d"])
	prop.add_flame(0, -4, -13, 8, 9, PALETTE["orange"])
	prop.add_flame(0, -2, -18, 4, 6, PALETTE["orange"])
	prop.add_flame(0, -2, -11, 4, 7, PALETTE["yellow"])
	prop.add_flame(1, -5, -12, 10, 8, PALETTE["orange"])
	prop.add_flame(1, -1, -19, 3, 8, PALETTE["orange"])
	prop.add_flame(1, -3, -10, 6, 6, PALETTE["yellow"])
	var light := _add_light(_ysort, Vector2(x, y - 10), 2.0, Color("ff8a3c"), 0.4)
	_flicker_light(light, 0.3, 0.48)
	_fire_layer = prop
	_register_depth_prop(prop, x, y)
	_attach_campfire_warmth(prop, 42.0, 1.2, 1)
	return prop


func _attach_campfire_warmth(
	prop: RectCanvas,
	warm_radius: float = 42.0,
	warm_interval: float = 1.2,
	heal_amount: int = 1
) -> void:
	if prop == null:
		return

	var warm_area := Area2D.new()
	warm_area.name = "CampfireWarmthZone"
	warm_area.position = Vector2(0.0, -4.0)
	warm_area.monitoring = true
	warm_area.monitorable = false

	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = warm_radius
	shape_node.shape = circle
	warm_area.add_child(shape_node)

	var warm_timer := Timer.new()
	warm_timer.name = "WarmthTimer"
	warm_timer.wait_time = warm_interval
	warm_timer.autostart = false
	warm_area.add_child(warm_timer)

	warm_area.body_entered.connect(func(body: Node) -> void:
		if body != null and body.is_in_group("player"):
			if body.has_method("warm_up"):
				body.call("warm_up", heal_amount)
			warm_timer.start()
	)

	warm_area.body_exited.connect(func(body: Node) -> void:
		if body != null and body.is_in_group("player"):
			var has_other_player := false
			for overlapping in warm_area.get_overlapping_bodies():
				if overlapping != body and overlapping != null and overlapping.is_in_group("player"):
					has_other_player = true
					break
			if not has_other_player:
				warm_timer.stop()
	)

	warm_timer.timeout.connect(func() -> void:
		var warmed_any := false
		for body in warm_area.get_overlapping_bodies():
			if body != null and body.is_in_group("player") and body.has_method("warm_up"):
				body.call("warm_up", heal_amount)
				warmed_any = true
		if not warmed_any:
			warm_timer.stop()
	)

	prop.add_child(warm_area)


func _make_garland(x0: int, x1: int, y: int, h: int, sag: int) -> RectCanvas:
	var prop := _make_prop(int((x0 + x1) / 2.0), y)
	var half := int((x1 - x0) / 2.0)
	for k in range(-half + 3, half - 2, 6):
		prop.add_dot(k - 1, -h + int(sag * (1.0 - pow(float(k) / float(half), 2))))
	return prop


func _make_stall(x: int, y: int, w: int, stripe_col: Color, gift_cols: Array[Color]) -> RectCanvas:
	if _is_on_path(x, y, w * 0.55, 14.0):
		return null
	var prop := _make_prop(x, y)
	_draw_shadow(prop, int(w / 2.0) + 4, 3)
	prop.add_rect(-int(w / 2.0), -28, 3, 28, PALETTE["wood_d"])
	prop.add_rect(int(w / 2.0) - 3, -28, 3, 28, PALETTE["wood_d"])
	prop.add_rect(-int(w / 2.0) + 3, -26, w - 6, 16, PALETTE["wood_d"].darkened(0.35))
	prop.add_emissive(-int(w / 2.0) + 5, -23, w - 10, 2, PALETTE["yellow"])
	prop.add_rect(-int(w / 2.0), -10, w, 10, PALETTE["wood"])
	prop.add_rect(-int(w / 2.0), -8, w, 1, PALETTE["wood_d"])
	prop.add_rect(-int(w / 2.0) - 1, -13, w + 2, 3, PALETTE["wood_d"])
	prop.add_rect(-int(w / 2.0) - 1, -14, w + 2, 1, PALETTE["snow_l"])
	for k in range(-int(w / 2.0) + 5, int(w / 2.0) - 6, 9):
		prop.add_rect(k, -18, 5, 5, gift_cols[_rng.randi() % gift_cols.size()])
		prop.add_rect(k + 2, -18, 1, 5, PALETTE["gold"])
	var count := int((w + 6) / 4.0)
	for i in range(count):
		var col: Color = stripe_col if i % 2 == 0 else PALETTE["white"]
		prop.add_rect(-int(w / 2.0) - 3 + i * 4, -36, 4, 9, col)
		prop.add_rect(-int(w / 2.0) - 3 + i * 4, -27, 4, 2, col)
	prop.add_rect(-int(w / 2.0) - 3, -39, w + 6, 4, PALETTE["snow_l"])
	for k in range(-int(w / 2.0) + 2, int(w / 2.0) - 1, 8):
		prop.add_dot(k, -26)
	_add_light(_ysort, Vector2(x, y - 18), 0.9, PALETTE["warm"], 0.25)
	_register_depth_prop(prop, x, y, 0.0, float(w))
	return prop


func _make_candy_lamp(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 5)
	for k in range(6):
		prop.add_rect(-1, -4 - k * 4, 2, 4, PALETTE["red"] if k % 2 == 0 else PALETTE["white"])
	prop.add_rect(-1, -28, 2, 4, PALETTE["white"])
	prop.add_rect(-1, -30, 8, 2, PALETTE["red"])
	prop.add_rect(6, -28, 2, 3, PALETTE["white"])
	prop.add_rect(3, -25, 8, 8, PALETTE["iron"])
	prop.add_emissive(4, -24, 6, 6, PALETTE["yellow"])
	prop.add_rect(2, -27, 10, 2, PALETTE["snow_l"])
	var light := _add_light(_ysort, Vector2(x + 7, y - 21), 1.3, PALETTE["warm"], 0.3)
	_flicker_light(light, 0.24, 0.36)
	_register_depth_prop(prop, x, y)
	return prop


func _make_mailbox(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 7)
	prop.add_rect(-1, -14, 3, 14, PALETTE["wood_d"])
	prop.add_rect(-6, -24, 13, 10, PALETTE["red"])
	prop.add_rect(-6, -24, 13, 2, PALETTE["red"].lightened(0.2))
	prop.add_rect(-6, -26, 13, 2, PALETTE["snow_l"])
	prop.add_rect(-2, -21, 5, 1, PALETTE["coal"])
	prop.add_rect(7, -30, 2, 10, PALETTE["gold"])
	prop.add_rect(9, -30, 3, 3, PALETTE["gold"])
	_register_depth_prop(prop, x, y)
	return prop


func _make_sleigh(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 22, 5)
	prop.add_rect(-18, -3, 36, 2, PALETTE["iron"])
	prop.add_rect(16, -7, 3, 5, PALETTE["iron"])
	prop.add_rect(18, -10, 2, 4, PALETTE["iron"])
	prop.add_rect(-16, -9, 3, 6, PALETTE["wood_d"])
	prop.add_rect(12, -9, 3, 6, PALETTE["wood_d"])
	prop.add_rect(-17, -13, 34, 6, PALETTE["red"])
	prop.add_rect(-17, -8, 34, 1, PALETTE["gold"])
	prop.add_rect(14, -18, 5, 6, PALETTE["red"])
	prop.add_rect(-19, -20, 4, 12, PALETTE["red"].darkened(0.3))
	prop.add_rect(-10, -20, 8, 8, PALETTE["blue"])
	prop.add_rect(-8, -20, 2, 8, PALETTE["gold"])
	prop.add_rect(-2, -18, 8, 6, PALETTE["green"])
	prop.add_rect(0, -18, 2, 6, PALETTE["gold"])
	_draw_blob(prop, 8, -16, 5, 5, PALETTE["sack"])
	prop.add_rect(7, -22, 3, 2, PALETTE["red"])
	prop.add_rect(-10, -21, 16, 1, PALETTE["snow_l"])
	prop.add_dot(-14, -14)
	prop.add_dot(10, -12)
	_register_depth_prop(prop, x, y)
	_add_collider(prop, 36.0, 9.0, -3.0)
	return prop


func _make_reindeer(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	_draw_shadow(prop, 17, 4)
	for k in [-11, -6, 6, 11]:
		prop.add_rect(k, -9, 3, 9, PALETTE["deer_d"])
		prop.add_rect(k, -1, 3, 1, PALETTE["coal"])
	prop.add_rect(-14, -18, 28, 10, PALETTE["deer"])
	prop.add_rect(-11, -10, 22, 2, PALETTE["deer_l"])
	prop.add_rect(-17, -17, 4, 3, PALETTE["white"])
	prop.add_rect(9, -25, 5, 10, PALETTE["deer"])
	prop.add_rect(12, -29, 8, 7, PALETTE["deer"])
	prop.add_rect(18, -27, 4, 4, PALETTE["deer_l"])
	prop.add_rect(21, -27, 2, 2, PALETTE["red"])
	prop.add_rect(16, -28, 1, 1, PALETTE["coal"])
	prop.add_rect(13, -35, 1, 7, PALETTE["wood_d"])
	prop.add_rect(11, -35, 3, 1, PALETTE["wood_d"])
	prop.add_rect(16, -34, 1, 6, PALETTE["wood_d"])
	prop.add_rect(16, -34, 3, 1, PALETTE["wood_d"])
	prop.add_rect(5, -18, 2, 10, PALETTE["red"])
	prop.add_rect(5, -9, 2, 2, PALETTE["gold"])
	prop.add_dot(-6, -19)
	prop.add_dot(0, -19)
	_register_depth_prop(prop, x, y)
	_add_collider(prop, 28.0, 9.0, -3.0)
	return prop


func _make_workshop(x: int, y: int) -> RectCanvas:
	var prop := _make_prop(x, y)
	var w := 140
	var h := 30
	var rh := 18
	var rw := w + 12
	_draw_shadow(prop, int(w / 2.0) + 2, 3)
	for cx in [-46, 34]:
		prop.add_rect(cx, -h - rh - 8, 10, 16, PALETTE["brick"])
		prop.add_rect(cx - 1, -h - rh - 10, 12, 3, PALETTE["snow_l"])
	prop.add_rect(-int(w / 2.0), -h, w, h, PALETTE["log"])
	for k in range(-h + 5, -4, 5):
		prop.add_rect(-int(w / 2.0), k, w, 1, PALETTE["log"].darkened(0.3))
	prop.add_rect(-int(w / 2.0), -4, w, 4, PALETTE["log"].darkened(0.45))
	prop.add_rect(-8, -22, 16, 22, PALETTE["door"])
	prop.add_rect(0, -22, 1, 22, PALETTE["frame"])
	prop.add_rect(-3, -9, 1, 2, PALETTE["gold"])
	prop.add_rect(2, -9, 1, 2, PALETTE["gold"])
	_draw_blob(prop, 0, -14, 7, 7, PALETTE["fir"])
	_draw_blob(prop, 0, -14, 3, 3, PALETTE["door"])
	prop.add_rect(-3, -8, 6, 3, PALETTE["red"])
	prop.add_rect(-12, -26, 24, 3, PALETTE["wood_d"])
	prop.add_rect(-12, -27, 24, 2, PALETTE["snow_l"])
	for sx in [-58, -36, 26, 48]:
		prop.add_rect(sx - 1, -26, 12, 12, PALETTE["frame"])
		prop.add_emissive(sx, -25, 4, 4, PALETTE["win"])
		prop.add_emissive(sx + 6, -25, 4, 4, PALETTE["win"])
		prop.add_emissive(sx, -19, 4, 4, PALETTE["win"])
		prop.add_emissive(sx + 6, -19, 4, 4, PALETTE["win"])
		prop.add_rect(sx - 2, -14, 14, 2, PALETTE["snow_l"])
		_add_light(_ysort, Vector2(x + sx + 5, y - 20), 0.8, PALETTE["warm"], 0.25)
	for i in range(rh):
		var inset := int(10.0 * (1.0 - float(i) / float(rh)))
		var yy := -h - rh + i
		var col: Color = PALETTE["roof4"] if i % 4 != 3 else PALETTE["roof4"].darkened(0.25)
		prop.add_rect(-int(rw / 2.0) + inset, yy, rw - inset * 2, 1, col)
		if i < 6:
			prop.add_rect(-int(rw / 2.0) + inset, yy, rw - inset * 2, 1, PALETTE["snow_l"])
	for k in range(-int(rw / 2.0) + 3, int(rw / 2.0) - 3, 5):
		prop.add_rect(k, -h, 1, 2 + _rng.randi_range(0, 2), PALETTE["ice_l"])
	for k in range(-int(w / 2.0) + 4, int(w / 2.0) - 3, 8):
		prop.add_dot(k, -h + 3)
	prop.add_emissive(-1, -h - 9, 3, 7, PALETTE["gold"])
	prop.add_emissive(-3, -h - 7, 7, 3, PALETTE["gold"])
	prop.add_emissive(-1, -h - 7, 3, 3, PALETTE["yellow"])
	_add_light(_ysort, Vector2(x, y - 12), 1.1, PALETTE["warm"], 0.25)
	_register_depth_prop(prop, x, y, 0.0, float(w))
	return prop


func _scatter_prop(x: int, y: int, kind: int, mode: int) -> void:
	if _is_on_path(x, y, 16.0, 12.0):
		return
	var roll := _rng.randf()
	var thresholds: Array[float] = [0.45, 0.7, 0.35, 0.6]
	var pf: float = thresholds[kind]
	if mode == 2:
		_make_bush(x, y, _rng.randi_range(5, 7))
	elif roll < pf:
		if mode == 1:
			_make_fir(x, y, 2, _rng.randi_range(18, 24), _rng.randf() < 0.6)
		else:
			_make_fir(x, y, _rng.randi_range(2, 3), _rng.randi_range(24, 32), _rng.randf() < 0.6)
	elif roll < pf + 0.25:
		_make_bush(x, y, _rng.randi_range(6, 9))
	else:
		if mode == 1:
			_make_bush(x, y, 7)
		else:
			_make_tree(x, y)


func _fill_bottom_edge(kind: int, leave_center_gap: bool = false) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var x := 10
	while x < rw - 4:
		if not leave_center_gap or abs(x - 240) > 34:
			_scatter_prop(x, 240 + _rng.randi_range(0, 6), kind, 1)
		x += _rng.randi_range(22, 30)
	x = 4
	while x < rw:
		if not leave_center_gap or abs(x - 240) > 34:
			_scatter_prop(x, 256 + _rng.randi_range(0, 10), kind, 0)
		x += _rng.randi_range(22, 32)


func _fill_side_edge(x_pos: int, has_door: bool, kind: int) -> void:
	var y := 82
	while y < 258:
		var yy := y + _rng.randi_range(-3, 3)
		var mode := 0
		var allowed := true
		if has_door:
			if yy > 96 and yy < DOOR_BOTTOM + 24:
				allowed = false
			elif yy >= DOOR_BOTTOM + 24 and yy < DOOR_BOTTOM + 52:
				mode = 2
		if allowed:
			_scatter_prop(x_pos + _rng.randi_range(-4, 4), yy, kind, mode)
		y += _rng.randi_range(20, 26)


func _fill_outer_top_strip(kind: int, skip_start: int = 210, skip_end: int = 270) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var x := -14
	while x <= rw + 14:
		if x < skip_start or x > skip_end:
			if kind == 1:
				if _rng.randf() < 0.72:
					_make_fir(x, 14 + _rng.randi_range(0, 6), 3, _rng.randi_range(22, 28), false)
				else:
					_make_tree(x, 18 + _rng.randi_range(0, 5))
			else:
				if _rng.randf() < 0.65:
					_make_fir(x, 16 + _rng.randi_range(0, 6), 2, _rng.randi_range(20, 26), false)
				else:
					_make_bush(x, 24 + _rng.randi_range(0, 4), 6)
		x += _rng.randi_range(15, 22)


func _fill_forest_top(skip_start: int, skip_end: int, has_top_exit: bool) -> void:
	var rw := int(BASE_ROOM_SIZE.x)

	var x := -14
	while x <= rw + 14:
		var blocked_by_exit: bool = has_top_exit and abs(x - 240) < 36
		if not blocked_by_exit and (x < skip_start - 18 or x > skip_end + 18):
			if _rng.randf() < 0.72:
				_make_fir(x, 14 + _rng.randi_range(0, 6), 3, _rng.randi_range(22, 28), false)
			else:
				_make_tree(x, 18 + _rng.randi_range(0, 5))
		x += _rng.randi_range(13, 18)

	x = -8
	while x <= rw + 8:
		var blocked_by_exit: bool = has_top_exit and abs(x - 240) < 36
		if not blocked_by_exit and (x < skip_start - 12 or x > skip_end + 12):
			_make_fir(x, 34 + _rng.randi_range(0, 5), 3, _rng.randi_range(24, 30), _rng.randf() < 0.25)
		x += _rng.randi_range(14, 19)

	x = -4
	while x <= rw + 4:
		var blocked_by_exit: bool = has_top_exit and abs(x - 240) < 36
		if not blocked_by_exit and (x < skip_start or x > skip_end):
			_make_fir(x, 55 + _rng.randi_range(0, 6), 3, _rng.randi_range(25, 32), _rng.randf() < 0.55)
		x += _rng.randi_range(16, 22)


func _build_square(parent: Node, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var has_top := _has_coord(coords + Vector2i(0, -1))
	var has_bottom := _has_coord(coords + Vector2i(0, 1))
	_fill_outer_top_strip(0, 206, 274)
	_make_house(70, 60, 64, PALETTE["wall1"], PALETTE["roof1"])
	_make_house(170, 60, 64, PALETTE["wall2"], PALETTE["roof2"])
	_make_house(310, 60, 64, PALETTE["wall3"], PALETTE["roof3"])
	_make_house(408, 60, 56, PALETTE["wall4"], PALETTE["roof1"])
	_make_fir(16, 60, 3, 26, true)
	_make_fir(122, 62, 2, 22, true)
	_make_bush(358, 60, 7)
	_make_fir(462, 60, 3, 26, true)
	_make_fir(240, 152, 4, 40, true, true)
	_make_gift(216, 158, PALETTE["red"])
	_make_gift(264, 160, PALETTE["blue"])
	_make_gift(250, 166, PALETTE["green"])
	_make_snowman(100, 192)
	_make_bench(155, 214)
	_make_bench(325, 214)
	_make_lamp(64, 100)
	_make_lamp(416, 100)
	_make_lamp(64, 216)
	_make_lamp(416, 216)
	_fill_bottom_edge(0, has_bottom)
	_fill_side_edge(24, _has_coord(coords + Vector2i(-1, 0)), 0)
	_fill_side_edge(rw - 24, _has_coord(coords + Vector2i(1, 0)), 0)
	if not has_top:
		_make_house(240, 60, 64, PALETTE["wall2"], PALETTE["roof3"])
	_add_light(parent, Vector2(240, 140), 2.0, PALETTE["warm"], 0.2)


func _build_forest(parent: Node, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var has_top := _has_coord(coords + Vector2i(0, -1))
	var has_bottom := _has_coord(coords + Vector2i(0, 1))
	_fill_forest_top(362, 446, has_top)
	_make_house(404, 60, 56, PALETTE["wall1"], PALETTE["roof3"])
	_make_bush(358, 60, 7)
	_make_campfire(190, 152)
	_make_stump(158, 170)
	_make_stump(224, 172)
	_make_gift(250, 178, PALETTE["green"])
	_make_fir(96, 120, 3, 30, true, true)
	_make_fir(404, 206, 3, 32, true, true)
	_make_fir(288, 112, 2, 22, true)
	_make_rock(270, 200, 7)
	_make_rock(392, 100, 6)
	_make_rock(80, 200, 6)
	_make_lamp(66, 100)
	_make_lamp(416, 100)
	_make_lamp(64, 216)
	_fill_bottom_edge(1, has_bottom)
	_fill_side_edge(24, _has_coord(coords + Vector2i(-1, 0)), 1)
	_fill_side_edge(rw - 24, _has_coord(coords + Vector2i(1, 0)), 1)
	_add_light(parent, Vector2(240, 145), 1.8, Color("6c8cff"), 0.16)


func _build_rink(parent: Node, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var has_bottom := _has_coord(coords + Vector2i(0, 1))
	_fill_outer_top_strip(2, 206, 274)
	var stall_positions: Array[int] = [66, 134, 202, 278, 346, 414]
	var stripes: Array[Color] = [PALETTE["awn_g"], PALETTE["awn_b"]]
	var gift_cols: Array[Color] = [PALETTE["blue"], PALETTE["green"], PALETTE["gold"]]
	for k in range(stall_positions.size()):
		_make_stall(stall_positions[k], 60, 48, stripes[k % stripes.size()], gift_cols)
	_make_fir(16, 62, 3, 24, true)
	_make_fir(462, 60, 3, 26, true)
	_make_lamp(132, 98)
	_make_lamp(348, 98)
	_make_lamp(132, 196)
	_make_lamp(348, 196)
	_make_garland(132, 348, 98, 28, 6)
	_make_garland(132, 348, 196, 28, 6)
	_make_fir(84, 112, 3, 30, true, true)
	_make_fir(398, 112, 3, 30, true, true)
	_make_bench(104, 208)
	_make_bench(376, 208)
	_make_snowman(60, 206)
	_make_snowman(420, 206)
	_fill_bottom_edge(2, has_bottom)
	_fill_side_edge(24, _has_coord(coords + Vector2i(-1, 0)), 2)
	_fill_side_edge(rw - 24, _has_coord(coords + Vector2i(1, 0)), 2)
	_add_light(parent, Vector2(240, 144), 2.1, Color("9bd0ff"), 0.2)


func _build_workshop(parent: Node, coords: Vector2i) -> void:
	var rw := int(BASE_ROOM_SIZE.x)
	var has_bottom := _has_coord(coords + Vector2i(0, 1))
	_fill_outer_top_strip(3, 165, 315)
	_ground.add_rect(208, 60, 64, 10, PALETTE["wood"])
	for k in range(0, 64, 8):
		_ground.add_rect(208 + k, 60, 1, 10, PALETTE["wood_d"])
	_make_workshop(240, 60)
	_make_fir(16, 60, 3, 26, true)
	_make_fir(60, 60, 3, 28, true)
	_make_bush(86, 60, 6)
	_make_fir(112, 62, 2, 22, true)
	_make_bush(150, 60, 7)
	_make_bush(330, 60, 7)
	_make_fir(368, 62, 2, 22, true)
	_make_fir(420, 60, 3, 28, true)
	_make_fir(462, 60, 3, 26, true)
	_make_mailbox(196, 98)
	_make_sleigh(112, 206)
	_make_reindeer(158, 206)
	_make_reindeer(198, 206)
	_make_gift(304, 192, PALETTE["red"])
	_make_gift(322, 196, PALETTE["blue"])
	_make_gift(340, 192, PALETTE["green"])
	_make_gift(313, 183, PALETTE["orange"])
	_make_gift(331, 185, PALETTE["red"])
	_make_fir(384, 206, 3, 32, true, true)
	_make_candy_lamp(70, 104)
	_make_candy_lamp(410, 104)
	_make_candy_lamp(410, 216)
	_fill_bottom_edge(3, has_bottom)
	_fill_side_edge(24, _has_coord(coords + Vector2i(-1, 0)), 3)
	_fill_side_edge(rw - 24, _has_coord(coords + Vector2i(1, 0)), 3)
	_add_light(parent, Vector2(240, 130), 2.0, PALETTE["warm"], 0.2)


func _add_collider(prop: RectCanvas, width: float, height: float, offset_y: float = -3.0) -> void:
	if prop == null:
		return
	var body := StaticBody2D.new()
	body.position = Vector2(0.0, offset_y)
	var shape_node := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(width, height)
	shape_node.shape = rect_shape
	body.add_child(shape_node)
	prop.add_child(body)


func _register_depth_prop(prop: RectCanvas, base_x: float, base_y: float, crown_h: float = 0.0, crown_w: float = 0.0) -> void:
	_tracked_props.append({
		"node": prop,
		"base_x": base_x,
		"base_y": base_y,
		"crown_h": crown_h,
		"crown_w": crown_w,
	})

	var col_w := 18.0
	var col_h := 10.0
	var col_offset_y := -3.0

	if crown_w > 0.0 and crown_h > 0.0:
		col_w = maxf(12.0, crown_w * 0.75)
		col_h = 8.0
		col_offset_y = -2.0
	elif crown_w > 0.0:
		col_w = float(crown_w)
		col_h = 10.0
		col_offset_y = -4.0

	_add_collider(prop, col_w, col_h, col_offset_y)


class LightLayer extends Node2D:
	var emissives: Array = []
	var flame_frames: Array = [[], []]
	var dots: Array[Vector2] = []
	var phase: int = 0
	var colors: Array[Color] = [
		Color("ff5a5a"),
		Color("ffe066"),
		Color("6dff8a"),
		Color("6ab8ff"),
	]

	func _init() -> void:
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat

	func _draw() -> void:
		for q in emissives:
			draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
		for q in flame_frames[phase % 2]:
			draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
		for i in range(dots.size()):
			draw_rect(Rect2(dots[i].x, dots[i].y, 2, 2), colors[(i + phase) % colors.size()])


class RectCanvas extends Node2D:
	var rects: Array = []
	var glow: LightLayer = null

	func add_rect(x: int, y: int, w: int, h: int, col: Color) -> void:
		rects.append([x, y, w, h, col])

	func _ensure_glow() -> LightLayer:
		if glow == null:
			glow = LightLayer.new()
			add_child(glow)
		return glow

	func add_emissive(x: int, y: int, w: int, h: int, col: Color) -> void:
		_ensure_glow().emissives.append([x, y, w, h, col])

	func add_flame(frame_idx: int, x: int, y: int, w: int, h: int, col: Color) -> void:
		_ensure_glow().flame_frames[frame_idx].append([x, y, w, h, col])

	func add_dot(x: int, y: int) -> void:
		_ensure_glow().dots.append(Vector2(x, y))

	func _draw() -> void:
		for q in rects:
			draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
