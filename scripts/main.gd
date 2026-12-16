extends Node3D
const U = preload("res://scripts/util.gd")
const World = preload("res://scripts/world.gd")
const Car = preload("res://scripts/car.gd")
const Sound = preload("res://scripts/sound.gd")
# name, colour, top speed m/s, power, price
const CARS := [["Grey Sedan", Color(0.45, 0.47, 0.5), 50.0, 9.0, 0], ["Red Sport", Color(0.7, 0.05, 0.05), 62.0, 12.0, 150], ["Blue GT", Color(0.05, 0.2, 0.65), 75.0, 15.0, 400]]
var world := World.new()
var car := Car.new()
var sound := Sound.new()
var cam := Camera3D.new()
var ui := CanvasLayer.new()
var menu: Control
var hud: Label
var bar: HBoxContainer
var pads := {}
var touches := {}
var state := "menu"
var target := 0.0
var dist := 0.0
var min_z := 0.0
var mode := 2
var yaw := 0.0
var pitch := 0.3
var zoom := 7.5
var coins := 0
var owned := [0]
var chosen := 0
var volume := 0.8

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.67, 0.75, 0.82)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	for n in [world, car, cam, sound, ui]:
		add_child(n)
	cam.far = 600.0
	_load()
	for k in ["<", ">", "BRAKE", "GAS"]:
		var p := Button.new()
		p.text = k
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_font_size_override("font_size", 36)
		p.modulate.a = 0.7
		ui.add_child(p)
		pads[k] = p
	hud = Label.new()
	hud.position = Vector2(20, 14)
	hud.add_theme_font_size_override("font_size", 30)
	ui.add_child(hud)
	bar = HBoxContainer.new()
	ui.add_child(bar)
	_button(bar, "CAMERA", _next_cam)
	_button(bar, "MUSIC", func(): sound.music = not sound.music)
	_button(bar, "PAUSE", _pause)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_main_menu()

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var xs := [20.0, 200.0, s.x - 380.0, s.x - 200.0]
	var i := 0
	for p in pads.values():
		p.position = Vector2(xs[i], s.y - 180)
		p.size = Vector2(160, 150)
		i += 1
	bar.position = Vector2(s.x - 420, 14)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(130, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func(): sound.click = 0.05)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _panel(title: String, items: Array) -> VBoxContainer:
	if menu:
		menu.queue_free()
	menu = CenterContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var p := PanelContainer.new()
	menu.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 420
	p.add_child(v)
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 34)
	v.add_child(l)
	for it in items:
		_button(v, it[0], it[1])
	return v

func _main_menu() -> void:
	state = "menu"
	car.reset()
	_apply_car()
	_panel("INFINITE DRIVE\nCoins: %d" % coins, [["Free Drive", _distances], ["Car Selection", _garage], ["Settings", _settings]])

func _distances() -> void:
	var items := []
	for km in [1, 2, 3]:
		items.append(["%d KM" % km, _start.bind(km * 1000.0)])
	items.append(["Endless Drive", _start.bind(0.0)])
	items.append(["Back", _main_menu])
	_panel("Choose distance", items)

func _garage() -> void:
	var items := []
	for i in CARS.size():
		var c = CARS[i]
		var tag: String = "selected" if i == chosen else ("owned" if i in owned else "%d coins" % c[4])
		items.append(["%s  -  %d km/h  (%s)" % [c[0], int(c[2] * 3.6), tag], _pick.bind(i)])
	items.append(["Back", _main_menu])
	_panel("Cars  |  Coins: %d" % coins, items)

func _pick(i: int) -> void:
	if not i in owned and coins >= CARS[i][4]:
		coins -= CARS[i][4]
		owned.append(i)
	if i in owned:
		chosen = i
		_apply_car()
		_save()
	_garage()

func _apply_car() -> void:
	car.paint.albedo_color = CARS[chosen][1]
	car.top = CARS[chosen][2]
	car.power = CARS[chosen][3]

func _settings() -> void:
	var v := _panel("Volume / Mute", [["Mute / Unmute", func(): AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))], ["Back", _main_menu]])
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = volume
	s.value_changed.connect(_set_volume)
	v.add_child(s)

func _set_volume(x: float) -> void:
	volume = x
	AudioServer.set_bus_volume_db(0, linear_to_db(x))
	_save()

func _start(meters: float) -> void:
	target = meters
	dist = 0.0
	min_z = 0.0
	car.reset()
	_resume()

func _resume() -> void:
	state = "drive"
	touches.clear()
	if menu:
		menu.queue_free()
		menu = null

func _pause() -> void:
	if state == "drive":
		state = "pause"
		_panel("Paused", [["Resume", _resume], ["Restart", _start.bind(target)], ["Main Menu", _quit_run]])

func _quit_run() -> void:
	_award()
	_main_menu()

func _award() -> void:
	coins += int(dist / 20.0)
	_save()

func _finish() -> void:
	state = "done"
	_award()
	_panel("FINISH!\nDistance: %.2f km\n+%d coins" % [dist / 1000.0, int(dist / 20.0)], [["Restart", _start.bind(target)], ["Main Menu", _main_menu]])

func _next_cam() -> void:
	mode = (mode + 1) % 3

func _save() -> void:
	var f := ConfigFile.new()
	for k in ["coins", "owned", "chosen", "volume"]:
		f.set_value("s", k, get(k))
	f.save("user://save.cfg")

func _load() -> void:
	var f := ConfigFile.new()
	if f.load("user://save.cfg") == OK:
		for k in ["coins", "owned", "chosen", "volume"]:
			set(k, f.get_value("s", k, get(k)))
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))

func _on_pad(pos: Vector2) -> bool:
	for p in pads.values():
		if p.get_global_rect().has_point(pos):
			return true
	return false

func _held(k: String) -> bool:
	for pos in touches.values():
		if pads[k].get_global_rect().has_point(pos):
			return true
	return false

func _orbit(rel: Vector2) -> void:
	yaw -= rel.x * 0.006
	pitch = clamp(pitch + rel.y * 0.004, 0.05, 1.3)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			# Second finger does not emulate the mouse, so handle top buttons here.
			if e.index > 0 and state == "drive":
				for b in bar.get_children():
					if b.get_global_rect().has_point(e.position):
						b.pressed.emit()
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		var old: Vector2 = touches.get(e.index, e.position)
		touches[e.index] = e.position
		if _on_pad(e.position):
			return
		var others := []
		for k in touches:
			if k != e.index and not _on_pad(touches[k]):
				others.append(touches[k])
		if others.is_empty():
			_orbit(e.relative)
		else:
			zoom = clamp(zoom - (e.position.distance_to(others[0]) - old.distance_to(others[0])) * 0.03, 4.0, 18.0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			if state == "pause":
				_resume()
			else:
				_pause()
		elif e.keycode == KEY_C:
			_next_cam()
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_orbit(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = max(zoom - 0.8, 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = min(zoom + 0.8, 18.0)

func _key(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func _process(delta: float) -> void:
	var driving := state == "drive"
	var gas := driving and (_key(KEY_W, KEY_UP) or _held("GAS"))
	var brake := driving and (_key(KEY_S, KEY_DOWN) or _held("BRAKE"))
	if driving:
		var turn := float(_key(KEY_A, KEY_LEFT) or _held("<")) - float(_key(KEY_D, KEY_RIGHT) or _held(">"))
		car.drive(delta, gas, brake, turn)
		if car.position.z < min_z:
			dist += (min_z - car.position.z) * sqrt(1.0 + pow(World.slope(car.position.z), 2))
			min_z = car.position.z
		if target > 0.0 and dist >= target:
			dist = target
			_finish()
	world.update_around(car.position.z)
	sound.rpm = fmod(car.speed, 16.0) / 16.0 * 0.7 + car.speed / 150.0
	sound.load_on = float(gas)
	sound.braking = brake and car.speed > 1.0
	for p in pads.values():
		p.visible = driving
	bar.visible = driving
	hud.visible = driving
	var goal: String = "ENDLESS" if target == 0.0 else "%d KM" % int(target / 1000.0)
	hud.text = "%d km/h\n%.2f km / %s" % [int(car.speed * 3.6), dist / 1000.0, goal]
	_camera(delta)

func _camera(delta: float) -> void:
	var shown: int = 2 if state == "menu" else mode
	car.visible = shown != 0
	car.body.visible = shown == 2
	car.cockpit.visible = shown == 1
	cam.fov = 70.0 if shown == 2 else 78.0
	cam.near = 0.05
	if shown == 2:
		var a := car.rotation.y + yaw
		var look := car.position + Vector3.UP
		var want := look + Vector3(sin(a) * cos(pitch), sin(pitch), cos(a) * cos(pitch)) * zoom
		cam.position = cam.position.lerp(want, 1.0 - exp(-12.0 * delta))
		cam.look_at(look)
	else:
		var offset := Vector3(0, 1.3, 0) if shown == 0 else Vector3(-0.4, 1.38, 0.15)
		cam.position = car.to_global(offset)
		cam.rotation = Vector3(-0.02 if shown == 0 else -0.12, car.rotation.y, 0)
