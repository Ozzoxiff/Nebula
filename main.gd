extends Node3D

@onready var cam: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $DirectionalLight3D

const PROJ_DIR := "user://projects"
const SETTINGS_PATH := "user://settings.cfg"
const MAX_UNDO := 40
const BASE_LIFT := 0.38
const DIRS4: Array[Vector3i] = [Vector3i(1,0,0), Vector3i(-1,0,0), Vector3i(0,0,1), Vector3i(0,0,-1)]
const PALETTE: Array[Color] = [
	Color(0.88, 0.84, 0.76), # 0: Штукатурка
	Color(0.56, 0.36, 0.22), # 1: Дерево
	Color(0.54, 0.56, 0.58), # 2: Камінь
	Color(0.68, 0.30, 0.24), # 3: Цегла
	Color(0.36, 0.56, 0.74), # 4: Синій
	Color(0.42, 0.58, 0.44), # 5: Мох/Сад
	Color(0.26, 0.30, 0.36)  # 6: Сланець
]
const MAT_NAMES: Array[String] = ["Штукатурка", "Дерево", "Камінь", "Цегла", "Синій", "Сад", "Сланець"]
const TOOL_NAMES: Array[String] = ["1: Будинок", "2: Глухий", "3: Колона", "4: Арка", "5: Балкон", "6: Платформа", "7: Вежа", "8: Ліхтар", "9: Пензель"]

var blocks: Dictionary = {}
var undo_stack: Array = []
var redo_stack: Array = []
var current_type := 0
var current_color := 0

var wall_mi: MeshInstance3D
var roof_mi: MeshInstance3D
var foundation_mi: MeshInstance3D
var column_mi: MeshInstance3D
var frame_mi: MeshInstance3D
var window_mi: MeshInstance3D
var door_mi: MeshInstance3D
var garden_mi: MeshInstance3D
var preview: MeshInstance3D
var sel_mi: MeshInstance3D
var water_mi: MeshInstance3D
var water_mat: ShaderMaterial
var env: Environment

var selecting := false
var sel_start := Vector2i.ZERO
var sel_end := Vector2i.ZERO
var cam_target := Vector3(0, 1.2, 0)
var cam_dist := 9.0
var cam_yaw := 0.55
var cam_pitch := 0.48
var orbiting := false
var panning := false

var is_night := true
var cur_project := ""
var has_active := false
var current_screen := "main"

var ui_root: CanvasLayer
var hud_layer: CanvasLayer
var screen_main: Control
var screen_proj: Control
var screen_set: Control
var screen_music: MusicPlayer3D
var screen_ach: Control
var screen_gallery: Control
var gallery_grid: GridContainer
var gallery_preview_rect: TextureRect
var gallery_preview_lbl: Label
var music_btn: Button
var current_track := 0
var projects_created := 0
var photos_saved := 0
var proj_list_box: VBoxContainer
var proj_name_edit: LineEdit
var hud_switch_btn: TextureButton
var lang_btn: Button
var lang_ukr := true
var sw_day_tex: ImageTexture
var sw_night_tex: ImageTexture

var toolbar_mc: MarginContainer
var toolbar_cc: CenterContainer
var toolbar_panel: PanelContainer
var toolbar_items: BoxContainer
var toolbar_pin_btn: Button
var toolbar_arrow_btn: Button
var toolbar_pinned := true
var toolbar_collapsed := false
var toolbar_dragging := false
var toolbar_drag_offset := Vector2.ZERO
var toolbar_dock := 0 # 0: bottom, 1: left, 2: top, 3: right
var toolbar_open := true
var toolbar_slide_t := 1.0
var ctrl_box: BoxContainer
var mat_box: BoxContainer
var type_scroll: ScrollContainer
var type_box: BoxContainer
var type_btns: Array[Button] = []
var color_btns: Array[Button] = []
var vol_slider: HSlider
var master_volume := 80.0

var wall_mat: StandardMaterial3D
var roof_mat: StandardMaterial3D
var foundation_mat: StandardMaterial3D
var column_mat: StandardMaterial3D
var frame_mat: StandardMaterial3D
var window_mat: StandardMaterial3D
var door_mat: StandardMaterial3D
var garden_mat: StandardMaterial3D
var sel_mat: StandardMaterial3D

var sfx_place: AudioStreamPlayer
var sfx_remove: AudioStreamPlayer
var sfx_water: AudioStreamPlayer
var sfx_chime: AudioStreamPlayer
var bgm_player: AudioStreamPlayer
var birds: Array = []
var boats: Array = []
var smoke_root: Node3D
var unlocked_goals: Dictionary = {}
var goals_btn: Button
var goals_panel: PanelContainer
var goals_list_v: VBoxContainer
var toast_lbl: Label
var toast_timer := 0.0
var time_mode := 0 # 0: Ніч, 1: Світанок, 2: День, 3: Захід

func _ready() -> void:
	var old := get_node_or_null("MeshInstance3D")
	if old: old.queue_free()
	sun.shadow_enabled = true
	var d := DirAccess.open("user://")
	if d and not d.dir_exists("projects"):
		d.make_dir("projects")
	load_settings()
	apply_master_volume(master_volume)
	setup_world()
	setup_materials()
	setup_water_and_ground()
	setup_meshes()
	setup_preview()
	setup_selection_box()
	setup_audio()
	setup_birds()
	setup_boats()
	smoke_root = Node3D.new()
	add_child(smoke_root)
	setup_cursor()
	setup_ui()
	apply_day_night()
	update_camera()
	show_screen("main")

func setup_world() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_sky_affect = 0.55
	env.fog_aerial_perspective = 0.5
	env.ssao_enabled = true
	env.ssao_radius = 1.3
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.15
	we.environment = env
	add_child(we)
	cam.far = 2500.0

func setup_materials() -> void:
	wall_mat = StandardMaterial3D.new()
	wall_mat.albedo_color = Color.WHITE
	wall_mat.vertex_color_use_as_albedo = true
	wall_mat.roughness = 0.88
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	roof_mat = StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.56, 0.25, 0.20)
	roof_mat.roughness = 0.82
	roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	foundation_mat = StandardMaterial3D.new()
	foundation_mat.albedo_color = Color(0.32, 0.36, 0.42)
	foundation_mat.roughness = 0.94
	foundation_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	column_mat = StandardMaterial3D.new()
	column_mat.albedo_color = Color.WHITE
	column_mat.vertex_color_use_as_albedo = true
	column_mat.roughness = 0.82
	column_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	frame_mat = StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.11, 0.14, 0.18)
	frame_mat.roughness = 0.85
	frame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color(1.0, 0.76, 0.34)
	window_mat.roughness = 0.25
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.64, 0.20)
	window_mat.emission_energy_multiplier = 2.1
	window_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	door_mat = StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.24, 0.18, 0.14)
	door_mat.roughness = 0.88
	door_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	garden_mat = StandardMaterial3D.new()
	garden_mat.albedo_color = Color(0.30, 0.48, 0.28)
	garden_mat.roughness = 0.92
	garden_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	sel_mat = StandardMaterial3D.new()
	sel_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.28)
	sel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sel_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func setup_meshes() -> void:
	wall_mi = MeshInstance3D.new(); wall_mi.material_override = wall_mat; add_child(wall_mi)
	roof_mi = MeshInstance3D.new(); roof_mi.material_override = roof_mat; add_child(roof_mi)
	foundation_mi = MeshInstance3D.new(); foundation_mi.material_override = foundation_mat; add_child(foundation_mi)
	column_mi = MeshInstance3D.new(); column_mi.material_override = column_mat; add_child(column_mi)
	frame_mi = MeshInstance3D.new(); frame_mi.material_override = frame_mat; add_child(frame_mi)
	window_mi = MeshInstance3D.new(); window_mi.material_override = window_mat; add_child(window_mi)
	door_mi = MeshInstance3D.new(); door_mi.material_override = door_mat; add_child(door_mi)
	garden_mi = MeshInstance3D.new(); garden_mi.material_override = garden_mat; add_child(garden_mi)

func setup_water_and_ground() -> void:
	var seabed := MeshInstance3D.new()
	var sb_mesh := PlaneMesh.new(); sb_mesh.size = Vector2(5000, 5000); seabed.mesh = sb_mesh
	var sb_mat := StandardMaterial3D.new(); sb_mat.albedo_color = Color(0.03, 0.09, 0.12); seabed.material_override = sb_mat
	seabed.position.y = -1.6; add_child(seabed)

	water_mi = MeshInstance3D.new()
	var w_mesh := PlaneMesh.new(); w_mesh.size = Vector2(5000, 5000); water_mi.mesh = w_mesh
	water_mi.position.y = 0.12
	water_mat = make_water_material()
	water_mi.material_override = water_mat
	add_child(water_mi)

func make_water_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 shallow_color : source_color = vec3(0.07, 0.25, 0.32);
uniform vec3 deep_color : source_color = vec3(0.025, 0.11, 0.16);
uniform vec3 foam_color : source_color = vec3(0.42, 0.58, 0.64);
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(world_pos.x * 0.25 + TIME * 0.7) * cos(world_pos.z * 0.25 + TIME * 0.5);
	float w2 = sin((world_pos.x + world_pos.z) * 0.7 + TIME * 1.1);
	VERTEX.y += w1 * 0.04 + w2 * 0.015;
}
void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc; view.xyz /= view.w;
	float diff = clamp((-view.z - -VERTEX.z) * 0.14, 0.0, 1.0);
	float n1 = sin(world_pos.x * 1.1 + TIME * 1.3) * cos(world_pos.z * 1.1 + TIME * 0.9);
	float n2 = sin(world_pos.x * 2.6 - TIME * 1.7) * sin(world_pos.z * 2.2 + TIME * 1.2);
	vec3 wn = normalize(vec3(n1 * 0.04, 1.0, n2 * 0.04));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float foam = (1.0 - smoothstep(0.0, 0.10, diff)) * (0.6 + 0.4 * sin(world_pos.x * 4.0 + world_pos.z * 4.0 + TIME * 1.8));
	vec3 col = mix(deep_color, shallow_color, diff);
	col = mix(col, foam_color, clamp(foam, 0.0, 1.0) * 0.45);
	ALBEDO = col;
	ALPHA = mix(0.97, 0.82, diff);
	ROUGHNESS = 0.42;
	SPECULAR = 0.22;
}
"""
	var mat := ShaderMaterial.new(); mat.shader = sh; return mat

func setup_preview() -> void:
	preview = MeshInstance3D.new()
	var pbox := BoxMesh.new(); pbox.size = Vector3(1.005, 1.005, 1.005); preview.mesh = pbox
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.85, 0.92, 1.0, 0.28)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	preview.material_override = pmat; preview.visible = false; add_child(preview)

func setup_selection_box() -> void:
	sel_mi = MeshInstance3D.new()
	var sbox := BoxMesh.new(); sbox.size = Vector3(1, 1, 1); sel_mi.mesh = sbox
	sel_mi.material_override = sel_mat; sel_mi.visible = false; add_child(sel_mi)

func make_btn(text: String, min_size := Vector2(320, 46)) -> Button:
	var b := Button.new()
	b.text = text; b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	return b

func make_panel_style(bg := Color(0.09, 0.14, 0.20, 0.94), border := Color(0.42, 0.54, 0.64, 0.9)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(2); sb.set_corner_radius_all(14)
	sb.content_margin_left = 20; sb.content_margin_right = 20
	sb.content_margin_top = 16; sb.content_margin_bottom = 16
	return sb

func setup_ui() -> void:
	sw_day_tex = make_voxel_switch(false)
	sw_night_tex = make_voxel_switch(true)

	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var hud_root := Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud_root)

	# --- ВЕРХНЯ ПАНЕЛЬ (прив'язана до верху) ---
	var top_mc := MarginContainer.new()
	top_mc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_mc.offset_left = 12
	top_mc.offset_right = -12
	top_mc.offset_top = 10
	top_mc.offset_bottom = 58
	top_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(top_mc)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_mc.add_child(top_hb)

	var hint_panel := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.06, 0.11, 0.16, 0.78)
	hsb.set_corner_radius_all(10)
	hsb.content_margin_left = 12; hsb.content_margin_right = 12
	hsb.content_margin_top = 6; hsb.content_margin_bottom = 6
	hint_panel.add_theme_stylebox_override("panel", hsb)
	hint_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hb.add_child(hint_panel)

	var hint := Label.new()
	hint.text = "ЛКМ: ставити/фарбувати • ПКМ: видалити • Alt+ЛКМ: піпетка • Shift+ЛКМ: зона • 1-9: інструмент • F12: фото • Esc: меню"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.92, 0.94, 0.90))
	hint_panel.add_child(hint)

	hud_switch_btn = TextureButton.new()
	hud_switch_btn.texture_normal = sw_night_tex
	hud_switch_btn.custom_minimum_size = Vector2(112, 44)
	hud_switch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud_switch_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	hud_switch_btn.focus_mode = Control.FOCUS_NONE
	hud_switch_btn.pressed.connect(toggle_day_night)
	top_hb.add_child(hud_switch_btn)

	# --- ПЛАВАЮЧЕ ПОВІДОМЛЕННЯ (Toast) ---
	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_lbl.offset_top = 70; toast_lbl.offset_bottom = 104
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 18)
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.60))
	toast_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12))
	toast_lbl.add_theme_constant_override("outline_size", 5)
	toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_lbl.visible = false
	hud_root.add_child(toast_lbl)

	# --- ПАНЕЛЬ ІНСТРУМЕНТІВ (перетягування, згортання, горизонтальна/стойкова) ---
	toolbar_mc = MarginContainer.new()
	toolbar_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(toolbar_mc)

	toolbar_cc = CenterContainer.new()
	toolbar_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar_mc.add_child(toolbar_cc)

	toolbar_panel = PanelContainer.new()
	var tsb := make_panel_style(Color(0.08, 0.13, 0.19, 0.92), Color(0.42, 0.56, 0.68, 0.90))
	tsb.content_margin_left = 8; tsb.content_margin_right = 8
	tsb.content_margin_top = 8; tsb.content_margin_bottom = 8
	toolbar_panel.add_theme_stylebox_override("panel", tsb)
	toolbar_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	toolbar_panel.gui_input.connect(_on_toolbar_gui_input)
	toolbar_cc.add_child(toolbar_panel)

	var outer_box := VBoxContainer.new()
	outer_box.add_theme_constant_override("separation", 6)
	toolbar_panel.add_child(outer_box)

	ctrl_box = HBoxContainer.new()
	ctrl_box.add_theme_constant_override("separation", 6)
	ctrl_box.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_box.mouse_filter = Control.MOUSE_FILTER_PASS
	outer_box.add_child(ctrl_box)

	var drag_lbl := Label.new()
	drag_lbl.text = "⋮⋮"
	drag_lbl.add_theme_font_size_override("font_size", 14)
	drag_lbl.add_theme_color_override("font_color", Color(0.65, 0.75, 0.85))
	drag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl_box.add_child(drag_lbl)

	toolbar_arrow_btn = make_btn("▾", Vector2(32, 24))
	toolbar_arrow_btn.add_theme_font_size_override("font_size", 13)
	toolbar_arrow_btn.pressed.connect(func():
		toolbar_collapsed = not toolbar_collapsed
		update_arrow_btn()
		save_settings()
	)
	ctrl_box.add_child(toolbar_arrow_btn)

	toolbar_pin_btn = make_btn("📌", Vector2(32, 24))
	toolbar_pin_btn.add_theme_font_size_override("font_size", 12)
	toolbar_pin_btn.tooltip_text = "Завжди відкрита / При наведенні"
	toolbar_pin_btn.pressed.connect(func():
		toolbar_pinned = not toolbar_pinned
		update_pin_btn()
		save_settings()
	)
	ctrl_box.add_child(toolbar_pin_btn)
	update_pin_btn()

	toolbar_items = BoxContainer.new()
	toolbar_items.add_theme_constant_override("separation", 6)
	outer_box.add_child(toolbar_items)

	mat_box = BoxContainer.new()
	mat_box.add_theme_constant_override("separation", 5)
	mat_box.alignment = BoxContainer.ALIGNMENT_CENTER
	toolbar_items.add_child(mat_box)

	for ci in range(PALETTE.size()):
		var cb := make_btn(MAT_NAMES[ci], Vector2(92, 26))
		cb.add_theme_font_size_override("font_size", 12)
		var csb := StyleBoxFlat.new()
		csb.bg_color = PALETTE[ci].darkened(0.28)
		csb.set_corner_radius_all(6)
		csb.set_border_width_all(2)
		csb.border_color = PALETTE[ci]
		cb.add_theme_stylebox_override("normal", csb)
		cb.add_theme_stylebox_override("hover", csb)
		cb.add_theme_stylebox_override("pressed", csb)
		var cidx := ci
		cb.pressed.connect(func(): select_color(cidx))
		mat_box.add_child(cb)
		color_btns.append(cb)
	update_color_buttons()

	type_scroll = ScrollContainer.new()
	type_scroll.custom_minimum_size = Vector2(680, 72)
	type_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	type_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	toolbar_items.add_child(type_scroll)

	type_box = BoxContainer.new()
	type_box.add_theme_constant_override("separation", 6)
	type_scroll.add_child(type_box)

	for i in range(TOOL_NAMES.size()):
		var b := make_btn(TOOL_NAMES[i], Vector2(102, 62))
		b.icon = TownDetails.make_tool_icon(i)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 12)
		var idx := i
		b.pressed.connect(func(): select_block_type(idx))
		type_box.add_child(b)
		type_btns.append(b)
	update_type_buttons()
	apply_toolbar_dock()
	update_arrow_btn()

	# --- МЕНЮ / ЕКРАНИ ---
	ui_root = CanvasLayer.new()
	add_child(ui_root)

	# MAIN
	screen_main = Control.new(); screen_main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(screen_main)
	var bg1 := ColorRect.new(); bg1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg1.color = Color(0.03, 0.08, 0.13, 0.72); screen_main.add_child(bg1)
	var c1 := CenterContainer.new(); c1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen_main.add_child(c1)
	var p1 := PanelContainer.new(); p1.add_theme_stylebox_override("panel", make_panel_style()); c1.add_child(p1)
	var v1 := VBoxContainer.new(); v1.add_theme_constant_override("separation", 14); p1.add_child(v1)
	var t1 := Label.new()
	t1.text = "Rafasceper"; t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t1.add_theme_font_size_override("font_size", 52); t1.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	v1.add_child(t1)
	var sp1 := Control.new(); sp1.custom_minimum_size = Vector2(0, 8); v1.add_child(sp1)
	var b_play := make_btn("Грати"); b_play.pressed.connect(func(): show_screen("projects")); v1.add_child(b_play)
	var b_ach := make_btn("Досягнення"); b_ach.pressed.connect(func(): show_screen("achievements")); v1.add_child(b_ach)
	var b_gal := make_btn("Галерея фото"); b_gal.pressed.connect(func(): show_screen("gallery")); v1.add_child(b_gal)
	var b_set := make_btn("Налаштування"); b_set.pressed.connect(func(): show_screen("settings")); v1.add_child(b_set)
	var b_quit := make_btn("Вийти з гри"); b_quit.pressed.connect(func(): get_tree().quit()); v1.add_child(b_quit)

	# PROJECTS
	screen_proj = Control.new(); screen_proj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(screen_proj)
	var bg2 := ColorRect.new(); bg2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg2.color = Color(0.03, 0.08, 0.13, 0.78); screen_proj.add_child(bg2)
	var c2 := CenterContainer.new(); c2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen_proj.add_child(c2)
	var p2 := PanelContainer.new(); p2.add_theme_stylebox_override("panel", make_panel_style()); p2.custom_minimum_size = Vector2(600, 460); c2.add_child(p2)
	var v2 := VBoxContainer.new(); v2.add_theme_constant_override("separation", 12); p2.add_child(v2)
	var t2 := Label.new()
	t2.text = "Проєкти"; t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t2.add_theme_font_size_override("font_size", 30); t2.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	v2.add_child(t2)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(520, 240); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v2.add_child(sc)
	proj_list_box = VBoxContainer.new(); proj_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; proj_list_box.add_theme_constant_override("separation", 8); sc.add_child(proj_list_box)
	var h2 := HBoxContainer.new(); h2.add_theme_constant_override("separation", 8); v2.add_child(h2)
	proj_name_edit = LineEdit.new(); proj_name_edit.placeholder_text = "Назва нового проєкту..."; proj_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; proj_name_edit.custom_minimum_size = Vector2(280, 40); h2.add_child(proj_name_edit)
	var b_new := make_btn("Новий", Vector2(110, 40)); b_new.pressed.connect(func(): create_new_project(proj_name_edit.text)); h2.add_child(b_new)
	var b_back2 := make_btn("Назад", Vector2(520, 40)); b_back2.pressed.connect(func(): show_screen("main")); v2.add_child(b_back2)

	# SETTINGS
	screen_set = Control.new(); screen_set.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(screen_set)
	var bg3 := ColorRect.new(); bg3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg3.color = Color(0.03, 0.08, 0.13, 0.78); screen_set.add_child(bg3)
	var c3 := CenterContainer.new(); c3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen_set.add_child(c3)
	var p3 := PanelContainer.new(); p3.add_theme_stylebox_override("panel", make_panel_style()); p3.custom_minimum_size = Vector2(500, 360); c3.add_child(p3)
	var v3 := VBoxContainer.new(); v3.add_theme_constant_override("separation", 14); p3.add_child(v3)
	var t3 := Label.new()
	t3.text = "Налаштування"; t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t3.add_theme_font_size_override("font_size", 30); t3.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	v3.add_child(t3)
	var l_vol := Label.new(); l_vol.text = "Загальна гучність"; l_vol.add_theme_font_size_override("font_size", 17); v3.add_child(l_vol)
	vol_slider = HSlider.new(); vol_slider.min_value = 0.0; vol_slider.max_value = 100.0; vol_slider.step = 1.0; vol_slider.value = master_volume; vol_slider.custom_minimum_size = Vector2(400, 30)
	vol_slider.value_changed.connect(func(val: float):
		master_volume = val
		apply_master_volume(val)
		save_settings()
	)
	v3.add_child(vol_slider)
	lang_btn = make_btn("Мова: Українська" if lang_ukr else "Мова: English (скоро)", Vector2(400, 42))
	lang_btn.pressed.connect(func():
		lang_ukr = not lang_ukr
		lang_btn.text = "Мова: Українська" if lang_ukr else "Мова: English (скоро)"
		save_settings()
	)
	v3.add_child(lang_btn)
	music_btn = make_btn("Музика: " + AudioGen.get_track_names()[current_track], Vector2(400, 42))
	music_btn.pressed.connect(func(): show_screen("music"))
	v3.add_child(music_btn)
	var b_back3 := make_btn("Назад", Vector2(400, 42)); b_back3.pressed.connect(func(): show_screen("main")); v3.add_child(b_back3)

	# MUSIC 3D TURNTABLE MINI-GAME
	screen_music = MusicPlayer3D.new()
	ui_root.add_child(screen_music)
	screen_music.track_previewed.connect(func(idx: int):
		if idx < 0:
			bgm_player.stop()
		else:
			bgm_player.stream = AudioGen.make_track(idx)
			bgm_player.play()
	)
	screen_music.track_confirmed.connect(func(idx: int):
		current_track = clampi(idx, 0, AudioGen.get_track_names().size() - 1)
		bgm_player.stream = AudioGen.make_track(current_track)
		bgm_player.play()
		if music_btn: music_btn.text = "Музика: " + AudioGen.get_track_names()[current_track]
		save_settings()
		show_screen("settings")
	)
	screen_music.closed.connect(func():
		bgm_player.stream = AudioGen.make_track(current_track)
		bgm_player.play()
		show_screen("settings")
	)

	# ACHIEVEMENTS LIBRARY
	screen_ach = Control.new(); screen_ach.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(screen_ach)
	var bg_a := ColorRect.new(); bg_a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg_a.color = Color(0.03, 0.08, 0.13, 0.84); screen_ach.add_child(bg_a)
	var ca := CenterContainer.new(); ca.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen_ach.add_child(ca)
	var pa := PanelContainer.new(); pa.add_theme_stylebox_override("panel", make_panel_style()); pa.custom_minimum_size = Vector2(680, 520); ca.add_child(pa)
	var va := VBoxContainer.new(); va.add_theme_constant_override("separation", 10); pa.add_child(va)
	var ta := Label.new()
	ta.text = "Бібліотека Досягнень"; ta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ta.add_theme_font_size_override("font_size", 30); ta.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	va.add_child(ta)
	var sc_a := ScrollContainer.new(); sc_a.custom_minimum_size = Vector2(620, 370); sc_a.size_flags_vertical = Control.SIZE_EXPAND_FILL; va.add_child(sc_a)
	goals_list_v = VBoxContainer.new(); goals_list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; goals_list_v.add_theme_constant_override("separation", 8); sc_a.add_child(goals_list_v)
	var b_back_a := make_btn("Назад", Vector2(620, 40)); b_back_a.pressed.connect(func(): show_screen("main")); va.add_child(b_back_a)

	# PHOTO GALLERY VIEWER
	screen_gallery = Control.new(); screen_gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui_root.add_child(screen_gallery)
	var bg_g := ColorRect.new(); bg_g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg_g.color = Color(0.03, 0.08, 0.13, 0.88); screen_gallery.add_child(bg_g)
	var cg := CenterContainer.new(); cg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen_gallery.add_child(cg)
	var pg := PanelContainer.new(); pg.add_theme_stylebox_override("panel", make_panel_style()); pg.custom_minimum_size = Vector2(820, 560); cg.add_child(pg)
	var vg := VBoxContainer.new(); vg.add_theme_constant_override("separation", 10); pg.add_child(vg)
	var tg := Label.new()
	tg.text = "Галерея знімків (F12 у грі — нове фото)"; tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tg.add_theme_font_size_override("font_size", 26); tg.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	vg.add_child(tg)
	var hg := HBoxContainer.new(); hg.add_theme_constant_override("separation", 14); hg.size_flags_vertical = Control.SIZE_EXPAND_FILL; vg.add_child(hg)
	var sc_g := ScrollContainer.new(); sc_g.custom_minimum_size = Vector2(260, 400); hg.add_child(sc_g)
	gallery_grid = GridContainer.new(); gallery_grid.columns = 1; gallery_grid.add_theme_constant_override("v_separation", 8); sc_g.add_child(gallery_grid)
	var pv_v := VBoxContainer.new(); pv_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pv_v.add_theme_constant_override("separation", 8); hg.add_child(pv_v)
	gallery_preview_rect = TextureRect.new()
	gallery_preview_rect.custom_minimum_size = Vector2(490, 340)
	gallery_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gallery_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pv_v.add_child(gallery_preview_rect)
	gallery_preview_lbl = Label.new(); gallery_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; gallery_preview_lbl.add_theme_font_size_override("font_size", 14); pv_v.add_child(gallery_preview_lbl)
	var b_back_g := make_btn("Назад", Vector2(760, 40)); b_back_g.pressed.connect(func(): show_screen("main")); vg.add_child(b_back_g)

	show_screen("main")

func update_pin_btn() -> void:
	if not toolbar_pin_btn: return
	toolbar_pin_btn.modulate = Color(1.0, 0.92, 0.65) if toolbar_pinned else Color(0.65, 0.72, 0.80)

func update_arrow_btn() -> void:
	if not toolbar_arrow_btn: return
	if toolbar_items: toolbar_items.visible = not toolbar_collapsed
	if toolbar_dock == 0: toolbar_arrow_btn.text = "▴" if toolbar_collapsed else "▾"
	elif toolbar_dock == 2: toolbar_arrow_btn.text = "▾" if toolbar_collapsed else "▴"
	elif toolbar_dock == 1: toolbar_arrow_btn.text = "▸" if toolbar_collapsed else "◂"
	else: toolbar_arrow_btn.text = "◂" if toolbar_collapsed else "▸"

func _on_toolbar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			toolbar_dragging = true
			toolbar_drag_offset = get_viewport().get_mouse_position() - toolbar_panel.global_position
		elif toolbar_dragging:
			toolbar_dragging = false
			var vp_sz := get_viewport().get_visible_rect().size
			var c := toolbar_panel.global_position + toolbar_panel.size * 0.5
			var d_bot := vp_sz.y - c.y
			var d_top := c.y
			var d_left := c.x
			var d_right := vp_sz.x - c.x
			var m := minf(minf(d_bot, d_top), minf(d_left, d_right))
			if m == d_left: toolbar_dock = 1
			elif m == d_right: toolbar_dock = 3
			elif m == d_top: toolbar_dock = 2
			else: toolbar_dock = 0
			apply_toolbar_dock()
			update_arrow_btn()
			save_settings()
	elif event is InputEventMouseMotion and toolbar_dragging:
		toolbar_panel.global_position = get_viewport().get_mouse_position() - toolbar_drag_offset

func apply_toolbar_dock() -> void:
	if not toolbar_mc: return
	var is_vert := (toolbar_dock == 1 or toolbar_dock == 3)
	toolbar_items.vertical = not is_vert
	mat_box.vertical = is_vert
	type_box.vertical = is_vert
	if is_vert:
		type_scroll.custom_minimum_size = Vector2(114, 340)
		type_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		type_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		for cb in color_btns: cb.custom_minimum_size = Vector2(96, 28)
	else:
		type_scroll.custom_minimum_size = Vector2(680, 72)
		type_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		type_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		for cb in color_btns: cb.custom_minimum_size = Vector2(92, 26)
	if toolbar_dock == 0:
		toolbar_mc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		toolbar_mc.offset_left = 12; toolbar_mc.offset_right = -12
		toolbar_mc.offset_top = -170; toolbar_mc.offset_bottom = -8
	elif toolbar_dock == 2:
		toolbar_mc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		toolbar_mc.offset_left = 12; toolbar_mc.offset_right = -12
		toolbar_mc.offset_top = 64; toolbar_mc.offset_bottom = 226
	elif toolbar_dock == 1:
		toolbar_mc.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		toolbar_mc.offset_left = 8; toolbar_mc.offset_right = 248
		toolbar_mc.offset_top = 64; toolbar_mc.offset_bottom = -12
	else:
		toolbar_mc.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		toolbar_mc.offset_left = -248; toolbar_mc.offset_right = -8
		toolbar_mc.offset_top = 64; toolbar_mc.offset_bottom = -12

func select_block_type(t: int) -> void:
	current_type = clampi(t, 0, TOOL_NAMES.size() - 1)
	update_type_buttons()

func select_color(c: int) -> void:
	current_color = clampi(c, 0, PALETTE.size() - 1)
	update_color_buttons()

func update_color_buttons() -> void:
	for i in range(color_btns.size()):
		var b := color_btns[i]
		var sb := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		if i == current_color:
			sb.border_color = Color(1.0, 0.96, 0.82)
			sb.set_border_width_all(3)
		else:
			sb.border_color = Color(0.15, 0.20, 0.26, 0.8)
			sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)

func get_block_type(g: Vector3i) -> int:
	var v = blocks.get(g, null)
	if v is Vector2i: return v.x
	if v is int: return v
	return 0

func get_block_color(g: Vector3i) -> int:
	var v = blocks.get(g, null)
	if v is Vector2i: return clampi(v.y, 0, PALETTE.size() - 1)
	return 6

func apply_master_volume(val: float) -> void:
	var lin := clampf(val / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(lin, 0.0001)))

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK: return
	master_volume = float(cfg.get_value("audio", "master_volume", 80.0))
	# Check rack/track clamp & add smooth boat bounds cache
	current_track = clampi(int(cfg.get_value("audio", "current_track", 0)), 0, 4)
	is_night = bool(cfg.get_value("world", "is_night", true))
	time_mode = clampi(int(cfg.get_value("world", "time_mode", 0 if is_night else 2)), 0, 3)
	var saved_goals = cfg.get_value("progress", "unlocked_goals", {})
	if saved_goals is Dictionary: unlocked_goals = saved_goals.duplicate()
	projects_created = int(cfg.get_value("progress", "projects_created", 0))
	photos_saved = int(cfg.get_value("progress", "photos_saved", 0))
	lang_ukr = bool(cfg.get_value("ui", "lang_ukr", true))
	toolbar_pinned = bool(cfg.get_value("ui", "toolbar_pinned", false))
	toolbar_dock = clampi(int(cfg.get_value("ui", "toolbar_dock", 0)), 0, 3)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "current_track", current_track)
	cfg.set_value("world", "is_night", is_night)
	cfg.set_value("world", "time_mode", time_mode)
	cfg.set_value("progress", "unlocked_goals", unlocked_goals)
	cfg.set_value("progress", "projects_created", projects_created)
	cfg.set_value("progress", "photos_saved", photos_saved)
	cfg.set_value("ui", "lang_ukr", lang_ukr)
	cfg.set_value("ui", "toolbar_pinned", toolbar_pinned)
	cfg.set_value("ui", "toolbar_dock", toolbar_dock)
	cfg.save(SETTINGS_PATH)

func update_type_buttons() -> void:
	for i in range(type_btns.size()):
		var b := type_btns[i]
		b.text = b.text.trim_prefix("● ")
		if i == current_type:
			b.modulate = Color(1.0, 0.92, 0.72)
			b.text = "● " + b.text
		else:
			b.modulate = Color(0.75, 0.80, 0.86)

func show_screen(s: String) -> void:
	current_screen = s
	var open := s != ""
	if ui_root: ui_root.visible = open
	if hud_layer: hud_layer.visible = not open
	if screen_main: screen_main.visible = (s == "main")
	if screen_proj: screen_proj.visible = (s == "projects")
	if screen_set: screen_set.visible = (s == "settings")
	if screen_music: screen_music.visible = (s == "music")
	if screen_ach: screen_ach.visible = (s == "achievements")
	if screen_gallery: screen_gallery.visible = (s == "gallery")
	if s == "projects": refresh_projects_list()
	if s == "music" and screen_music: screen_music.open_with_track(current_track)
	if s == "achievements": refresh_goals_ui()
	if s == "gallery": refresh_gallery_ui()

func refresh_projects_list() -> void:
	for ch in proj_list_box.get_children(): ch.queue_free()
	var files := DirAccess.get_files_at(PROJ_DIR)
	var found := false
	for f in files:
		if not f.ends_with(".json"): continue
		found = true
		var pname := f.get_basename()
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
		var b_load := make_btn(pname, Vector2(390, 38)); b_load.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b_load.pressed.connect(func(): load_project(pname)); row.add_child(b_load)
		var b_del := make_btn("✕", Vector2(46, 38))
		b_del.pressed.connect(func():
			var path := PROJ_DIR + "/" + pname + ".json"
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			refresh_projects_list()
		)
		row.add_child(b_del); proj_list_box.add_child(row)
	if not found:
		var empty_lbl := Label.new()
		empty_lbl.text = "Ще немає проєктів. Введи назву нижче і натисни «Новий»."
		empty_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.85))
		proj_list_box.add_child(empty_lbl)

func sanitize_name(raw: String) -> String:
	var s := raw.strip_edges()
	if s.is_empty(): s = "Острів_" + str(Time.get_ticks_msec() % 10000)
	for bad in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]: s = s.replace(bad, "_")
	return s

func create_new_project(raw_name: String) -> void:
	cur_project = sanitize_name(raw_name); has_active = true
	projects_created += 1
	save_settings()
	blocks.clear(); blocks[Vector3i(0, 0, 0)] = Vector2i(0, current_color); undo_stack.clear(); redo_stack.clear()
	rebuild_visuals(); save_project(); show_screen("")

func load_project(pname: String) -> void:
	var path := PROJ_DIR + "/" + pname + ".json"
	if not FileAccess.file_exists(path): return
	var f := FileAccess.open(path, FileAccess.READ)
	if not f: return
	var parsed = JSON.parse_string(f.get_as_text())
	blocks.clear()
	if parsed is Dictionary:
		var arr = parsed.get("blocks", [])
		if arr is Array:
			for item in arr:
				if item is Array and item.size() >= 3:
					var t := int(item[3]) if item.size() >= 4 else 0
					var c := int(item[4]) if item.size() >= 5 else 6
					blocks[Vector3i(int(item[0]), int(item[1]), int(item[2]))] = Vector2i(t, clampi(c, 0, PALETTE.size() - 1))
	elif parsed is Array:
		for item in parsed:
			if item is Array and item.size() >= 3:
				var t2 := int(item[3]) if item.size() >= 4 else 0
				var c2 := int(item[4]) if item.size() >= 5 else 6
				blocks[Vector3i(int(item[0]), int(item[1]), int(item[2]))] = Vector2i(t2, clampi(c2, 0, PALETTE.size() - 1))
	if blocks.is_empty(): blocks[Vector3i(0, 0, 0)] = Vector2i(0, 0)
	cur_project = pname; has_active = true; undo_stack.clear(); redo_stack.clear()
	rebuild_visuals(); show_screen("")

func save_project() -> void:
	if not has_active or cur_project.is_empty(): return
	var data := []
	for g_key in blocks.keys():
		var g: Vector3i = g_key
		data.append([g.x, g.y, g.z, get_block_type(g), get_block_color(g)])
	var f := FileAccess.open(PROJ_DIR + "/" + cur_project + ".json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"name": cur_project, "blocks": data}))

func make_voxel_switch(is_night_mode: bool) -> ImageTexture:
	var img := Image.create_empty(112, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cell := 4
	for iy in range(12):
		for ix in range(28):
			var gx: float = float(ix * cell) + 2.0; var gy: float = float(iy * cell) + 2.0
			var px := clampf(gx, 18.0, 94.0)
			var dist := Vector2(gx - px, gy - 24.0).length()
			var col := Color(0, 0, 0, 0)
			if dist <= 15.0:
				if gx < 56.0:
					if not is_night_mode:
						var ds := Vector2(gx - 34.0, gy - 24.0).length()
						if ds <= 6.2: col = Color(1.0, 0.93, 0.48)
						elif ds <= 10.5:
							var ang := atan2(gy - 24.0, gx - 34.0)
							col = Color(1.0, 0.74, 0.22) if absf(sin(ang * 4.0)) > 0.68 else Color(0.56, 0.72, 0.82)
						else: col = Color(0.56, 0.72, 0.82)
					else:
						col = Color(0.10, 0.16, 0.24)
						if Vector2(gx - 34.0, gy - 24.0).length() <= 6.2: col = Color(0.30, 0.39, 0.50)
				else:
					if is_night_mode:
						col = Color(0.06, 0.12, 0.22)
						var dm := Vector2(gx - 78.0, gy - 24.0).length()
						var dm2 := Vector2(gx - 82.5, gy - 21.0).length()
						if dm <= 7.2 and dm2 > 5.8: col = Color(1.0, 0.94, 0.62)
						elif dm <= 9.2 and dm > 7.2 and not (dm2 <= 6.2): col = Color(0.45, 0.55, 0.42)
						elif (ix == 18 and iy == 4) or (ix == 21 and iy == 3) or (ix == 20 and iy == 8): col = Color(1.0, 0.90, 0.55)
					else:
						col = Color(0.44, 0.56, 0.66)
						var dm3 := Vector2(gx - 78.0, gy - 24.0).length()
						var dm4 := Vector2(gx - 82.5, gy - 21.0).length()
						if dm3 <= 7.2 and dm4 > 5.8: col = Color(0.58, 0.68, 0.78)
			elif dist <= 21.5:
				var shade := 0.0
				if gy < 20.0: shade = 0.18
				elif gy > 28.0: shade = -0.16
				if (ix + iy) % 2 == 0: shade += 0.04
				col = Color(0.34 + shade, 0.45 + shade, 0.56 + shade, 1.0)
				if dist > 20.0: col = Color(0.14, 0.20, 0.28, 1.0)
			if col.a > 0.0:
				for dy in range(cell):
					for dx in range(cell): img.set_pixel(ix * cell + dx, iy * cell + dy, col)
	return ImageTexture.create_from_image(img)

func toggle_day_night() -> void:
	time_mode = (time_mode + 1) % 4
	is_night = (time_mode == 0)
	apply_day_night()
	save_settings()
	var mode_names: Array[String] = ["🌙 Ніч", "🌅 Світанок", "☀️ День", "🌇 Захід"]
	show_toast(mode_names[time_mode])

func apply_day_night() -> void:
	if hud_switch_btn: hud_switch_btn.texture_normal = sw_night_tex if (time_mode == 0 or time_mode == 3) else sw_day_tex
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	if time_mode == 0: # Ніч
		sun.rotation_degrees = Vector3(-42, 38, 0); sun.light_energy = 0.92; sun.light_color = Color(0.84, 0.90, 0.96)
		sky_mat.sky_top_color = Color(0.07, 0.19, 0.25); sky_mat.sky_horizon_color = Color(0.16, 0.31, 0.38)
		sky_mat.ground_bottom_color = Color(0.03, 0.11, 0.15); sky_mat.ground_horizon_color = Color(0.16, 0.31, 0.38)
		env.ambient_light_color = Color(0.40, 0.52, 0.62); env.ambient_light_energy = 0.78
		env.fog_light_color = Color(0.12, 0.25, 0.32); env.fog_density = 0.011; env.fog_sky_affect = 0.55
		window_mat.albedo_color = Color(1.0, 0.76, 0.34); window_mat.emission_enabled = true; window_mat.emission_energy_multiplier = 2.1
		if water_mat:
			water_mat.set_shader_parameter("shallow_color", Color(0.07, 0.25, 0.32))
			water_mat.set_shader_parameter("deep_color", Color(0.025, 0.11, 0.16))
			water_mat.set_shader_parameter("foam_color", Color(0.42, 0.58, 0.64))
	elif time_mode == 1: # Світанок
		sun.rotation_degrees = Vector3(-18, -50, 0); sun.light_energy = 1.05; sun.light_color = Color(1.0, 0.80, 0.66)
		sky_mat.sky_top_color = Color(0.28, 0.42, 0.64); sky_mat.sky_horizon_color = Color(0.94, 0.68, 0.58)
		sky_mat.ground_bottom_color = Color(0.18, 0.26, 0.38); sky_mat.ground_horizon_color = Color(0.94, 0.68, 0.58)
		env.ambient_light_color = Color(0.76, 0.64, 0.66); env.ambient_light_energy = 0.62
		env.fog_light_color = Color(0.86, 0.68, 0.62); env.fog_density = 0.0065; env.fog_sky_affect = 0.40
		window_mat.albedo_color = Color(1.0, 0.82, 0.48); window_mat.emission_enabled = true; window_mat.emission_energy_multiplier = 1.1
		if water_mat:
			water_mat.set_shader_parameter("shallow_color", Color(0.18, 0.40, 0.52))
			water_mat.set_shader_parameter("deep_color", Color(0.08, 0.20, 0.34))
			water_mat.set_shader_parameter("foam_color", Color(0.90, 0.78, 0.74))
	elif time_mode == 2: # День
		sun.rotation_degrees = Vector3(-48, 35, 0); sun.light_energy = 0.95; sun.light_color = Color(1.0, 0.95, 0.86)
		sky_mat.sky_top_color = Color(0.22, 0.46, 0.74); sky_mat.sky_horizon_color = Color(0.64, 0.78, 0.88)
		sky_mat.ground_bottom_color = Color(0.18, 0.36, 0.52); sky_mat.ground_horizon_color = Color(0.64, 0.78, 0.88)
		env.ambient_light_color = Color(0.64, 0.72, 0.82); env.ambient_light_energy = 0.58
		env.fog_light_color = Color(0.58, 0.72, 0.82); env.fog_density = 0.0018; env.fog_sky_affect = 0.15
		window_mat.albedo_color = Color(0.16, 0.27, 0.38); window_mat.emission_enabled = false; window_mat.emission_energy_multiplier = 0.0
		if water_mat:
			water_mat.set_shader_parameter("shallow_color", Color(0.10, 0.42, 0.58))
			water_mat.set_shader_parameter("deep_color", Color(0.04, 0.18, 0.30))
			water_mat.set_shader_parameter("foam_color", Color(0.78, 0.88, 0.92))
	else: # Захід
		sun.rotation_degrees = Vector3(-14, 145, 0); sun.light_energy = 1.15; sun.light_color = Color(1.0, 0.62, 0.36)
		sky_mat.sky_top_color = Color(0.18, 0.20, 0.42); sky_mat.sky_horizon_color = Color(0.96, 0.50, 0.32)
		sky_mat.ground_bottom_color = Color(0.10, 0.12, 0.24); sky_mat.ground_horizon_color = Color(0.96, 0.50, 0.32)
		env.ambient_light_color = Color(0.72, 0.48, 0.46); env.ambient_light_energy = 0.64
		env.fog_light_color = Color(0.84, 0.48, 0.38); env.fog_density = 0.0055; env.fog_sky_affect = 0.45
		window_mat.albedo_color = Color(1.0, 0.74, 0.30); window_mat.emission_enabled = true; window_mat.emission_energy_multiplier = 1.8
		if water_mat:
			water_mat.set_shader_parameter("shallow_color", Color(0.24, 0.32, 0.42))
			water_mat.set_shader_parameter("deep_color", Color(0.08, 0.12, 0.24))
			water_mat.set_shader_parameter("foam_color", Color(0.95, 0.70, 0.56))

func setup_cursor() -> void:
	var sz := 24
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var out := Color(0.09, 0.13, 0.18, 1.0)
	var fill := Color(0.96, 0.92, 0.84, 1.0)
	var hi := Color(1.0, 0.98, 0.94, 1.0)
	var poly := PackedVector2Array([
		Vector2(2, 2), Vector2(2, 18), Vector2(6.5, 14.0),
		Vector2(9.5, 20.5), Vector2(12.2, 19.2), Vector2(9.2, 12.8), Vector2(14.5, 12.5)
	])
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			if Geometry2D.is_point_in_polygon(p, poly):
				var near_edge := false
				for i in range(poly.size()):
					var a := poly[i]; var b := poly[(i + 1) % poly.size()]
					if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 1.25:
						near_edge = true; break
				if near_edge: img.set_pixel(x, y, out)
				else: img.set_pixel(x, y, hi if p.x + p.y < 14.0 else fill)
	var tex := ImageTexture.create_from_image(img)
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, Vector2(2, 2))
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_POINTING_HAND, Vector2(2, 2))

func setup_audio() -> void:
	sfx_place = AudioStreamPlayer.new(); sfx_place.stream = AudioGen.make_clay_sound(true); sfx_place.volume_db = -5.0; add_child(sfx_place)
	sfx_remove = AudioStreamPlayer.new(); sfx_remove.stream = AudioGen.make_clay_sound(false); sfx_remove.volume_db = -6.0; add_child(sfx_remove)
	sfx_water = AudioStreamPlayer.new(); sfx_water.stream = AudioGen.make_water_splash_soft(); sfx_water.volume_db = -7.0; add_child(sfx_water)
	sfx_chime = AudioStreamPlayer.new(); sfx_chime.stream = AudioGen.make_chime_sound(); sfx_chime.volume_db = -6.0; add_child(sfx_chime)
	bgm_player = AudioStreamPlayer.new(); bgm_player.stream = AudioGen.make_track(current_track); bgm_player.volume_db = -13.0; add_child(bgm_player); bgm_player.play()

func play_clay(is_place: bool) -> void:
	if is_place: sfx_place.pitch_scale = randf_range(0.92, 1.08); sfx_place.play()
	else: sfx_remove.pitch_scale = randf_range(0.92, 1.08); sfx_remove.play()

func play_water() -> void:
	sfx_water.pitch_scale = randf_range(0.94, 1.08); sfx_water.play()

func setup_birds() -> void:
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.94, 0.95, 0.96)
	bmat.roughness = 0.7
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	# Simple V-shaped gull silhouette
	add_quad(v, n, idx, Vector3(0.0, 0.0, -0.06), Vector3(0.22, 0.06, 0.04), Vector3(0.22, 0.06, -0.02), Vector3(0.0, 0.0, 0.04), Vector3.UP)
	add_quad(v, n, idx, Vector3(0.0, 0.0, 0.04), Vector3(-0.22, 0.06, -0.02), Vector3(-0.22, 0.06, 0.04), Vector3(0.0, 0.0, -0.06), Vector3.UP)
	var bmesh := make_mesh(v, n, idx)
	for i in range(6):
		var mi := MeshInstance3D.new()
		mi.mesh = bmesh
		mi.material_override = bmat
		add_child(mi)
		birds.append({
			"node": mi,
			"radius": 5.5 + float(i) * 1.4,
			"speed": 0.22 + float(i % 3) * 0.06,
			"angle": float(i) * 1.1,
			"height": 5.8 + float(i % 4) * 0.9
		})

func update_birds(delta: float) -> void:
	for b in birds:
		b["angle"] += float(b["speed"]) * delta
		var a: float = float(b["angle"])
		var r: float = float(b["radius"])
		var h: float = float(b["height"]) + sin(a * 2.0) * 0.25
		var node: MeshInstance3D = b["node"]
		node.position = Vector3(cam_target.x + cos(a) * r, h, cam_target.z + sin(a) * r)
		node.rotation.y = -a
		node.rotation.z = 0.18

func setup_boats() -> void:
	var hull_cols: Array[Color] = [Color(0.46, 0.28, 0.18), Color(0.28, 0.42, 0.52), Color(0.56, 0.30, 0.24)]
	var sail_cols: Array[Color] = [Color(0.95, 0.92, 0.84), Color(0.96, 0.84, 0.58), Color(0.92, 0.94, 0.96)]
	for i in range(3):
		var bnode := TownGoals.make_boat_node(hull_cols[i], sail_cols[i])
		add_child(bnode)
		boats.append({
			"node": bnode,
			"radius": 6.8 + float(i) * 2.2,
			"speed": 0.11 + float(i) * 0.035,
			"angle": float(i) * 2.1,
			"phase": float(i) * 1.7
		})

func update_boats(delta: float) -> void:
	var center := Vector2(0.5, 0.5)
	var max_r := 3.5
	if not blocks.is_empty():
		var sum := Vector2.ZERO
		for g_key in blocks.keys():
			var g: Vector3i = g_key
			sum += Vector2(float(g.x) + 0.5, float(g.z) + 0.5)
		center = sum / float(blocks.size())
		for g_key in blocks.keys():
			var g: Vector3i = g_key
			var d := Vector2(float(g.x) + 0.5, float(g.z) + 0.5).distance_to(center)
			if d > max_r: max_r = d
	for i in range(boats.size()):
		var b: Dictionary = boats[i]
		b["angle"] = float(b["angle"]) + float(b["speed"]) * delta
		b["phase"] = float(b["phase"]) + delta * 1.8
		var a: float = float(b["angle"])
		var target_r := max_r + 2.6 + float(i) * 2.1
		var cur_r: float = float(b["radius"])
		var r := lerpf(cur_r, target_r, delta * 1.8)
		# Extra local push-out if a stray dock/block lies near the boat path
		var px := center.x + cos(a) * r
		var pz := center.y + sin(a) * r
		var gx := floori(px); var gz := floori(pz)
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				if blocks.has(Vector3i(gx + ox, 0, gz + oz)):
					r += 1.6
					px = center.x + cos(a) * r
					pz = center.y + sin(a) * r
					break
		b["radius"] = r
		var ph: float = float(b["phase"])
		var node: Node3D = b["node"]
		node.position = Vector3(px, 0.14 + sin(ph) * 0.035, pz)
		node.rotation.y = -a
		node.rotation.z = sin(ph * 0.8) * 0.06

func show_toast(msg: String, dur := 2.8) -> void:
	if not toast_lbl: return
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_timer = dur

func refresh_goals_ui() -> void:
	var stats := TownGoals.compute_stats(blocks, DIRS4, projects_created, photos_saved)
	var fresh := TownGoals.check_newly_unlocked(stats, unlocked_goals)
	if not fresh.is_empty():
		save_settings()
		if sfx_chime: sfx_chime.play()
		show_toast("🏆 Отримано досягнення: " + str(fresh[0]["title"]) + "!", 3.8)
	var done_cnt := 0
	for def in TownGoals.GOAL_DEFS:
		if bool(unlocked_goals.get(str(def["id"]), false)): done_cnt += 1
	if not goals_list_v: return
	for ch in goals_list_v.get_children(): ch.queue_free()
	var hdr := Label.new()
	hdr.text = "Відкрито: %d / %d" % [done_cnt, TownGoals.GOAL_DEFS.size()]
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.90, 0.68))
	goals_list_v.add_child(hdr)
	for def in TownGoals.GOAL_DEFS:
		var gid: String = str(def["id"])
		var target: int = int(def["target"])
		var ok: bool = bool(unlocked_goals.get(gid, false))
		var prog := mini(TownGoals.get_progress(gid, stats), target)
		var card := PanelContainer.new()
		var csb := make_panel_style(Color(0.11, 0.19, 0.22, 0.92) if ok else Color(0.07, 0.10, 0.15, 0.88), Color(0.55, 0.82, 0.56, 0.9) if ok else Color(0.28, 0.34, 0.42, 0.7))
		csb.content_margin_left = 14; csb.content_margin_right = 14
		csb.content_margin_top = 8; csb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", csb)
		var cv := HBoxContainer.new(); cv.add_theme_constant_override("separation", 12); card.add_child(cv)
		var icon_lbl := Label.new()
		icon_lbl.text = "✅" if ok else "🔒"
		icon_lbl.add_theme_font_size_override("font_size", 22)
		cv.add_child(icon_lbl)
		var tv := VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_child(tv)
		var tl := Label.new()
		tl.text = str(def["title"])
		tl.add_theme_font_size_override("font_size", 16)
		tl.add_theme_color_override("font_color", Color(0.86, 0.98, 0.78) if ok else Color(0.86, 0.88, 0.92))
		tv.add_child(tl)
		var dl := Label.new()
		dl.text = str(def["desc"])
		dl.add_theme_font_size_override("font_size", 13)
		dl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.84))
		tv.add_child(dl)
		var pl := Label.new()
		pl.text = "Отримано" if ok else ("%d / %d" % [prog, target])
		pl.add_theme_font_size_override("font_size", 14)
		pl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.56) if ok else Color(0.62, 0.70, 0.78))
		cv.add_child(pl)
		goals_list_v.add_child(card)

func refresh_gallery_ui() -> void:
	if not gallery_grid: return
	for ch in gallery_grid.get_children(): ch.queue_free()
	var dir_path := "user://screenshots"
	if not DirAccess.dir_exists_absolute(dir_path):
		gallery_preview_rect.texture = null
		gallery_preview_lbl.text = "Ще немає знімків. Натисни F12 під час гри!"
		return
	var files := DirAccess.get_files_at(dir_path)
	var found := false
	for f in files:
		if not f.ends_with(".png"): continue
		found = true
		var fname: String = f
		var b := make_btn(fname, Vector2(236, 36))
		b.add_theme_font_size_override("font_size", 12)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			var img := Image.load_from_file(dir_path + "/" + fname)
			if img:
				gallery_preview_rect.texture = ImageTexture.create_from_image(img)
				gallery_preview_lbl.text = fname
		)
		gallery_grid.add_child(b)
	if not found:
		gallery_preview_rect.texture = null
		gallery_preview_lbl.text = "Ще немає знімків. Натисни F12 під час гри!"
	elif gallery_grid.get_child_count() > 0:
		var first_btn := gallery_grid.get_child(0) as Button
		if first_btn: first_btn.emit_signal("pressed")

func take_photo_postcard() -> void:
	var dir := DirAccess.open("user://")
	if dir and not dir.dir_exists("screenshots"):
		dir.make_dir("screenshots")
	hud_layer.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	hud_layer.visible = true
	var fname := "rafasceper_%d.png" % Time.get_unix_time_from_system()
	var full_path := "user://screenshots/" + fname
	if img and img.save_png(ProjectSettings.globalize_path(full_path)) == OK:
		photos_saved += 1
		save_settings()
		if sfx_chime: sfx_chime.play()
		show_toast("📷 Фото збережено у Галерею!", 2.8)
		refresh_goals_ui()

func _process(delta: float) -> void:
	update_birds(delta)
	update_boats(delta)
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and toast_lbl:
			toast_lbl.visible = false
	if current_screen != "":
		preview.visible = false; return
	if toolbar_panel and not toolbar_dragging:
		var mp := get_viewport().get_mouse_position()
		var vp_sz := get_viewport().get_visible_rect().size
		var panel_rect := Rect2(toolbar_panel.global_position - Vector2(18, 18), toolbar_panel.size + Vector2(36, 36))
		var edge_hover := false
		if toolbar_dock == 0: edge_hover = mp.y >= vp_sz.y - 36.0 and absf(mp.x - vp_sz.x * 0.5) < 260.0
		elif toolbar_dock == 2: edge_hover = mp.y <= 92.0 and absf(mp.x - vp_sz.x * 0.5) < 260.0
		elif toolbar_dock == 1: edge_hover = mp.x <= 36.0 and absf(mp.y - vp_sz.y * 0.5) < 240.0
		else: edge_hover = mp.x >= vp_sz.x - 36.0 and absf(mp.y - vp_sz.y * 0.5) < 240.0
		toolbar_open = toolbar_pinned or panel_rect.has_point(mp) or edge_hover
		toolbar_slide_t = move_toward(toolbar_slide_t, 1.0 if toolbar_open else 0.0, delta * 8.0)
		var sm := toolbar_slide_t * toolbar_slide_t * (3.0 - 2.0 * toolbar_slide_t)
		if toolbar_dock == 0:
			var y_off := lerpf(132.0, 0.0, sm)
			toolbar_mc.offset_top = -170.0 + y_off; toolbar_mc.offset_bottom = -8.0 + y_off
		elif toolbar_dock == 2:
			var y_off2 := lerpf(-140.0, 0.0, sm)
			toolbar_mc.offset_top = 64.0 + y_off2; toolbar_mc.offset_bottom = 226.0 + y_off2
		elif toolbar_dock == 1:
			var x_off := lerpf(-215.0, 0.0, sm)
			toolbar_mc.offset_left = 8.0 + x_off; toolbar_mc.offset_right = 248.0 + x_off
		else:
			var x_off2 := lerpf(215.0, 0.0, sm)
			toolbar_mc.offset_left = -248.0 + x_off2; toolbar_mc.offset_right = -8.0 + x_off2
	var move := Vector3.ZERO
	var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)); var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	if Input.is_key_pressed(KEY_W): move += fwd
	if Input.is_key_pressed(KEY_S): move -= fwd
	if Input.is_key_pressed(KEY_D): move += right
	if Input.is_key_pressed(KEY_A): move -= right
	if move.length_squared() > 0.0:
		cam_target += move.normalized() * delta * (7.0 + cam_dist * 0.45)
		cam_target.x = clamp(cam_target.x, -80.0, 80.0); cam_target.z = clamp(cam_target.z, -80.0, 80.0); cam_target.y = clamp(cam_target.y, 0.0, 25.0)
	if Input.is_key_pressed(KEY_Q): cam_yaw -= delta * 1.6
	if Input.is_key_pressed(KEY_E): cam_yaw += delta * 1.6
	if Input.is_key_pressed(KEY_R): cam_pitch = clamp(cam_pitch + delta * 1.2, 0.15, 1.35)
	if Input.is_key_pressed(KEY_F): cam_pitch = clamp(cam_pitch - delta * 1.2, 0.15, 1.35)
	update_camera()
	if selecting:
		var cell := ground_cell_from_mouse()
		if cell.x != 999999 and cell != sel_end: sel_end = cell; update_selection_visual()
		preview.visible = false
	else:
		var hit := raycast_grid()
		if current_type == 8:
			if not hit.is_empty() and blocks.has(hit.block_pos):
				preview.visible = true; preview.position = Vector3(hit.block_pos) + Vector3(0.5, 0.5 + BASE_LIFT, 0.5)
				preview.scale = Vector3(1.03, 1.03, 1.03)
			else: preview.visible = false
		elif not hit.is_empty() and hit.place_pos.y >= 0 and not blocks.has(hit.place_pos):
			preview.visible = true; preview.position = Vector3(hit.place_pos) + Vector3(0.5, 0.5 + BASE_LIFT, 0.5)
			if current_type == 2 or current_type == 6: preview.scale = Vector3(0.75, 0.98, 0.75)
			elif current_type == 4 or current_type == 5: preview.scale = Vector3(1.0, 0.25, 1.0); preview.position.y -= 0.36
			elif current_type == 7: preview.scale = Vector3(0.35, 0.95, 0.35)
			else: preview.scale = Vector3(1, 1, 1)
		else: preview.visible = false

func update_camera() -> void:
	var offset := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	cam.position = cam_target + offset; cam.look_at(cam_target)

func ground_cell_from_mouse() -> Vector2i:
	var mp := get_viewport().get_mouse_position()
	var origin := cam.project_ray_origin(mp); var dir := cam.project_ray_normal(mp)
	if dir.y >= -0.0001: return Vector2i(999999, 999999)
	var t := -origin.y / dir.y
	if t < 0.0: return Vector2i(999999, 999999)
	var p := origin + dir * t
	return Vector2i(floori(p.x), floori(p.z))

func update_selection_visual() -> void:
	var minx := mini(sel_start.x, sel_end.x); var maxx := maxi(sel_start.x, sel_end.x)
	var minz := mini(sel_start.y, sel_end.y); var maxz := maxi(sel_start.y, sel_end.y)
	var max_y := 1.0 + BASE_LIFT
	for g_key in blocks.keys():
		var g: Vector3i = g_key
		if g.x >= minx and g.x <= maxx and g.z >= minz and g.z <= maxz: max_y = maxf(max_y, float(g.y) + 1.2 + BASE_LIFT)
	sel_mi.visible = true
	sel_mi.scale = Vector3(float(maxx - minx + 1) + 0.04, max_y, float(maxz - minz + 1) + 0.04)
	sel_mi.position = Vector3((float(minx) + float(maxx + 1)) * 0.5, max_y * 0.5, (float(minz) + float(maxz + 1)) * 0.5)

func finish_selection_delete() -> void:
	sel_mi.visible = false
	var minx := mini(sel_start.x, sel_end.x); var maxx := maxi(sel_start.x, sel_end.x)
	var minz := mini(sel_start.y, sel_end.y); var maxz := maxi(sel_start.y, sel_end.y)
	var to_remove: Array[Vector3i] = []
	for g_key in blocks.keys():
		var g: Vector3i = g_key
		if g.x >= minx and g.x <= maxx and g.z >= minz and g.z <= maxz: to_remove.append(g)
	if to_remove.is_empty(): return
	push_undo()
	for g in to_remove: blocks.erase(g)
	rebuild_visuals(); play_clay(false); save_project()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if current_screen == "": show_screen("main")
			elif current_screen != "main": show_screen("main")
			return
		if current_screen != "": return
		if event.keycode == KEY_F12: take_photo_postcard(); return
		if event.keycode == KEY_1: select_block_type(0); return
		if event.keycode == KEY_2: select_block_type(1); return
		if event.keycode == KEY_3: select_block_type(2); return
		if event.keycode == KEY_4: select_block_type(3); return
		if event.keycode == KEY_5: select_block_type(4); return
		if event.keycode == KEY_6: select_block_type(5); return
		if event.keycode == KEY_7: select_block_type(6); return
		if event.keycode == KEY_8: select_block_type(7); return
		if event.keycode == KEY_9: select_block_type(8); return
		if event.keycode == KEY_Z and Input.is_key_pressed(KEY_CTRL):
			if Input.is_key_pressed(KEY_SHIFT): redo()
			else: undo()
		elif event.keycode == KEY_Y and Input.is_key_pressed(KEY_CTRL):
			redo()
		return
	if current_screen != "": return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			orbiting = event.pressed; panning = event.pressed and Input.is_key_pressed(KEY_SHIFT)
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var mp := get_viewport().get_mouse_position()
			if toolbar_panel and Rect2(toolbar_panel.global_position, toolbar_panel.size).has_point(mp):
				var step := -48 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 48
				if toolbar_dock == 1 or toolbar_dock == 3:
					type_scroll.scroll_vertical += step
				else:
					type_scroll.scroll_horizontal += step
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				cam_dist = max(2.5, cam_dist - 0.8)
			else:
				cam_dist = min(45.0, cam_dist + 0.8)
			update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if Input.is_key_pressed(KEY_ALT):
					var hit_pick := raycast_grid()
					if not hit_pick.is_empty() and blocks.has(hit_pick.block_pos):
						select_block_type(get_block_type(hit_pick.block_pos))
						select_color(get_block_color(hit_pick.block_pos))
				elif Input.is_key_pressed(KEY_SHIFT):
					var cell := ground_cell_from_mouse()
					if cell.x != 999999: selecting = true; sel_start = cell; sel_end = cell; update_selection_visual()
				else:
					var hit := raycast_grid()
					if not hit.is_empty():
						if current_type == 8:
							paint_block(hit.block_pos, current_color)
						else:
							place_block(hit.place_pos, current_type)
			elif selecting:
				selecting = false; finish_selection_delete()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			var hit := raycast_grid()
			if not hit.is_empty(): remove_block(hit.block_pos)

	if event is InputEventMouseMotion and orbiting:
		if panning:
			var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)); var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
			cam_target -= right * event.relative.x * 0.012 * cam_dist * 0.1
			cam_target += fwd * event.relative.y * 0.012 * cam_dist * 0.1
			cam_target.x = clamp(cam_target.x, -80.0, 80.0); cam_target.z = clamp(cam_target.z, -80.0, 80.0)
		else:
			cam_yaw -= event.relative.x * 0.006; cam_pitch = clamp(cam_pitch + event.relative.y * 0.006, 0.15, 1.35)
		update_camera()

func push_undo() -> void:
	undo_stack.append(blocks.duplicate())
	redo_stack.clear()
	if undo_stack.size() > MAX_UNDO: undo_stack.pop_front()

func undo() -> void:
	if undo_stack.is_empty(): return
	redo_stack.append(blocks.duplicate())
	blocks = undo_stack.pop_back()
	rebuild_visuals(); play_clay(false); save_project()

func redo() -> void:
	if redo_stack.is_empty(): return
	undo_stack.append(blocks.duplicate())
	blocks = redo_stack.pop_back()
	rebuild_visuals(); play_clay(true); save_project()

func raycast_grid() -> Dictionary:
	var mp := get_viewport().get_mouse_position()
	var origin := cam.project_ray_origin(mp); var dir := cam.project_ray_normal(mp)
	var origin_lift := Vector3(origin.x, origin.y - BASE_LIFT, origin.z)
	var pos := Vector3i(floori(origin_lift.x), floori(origin_lift.y), floori(origin_lift.z))
	var step := Vector3i(1 if dir.x >= 0.0 else -1, 1 if dir.y >= 0.0 else -1, 1 if dir.z >= 0.0 else -1)
	var t_delta := Vector3(abs(1.0 / dir.x) if abs(dir.x) > 1e-6 else 1e9, abs(1.0 / dir.y) if abs(dir.y) > 1e-6 else 1e9, abs(1.0 / dir.z) if abs(dir.z) > 1e-6 else 1e9)
	var t_max := Vector3(((pos.x + (1 if dir.x >= 0.0 else 0)) - origin_lift.x) / dir.x if abs(dir.x) > 1e-6 else 1e9, ((pos.y + (1 if dir.y >= 0.0 else 0)) - origin_lift.y) / dir.y if abs(dir.y) > 1e-6 else 1e9, ((pos.z + (1 if dir.z >= 0.0 else 0)) - origin_lift.z) / dir.z if abs(dir.z) > 1e-6 else 1e9)
	var face := Vector3i(0, 1, 0); var prev := pos
	for _i in range(500):
		if pos.y < 0:
			var ground := Vector3i(prev.x, 0, prev.z)
			if blocks.has(ground): return {"place_pos": ground + face, "block_pos": ground}
			return {"place_pos": ground, "block_pos": ground}
		if blocks.has(pos): return {"place_pos": pos + face, "block_pos": pos}
		prev = pos
		if t_max.x < t_max.y and t_max.x < t_max.z: t_max.x += t_delta.x; pos.x += step.x; face = Vector3i(-step.x, 0, 0)
		elif t_max.y < t_max.z: t_max.y += t_delta.y; pos.y += step.y; face = Vector3i(0, -step.y, 0)
		else: t_max.z += t_delta.z; pos.z += step.z; face = Vector3i(0, 0, -step.z)
	return {}

func paint_block(g: Vector3i, c: int) -> void:
	if not blocks.has(g): return
	var old_t := get_block_type(g)
	var old_c := get_block_color(g)
	if old_c == c: return
	push_undo(); blocks[g] = Vector2i(old_t, c); rebuild_visuals(); play_clay(true); save_project()

func place_block(g: Vector3i, btype: int) -> void:
	if g.y < 0 or blocks.has(g): return
	push_undo(); blocks[g] = Vector2i(btype, current_color); rebuild_visuals()
	var pop := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = Vector3(0.96, 0.96, 0.96); pop.mesh = box
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = PALETTE[current_color]
	pop.material_override = pmat
	pop.position = Vector3(g) + Vector3(0.5, 0.5 + BASE_LIFT, 0.5); pop.scale = Vector3(0.1, 0.1, 0.1); add_child(pop)
	var tw := create_tween()
	tw.tween_property(pop, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(pop.queue_free)
	play_clay(true)
	if g.y == 0: play_water()
	save_project()

func remove_block(g: Vector3i) -> void:
	if not blocks.has(g): return
	push_undo(); blocks.erase(g); rebuild_visuals(); play_clay(false)
	if g.y == 0: play_water()
	save_project()

func block_hash(g: Vector3i) -> int:
	return abs((g.x * 73856093) ^ (g.y * 19349663) ^ (g.z * 83492791))

func get_cluster_sdf(cluster: Dictionary, wx: float, wz: float) -> Dictionary:
	var cx0 := floori(wx); var cz0 := floori(wz)
	if cluster.has(Vector2i(cx0, cz0)):
		var min_dist := 10.0; var best_qx := wx; var best_qz := wz
		if not cluster.has(Vector2i(cx0 + 1, cz0)):
			var qx := float(cx0 + 1); var qz := clampf(wz, float(cz0), float(cz0 + 1))
			var d := Vector2(wx - qx, wz - qz).length()
			if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
		if not cluster.has(Vector2i(cx0 - 1, cz0)):
			var qx := float(cx0); var qz := clampf(wz, float(cz0), float(cz0 + 1))
			var d := Vector2(wx - qx, wz - qz).length()
			if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
		if not cluster.has(Vector2i(cx0, cz0 + 1)):
			var qx := clampf(wx, float(cx0), float(cx0 + 1)); var qz := float(cz0 + 1)
			var d := Vector2(wx - qx, wz - qz).length()
			if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
		if not cluster.has(Vector2i(cx0, cz0 - 1)):
			var qx := clampf(wx, float(cx0), float(cx0 + 1)); var qz := float(cz0)
			var d := Vector2(wx - qx, wz - qz).length()
			if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
		if min_dist > 5.0: return {"d": 1.0, "nx": 0.0, "nz": 0.0, "qx": wx, "qz": wz}
		var nx := 0.0; var nz := 0.0
		if min_dist > 1e-5: nx = (wx - best_qx) / min_dist; nz = (wz - best_qz) / min_dist
		return {"d": min_dist, "nx": nx, "nz": nz, "qx": best_qx, "qz": best_qz}
	else:
		var min_dist := 10.0; var best_qx := wx; var best_qz := wz; var found := false
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				var cx := cx0 + ox; var cz := cz0 + oz
				if not cluster.has(Vector2i(cx, cz)): continue
				found = true
				if not cluster.has(Vector2i(cx + 1, cz)):
					var qx := float(cx + 1); var qz := clampf(wz, float(cz), float(cz + 1))
					var d := Vector2(wx - qx, wz - qz).length()
					if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
				if not cluster.has(Vector2i(cx - 1, cz)):
					var qx := float(cx); var qz := clampf(wz, float(cz), float(cz + 1))
					var d := Vector2(wx - qx, wz - qz).length()
					if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
				if not cluster.has(Vector2i(cx, cz + 1)):
					var qx := clampf(wx, float(cx), float(cx + 1)); var qz := float(cz + 1)
					var d := Vector2(wx - qx, wz - qz).length()
					if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
				if not cluster.has(Vector2i(cx, cz - 1)):
					var qx := clampf(wx, float(cx), float(cx + 1)); var qz := float(cz)
					var d := Vector2(wx - qx, wz - qz).length()
					if d < min_dist: min_dist = d; best_qx = qx; best_qz = qz
		if not found: return {"d": -10.0, "nx": 0.0, "nz": 0.0, "qx": wx, "qz": wz}
		var nx := 0.0; var nz := 0.0
		if min_dist > 1e-5: nx = -(wx - best_qx) / min_dist; nz = -(wz - best_qz) / min_dist
		return {"d": -min_dist, "nx": nx, "nz": nz, "qx": best_qx, "qz": best_qz}

func rebuild_visuals() -> void:
	var solid := {}
	for g_key in blocks.keys():
		var bt := get_block_type(g_key)
		if bt == 0 or bt == 1: solid[g_key] = true

	var wv := PackedVector3Array(); var wn := PackedVector3Array(); var wi := PackedInt32Array(); var wc := PackedColorArray()
	var rv := PackedVector3Array(); var rn := PackedVector3Array(); var ri := PackedInt32Array()
	var fdn_v := PackedVector3Array(); var fdn_n := PackedVector3Array(); var fdn_i := PackedInt32Array()
	var col_v := PackedVector3Array(); var col_n := PackedVector3Array(); var col_i := PackedInt32Array(); var col_c := PackedColorArray()
	var fv := PackedVector3Array(); var fn := PackedVector3Array(); var fi := PackedInt32Array()
	var gv := PackedVector3Array(); var gn := PackedVector3Array(); var gi := PackedInt32Array()
	var dv := PackedVector3Array(); var dn := PackedVector3Array(); var di := PackedInt32Array()
	var gar_v := PackedVector3Array(); var gar_n := PackedVector3Array(); var gar_i := PackedInt32Array()
	var r_wall := 0.12

	for g_key in blocks.keys():
		var g: Vector3i = g_key
		var btype: int = get_block_type(g)
		var cidx: int = get_block_color(g)
		var wcol: Color = PALETTE[cidx]
		if btype == 2:
			add_column_block(col_v, col_n, col_i, col_c, g, blocks.has(g + Vector3i(0, -1, 0)), blocks.has(g + Vector3i(0, 1, 0)), wcol)
			continue
		if btype == 3:
			TownDetails.add_arch_block(wv, wn, wi, wc, fdn_v, fdn_n, fdn_i, g, BASE_LIFT, wcol)
			continue
		if btype == 4:
			TownDetails.add_balcony_block(wv, wn, wi, wc, fdn_v, fdn_n, fdn_i, fv, fn, fi, blocks, DIRS4, g, BASE_LIFT, wcol)
			continue
		if btype == 5:
			TownDetails.add_platform_block(wv, wn, wi, wc, fdn_v, fdn_n, fdn_i, g, BASE_LIFT, wcol)
			continue
		if btype == 6:
			TownDetails.add_tower_block(wv, wn, wi, wc, rv, rn, ri, fdn_v, fdn_n, fdn_i, gv, gn, gi, blocks.has(g + Vector3i(0, 1, 0)), g, BASE_LIFT, wcol)
			continue
		if btype == 7:
			TownDetails.add_lantern_block(fv, fn, fi, gv, gn, gi, fdn_v, fdn_n, fdn_i, g, BASE_LIFT)
			continue
		var base := Vector3(g) + Vector3(0.0, BASE_LIFT, 0.0)
		var hval: int = block_hash(g)
		add_rounded_wall_block(wv, wn, wi, wc, solid, fdn_v, fdn_n, fdn_i, g, r_wall, BASE_LIFT, wcol)
		# Material-specific architectural trim (Wood beams vs Stone plinth)
		if cidx == 1:
			add_box(dv, dn, di, base + Vector3(-0.01, 0.90, -0.01), Vector3(1.02, 0.09, 1.02))
			for cx in [-0.01, 0.93]:
				for cz in [-0.01, 0.93]:
					if not solid.has(g + Vector3i(1 if cx > 0 else -1, 0, 0)) or not solid.has(g + Vector3i(0, 0, 1 if cz > 0 else -1)):
						add_box(dv, dn, di, base + Vector3(cx, 0.0, cz), Vector3(0.08, 0.92, 0.08))
		elif cidx == 2:
			add_box(fdn_v, fdn_n, fdn_i, base + Vector3(-0.02, 0.0, -0.02), Vector3(1.04, 0.14, 1.04))
		if btype == 0:
			for dir in DIRS4:
				if solid.has(g + dir): continue
				var is_door: bool = (g.y == 0) and (dir == Vector3i(0, 0, 1)) and (hval % 2 == 0)
				add_window_or_door(fv, fn, fi, gv, gn, gi, dv, dn, di, base, dir, is_door, hval)
				if not is_door and g.y >= 1 and (hval + dir.x * 3 + dir.z * 5) % 4 == 0:
					TownDetails.add_flower_box(fv, fn, fi, gar_v, gar_n, gar_i, base, dir)

	var visited_ground: Dictionary = {}
	for g_key in solid.keys():
		var g: Vector3i = g_key
		if g.y != 0 or visited_ground.has(Vector2i(g.x, g.z)): continue
		var cluster: Dictionary = {}
		var q: Array[Vector2i] = [Vector2i(g.x, g.z)]
		visited_ground[Vector2i(g.x, g.z)] = true
		var head := 0
		while head < q.size():
			var cur: Vector2i = q[head]; head += 1; cluster[cur] = true
			for nb in [Vector2i(cur.x + 1, cur.y), Vector2i(cur.x - 1, cur.y), Vector2i(cur.x, cur.y + 1), Vector2i(cur.x, cur.y - 1)]:
				if solid.has(Vector3i(nb.x, 0, nb.y)) and not visited_ground.has(nb):
					visited_ground[nb] = true; q.append(nb)
		build_cluster_foundation(fdn_v, fdn_n, fdn_i, cluster)

	build_courtyards(solid, fdn_v, fdn_n, fdn_i, gar_v, gar_n, gar_i, dv, dn, di)
	TownDetails.add_docks_and_stairs(solid, blocks, DIRS4, BASE_LIFT, fdn_v, fdn_n, fdn_i, dv, dn, di)

	if smoke_root:
		for ch in smoke_root.get_children(): ch.queue_free()

	var visited_roof: Dictionary = {}
	for g_key in solid.keys():
		var g: Vector3i = g_key
		if blocks.has(g + Vector3i(0, 1, 0)) or visited_roof.has(g): continue
		var cluster: Dictionary = {}
		var q: Array[Vector3i] = [g]
		visited_roof[g] = true
		var head := 0
		while head < q.size():
			var cur: Vector3i = q[head]; head += 1; cluster[Vector2i(cur.x, cur.z)] = true
			for d in DIRS4:
				var nb: Vector3i = cur + d
				if solid.has(nb) and not blocks.has(nb + Vector3i(0, 1, 0)) and not visited_roof.has(nb):
					visited_roof[nb] = true; q.append(nb)
		build_cluster_roof(rv, rn, ri, wv, wn, wi, wc, cluster, float(g.y) + 1.0 + BASE_LIFT)

	wall_mi.mesh = make_mesh(wv, wn, wi, wc)
	roof_mi.mesh = make_mesh(rv, rn, ri)
	foundation_mi.mesh = make_mesh(fdn_v, fdn_n, fdn_i)
	column_mi.mesh = make_mesh(col_v, col_n, col_i, col_c)
	frame_mi.mesh = make_mesh(fv, fn, fi)
	window_mi.mesh = make_mesh(gv, gn, gi)
	door_mi.mesh = make_mesh(dv, dn, di)
	garden_mi.mesh = make_mesh(gar_v, gar_n, gar_i)
	refresh_goals_ui()

func add_disc(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, cx: float, cz: float, y0: float, y1: float, r0: float, r1: float, seg: int, cap_top: bool, cap_bot: bool) -> void:
	for i in range(seg):
		var a0 := (float(i) / float(seg)) * TAU; var a1 := (float(i + 1) / float(seg)) * TAU
		var c0 := cos(a0); var s0 := sin(a0); var c1 := cos(a1); var s1 := sin(a1)
		var n0 := Vector3(c0, 0.0, s0); var n1 := Vector3(c1, 0.0, s1)
		var p00 := Vector3(cx + c0 * r0, y0, cz + s0 * r0); var p10 := Vector3(cx + c1 * r0, y0, cz + s1 * r0)
		var p01 := Vector3(cx + c0 * r1, y1, cz + s0 * r1); var p11 := Vector3(cx + c1 * r1, y1, cz + s1 * r1)
		add_quad_4n(v, n, idx, p00, p10, p11, p01, n0, n1, n1, n0)
		if cap_top: add_tri_3n(v, n, idx, Vector3(cx, y1, cz), p01, p11, Vector3.UP, Vector3.UP, Vector3.UP)
		if cap_bot: add_tri_3n(v, n, idx, Vector3(cx, y0, cz), p10, p00, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)

func add_column_block(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, g: Vector3i, has_below: bool, has_above: bool, col: Color) -> void:
	var cx := float(g.x) + 0.5; var cz := float(g.z) + 0.5
	var y0 := float(g.y) + BASE_LIFT; var y1 := y0 + 1.0
	var seg := 14; var shaft_r := 0.31; var shaft_bot := y0; var shaft_top := y1
	if not has_below:
		var base_bot := -0.65 if g.y == 0 else y0
		TownDetails._disc_c(v, n, idx, c, cx, cz, base_bot, y0 + 0.14, 0.46, 0.46, seg, true, false, col.darkened(0.08))
		TownDetails._disc_c(v, n, idx, c, cx, cz, y0 + 0.14, y0 + 0.24, 0.40, 0.40, seg, true, false, col)
		TownDetails._disc_c(v, n, idx, c, cx, cz, y0 + 0.24, y0 + 0.30, 0.35, 0.33, seg, true, false, col)
		shaft_bot = y0 + 0.30
	if not has_above:
		TownDetails._disc_c(v, n, idx, c, cx, cz, y1 - 0.30, y1 - 0.22, 0.33, 0.36, seg, true, false, col)
		TownDetails._disc_c(v, n, idx, c, cx, cz, y1 - 0.22, y1 - 0.12, 0.40, 0.40, seg, true, false, col)
		TownDetails._disc_c(v, n, idx, c, cx, cz, y1 - 0.12, y1, 0.46, 0.46, seg, true, true, col.lightened(0.06))
		shaft_top = y1 - 0.30
	if shaft_top > shaft_bot + 0.01:
		TownDetails._disc_c(v, n, idx, c, cx, cz, shaft_bot, shaft_top, shaft_r, shaft_r, seg, false, false, col)

func build_cluster_foundation(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, cluster: Dictionary) -> void:
	if cluster.is_empty(): return
	var min_cx := 999999; var max_cx := -999999; var min_cz := 999999; var max_cz := -999999
	for k in cluster.keys():
		var c: Vector2i = k
		if c.x < min_cx: min_cx = c.x
		if c.x > max_cx: max_cx = c.x
		if c.y < min_cz: min_cz = c.y
		if c.y > max_cz: max_cz = c.y
	var pad := 0.28; var bevel_w := 0.14; var rim_y := 0.20; var y_bot := -0.75; var s_step := 0.2; var margin := pad + 0.25
	var x0 := float(min_cx) - margin; var z0 := float(min_cz) - margin
	var x1 := float(max_cx + 1) + margin; var z1 := float(max_cz + 1) + margin
	var nx := int(ceil((x1 - x0) / s_step)) + 1; var nz := int(ceil((z1 - z0) / s_step)) + 1
	var total := nx * nz
	var s_arr := PackedFloat32Array(); s_arr.resize(total)
	var pos_arr := PackedVector3Array(); pos_arr.resize(total)
	var norm_arr := PackedVector3Array(); norm_arr.resize(total)
	for iz in range(nz):
		var wz := z0 + float(iz) * s_step
		for ix in range(nx):
			var wx := x0 + float(ix) * s_step
			var sdf := get_cluster_sdf(cluster, wx, wz)
			var s_val: float = float(sdf["d"]) + pad
			var i_1d := iz * nx + ix; s_arr[i_1d] = s_val
			var nx_v: float = float(sdf["nx"]); var nz_v: float = float(sdf["nz"])
			var px := wx; var pz := wz; var y_v := rim_y
			if s_val < 0.0:
				px = float(sdf["qx"]) + nx_v * pad; pz = float(sdf["qz"]) + nz_v * pad; y_v = rim_y
			elif s_val < bevel_w:
				var t_v := clampf(s_val / bevel_w, 0.0, 1.0); var sm := t_v * t_v * (3.0 - 2.0 * t_v)
				y_v = lerpf(rim_y, BASE_LIFT, sm)
			else: y_v = BASE_LIFT
			pos_arr[i_1d] = Vector3(px, y_v, pz)
			norm_arr[i_1d] = Vector3(nx_v * 0.45, 1.0, nz_v * 0.45).normalized()
	var contour_edges: Array = []
	for iz in range(nz - 1):
		for ix in range(nx - 1):
			var c00 := iz * nx + ix; var c10 := c00 + 1; var c11 := c00 + nx + 1; var c01 := c00 + nx
			clip_fdn_top_tri(v, n, idx, pos_arr[c00], pos_arr[c01], pos_arr[c11], norm_arr[c00], norm_arr[c01], norm_arr[c11], s_arr[c00], s_arr[c01], s_arr[c11], rim_y, contour_edges)
			clip_fdn_top_tri(v, n, idx, pos_arr[c00], pos_arr[c11], pos_arr[c10], norm_arr[c00], norm_arr[c11], norm_arr[c10], s_arr[c00], s_arr[c11], s_arr[c10], rim_y, contour_edges)
	for edge in contour_edges:
		var pa: Vector3 = edge[0]; var pb: Vector3 = edge[1]; var na: Vector3 = edge[2]; var nb: Vector3 = edge[3]
		var pa_b := Vector3(pa.x, y_bot, pa.z); var pb_b := Vector3(pb.x, y_bot, pb.z)
		var wna := Vector3(na.x, 0.15, na.z); var wnb := Vector3(nb.x, 0.15, nb.z)
		if wna.length_squared() < 0.01: wna = Vector3.RIGHT
		if wnb.length_squared() < 0.01: wnb = wna
		wna = wna.normalized(); wnb = wnb.normalized()
		add_quad_4n(v, n, idx, pa, pb, pb_b, pa_b, wna, wnb, wnb, wna)

func clip_fdn_top_tri(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, pA: Vector3, pB: Vector3, pC: Vector3, nA: Vector3, nB: Vector3, nC: Vector3, sA: float, sB: float, sC: float, rim_y: float, contour_edges: Array) -> void:
	if sA < 0.0 and sB < 0.0 and sC < 0.0: return
	if sA >= 0.0 and sB >= 0.0 and sC >= 0.0:
		add_tri_3n(v, n, idx, pA, pB, pC, nA, nB, nC); return
	var pts_p: Array[Vector3] = []; var pts_n: Array[Vector3] = []
	var ds: Array[float] = [sA, sB, sC]; var ps: Array[Vector3] = [pA, pB, pC]; var ns: Array[Vector3] = [nA, nB, nC]; var crosses: Array = []
	for i in range(3):
		var j := (i + 1) % 3; var di := ds[i]; var dj := ds[j]
		var in_i := di >= 0.0; var in_j := dj >= 0.0
		if in_i: pts_p.append(ps[i]); pts_n.append(ns[i])
		if in_i != in_j:
			var denom := di - dj; var tt := 0.5
			if absf(denom) > 1e-6: tt = clampf(di / denom, 0.0, 1.0)
			var pi := ps[i].lerp(ps[j], tt); pi.y = rim_y
			var ni := ns[i].lerp(ns[j], tt)
			if ni.length_squared() > 1e-6: ni = ni.normalized()
			else: ni = Vector3.UP
			pts_p.append(pi); pts_n.append(ni); crosses.append([pi, ni])
	if pts_p.size() >= 3:
		for k in range(1, pts_p.size() - 1):
			add_tri_3n(v, n, idx, pts_p[0], pts_p[k], pts_p[k + 1], pts_n[0], pts_n[k], pts_n[k + 1])
	if crosses.size() == 2:
		contour_edges.append([crosses[0][0], crosses[1][0], crosses[0][1], crosses[1][1]])

func add_rounded_wall_block(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, blocks_dict: Dictionary, fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array, g: Vector3i, r: float, lift: float, col: Color) -> void:
	var base := Vector3(g) + Vector3(0.0, lift, 0.0); var seg := 4
	var exp_px: bool = not blocks_dict.has(g + Vector3i(1, 0, 0)); var exp_nx: bool = not blocks_dict.has(g + Vector3i(-1, 0, 0))
	var exp_pz: bool = not blocks_dict.has(g + Vector3i(0, 0, 1)); var exp_nz: bool = not blocks_dict.has(g + Vector3i(0, 0, -1))
	var exp_ny: bool = not blocks_dict.has(g + Vector3i(0, -1, 0))
	if exp_px:
		var b_pz: bool = exp_pz and not blocks_dict.has(g + Vector3i(1, 0, 1)); var b_nz: bool = exp_nz and not blocks_dict.has(g + Vector3i(1, 0, -1))
		var z0: float = r if b_nz else 0.0; var z1: float = 1.0 - r if b_pz else 1.0
		add_quad_c(v, n, idx, c, base + Vector3(1.0, 0.0, z1), base + Vector3(1.0, 1.0, z1), base + Vector3(1.0, 1.0, z0), base + Vector3(1.0, 0.0, z0), Vector3(1, 0, 0), col)
	if exp_nx:
		var b_pz2: bool = exp_pz and not blocks_dict.has(g + Vector3i(-1, 0, 1)); var b_nz2: bool = exp_nz and not blocks_dict.has(g + Vector3i(-1, 0, -1))
		var z0_2: float = r if b_nz2 else 0.0; var z1_2: float = 1.0 - r if b_pz2 else 1.0
		add_quad_c(v, n, idx, c, base + Vector3(0.0, 0.0, z0_2), base + Vector3(0.0, 1.0, z0_2), base + Vector3(0.0, 1.0, z1_2), base + Vector3(0.0, 0.0, z1_2), Vector3(-1, 0, 0), col)
	if exp_pz:
		var b_px: bool = exp_px and not blocks_dict.has(g + Vector3i(1, 0, 1)); var b_nx: bool = exp_nx and not blocks_dict.has(g + Vector3i(-1, 0, 1))
		var x0: float = r if b_nx else 0.0; var x1: float = 1.0 - r if b_px else 1.0
		add_quad_c(v, n, idx, c, base + Vector3(x1, 0.0, 1.0), base + Vector3(x1, 1.0, 1.0), base + Vector3(x0, 1.0, 1.0), base + Vector3(x0, 0.0, 1.0), Vector3(0, 0, 1), col)
	if exp_nz:
		var b_px2: bool = exp_px and not blocks_dict.has(g + Vector3i(1, 0, -1)); var b_nx2: bool = exp_nx and not blocks_dict.has(g + Vector3i(-1, 0, -1))
		var x0_2: float = r if b_nx2 else 0.0; var x1_2: float = 1.0 - r if b_px2 else 1.0
		add_quad_c(v, n, idx, c, base + Vector3(x0_2, 0.0, 0.0), base + Vector3(x0_2, 1.0, 0.0), base + Vector3(x1_2, 1.0, 0.0), base + Vector3(x1_2, 0.0, 0.0), Vector3(0, 0, -1), col)
	if exp_ny and g.y > 0:
		add_quad_c(v, n, idx, c, base + Vector3(0.0, 0.0, 0.0), base + Vector3(1.0, 0.0, 0.0), base + Vector3(1.0, 0.0, 1.0), base + Vector3(0.0, 0.0, 1.0), Vector3(0, -1, 0), col.darkened(0.22))
		# Stone corbel brackets under overhanging blocks
		add_box(fdn_v, fdn_n, fdn_i, base + Vector3(0.06, -0.14, 0.06), Vector3(0.14, 0.14, 0.14))
		add_box(fdn_v, fdn_n, fdn_i, base + Vector3(0.80, -0.14, 0.06), Vector3(0.14, 0.14, 0.14))
		add_box(fdn_v, fdn_n, fdn_i, base + Vector3(0.06, -0.14, 0.80), Vector3(0.14, 0.14, 0.14))
		add_box(fdn_v, fdn_n, fdn_i, base + Vector3(0.80, -0.14, 0.80), Vector3(0.14, 0.14, 0.14))
		for d in DIRS4:
			if blocks_dict.has(g + d + Vector3i(0, -1, 0)):
				var cx := 0.5 + float(d.x) * 0.36
				var cz := 0.5 + float(d.z) * 0.36
				var sx := 0.24 if d.x != 0 else 0.72
				var sz := 0.24 if d.z != 0 else 0.72
				add_box(fdn_v, fdn_n, fdn_i, base + Vector3(cx - sx * 0.5, -0.28, cz - sz * 0.5), Vector3(sx, 0.28, sz))
	var corner_defs: Array = [
		{"dx": 1, "dz": 1, "cx": 1.0 - r, "cz": 1.0 - r, "ang0": 0.0, "ok": exp_px and exp_pz},
		{"dx": -1, "dz": 1, "cx": r, "cz": 1.0 - r, "ang0": PI * 0.5, "ok": exp_nx and exp_pz},
		{"dx": -1, "dz": -1, "cx": r, "cz": r, "ang0": PI, "ok": exp_nx and exp_nz},
		{"dx": 1, "dz": -1, "cx": 1.0 - r, "cz": r, "ang0": PI * 1.5, "ok": exp_px and exp_nz}
	]
	for c_info in corner_defs:
		var ok: bool = bool(c_info["ok"])
		if not ok: continue
		var dx_i: int = int(c_info["dx"]); var dz_i: int = int(c_info["dz"])
		if blocks_dict.has(g + Vector3i(dx_i, 0, dz_i)): continue
		var cx_off: float = float(c_info["cx"]); var cz_off: float = float(c_info["cz"]); var ang0: float = float(c_info["ang0"])
		var prev_p := Vector3.ZERO; var prev_n := Vector3.ZERO
		for s in range(seg + 1):
			var th: float = ang0 + (float(s) / float(seg)) * (PI * 0.5)
			var px: float = base.x + cx_off + r * cos(th); var pz: float = base.z + cz_off + r * sin(th)
			var nn := Vector3(cos(th), 0.0, sin(th))
			if s > 0:
				add_quad_4n_c(v, n, idx, c, Vector3(prev_p.x, base.y, prev_p.z), Vector3(prev_p.x, base.y + 1.0, prev_p.z), Vector3(px, base.y + 1.0, pz), Vector3(px, base.y, pz), prev_n, prev_n, nn, nn, col)
			prev_p = Vector3(px, base.y, pz); prev_n = nn

func build_courtyards(solid: Dictionary, fdn_v: PackedVector3Array, fdn_n: PackedVector3Array, fdn_i: PackedInt32Array, gar_v: PackedVector3Array, gar_n: PackedVector3Array, gar_i: PackedInt32Array, dv: PackedVector3Array, dn: PackedVector3Array, di: PackedInt32Array) -> void:
	var checked := {}
	for g_key in solid.keys():
		var g: Vector3i = g_key
		if g.y != 0: continue
		for d in DIRS4:
			var nb: Vector3i = g + d
			if solid.has(nb) or blocks.has(nb) or checked.has(nb): continue
			checked[nb] = true
			var count := 0
			for d2 in DIRS4:
				if solid.has(nb + d2): count += 1
			if count >= 3:
				var bx := float(nb.x); var bz := float(nb.z)
				add_box(fdn_v, fdn_n, fdn_i, Vector3(bx, -0.5, bz), Vector3(1.0, 0.5 + BASE_LIFT - 0.04, 1.0))
				add_box(gar_v, gar_n, gar_i, Vector3(bx + 0.08, BASE_LIFT - 0.04, bz + 0.08), Vector3(0.84, 0.06, 0.84))
				if block_hash(nb) % 2 == 0:
					add_disc(dv, dn, di, bx + 0.5, bz + 0.5, BASE_LIFT + 0.02, BASE_LIFT + 0.42, 0.08, 0.06, 8, false, false)
					add_disc(gar_v, gar_n, gar_i, bx + 0.5, bz + 0.5, BASE_LIFT + 0.38, BASE_LIFT + 0.72, 0.28, 0.16, 10, true, true)
					add_disc(gar_v, gar_n, gar_i, bx + 0.5, bz + 0.5, BASE_LIFT + 0.68, BASE_LIFT + 0.92, 0.18, 0.04, 10, true, true)

func build_cluster_roof(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, wv: PackedVector3Array, wn: PackedVector3Array, wi: PackedInt32Array, wc: PackedColorArray, cluster: Dictionary, top_y: float) -> void:
	if cluster.is_empty(): return
	var min_cx := 999999; var max_cx := -999999; var min_cz := 999999; var max_cz := -999999
	for k in cluster.keys():
		var c: Vector2i = k
		if c.x < min_cx: min_cx = c.x
		if c.x > max_cx: max_cx = c.x
		if c.y < min_cz: min_cz = c.y
		if c.y > max_cz: max_cz = c.y
	var ov := 0.06; var ed := 0.05; var peak_h := 0.36; var ramp := 0.52; var s_step := 0.2; var th := -ov
	var rim_y := top_y - ed; var margin := ov + 0.25
	var x0 := float(min_cx) - margin; var z0 := float(min_cz) - margin
	var x1 := float(max_cx + 1) + margin; var z1 := float(max_cz + 1) + margin
	var nx := int(ceil((x1 - x0) / s_step)) + 1; var nz := int(ceil((z1 - z0) / s_step)) + 1
	var total := nx * nz
	var d_arr := PackedFloat32Array(); d_arr.resize(total)
	var pos_arr := PackedVector3Array(); pos_arr.resize(total)
	var norm_arr := PackedVector3Array(); norm_arr.resize(total)
	for iz in range(nz):
		var wz := z0 + float(iz) * s_step
		for ix in range(nx):
			var wx := x0 + float(ix) * s_step
			var sdf := get_cluster_sdf(cluster, wx, wz)
			var d_v: float = float(sdf["d"]); var i_1d := iz * nx + ix; d_arr[i_1d] = d_v
			var nx_v: float = float(sdf["nx"]); var nz_v: float = float(sdf["nz"])
			var px := wx; var pz := wz; var y_v := rim_y
			if d_v >= th:
				if d_v < 0.0:
					var u := clampf(-d_v / ov, 0.0, 1.0); y_v = top_y - ed * (u * u)
				else:
					var t_v := clampf(d_v / ramp, 0.0, 1.0); var sm := t_v * t_v * (3.0 - 2.0 * t_v); y_v = top_y + peak_h * sm
			else:
				px = float(sdf["qx"]) + nx_v * th; pz = float(sdf["qz"]) + nz_v * th; y_v = rim_y
			pos_arr[i_1d] = Vector3(px, y_v, pz)
			norm_arr[i_1d] = Vector3(nx_v * 0.45, 1.0, nz_v * 0.45).normalized()
	for iz in range(nz - 1):
		for ix in range(nx - 1):
			var c00 := iz * nx + ix; var c10 := c00 + 1; var c11 := c00 + nx + 1; var c01 := c00 + nx
			if maxf(maxf(d_arr[c00], d_arr[c10]), maxf(d_arr[c11], d_arr[c01])) < th: continue
			clip_roof_tri(v, n, idx, pos_arr[c00], pos_arr[c01], pos_arr[c11], norm_arr[c00], norm_arr[c01], norm_arr[c11], d_arr[c00], d_arr[c01], d_arr[c11], th, rim_y)
			clip_roof_tri(v, n, idx, pos_arr[c00], pos_arr[c11], pos_arr[c10], norm_arr[c00], norm_arr[c11], norm_arr[c10], d_arr[c00], d_arr[c11], d_arr[c10], th, rim_y)
	if cluster.size() == 1:
		var k0: Vector2i = cluster.keys()[0]; var cx := float(k0.x) + 0.5; var cz := float(k0.y) + 0.5
		var spire_base_y := top_y + peak_h - 0.02; var spire_tip_y := top_y + peak_h + 0.10; var spire_r := 0.03
		for si in range(8):
			var a0 := (float(si) / 8.0) * TAU; var a1 := (float(si + 1) / 8.0) * TAU
			add_tri_3n(v, n, idx, Vector3(cx + cos(a0) * spire_r, spire_base_y, cz + sin(a0) * spire_r), Vector3(cx + cos(a1) * spire_r, spire_base_y, cz + sin(a1) * spire_r), Vector3(cx, spire_tip_y, cz), Vector3(cos(a0), 0.4, sin(a0)).normalized(), Vector3(cos(a1), 0.4, sin(a1)).normalized(), Vector3.UP)
	else:
		var brick_col := Color(0.62, 0.34, 0.28)
		for k in cluster.keys():
			var c: Vector2i = k
			if block_hash(Vector3i(c.x, int(top_y), c.y)) % 5 == 0:
				var chx := float(c.x) + 0.65; var chz := float(c.y) + 0.30
				add_box_c(wv, wn, wi, wc, Vector3(chx, top_y + 0.05, chz), Vector3(0.16, 0.44, 0.16), brick_col)
				add_box_c(wv, wn, wi, wc, Vector3(chx - 0.02, top_y + 0.46, chz - 0.02), Vector3(0.20, 0.05, 0.20), brick_col.darkened(0.2))
				if smoke_root and smoke_root.get_child_count() < 12:
					smoke_root.add_child(TownGoals.make_smoke_emitter(Vector3(chx + 0.08, top_y + 0.56, chz + 0.08)))

func clip_roof_tri(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, pA: Vector3, pB: Vector3, pC: Vector3, nA: Vector3, nB: Vector3, nC: Vector3, dA: float, dB: float, dC: float, th: float, rim_y: float) -> void:
	if dA < th and dB < th and dC < th: return
	if dA >= th and dB >= th and dC >= th:
		add_tri_3n(v, n, idx, pA, pB, pC, nA, nB, nC); return
	var pts_p: Array[Vector3] = []; var pts_n: Array[Vector3] = []
	var ds: Array[float] = [dA, dB, dC]; var ps: Array[Vector3] = [pA, pB, pC]; var ns: Array[Vector3] = [nA, nB, nC]
	for i in range(3):
		var j := (i + 1) % 3; var di := ds[i]; var dj := ds[j]
		var in_i := di >= th; var in_j := dj >= th
		if in_i: pts_p.append(ps[i]); pts_n.append(ns[i])
		if in_i != in_j:
			var denom := di - dj; var tt := 0.5
			if absf(denom) > 1e-6: tt = clampf((di - th) / denom, 0.0, 1.0)
			var pi := ps[i].lerp(ps[j], tt); pi.y = rim_y
			var ni := ns[i].lerp(ns[j], tt)
			if ni.length_squared() > 1e-6: ni = ni.normalized()
			else: ni = Vector3.UP
			pts_p.append(pi); pts_n.append(ni)
	if pts_p.size() >= 3:
		for k in range(1, pts_p.size() - 1):
			add_tri_3n(v, n, idx, pts_p[0], pts_p[k], pts_p[k + 1], pts_n[0], pts_n[k], pts_n[k + 1])

func add_arched_plate(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, center: Vector3, right: Vector3, up: Vector3, normal: Vector3, w: float, h: float, offset_n: float) -> void:
	var c := center + normal * offset_n; var hw := w * 0.5; var r_arch := hw
	var h_rect := maxf(0.02, h - r_arch); var bottom_y := -h * 0.5; var arc_cy := bottom_y + h_rect
	var pts: Array[Vector3] = [c + right * (-hw) + up * bottom_y, c + right * hw + up * bottom_y, c + right * hw + up * arc_cy]
	for i in range(1, 5):
		var th := (float(i) / 5.0) * PI
		pts.append(c + right * (cos(th) * hw) + up * (arc_cy + sin(th) * hw))
	pts.append(c + right * (-hw) + up * arc_cy)
	var base_v := v.size(); v.append(c + up * arc_cy); n.append(normal)
	for p in pts: v.append(p); n.append(normal)
	var cnt := pts.size()
	for i in range(cnt):
		idx.append(base_v); idx.append(base_v + 1 + i); idx.append(base_v + 1 + ((i + 1) % cnt))

func add_window_or_door(fv: PackedVector3Array, fn: PackedVector3Array, fi: PackedInt32Array, gv: PackedVector3Array, gn: PackedVector3Array, gi: PackedInt32Array, dv: PackedVector3Array, dn: PackedVector3Array, di: PackedInt32Array, base: Vector3, dir: Vector3i, is_door: bool, hval: int) -> void:
	var face_center := base + Vector3(0.5, 0.5, 0.5) + Vector3(dir) * 0.502
	var right := Vector3(1, 0, 0) if dir.z != 0 else Vector3(0, 0, 1)
	var up := Vector3(0, 1, 0); var normal := Vector3(dir)
	if is_door:
		var center := face_center + up * (-0.18)
		add_arched_plate(fv, fn, fi, center, right, up, normal, 0.42, 0.65, 0.0)
		add_arched_plate(dv, dn, di, center, right, up, normal, 0.36, 0.60, 0.005)
		return
	var windows: Array = []
	if hval % 3 == 0: windows = [{"x": 0.0, "y": 0.10, "w": 0.20, "h": 0.26}]
	elif hval % 3 == 1: windows = [{"x": -0.16, "y": 0.10, "w": 0.16, "h": 0.24}, {"x": 0.16, "y": 0.10, "w": 0.16, "h": 0.24}]
	else: windows = [{"x": -0.14, "y": 0.12, "w": 0.16, "h": 0.26}, {"x": 0.14, "y": 0.12, "w": 0.16, "h": 0.26}]
	for win in windows:
		var center := face_center + right * float(win["x"]) + up * float(win["y"])
		add_arched_plate(fv, fn, fi, center, right, up, normal, float(win["w"]) + 0.045, float(win["h"]) + 0.045, 0.0)
		add_arched_plate(gv, gn, gi, center, right, up, normal, float(win["w"]), float(win["h"]), 0.005)

func add_quad(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, normal: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	for _i in range(4): n.append(normal)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

func add_quad_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, normal: Vector3, col: Color) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	for _i in range(4): n.append(normal); c.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

func add_quad_4n(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, n1: Vector3, n2: Vector3, n3: Vector3, n4: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	n.append(n1); n.append(n2); n.append(n3); n.append(n4)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

func add_quad_4n_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3, n1: Vector3, n2: Vector3, n3: Vector3, n4: Vector3, col: Color) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3); v.append(p4)
	n.append(n1); n.append(n2); n.append(n3); n.append(n4)
	for _i in range(4): c.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

func add_box(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, pos: Vector3, sz: Vector3) -> void:
	var x0 := pos.x; var y0 := pos.y; var z0 := pos.z
	var x1 := x0 + sz.x; var y1 := y0 + sz.y; var z1 := z0 + sz.z
	add_quad(v, n, idx, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(1, 0, 0))
	add_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(-1, 0, 0))
	add_quad(v, n, idx, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1))
	add_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1))
	add_quad(v, n, idx, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 1, 0))
	add_quad(v, n, idx, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(0, -1, 0))

func add_box_c(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray, pos: Vector3, sz: Vector3, col: Color) -> void:
	var x0 := pos.x; var y0 := pos.y; var z0 := pos.z
	var x1 := x0 + sz.x; var y1 := y0 + sz.y; var z1 := z0 + sz.z
	add_quad_c(v, n, idx, c, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(1, 0, 0), col)
	add_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(-1, 0, 0), col)
	add_quad_c(v, n, idx, c, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0, 0, 1), col)
	add_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0, 0, -1), col)
	add_quad_c(v, n, idx, c, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 1, 0), col)
	add_quad_c(v, n, idx, c, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(0, -1, 0), col)

func add_tri_3n(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, p1: Vector3, p2: Vector3, p3: Vector3, n1: Vector3, n2: Vector3, n3: Vector3) -> void:
	var base := v.size()
	v.append(p1); v.append(p2); v.append(p3)
	n.append(n1); n.append(n2); n.append(n3)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)

func make_mesh(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, c: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	if v.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	if not c.is_empty(): arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
