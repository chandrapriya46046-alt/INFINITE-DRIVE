extends Node3D
# Kinematic driving model with body roll/pitch and guardrail contact.
const U = preload("res://scripts/util.gd")
const World = preload("res://scripts/world.gd")
var speed := 0.0
var top := 50.0
var power := 9.0
var steer := 0.0
var body := Node3D.new()
var cockpit := Node3D.new()
var wheel := Node3D.new()
var dial := Label3D.new()
var spinners: Array = []
var paint := U.mat(Color(0.45, 0.47, 0.5), 0.3)

func _ready() -> void:
	paint.metallic = 0.6
	add_child(body)
	add_child(cockpit)
	var glass := U.mat(Color(0.05, 0.08, 0.11), 0.1)
	_extrude([Vector2(-2.3, 0.35), Vector2(-2.3, 0.72), Vector2(-1.9, 0.86), Vector2(-0.9, 0.98), Vector2(1.6, 1.02), Vector2(2.25, 0.95), Vector2(2.3, 0.4)], 1.8, paint)
	_extrude([Vector2(-0.95, 0.97), Vector2(-0.25, 1.42), Vector2(0.75, 1.45), Vector2(1.75, 1.0)], 1.6, glass)
	U.part(body, U.box(Vector3(1.5, 0.06, 1.0)), paint, Vector3(0, 1.47, 0.25))
	for x in [-0.62, 0.62]:
		U.part(body, U.box(Vector3(0.45, 0.14, 0.08)), U.mat(Color(1, 0.97, 0.8), 0.2, true), Vector3(x, 0.68, -2.3))
		U.part(body, U.box(Vector3(0.45, 0.14, 0.08)), U.mat(Color(0.8, 0.02, 0.02), 0.2, true), Vector3(x, 0.82, 2.29))
	for x in [-0.88, 0.88]:
		for z in [-1.45, 1.45]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.36, z)
			add_child(w)
			U.part(w, U.cyl(0.36, 0.36, 0.26, 18), U.mat(Color(0.03, 0.03, 0.03)), Vector3.ZERO, Vector3(0, 0, PI / 2))
			for a in [0.0, PI / 2]:
				U.part(w, U.box(Vector3(0.28, 0.42, 0.07)), U.mat(Color(0.7, 0.7, 0.73), 0.3), Vector3.ZERO, Vector3(a, 0, 0))
			spinners.append(w)
	_interior()

func _extrude(pts: Array, width: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	var h := width / 2.0
	for x in [-h, h]:
		for k in tris:
			st.add_vertex(Vector3(x, pts[k].y, pts[k].x))
	for k in pts.size():
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % pts.size()]
		var q := [Vector3(-h, a.y, a.x), Vector3(h, a.y, a.x), Vector3(h, b.y, b.x), Vector3(-h, b.y, b.x)]
		for j in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[j])
	st.generate_normals()
	var mm: StandardMaterial3D = m
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	U.part(body, st.commit(), m, Vector3.ZERO)

func _interior() -> void:
	var dark := U.mat(Color(0.07, 0.07, 0.08))
	var skin := U.mat(Color(0.65, 0.45, 0.33))
	U.part(cockpit, U.box(Vector3(1.75, 0.3, 0.45)), dark, Vector3(0, 0.88, -0.75))
	U.part(cockpit, U.box(Vector3(1.75, 0.08, 1.4)), dark, Vector3(0, 1.66, 0.3))
	U.part(cockpit, U.box(Vector3(1.7, 0.04, 1.2)), paint, Vector3(0, 0.82, -1.6))
	for x in [-0.85, 0.85]:
		U.part(cockpit, U.box(Vector3(0.07, 0.85, 0.07)), dark, Vector3(x, 1.3, -0.65), Vector3(0.6, 0, 0))
		U.part(cockpit, U.box(Vector3(0.1, 0.45, 2.0)), dark, Vector3(x, 0.8, 0.2))
	for x in [-0.42, 0.42]:
		U.part(cockpit, U.box(Vector3(0.55, 0.8, 0.15)), dark, Vector3(x, 0.85, 0.65), Vector3(0.15, 0, 0))
	wheel.position = Vector3(-0.4, 0.97, -0.45)
	cockpit.add_child(wheel)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.21
	U.part(wheel, ring, dark, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	U.part(wheel, U.box(Vector3(0.36, 0.045, 0.03)), dark, Vector3.ZERO)
	for x in [-0.19, 0.19]:
		U.part(wheel, U.box(Vector3(0.08, 0.1, 0.08)), skin, Vector3(x, 0.02, 0.02))
		U.part(wheel, U.box(Vector3(0.08, 0.08, 0.34)), dark, Vector3(x * 1.2, -0.02, 0.2))
	dial.position = Vector3(-0.4, 1.08, -0.6)
	dial.pixel_size = 0.0014
	dial.font_size = 48
	cockpit.add_child(dial)

func reset() -> void:
	position = Vector3(World.cx(0) + 2.8, 0, 0)
	rotation = Vector3(0, atan(World.slope(0)), 0)
	speed = 0.0
	steer = 0.0

func drive(delta: float, gas: bool, brake: bool, turn: float) -> void:
	if gas:
		speed += power * (1.0 - speed / top) * delta
	if brake:
		speed -= 18.0 * delta
	speed = max(speed - (0.4 + speed * speed * 0.0006) * delta, 0.0)
	steer = move_toward(steer, turn, 3.5 * delta)
	var road_yaw := atan(World.slope(position.z))
	rotation.y += steer * min(speed / 8.0, 1.0) * 1.3 / (1.0 + speed / 35.0) * delta
	rotation.y = road_yaw + clamp(wrapf(rotation.y - road_yaw, -PI, PI), -1.3, 1.3)
	position += Vector3(-sin(rotation.y), 0, -cos(rotation.y)) * speed * delta
	var off := position.x - World.cx(position.z)
	if abs(off) > 5.6:
		position.x = World.cx(position.z) + clamp(off, -5.6, 5.6)
		rotation.y = lerp_angle(rotation.y, atan(World.slope(position.z)), 5.0 * delta)
		speed *= 1.0 - 1.2 * delta
	body.rotation.z = lerp(body.rotation.z, -steer * speed * 0.0012, 6.0 * delta)
	body.rotation.x = lerp(body.rotation.x, -0.025 if brake and speed > 1.0 else (0.012 if gas else 0.0), 5.0 * delta)
	for w in spinners:
		w.rotate_x(-speed * delta / 0.36)
	wheel.rotation.z = steer * 1.6
	dial.text = "%d km/h" % int(speed * 3.6)
