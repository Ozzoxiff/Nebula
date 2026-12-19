class_name TownDetails
extends RefCounted

static func _quad(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, normal: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	for _i in range(4): n.append(normal)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

static func _quad_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, normal: Vector3, col: Color) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	for _i in range(4): n.append(normal); c.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

static func _quad_4n(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, n1: Vector3, n2: Vector3, n3: Vector3, n4: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	n.append(n1); n.append(n2); n.append(n3); n.append(n4)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

static func _tri_3n(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, n1: Vector3, n2: Vector3, n3: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3)
	n.append(n1); n.append(n2); n.append(n3)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)

static func _box(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, pos: Vector3, sz: Vector3) -> void:
	var x0 := pos.x; var y0 := pos.y; var z0 := pos.z
	var x1 := x0 + sz.x; var y1 := y0 + sz.y; var z1 := z0 + sz.z
	_quad(v, n, idx, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(1, 0, 0))
	_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(-1, 0, 0))
	_quad(v, n, idx, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1))
	_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1))
	_quad(v, n, idx, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 1, 0))
	_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(0, -1, 0))

static func _box_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, pos: Vector3, sz: Vector3, col: Color) -> void:
	var x0 := pos.x; var y0 := pos.y; var z0 := pos.z
	var x1 := x0 + sz.x; var y1 := y0 + sz.y; var z1 := z0 + sz.z
	_quad_c(v, n, idx, c, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(1, 0, 0), col)
	_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(-1, 0, 0), col)
	_quad_c(v, n, idx, c, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1), col)
	_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1), col)
	_quad_c(v, n, idx, c, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 1, 0), col)
	_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(0, -1, 0), col)

static func _disc(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, cx: float, cz: float, y0: float, y1: float, r0: float, r1: float, seg: int, cap_top: bool, cap_bot: bool) -> void:
	for i in range(seg):
		var a0 := (float(i) / float(seg)) * TAU; var a1 := (float(i + 1) / float(seg)) * TAU
		var c0 := cos(a0); var s0 := sin(a0); var c1 := cos(a1); var s1 := sin(a1)
		var n0 := Vector3(c0, 0.0, s0); var n1 := Vector3(c1, 0.0, s1)
		var p00 := Vector3(cx + c0 * r0, y0, cz + s0 * r0); var p10 := Vector3(cx + c1 * r0, y0, cz + s1 * r0)
		var p01 := Vector3(cx + c0 * r1, y1, cz + s0 * r1); var p11 := Vector3(cx + c1 * r1, y1, cz + s1 * r1)
		_quad_4n(v, n, idx, p00, p10, p11, p01, n0, n1, n1, n0)
		if cap_top: _tri_3n(v, n, idx, Vector3(cx, y1, cz), p01, p11, Vector3.UP, Vector3.UP, Vector3.UP)
		if cap_bot: _tri_3n(v, n, idx, Vector3(cx, y0, cz), p10, p00, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)

static func _disc_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, cx: float, cz: float, y0: float, y1: float, r0: float, r1: float, seg: int, cap_top: bool, cap_bot: bool, col: Color) -> void:
	for i in range(seg):
		var a0 := (float(i) / float(seg)) * TAU; var a1 := (float(i + 1) / float(seg)) * TAU
		var c0 := cos(a0); var s0 := sin(a0); var c1 := cos(a1); var s1 := sin(a1)
		var n0 := Vector3(c0, 0.0, s0); var n1 := Vector3(c1, 0.0, s1)
		var p00 := Vector3(cx + c0 * r0, y0, cz + s0 * r0); var p10 := Vector3(cx + c1 * r0, y0, cz + s1 * r0)
		var p01 := Vector3(cx + c0 * r1, y1, cz + s0 * r1); var p11 := Vector3(cx + c1 * r1, y1, cz + s1 * r1)
		var base := v.size()
		v.append(p00); v.append(p10); v.append(p11); v.append(p01)
		n.append(n0); n.append(n1); n.append(n1); n.append(n0)
		for _k in range(4): c.append(col)
		idx.append(base); idx.append(base + 1); idx.append(base + 2)
		idx.append(base); idx.append(base + 2); idx.append(base + 3)
		if cap_top:
			var b2 := v.size()
			v.append(Vector3(cx, y1, cz)); v.append(p01); v.append(p11)
			for _k in range(3): n.append(Vector3.UP); c.append(col)
			idx.append(b2); idx.append(b2 + 1); idx.append(b2 + 2)
		if cap_bot:
			var b3 := v.size()
			v.append(Vector3(cx, y0, cz)); v.append(p10); v.append(p00)
			for _k in range(3): n.append(Vector3.DOWN); c.append(col)
			idx.append(b3); idx.append(b3 + 1); idx.append(b3 + 2)

static func _hash(g: Vector3i) -> int:
	return abs((g.x * 73856093) ^ (g.y * 19349663) ^ (g.z * 83492791))

static func add_docks_and_stairs(
	solid: Dictionary,
	blocks: Dictionary,
	dirs4: Array[Vector3i],
	base_lift: float,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	dv: PackedVector3Array, dn: PackedVector3Array, di: PackedInt32Array
) -> void:
	for g_key in solid.keys():
		var g: Vector3i = g_key
		if g.y != 0: continue
		for d in dirs4:
			var nb: Vector3i = g + d
			if solid.has(nb) or blocks.has(nb): continue
			var enc := 0
			for d2 in dirs4:
				if solid.has(nb + d2): enc += 1
			if enc >= 3: continue

			var h := _hash(g + d * 7)
			if h % 7 == 0:
				var bx := float(g.x) + 0.5 + float(d.x) * 0.72
				var bz := float(g.z) + 0.5 + float(d.z) * 0.72
				var sx := 0.95 if d.x != 0 else 0.76
				var sz := 0.95 if d.z != 0 else 0.76
				_box(dv, dn, di, Vector3(bx - sx * 0.5, 0.20, bz - sz * 0.5), Vector3(sx, 0.08, sz))
				var px_off := float(d.x) * 0.36
				var pz_off := float(d.z) * 0.36
				var perp_x := 0.28 if d.x == 0 else 0.0
				var perp_z := 0.28 if d.z == 0 else 0.0
				_disc(dv, dn, di, bx + px_off + perp_x, bz + pz_off + perp_z, -0.45, 0.42, 0.055, 0.055, 6, true, false)
				_disc(dv, dn, di, bx + px_off - perp_x, bz + pz_off - perp_z, -0.45, 0.42, 0.055, 0.055, 6, true, false)
			elif h % 7 == 3:
				for step_i in range(3):
					var dist := 0.62 + float(step_i) * 0.14
					var sy := base_lift - 0.06 - float(step_i) * 0.08
					var cx := float(g.x) + 0.5 + float(d.x) * dist
					var cz := float(g.z) + 0.5 + float(d.z) * dist
					var sx := 0.16 if d.x != 0 else 0.56
					var sz := 0.16 if d.z != 0 else 0.56
					_box(fdn_v, fdn_n, fdn_i, Vector3(cx - sx * 0.5, 0.05, cz - sz * 0.5), Vector3(sx, sy - 0.05, sz))

static func add_flower_box(
	fv: PackedVector3Array, fn: PackedVector3Array, fi: PackedInt32Array,
	gar_v: PackedVector3Array, gar_n: PackedVector3Array, gar_i: PackedInt32Array,
	base: Vector3, dir: Vector3i
) -> void:
	var face_center := base + Vector3(0.5, 0.38, 0.5) + Vector3(dir) * 0.54
	var sx := 0.34 if dir.z != 0 else 0.10
	var sz := 0.10 if dir.z != 0 else 0.34
	_box(fv, fn, fi, face_center - Vector3(sx * 0.5, 0.04, sz * 0.5), Vector3(sx, 0.08, sz))
	_box(gar_v, gar_n, gar_i, face_center - Vector3(sx * 0.44, -0.03, sz * 0.44), Vector3(sx * 0.88, 0.07, sz * 0.88))

static func add_arch_block(
	wv: PackedVector3Array, wn: PackedVector3Array, wi: PackedInt32Array, wc: PackedColorArray,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	g: Vector3i, base_lift: float, col: Color
) -> void:
	var base := Vector3(g) + Vector3(0.0, base_lift, 0.0)
	if g.y == 0:
		_box(fdn_v, fdn_n, fdn_i, Vector3(float(g.x), -0.5, float(g.z)), Vector3(1.0, 0.5 + base_lift, 1.0))
	# Four corner pillars + arched top lintel
	for cx in [0.04, 0.74]:
		for cz in [0.04, 0.74]:
			_box_c(wv, wn, wi, wc, base + Vector3(cx, 0.0, cz), Vector3(0.22, 0.78, 0.22), col)
	_box_c(wv, wn, wi, wc, base + Vector3(0.0, 0.78, 0.0), Vector3(1.0, 0.22, 1.0), col)
	_box_c(wv, wn, wi, wc, base + Vector3(0.22, 0.68, 0.04), Vector3(0.56, 0.10, 0.18), col.darkened(0.12))
	_box_c(wv, wn, wi, wc, base + Vector3(0.22, 0.68, 0.78), Vector3(0.56, 0.10, 0.18), col.darkened(0.12))

static func add_balcony_block(
	wv: PackedVector3Array, wn: PackedVector3Array, wi: PackedInt32Array, wc: PackedColorArray,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	fv: PackedVector3Array, fn: PackedVector3Array, fi: PackedInt32Array,
	blocks: Dictionary, dirs4: Array[Vector3i], g: Vector3i, base_lift: float, col: Color
) -> void:
	var base := Vector3(g) + Vector3(0.0, base_lift, 0.0)
	if g.y == 0:
		_box(fdn_v, fdn_n, fdn_i, Vector3(float(g.x), -0.5, float(g.z)), Vector3(1.0, 0.5 + base_lift, 1.0))
	_box_c(wv, wn, wi, wc, base, Vector3(1.0, 0.16, 1.0), col)
	for d in dirs4:
		if blocks.has(g + d): continue
		var rx := 0.96 if d.z != 0 else 0.06
		var rz := 0.06 if d.z != 0 else 0.96
		var px := 0.02 if d.z != 0 else (0.92 if d.x > 0 else 0.02)
		var pz := 0.02 if d.x != 0 else (0.92 if d.z > 0 else 0.02)
		_box(fv, fn, fi, base + Vector3(px, 0.42, pz), Vector3(rx, 0.05, rz))
		for p_off in [0.06, 0.48, 0.88]:
			var bx: float = float(p_off) if d.z != 0 else px
			var bz: float = pz if d.z != 0 else float(p_off)
			_box(fv, fn, fi, base + Vector3(bx, 0.16, bz), Vector3(0.05, 0.28, 0.05))

static func add_tower_block(
	wv: PackedVector3Array, wn: PackedVector3Array, wi: PackedInt32Array, wc: PackedColorArray,
	rv: PackedVector3Array, rn: PackedVector3Array, ri: PackedInt32Array,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	gv: PackedVector3Array, gn: PackedVector3Array, gi: PackedInt32Array,
	has_above: bool, g: Vector3i, base_lift: float, col: Color
) -> void:
	var cx := float(g.x) + 0.5; var cz := float(g.z) + 0.5
	var y0 := float(g.y) + base_lift; var y1 := y0 + 1.0
	if g.y == 0:
		_box(fdn_v, fdn_n, fdn_i, Vector3(float(g.x), -0.5, float(g.z)), Vector3(1.0, 0.5 + base_lift, 1.0))
	_disc_c(wv, wn, wi, wc, cx, cz, y0, y1, 0.42, 0.42, 10, true, g.y > 0, col)
	# Small slit window
	_box(gv, gn, gi, Vector3(cx - 0.06, y0 + 0.42, cz + 0.40), Vector3(0.12, 0.24, 0.05))
	_box(gv, gn, gi, Vector3(cx - 0.06, y0 + 0.42, cz - 0.45), Vector3(0.12, 0.24, 0.05))
	if not has_above:
		_disc(rv, rn, ri, cx, cz, y1, y1 + 0.72, 0.48, 0.02, 10, true, true)

static func add_lantern_block(
	fv: PackedVector3Array, fn: PackedVector3Array, fi: PackedInt32Array,
	gv: PackedVector3Array, gn: PackedVector3Array, gi: PackedInt32Array,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	g: Vector3i, base_lift: float
) -> void:
	var cx := float(g.x) + 0.5; var cz := float(g.z) + 0.5
	var y0 := float(g.y) + base_lift
	if g.y == 0:
		_box(fdn_v, fdn_n, fdn_i, Vector3(float(g.x) + 0.28, -0.5, float(g.z) + 0.28), Vector3(0.44, 0.5 + base_lift, 0.44))
	_disc(fv, fn, fi, cx, cz, y0, y0 + 0.10, 0.14, 0.10, 8, true, true)
	_disc(fv, fn, fi, cx, cz, y0 + 0.10, y0 + 0.78, 0.045, 0.04, 8, false, false)
	_box(gv, gn, gi, Vector3(cx - 0.09, y0 + 0.78, cz - 0.09), Vector3(0.18, 0.20, 0.18))
	_disc(fv, fn, fi, cx, cz, y0 + 0.98, y0 + 1.08, 0.14, 0.02, 8, true, true)

static func add_platform_block(
	wv: PackedVector3Array, wn: PackedVector3Array, wi: PackedInt32Array, wc: PackedColorArray,
	fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array,
	g: Vector3i, base_lift: float, col: Color
) -> void:
	var base := Vector3(g) + Vector3(0.0, base_lift, 0.0)
	if g.y == 0:
		_box(fdn_v, fdn_n, fdn_i, Vector3(float(g.x), -0.5, float(g.z)), Vector3(1.0, 0.5 + base_lift, 1.0))
	_box_c(wv, wn, wi, wc, base + Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.20, 1.0), col)
	_box_c(wv, wn, wi, wc, base + Vector3(0.04, 0.20, 0.04), Vector3(0.92, 0.04, 0.92), col.lightened(0.10))

static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, col)

static func make_tool_icon(idx: int) -> ImageTexture:
	var sz := 36
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wall := Color(0.88, 0.84, 0.76)
	var shade := Color(0.68, 0.64, 0.58)
	var roof := Color(0.72, 0.34, 0.26)
	var dark := Color(0.14, 0.18, 0.24)
	var glow := Color(1.0, 0.82, 0.36)
	var wood := Color(0.56, 0.36, 0.22)
	match idx:
		0: # Будинок
			_fill_rect(img, 7, 15, 22, 16, wall)
			_fill_rect(img, 21, 15, 8, 16, shade)
			for i in range(9): _fill_rect(img, 5 + i, 14 - i, 26 - i * 2, 2, roof)
			_fill_rect(img, 11, 19, 4, 5, glow)
			_fill_rect(img, 15, 24, 5, 7, wood)
		1: # Глухий
			_fill_rect(img, 7, 14, 22, 17, wall)
			_fill_rect(img, 21, 14, 8, 17, shade)
			for i in range(8): _fill_rect(img, 5 + i, 13 - i, 26 - i * 2, 2, roof)
		2: # Колона
			_fill_rect(img, 10, 27, 16, 4, shade)
			_fill_rect(img, 13, 10, 10, 17, wall)
			_fill_rect(img, 19, 10, 4, 17, shade)
			_fill_rect(img, 10, 6, 16, 4, wall)
		3: # Арка
			_fill_rect(img, 7, 14, 6, 17, wall)
			_fill_rect(img, 23, 14, 6, 17, shade)
			_fill_rect(img, 7, 8, 22, 7, wall)
			_fill_rect(img, 13, 15, 10, 3, shade)
		4: # Балкон
			_fill_rect(img, 5, 24, 26, 6, wall)
			_fill_rect(img, 5, 15, 26, 2, dark)
			for x in [7, 13, 19, 25]: _fill_rect(img, x, 17, 2, 7, dark)
		5: # Платформа
			_fill_rect(img, 4, 20, 28, 7, wall)
			_fill_rect(img, 6, 18, 24, 2, shade)
			_fill_rect(img, 4, 25, 28, 3, shade)
		6: # Вежа
			_fill_rect(img, 11, 16, 14, 15, wall)
			_fill_rect(img, 20, 16, 5, 15, shade)
			for i in range(11): _fill_rect(img, 9 + i, 15 - i, 18 - i * 2, 2, roof)
			_fill_rect(img, 16, 20, 3, 5, glow)
		7: # Ліхтар
			_fill_rect(img, 14, 28, 8, 3, dark)
			_fill_rect(img, 17, 14, 2, 14, dark)
			_fill_rect(img, 14, 8, 8, 6, glow)
			_fill_rect(img, 13, 6, 10, 2, dark)
		8: # Пензель
			_fill_rect(img, 16, 16, 4, 14, wood)
			_fill_rect(img, 13, 12, 10, 4, shade)
			_fill_rect(img, 13, 6, 10, 6, roof)
	return ImageTexture.create_from_image(img)
