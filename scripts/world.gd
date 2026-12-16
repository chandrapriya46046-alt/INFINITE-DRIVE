extends Node3D
# Endless road: 100 m chunks built ahead of the car and freed behind it.
const U = preload("res://scripts/util.gd")
const LEN := 100.0
var chunks := {}
var road_mat: StandardMaterial3D
var rail_mat: StandardMaterial3D
var tree: ArrayMesh
var rock: SphereMesh
var peak: CylinderMesh

static func cx(z: float) -> float:
	return 30.0 * sin(z / 130.0) + 12.0 * sin(z / 47.0)

static func slope(z: float) -> float:
	return 30.0 / 130.0 * cos(z / 130.0) + 12.0 / 47.0 * cos(z / 47.0)

func _ready() -> void:
	road_mat = U.mat(Color.WHITE, 0.95)
	road_mat.vertex_color_use_as_albedo = true
	road_mat.vertex_color_is_srgb = true
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rail_mat = U.mat(Color(0.65, 0.68, 0.7), 0.35)
	rail_mat.metallic = 0.7
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tree = ArrayMesh.new()
	_add(tree, [[U.cyl(0.2, 0.35, 2.5, 6), 1.25]], U.mat(Color(0.3, 0.2, 0.12)))
	_add(tree, [[U.cyl(0.0, 2.2, 3.5, 8), 3.5], [U.cyl(0.0, 1.7, 3.0, 8), 5.2], [U.cyl(0.0, 1.1, 2.5, 8), 6.8]], U.mat(Color(0.08, 0.27, 0.12)))
	rock = SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 4
	peak = U.cyl(0.0, 70.0, 80.0, 9)

func _add(mesh: ArrayMesh, parts: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	for p in parts:
		st.append_from(p[0], 0, Transform3D(Basis(), Vector3(0, p[1], 0)))
	st.set_material(m)
	st.commit(mesh)

func _strip(st: SurfaceTool, z0: float, z1: float, a: float, b: float, ya: float, yb: float, c: Color) -> void:
	var p := [Vector3(cx(z0) + a, ya, z0), Vector3(cx(z0) + b, yb, z0), Vector3(cx(z1) + b, yb, z1), Vector3(cx(z1) + a, ya, z1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.add_vertex(p[i])

func update_around(z: float) -> void:
	var cur := int(floor(-z / LEN))
	for i in range(cur - 1, cur + 6):
		if not chunks.has(i):
			chunks[i] = _build(i)
	for i in chunks.keys():
		if i < cur - 1 or i > cur + 5:
			chunks[i].queue_free()
			chunks.erase(i)

func _build(i: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var st := SurfaceTool.new()
	var rail := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 20:
		var z0 := -i * LEN - s * 5.0
		var z1 := z0 - 5.0
		_strip(st, z0, z1, -150, 150, -0.05, -0.05, Color(0.17, 0.33, 0.12))
		_strip(st, z0, z1, -7, 7, -0.02, -0.02, Color(0.38, 0.32, 0.22))
		_strip(st, z0, z1, -6, 6, 0.0, 0.0, Color(0.16, 0.16, 0.18))
		for x in [-5.6, 5.6]:
			_strip(st, z0, z1, x - 0.08, x + 0.08, 0.01, 0.01, Color.WHITE)
		if s % 2 == 0:
			_strip(st, z0, z1, -0.08, 0.08, 0.01, 0.01, Color(0.95, 0.75, 0.15))
		for x in [-6.6, 6.6]:
			_strip(rail, z0, z1, x, x, 0.5, 0.85, Color.WHITE)
			U.part(root, U.box(Vector3(0.12, 0.8, 0.12)), rail_mat, Vector3(cx(z0) + x, 0.4, z0))
	U.part(root, st.commit(), road_mat, Vector3.ZERO)
	U.part(root, rail.commit(), rail_mat, Vector3.ZERO)
	var r := RandomNumberGenerator.new()
	r.seed = i * 7919 + 13
	_scatter(root, r, i, tree, 220, 10.0, 70.0, Vector3.ONE, null)
	_scatter(root, r, i, rock, 120, 7.5, 30.0, Vector3(0.7, 0.5, 0.7), U.mat(Color(0.14, 0.36, 0.1)))
	_scatter(root, r, i, rock, 14, 9.0, 40.0, Vector3(3, 2.4, 3), U.mat(Color(0.4, 0.39, 0.37)))
	for side in [-1.0, 1.0]:
		var z := -i * LEN - r.randf() * LEN
		U.part(root, peak, U.mat(Color(0.24, 0.33, 0.3)), Vector3(cx(z) + side * r.randf_range(130, 190), 30, z))
	return root

func _scatter(root: Node3D, r: RandomNumberGenerator, i: int, mesh: Mesh, count: int, near: float, far: float, size: Vector3, m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for n in count:
		var z := -i * LEN - r.randf() * LEN
		var x := cx(z) + (1.0 if n % 2 == 0 else -1.0) * r.randf_range(near, far)
		var b := Basis(Vector3.UP, r.randf() * TAU).scaled(size * r.randf_range(0.7, 1.5))
		mm.set_instance_transform(n, Transform3D(b, Vector3(x, 0, z)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	root.add_child(node)
