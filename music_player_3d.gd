class_name MusicPlayer3D
extends Control

signal track_previewed(idx: int)
signal track_confirmed(idx: int)
signal closed

const DISC_COLORS: Array[Color] = [
	Color(0.90, 0.72, 0.30), # Jazz Gold
	Color(0.36, 0.68, 0.86), # Lo-Fi Rain Blue
	Color(0.84, 0.42, 0.32), # Sea Waltz Terracotta
	Color(0.68, 0.50, 0.88), # Night Synth Violet
	Color(0.42, 0.84, 0.64)  # Morning Breeze Mint ★
]

var track_names: Array[String] = []
var playing_idx := 0
var is_playing := true
var hovered_rack := -1

var svp_container: SubViewportContainer
var svp: SubViewport
var cam3d: Camera3D
var rack_discs: Array[Node3D] = []
var rack_spins: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var platter_disc: Node3D
var platter_label_mat: StandardMaterial3D
var arm_pivot: Node3D
var arm_tube_pivot: Node3D
var led_mat: StandardMaterial3D
var disc_fly_node: Node3D
var disc_fly_mat: StandardMaterial3D

var arm_swing := 1.0 # 0 = rest, 1 = over groove
var arm_drop := 1.0  # 0 = up, 1 = on groove
var drop_pending := false
var drop_timer := 0.0
var disc_rot := 0.0

var fly_active := false
var fly_t := 0.0
var fly_from := Vector3.ZERO
var fly_to := Vector3.ZERO
var fly_idx := 0

var status_lbl: Label
var confirm_btn: Button

const PLATTER_POS := Vector3(0.75, 0.42, 0.0)

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	track_names = AudioGen.get_track_names()

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.05, 0.08, 0.96)
	add_child(bg)

	# Full-screen 3D turntable studio viewport
	svp_container = SubViewportContainer.new()
	svp_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svp_container.stretch = true
	svp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	svp_container.gui_input.connect(_on_vp_input)
	add_child(svp_container)

	svp = SubViewport.new()
	svp.own_world_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svp.msaa_3d = Viewport.MSAA_2X
	svp_container.add_child(svp)

	_build_3d_scene()

	# Minimal top title & bottom buttons overlay
	var top_v := VBoxContainer.new()
	top_v.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_v.offset_top = 18; top_v.offset_bottom = 84
	top_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_v.add_theme_constant_override("separation", 4)
	add_child(top_v)

	var title := Label.new()
	title.text = "3D Музикальний Програвач"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_v.add_child(title)

	var hint := Label.new()
	hint.text = "Наведіть на платівку зліва щоб покрутити • Клік по платівці: покласти на програвач • Клік по програвачу: пауза/гра"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_v.add_child(hint)

	var bot_v := VBoxContainer.new()
	bot_v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_v.offset_top = -108; bot_v.offset_bottom = -20
	bot_v.add_theme_constant_override("separation", 10)
	bot_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_v)

	status_lbl = Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 18)
	status_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_v.add_child(status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	bot_v.add_child(btn_row)

	confirm_btn = _make_btn("Підтвердити", Vector2(220, 44))
	confirm_btn.modulate = Color(0.90, 1.0, 0.82)
	confirm_btn.pressed.connect(func(): track_confirmed.emit(playing_idx))
	btn_row.add_child(confirm_btn)

	var back_btn := _make_btn("Назад", Vector2(160, 44))
	back_btn.pressed.connect(func(): closed.emit())
	btn_row.add_child(back_btn)

	_update_status()

func _make_btn(t: String, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = t; b.custom_minimum_size = sz; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	return b

func _make_mat(col: Color, rough := 0.55, metal := 0.0, emit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.6
	return m

func _build_vinyl_mesh(radius: float, label_mat: StandardMaterial3D) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius; cyl.bottom_radius = radius; cyl.height = 0.028; cyl.radial_segments = 48
	body.mesh = cyl
	body.material_override = _make_mat(Color(0.05, 0.055, 0.07), 0.22, 0.18)
	root.add_child(body)

	# Subtle groove ring shine
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = radius * 0.58; tor.outer_radius = radius * 0.72
	tor.rings = 36; tor.ring_segments = 8
	ring.mesh = tor
	ring.scale = Vector3(1.0, 0.08, 1.0)
	ring.position.y = 0.015
	ring.material_override = _make_mat(Color(0.14, 0.16, 0.20), 0.18, 0.35)
	root.add_child(ring)

	# Colored center label
	var lbl_mi := MeshInstance3D.new()
	var lcyl := CylinderMesh.new()
	lcyl.top_radius = radius * 0.34; lcyl.bottom_radius = radius * 0.34; lcyl.height = 0.032; lcyl.radial_segments = 32
	lbl_mi.mesh = lcyl
	lbl_mi.material_override = label_mat
	root.add_child(lbl_mi)

	# Orientation marker line so rotation is clearly visible
	var mark := MeshInstance3D.new()
	var mbox := BoxMesh.new()
	mbox.size = Vector3(radius * 0.52, 0.008, 0.026)
	mark.mesh = mbox
	mark.position = Vector3(radius * 0.62, 0.016, 0.0)
	mark.material_override = _make_mat(Color(0.75, 0.78, 0.84), 0.3, 0.5)
	root.add_child(mark)

	# Spindle hole dot
	var hole := MeshInstance3D.new()
	var hcyl := CylinderMesh.new()
	hcyl.top_radius = radius * 0.055; hcyl.bottom_radius = radius * 0.055; hcyl.height = 0.036; hcyl.radial_segments = 16
	hole.mesh = hcyl
	hole.material_override = _make_mat(Color(0.08, 0.08, 0.10), 0.6)
	root.add_child(hole)

	return root

func _build_3d_scene() -> void:
	# Studio environment & warm cozy lighting
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.075, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.48, 0.56)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	we.environment = env
	svp.add_child(we)

	cam3d = Camera3D.new()
	cam3d.fov = 38.0
	cam3d.position = Vector3(-0.35, 3.05, 4.95)
	cam3d.look_at_from_position(cam3d.position, Vector3(-0.25, 0.38, -0.05), Vector3.UP)
	svp.add_child(cam3d)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48, 32, 0)
	key_light.light_color = Color(1.0, 0.91, 0.76)
	key_light.light_energy = 1.45
	key_light.shadow_enabled = true
	svp.add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-2.6, 2.2, -1.6)
	rim_light.light_color = Color(0.55, 0.75, 1.0)
	rim_light.light_energy = 1.8
	rim_light.omni_range = 8.0
	svp.add_child(rim_light)

	var lamp_light := OmniLight3D.new()
	lamp_light.position = Vector3(2.35, 1.45, -0.4)
	lamp_light.light_color = Color(1.0, 0.72, 0.38)
	lamp_light.light_energy = 2.4
	lamp_light.omni_range = 7.0
	svp.add_child(lamp_light)

	# Desk surface
	var desk := MeshInstance3D.new()
	var dbox := BoxMesh.new()
	dbox.size = Vector3(11.0, 0.3, 6.0)
	desk.mesh = dbox
	desk.position = Vector3(0.0, -0.15, 0.0)
	desk.material_override = _make_mat(Color(0.19, 0.13, 0.09), 0.72)
	svp.add_child(desk)

	# Left sorted wooden record rack
	var rack_base := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(2.35, 0.14, 1.35)
	rack_base.mesh = rbox
	rack_base.position = Vector3(-2.05, 0.07, 0.0)
	rack_base.material_override = _make_mat(Color(0.28, 0.18, 0.12), 0.68)
	svp.add_child(rack_base)

	var rack_back := MeshInstance3D.new()
	var rbbox := BoxMesh.new()
	rbbox.size = Vector3(2.35, 0.45, 0.10)
	rack_back.mesh = rbbox
	rack_back.position = Vector3(-2.05, 0.30, -0.62)
	rack_back.material_override = _make_mat(Color(0.24, 0.15, 0.10), 0.70)
	svp.add_child(rack_back)

	# 5 standing 3D vinyl records on the left rack
	rack_discs.clear()
	for i in range(track_names.size()):
		var rx := -3.02 + float(i) * 0.48
		var holder := Node3D.new()
		holder.position = Vector3(rx, 0.58, -0.05)
		holder.rotation_degrees = Vector3(-16.0, 12.0, 0.0)
		svp.add_child(holder)

		var lmat := _make_mat(DISC_COLORS[i], 0.42)
		var disc := _build_vinyl_mesh(0.42, lmat)
		disc.rotation_degrees.x = 90.0
		holder.add_child(disc)

		var lbl3d := Label3D.new()
		lbl3d.text = track_names[i]
		lbl3d.font_size = 20
		lbl3d.pixel_size = 0.0040
		lbl3d.modulate = Color(0.98, 0.94, 0.84)
		lbl3d.outline_size = 6
		lbl3d.outline_modulate = Color(0.06, 0.08, 0.12)
		lbl3d.position = Vector3(0.0, 0.52 + (0.14 if i % 2 == 1 else 0.0), 0.12)
		lbl3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		holder.add_child(lbl3d)

		rack_discs.append(holder)

	# Center 3D turntable plinth
	var plinth := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(2.95, 0.34, 2.35)
	plinth.mesh = pbox
	plinth.position = Vector3(0.95, 0.17, 0.0)
	plinth.material_override = _make_mat(Color(0.32, 0.20, 0.13), 0.46)
	svp.add_child(plinth)

	# Brass trim feet
	for fx in [-0.42, 2.32]:
		for fz in [-1.05, 1.05]:
			var foot := MeshInstance3D.new()
			var fcyl := CylinderMesh.new()
			fcyl.top_radius = 0.10; fcyl.bottom_radius = 0.12; fcyl.height = 0.06
			foot.mesh = fcyl
			foot.position = Vector3(fx, 0.03, fz)
			foot.material_override = _make_mat(Color(0.76, 0.62, 0.30), 0.28, 0.85)
			svp.add_child(foot)

	# Metal platter
	var platter := MeshInstance3D.new()
	var pl_cyl := CylinderMesh.new()
	pl_cyl.top_radius = 1.00; pl_cyl.bottom_radius = 1.02; pl_cyl.height = 0.08; pl_cyl.radial_segments = 48
	platter.mesh = pl_cyl
	platter.position = Vector3(PLATTER_POS.x, 0.37, PLATTER_POS.z)
	platter.material_override = _make_mat(Color(0.62, 0.66, 0.72), 0.24, 0.88)
	svp.add_child(platter)

	# Spinning vinyl disc on platter
	platter_label_mat = _make_mat(DISC_COLORS[0], 0.42)
	platter_disc = _build_vinyl_mesh(0.94, platter_label_mat)
	platter_disc.position = PLATTER_POS
	svp.add_child(platter_disc)

	# Center metal spindle
	var spindle := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.025; scyl.bottom_radius = 0.028; scyl.height = 0.14
	spindle.mesh = scyl
	spindle.position = PLATTER_POS + Vector3(0.0, 0.04, 0.0)
	spindle.material_override = _make_mat(Color(0.82, 0.84, 0.88), 0.18, 0.92)
	svp.add_child(spindle)

	# Articulated 3D tonearm
	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(2.05, 0.44, -0.78)
	svp.add_child(arm_pivot)

	var base_cyl := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.18; bcyl.bottom_radius = 0.22; bcyl.height = 0.18
	base_cyl.mesh = bcyl
	base_cyl.material_override = _make_mat(Color(0.22, 0.24, 0.28), 0.35, 0.78)
	arm_pivot.add_child(base_cyl)

	arm_tube_pivot = Node3D.new()
	arm_tube_pivot.position = Vector3(0.0, 0.10, 0.0)
	arm_pivot.add_child(arm_tube_pivot)

	var counterweight := MeshInstance3D.new()
	var cwcyl := CylinderMesh.new()
	cwcyl.top_radius = 0.09; cwcyl.bottom_radius = 0.09; cwcyl.height = 0.14
	counterweight.mesh = cwcyl
	counterweight.rotation_degrees.x = 90.0
	counterweight.position = Vector3(0.0, 0.0, -0.22)
	counterweight.material_override = _make_mat(Color(0.32, 0.34, 0.38), 0.28, 0.85)
	arm_tube_pivot.add_child(counterweight)

	var arm_tube := MeshInstance3D.new()
	var atcyl := CylinderMesh.new()
	atcyl.top_radius = 0.022; atcyl.bottom_radius = 0.022; atcyl.height = 1.28
	arm_tube.mesh = atcyl
	arm_tube.rotation_degrees.x = 90.0
	arm_tube.position = Vector3(0.0, 0.0, 0.56)
	arm_tube.material_override = _make_mat(Color(0.84, 0.86, 0.90), 0.16, 0.95)
	arm_tube_pivot.add_child(arm_tube)

	var headshell := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.11, 0.055, 0.18)
	headshell.mesh = hbox
	headshell.position = Vector3(0.0, -0.02, 1.20)
	headshell.material_override = _make_mat(Color(0.86, 0.68, 0.24), 0.24, 0.88)
	arm_tube_pivot.add_child(headshell)

	# Glowing amber power LED & brass knob
	led_mat = _make_mat(Color(1.0, 0.72, 0.22), 0.2, 0.0, true)
	var led := MeshInstance3D.new()
	var l_sph := SphereMesh.new()
	l_sph.radius = 0.042; l_sph.height = 0.084
	led.mesh = l_sph
	led.position = Vector3(2.12, 0.36, 0.92)
	led.material_override = led_mat
	svp.add_child(led)

	var knob := MeshInstance3D.new()
	var kcyl := CylinderMesh.new()
	kcyl.top_radius = 0.11; kcyl.bottom_radius = 0.12; kcyl.height = 0.08
	knob.mesh = kcyl
	knob.position = Vector3(1.86, 0.38, 0.92)
	knob.material_override = _make_mat(Color(0.76, 0.62, 0.30), 0.25, 0.9)
	svp.add_child(knob)

	# Cozy desk lamp on the far right
	var lamp_base := MeshInstance3D.new()
	var lbcyl := CylinderMesh.new()
	lbcyl.top_radius = 0.20; lbcyl.bottom_radius = 0.24; lbcyl.height = 0.08
	lamp_base.mesh = lbcyl
	lamp_base.position = Vector3(2.82, 0.04, -0.65)
	lamp_base.material_override = _make_mat(Color(0.24, 0.26, 0.30), 0.35, 0.8)
	svp.add_child(lamp_base)

	var lamp_stem := MeshInstance3D.new()
	var lscyl := CylinderMesh.new()
	lscyl.top_radius = 0.03; lscyl.bottom_radius = 0.03; lscyl.height = 1.45
	lamp_stem.mesh = lscyl
	lamp_stem.position = Vector3(2.82, 0.76, -0.65)
	lamp_stem.material_override = _make_mat(Color(0.76, 0.62, 0.30), 0.25, 0.9)
	svp.add_child(lamp_stem)

	var lamp_shade := MeshInstance3D.new()
	var lsh := CylinderMesh.new()
	lsh.top_radius = 0.22; lsh.bottom_radius = 0.44; lsh.height = 0.40
	lamp_shade.mesh = lsh
	lamp_shade.position = Vector3(2.68, 1.48, -0.52)
	lamp_shade.rotation_degrees = Vector3(0, 0, 14)
	lamp_shade.material_override = _make_mat(Color(1.0, 0.82, 0.48), 0.5, 0.0, true)
	svp.add_child(lamp_shade)

	# Flying transition disc
	disc_fly_mat = _make_mat(DISC_COLORS[0], 0.42)
	disc_fly_node = _build_vinyl_mesh(0.68, disc_fly_mat)
	disc_fly_node.visible = false
	svp.add_child(disc_fly_node)

func open_with_track(idx: int) -> void:
	playing_idx = clampi(idx, 0, track_names.size() - 1)
	if platter_label_mat:
		platter_label_mat.albedo_color = DISC_COLORS[playing_idx]
	is_playing = true
	arm_swing = 1.0
	arm_drop = 1.0
	drop_pending = false
	fly_active = false
	if disc_fly_node: disc_fly_node.visible = false
	_update_status()

func _update_status() -> void:
	if not status_lbl or track_names.is_empty(): return
	if fly_active:
		status_lbl.text = "Кладемо платівку: " + track_names[fly_idx] + "..."
	elif drop_pending:
		status_lbl.text = "Опускаємо голку на: " + track_names[playing_idx] + "..."
	elif is_playing and arm_drop > 0.65:
		status_lbl.text = "Грає: " + track_names[playing_idx]
	else:
		status_lbl.text = "На паузі: " + track_names[playing_idx]

func _start_disc_load(idx: int) -> void:
	fly_idx = clampi(idx, 0, track_names.size() - 1)
	fly_from = rack_discs[fly_idx].global_position
	fly_to = PLATTER_POS
	fly_t = 0.0
	fly_active = true
	drop_pending = false
	arm_swing = 0.0
	arm_drop = 0.0
	if disc_fly_mat: disc_fly_mat.albedo_color = DISC_COLORS[fly_idx]
	if disc_fly_node: disc_fly_node.visible = true
	_update_status()

func _pick_target(mp: Vector2) -> Dictionary:
	if not cam3d or not svp: return {}
	var origin := cam3d.project_ray_origin(mp)
	var dir := cam3d.project_ray_normal(mp)
	# Check rack discs by closest distance from ray to disc center
	var best_i := -1
	var best_d := 0.56
	for i in range(rack_discs.size()):
		var c := rack_discs[i].global_position + Vector3(0.0, 0.12, 0.0)
		var v := c - origin
		var proj := v.dot(dir)
		if proj < 0.0: continue
		var d := (origin + dir * proj).distance_to(c)
		if d < best_d:
			best_d = d
			best_i = i
	if best_i >= 0:
		return {"kind": "rack", "idx": best_i}
	# Check platter plane hit
	if dir.y < -0.001:
		var t := (PLATTER_POS.y - origin.y) / dir.y
		if t > 0.0:
			var p := origin + dir * t
			if Vector2(p.x - PLATTER_POS.x, p.z - PLATTER_POS.z).length() <= 1.25:
				return {"kind": "platter"}
	return {}

func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _pick_target(event.position)
		if hit.get("kind", "") == "rack":
			hovered_rack = int(hit["idx"])
		else:
			hovered_rack = -1
	elif event is InputEventMouseButton:
		if event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if hovered_rack >= 0:
				rack_spins[hovered_rack] += (-0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var hit := _pick_target(event.position)
			var kind: String = str(hit.get("kind", ""))
			if kind == "rack":
				_start_disc_load(int(hit["idx"]))
			elif kind == "platter" and not fly_active:
				is_playing = not is_playing
				if is_playing:
					drop_pending = true
					drop_timer = 0.0
				else:
					track_previewed.emit(-1)
				_update_status()

func _process(delta: float) -> void:
	if not visible: return

	# Smoothly hover-lift & spin rack vinyls
	for i in range(rack_discs.size()):
		var target_y := 0.78 if i == hovered_rack else (0.68 if i == playing_idx else 0.58)
		var rnode := rack_discs[i]
		rnode.position.y = lerpf(rnode.position.y, target_y, delta * 9.0)
		if i == hovered_rack:
			rack_spins[i] += delta * 2.6
		rnode.get_child(0).rotation.y = rack_spins[i]

	# Flying disc animation from rack to platter
	if fly_active:
		fly_t = minf(1.0, fly_t + delta * 1.9)
		var sm := fly_t * fly_t * (3.0 - 2.0 * fly_t)
		var p := fly_from.lerp(fly_to, sm)
		p.y += sin(sm * PI) * 0.85
		disc_fly_node.position = p
		disc_fly_node.rotation_degrees.x = lerpf(90.0, 0.0, sm)
		disc_fly_node.rotation.y += delta * 6.0
		if fly_t >= 1.0:
			fly_active = false
			disc_fly_node.visible = false
			playing_idx = fly_idx
			platter_label_mat.albedo_color = DISC_COLORS[playing_idx]
			is_playing = true
			drop_pending = true
			drop_timer = 0.0
			_update_status()

	# Articulated 3D tonearm animation
	if drop_pending:
		arm_swing = move_toward(arm_swing, 1.0, delta * 2.4)
		if arm_swing >= 0.98:
			drop_timer += delta
			if drop_timer >= 0.14:
				arm_drop = move_toward(arm_drop, 1.0, delta * 3.0)
				if arm_drop >= 0.98:
					drop_pending = false
					track_previewed.emit(playing_idx)
					_update_status()
	else:
		arm_swing = move_toward(arm_swing, 1.0 if is_playing else 0.0, delta * 2.6)
		arm_drop = move_toward(arm_drop, 1.0 if is_playing else 0.0, delta * 3.4)

	if arm_pivot:
		arm_pivot.rotation_degrees.y = lerpf(-12.0, -44.0, arm_swing)
	if arm_tube_pivot:
		arm_tube_pivot.rotation_degrees.x = lerpf(-9.0, 3.2, arm_drop)

	# Spin active disc on platter
	if is_playing and arm_drop > 0.55 and not fly_active:
		disc_rot -= delta * 2.2
		if platter_disc: platter_disc.rotation.y = disc_rot

	# Power LED state
	if led_mat:
		led_mat.emission_enabled = is_playing and not fly_active
		led_mat.albedo_color = Color(1.0, 0.72, 0.22) if led_mat.emission_enabled else Color(0.25, 0.22, 0.18)
