class_name TownGoals
extends RefCounted

const GOAL_DEFS: Array = [
	{"id": "first_island", "title": "Перший крок", "desc": "Створи свій перший проєкт", "target": 1},
	{"id": "builder_50", "title": "Архітектор-початківець", "desc": "Побудуй 50 блоків в одному місті", "target": 50},
	{"id": "builder_150", "title": "Майстер-будівельник", "desc": "Побудуй 150 блоків в одному місті", "target": 150},
	{"id": "builder_400", "title": "Велика Метрополія", "desc": "Побудуй 400 блоків в одному місті", "target": 400},
	{"id": "skyscraper", "title": "Небесна Вежа", "desc": "Зведи споруду висотою 10+ поверхів", "target": 10},
	{"id": "city_of_light", "title": "Місто Ліхтарів", "desc": "Постав 20+ ліхтарів", "target": 20},
	{"id": "courtyard_master", "title": "Сади Семіраміди", "desc": "Створи 6+ зелених двориків", "target": 6},
	{"id": "grand_arcade", "title": "Імператорська Аркада", "desc": "Побудуй 25+ арок", "target": 25},
	{"id": "all_materials", "title": "Алхімік Матеріалів", "desc": "Використай усі 7 матеріалів у місті", "target": 7},
	{"id": "photographer", "title": "Острівний Фотограф", "desc": "Збережи 3 знімки міста (клавіша F12)", "target": 3}
]

static func compute_stats(blocks: Dictionary, dirs4: Array[Vector3i], projects_created: int, photos_saved: int) -> Dictionary:
	var solid := {}
	var mat_used := {}
	var lanterns := 0
	var arches := 0
	var max_y := -1

	for g_key in blocks.keys():
		var g: Vector3i = g_key
		var v = blocks[g_key]
		var bt: int = v.x if v is Vector2i else int(v)
		var ci: int = v.y if v is Vector2i else 6
		mat_used[ci] = true
		if g.y > max_y: max_y = g.y
		if bt == 0 or bt == 1:
			solid[g] = true
		elif bt == 3:
			arches += 1
		elif bt == 7:
			lanterns += 1

	var courtyards := 0
	var checked := {}
	for g_key in solid.keys():
		var g: Vector3i = g_key
		if g.y != 0: continue
		for d in dirs4:
			var nb: Vector3i = g + d
			if solid.has(nb) or blocks.has(nb) or checked.has(nb): continue
			checked[nb] = true
			var cnt := 0
			for d2 in dirs4:
				if solid.has(nb + d2): cnt += 1
			if cnt >= 3:
				courtyards += 1

	return {
		"first_island": projects_created,
		"total": blocks.size(),
		"max_h": (max_y + 1) if max_y >= 0 else 0,
		"courtyards": courtyards,
		"lanterns": lanterns,
		"arches": arches,
		"materials": mat_used.size(),
		"photos": photos_saved
	}

static func get_progress(gid: String, stats: Dictionary) -> int:
	match gid:
		"first_island": return int(stats.get("first_island", 0))
		"builder_50", "builder_150", "builder_400": return int(stats.get("total", 0))
		"skyscraper": return int(stats.get("max_h", 0))
		"city_of_light": return int(stats.get("lanterns", 0))
		"courtyard_master": return int(stats.get("courtyards", 0))
		"grand_arcade": return int(stats.get("arches", 0))
		"all_materials": return int(stats.get("materials", 0))
		"photographer": return int(stats.get("photos", 0))
		_: return 0

static func check_newly_unlocked(stats: Dictionary, unlocked: Dictionary) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for def in GOAL_DEFS:
		var gid: String = str(def["id"])
		var target: int = int(def["target"])
		if get_progress(gid, stats) >= target and not bool(unlocked.get(gid, false)):
			unlocked[gid] = true
			fresh.append(def)
	return fresh

static func make_boat_node(hull_col: Color, sail_col: Color) -> Node3D:
	var root := Node3D.new()
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = hull_col
	hull_mat.roughness = 0.78

	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = sail_col
	sail_mat.roughness = 0.90
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var hull := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.36, 0.14, 0.78)
	hull.mesh = hbox
	hull.position.y = 0.04
	hull.material_override = hull_mat
	root.add_child(hull)

	var bow := MeshInstance3D.new()
	var bprism := PrismMesh.new()
	bprism.size = Vector3(0.36, 0.24, 0.14)
	bow.mesh = bprism
	bow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bow.position = Vector3(0.0, 0.04, 0.50)
	bow.material_override = hull_mat
	root.add_child(bow)

	var mast := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 0.02; mcyl.bottom_radius = 0.025; mcyl.height = 0.72
	mast.mesh = mcyl
	mast.position = Vector3(0.0, 0.42, 0.04)
	mast.material_override = hull_mat
	root.add_child(mast)

	var sail := MeshInstance3D.new()
	var sprism := PrismMesh.new()
	sprism.size = Vector3(0.42, 0.54, 0.02)
	sprism.left_to_right = 0.1
	sail.mesh = sprism
	sail.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	sail.position = Vector3(0.0, 0.48, -0.14)
	sail.material_override = sail_mat
	root.add_child(sail)

	return root

static func make_smoke_emitter(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 10
	p.lifetime = 3.2
	p.speed_scale = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	p.direction = Vector3(0.25, 1.0, 0.15)
	p.spread = 18.0
	p.gravity = Vector3(0.08, 0.18, 0.04)
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.24
	p.scale_amount_min = 0.10
	p.scale_amount_max = 0.26
	var mesh := SphereMesh.new()
	mesh.radius = 0.45; mesh.height = 0.9; mesh.radial_segments = 8; mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.90, 0.92, 0.32)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	p.mesh = mesh
	return p
