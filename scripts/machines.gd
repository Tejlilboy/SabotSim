class_name Machines
extends RefCounted
## Things with joints. Each function builds one machine under a parent and returns it. A machine has reset().

static func _look(color: Color) -> Material: return WorldLook.paint(color, 0.6)

static func _part(body: PhysicsBody3D, mesh: Mesh, shape: Shape3D, at: Vector3, color: Color, turned := Vector3.ZERO) -> void:
	var t := Transform3D(Basis.from_euler(turned), at)
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = _look(color); m.transform = t; body.add_child(m)
	var c := CollisionShape3D.new(); c.shape = shape; c.transform = t; body.add_child(c)

static func box(body: PhysicsBody3D, size: Vector3, at: Vector3, color: Color) -> void:
	var m := BoxMesh.new(); m.size = size; var s := BoxShape3D.new(); s.size = size; _part(body, m, s, at, color)

static func rod(body: PhysicsBody3D, r: float, h: float, at: Vector3, color: Color, turned := Vector3.ZERO) -> void:
	var m := CylinderMesh.new(); m.top_radius = r; m.bottom_radius = r; m.height = h; m.radial_segments = 24; m.rings = 0
	var s := CylinderShape3D.new(); s.radius = r; s.height = h; _part(body, m, s, at, color, turned)

static func frame() -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = Props.WORLD; b.collision_mask = 0; return b

static func mover(kg: float, material: String) -> MovingPart:
	var b := MovingPart.new(); b.mass = kg; b.material = material
	b.collision_layer = Props.LOOSE; b.collision_mask = Props.WORLD | Props.LOOSE | Props.SABOT; b.continuous_cd = true
	b.physics_material_override = PhysicsMaterial.new(); b.physics_material_override.friction = Props.MATERIALS[material].friction
	return b

## Joint that turns around the X axis of the machine.
static func hinge(m: Machine, a: Node3D, b: Node3D, at: Vector3, low := 0.0, high := 0.0) -> HingeJoint3D:
	var j := HingeJoint3D.new(); m.add_child(j); j.position = at; j.rotation = Vector3(0, PI / 2, 0)
	j.node_a = j.get_path_to(a); j.node_b = j.get_path_to(b)
	if low != high: j.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true); j.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, low); j.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, high)
	return j

static func start(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := Machine.new(); m.position = at; m.rotation.y = heading; to.add_child(m); return m

## Round target on an arm that swings freely from a bar.
static func swinging_target(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := start(to, at, heading); var f := frame(); m.add_child(f)
	for x: float in [-1.1, 1.1]: box(f, Vector3(0.12, 4.4, 0.12), Vector3(x, 2.2, 0), Color(0.35, 0.36, 0.38))
	box(f, Vector3(2.4, 0.12, 0.12), Vector3(0, 4.4, 0), Color(0.35, 0.36, 0.38))
	var t := mover(0.030, "steel"); t.position = Vector3(0, 2.6, 0); t.angular_damp = 0.25
	box(t, Vector3(0.08, 1.3, 0.08), Vector3(0, 1.0, 0), Color(0.35, 0.36, 0.38))
	rod(t, 0.7, 0.1, Vector3.ZERO, Color(0.72, 0.22, 0.20), Vector3(PI / 2, 0, 0))
	m.keep(t); hinge(m, f, t, Vector3(0, 4.25, 0)); return m

## Steel plate: a hit knocks it flat with a ding, and it stands up again after a few seconds.
static func steel_plate(to: Node3D, at: Vector3, heading := 0.0, m: Machine = null) -> Machine:
	if m: m.position = at; m.rotation.y = heading; to.add_child(m)
	else: m = start(to, at, heading)
	var f := frame(); m.add_child(f)
	box(f, Vector3(1.1, 0.2, 0.5), Vector3(0, 0.1, 0), Color(0.35, 0.36, 0.38))
	var p := Plate.new(); p.position = Vector3(0, 0.25, 0); p.collision_layer = Props.LOOSE; p.collision_mask = 0
	box(p, Vector3(0.16, 0.7, 0.06), Vector3(0, 0.35, 0), Color(0.55, 0.57, 0.60)); rod(p, 0.5, 0.07, Vector3(0, 1.15, 0), Color(0.72, 0.73, 0.75), Vector3(PI / 2, 0, 0))
	m.add_child(p); m.plate = p; return m

## Steel plate with a red middle: hitting it sets something off.
static func switch_plate(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := steel_plate(to, at, heading); rod(m.plate, 0.32, 0.09, Vector3(0, 1.15, 0), Color(0.72, 0.20, 0.18), Vector3(PI / 2, 0, 0)); return m

## Panel that swings on a hinge. The hinge is its own origin, the panel hangs off it.
static func flap(to: Node3D, at: Vector3, size: Vector3, middle: Vector3, from: float, till: float, color: Color, heading := 0.0) -> Flap:
	var f := Flap.new(); box(f, size, middle, color); f.position = at; f.base = Basis(Vector3.UP, heading); f.from = from; f.till = till; to.add_child(f); f.put_back(); return f

## Heavy ball on a rope of linked pieces.
static func wrecking_ball(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := start(to, at, heading); var f := frame(); m.add_child(f)
	box(f, Vector3(0.25, 6.0, 0.25), Vector3(-2.2, 3.0, 0), Color(0.35, 0.36, 0.38)); box(f, Vector3(2.6, 0.25, 0.25), Vector3(-1.0, 6.0, 0), Color(0.35, 0.36, 0.38))
	var last: Node3D = f; var y := 5.85; var seg := 0.5
	for i in 7:
		var r := mover(0.012, "rubber"); r.position = Vector3(0, y - seg / 2, 0); r.angular_damp = 1.0; r.collision_mask = Props.WORLD
		rod(r, 0.045, seg * 0.92, Vector3.ZERO, Color(0.25, 0.22, 0.18)); m.keep(r); m.pin(last, r, Vector3(0, y, 0)); last = r; y -= seg
	var b := mover(0.050, "steel"); b.position = Vector3(0, y - 0.55, 0); b.linear_damp = 0.02
	var mesh := SphereMesh.new(); mesh.radius = 0.55; mesh.height = 1.1; var s := SphereShape3D.new(); s.radius = 0.55; _part(b, mesh, s, Vector3.ZERO, Color(0.30, 0.31, 0.33))
	m.keep(b); m.pin(last, b, Vector3(0, y, 0)); return m

static func seesaw(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := start(to, at, heading); var f := frame(); m.add_child(f)
	for x: float in [-0.75, 0.75]: box(f, Vector3(0.2, 1.0, 0.5), Vector3(x, 0.5, 0), Color(0.35, 0.36, 0.38))
	var p := mover(0.120, "wood"); p.position = Vector3(0, 0.9, 0); p.angular_damp = 0.5
	box(p, Vector3(1.2, 0.12, 6.0), Vector3.ZERO, Color(0.70, 0.54, 0.35))
	m.keep(p); hinge(m, f, p, Vector3(0, 0.9, 0)); return m

## Lies flat until raised. A hit puts it down again.
static func pop_up(to: Node3D, at: Vector3, heading := 0.0) -> Machine:
	var m := steel_plate(to, at, heading); m.plate.pop_up = true; m.plate.stand()
	return m

## Steel plate that slides from side to side on a rail.
static func rail_target(to: Node3D, at: Vector3, reach: float, speed: float) -> Machine:
	var m := RailMachine.new(); m.reach = reach; m.speed = speed; steel_plate(to, at, 0.0, m)
	var f := frame(); m.add_child(f); box(f, Vector3(reach * 2 + 1.4, 0.08, 0.7), Vector3(0, 0.04, 0), Color(0.35, 0.36, 0.38)); return m
