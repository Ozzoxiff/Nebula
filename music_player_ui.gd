class_name MusicPlayerUI
extends Control

signal track_previewed(idx: int)
signal track_confirmed(idx: int)
signal closed

const DISC_COLORS: Array[Color] = [
	Color(0.88, 0.72, 0.34), # Jazz Gold
	Color(0.38, 0.68, 0.84), # Ambient Blue
	Color(0.82, 0.44, 0.34), # Bossa Terracotta
	Color(0.68, 0.54, 0.84)  # Lullaby Lavender
]

var track_names: Array[String] = []
var selected_idx := 0
var playing_idx := 0
var is_playing := true

var disc_rot := 0.0
var rack_spins: Array[float] = [0.0, 0.0, 0.0, 0.0]
var hovered_rack := -1
var dragging_idx := -1
var drag_pos := Vector2.ZERO

var arm_swing := 1.0 # 0 = rest, 1 = over record
var arm_drop := 1.0  # 0 = lifted, 1 = lowered on groove
var drop_pending := false
var drop_timer := 0.0

var deck_ctrl: Control
var status_lbl: Label
var confirm_btn: Button

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	track_names = AudioGen.get_track_names()
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.08, 0.13, 0.86)
	add_child(bg)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.14, 0.20, 0.96)
	sb.border_color = Color(0.42, 0.54, 0.64, 0.9)
	sb.set_border_width_all(2); sb.set_corner_radius_all(16)
	sb.content_margin_left = 24; sb.content_margin_right = 24
	sb.content_margin_top = 18; sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(780, 500)
	cc.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	panel.add_child(root_v)

	var title := Label.new()
	title.text = "Музикальний Програвач"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76))
	root_v.add_child(title)

	var hint := Label.new()
	hint.text = "Крутіть або перетягуйте диски зліва на програвач у центрі, щоб прослухати й обрати трек"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.72, 0.80, 0.86))
	root_v.add_child(hint)

	deck_ctrl = Control.new()
	deck_ctrl.custom_minimum_size = Vector2(720, 330)
	deck_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_ctrl.draw.connect(_on_deck_draw)
	deck_ctrl.gui_input.connect(_on_deck_input)
	root_v.add_child(deck_ctrl)

	status_lbl = Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 16)
	status_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65))
	root_v.add_child(status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	root_v.add_child(btn_row)

	confirm_btn = _make_btn("Підтвердити", Vector2(210, 42))
	confirm_btn.modulate = Color(0.92, 1.0, 0.84)
	confirm_btn.pressed.connect(func():
		track_confirmed.emit(playing_idx)
	)
	btn_row.add_child(confirm_btn)

	var back_btn := _make_btn("Назад", Vector2(160, 42))
	back_btn.pressed.connect(func(): closed.emit())
	btn_row.add_child(back_btn)

	_update_status()

func _make_btn(t: String, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = t; b.custom_minimum_size = sz; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	return b

func open_with_track(idx: int) -> void:
	selected_idx = clampi(idx, 0, track_names.size() - 1)
	playing_idx = selected_idx
	is_playing = true
	arm_swing = 1.0
	arm_drop = 1.0
	drop_pending = false
	_update_status()

func _update_status() -> void:
	if not status_lbl or track_names.is_empty(): return
	if is_playing and arm_drop > 0.7:
		status_lbl.text = "Грає: " + track_names[playing_idx]
	elif drop_pending:
		status_lbl.text = "Опускаємо голку на: " + track_names[playing_idx] + "..."
	else:
		status_lbl.text = "На паузі: " + track_names[playing_idx]

func _process(delta: float) -> void:
	if not visible: return
	if is_playing and arm_drop > 0.5:
		disc_rot += delta * 2.1
	for i in range(rack_spins.size()):
		if i == hovered_rack:
			rack_spins[i] += delta * 2.8
	if drop_pending:
		arm_swing = move_toward(arm_swing, 1.0, delta * 3.0)
		if arm_swing >= 0.98:
			drop_timer += delta
			if drop_timer >= 0.12:
				arm_drop = move_toward(arm_drop, 1.0, delta * 3.5)
				if arm_drop >= 0.98:
					drop_pending = false
					is_playing = true
					track_previewed.emit(playing_idx)
					_update_status()
	else:
		var target_swing := 1.0 if is_playing else 0.0
		var target_drop := 1.0 if is_playing else 0.0
		arm_swing = move_toward(arm_swing, target_swing, delta * 3.2)
		arm_drop = move_toward(arm_drop, target_drop, delta * 4.0)
	if deck_ctrl: deck_ctrl.queue_redraw()

func _get_rack_center(i: int) -> Vector2:
	return Vector2(92.0, 52.0 + float(i) * 76.0)

func _get_platter_center() -> Vector2:
	return Vector2(475.0, 165.0)

func _place_disc(idx: int) -> void:
	playing_idx = clampi(idx, 0, track_names.size() - 1)
	selected_idx = playing_idx
	arm_drop = 0.0
	arm_swing = 0.2
	drop_pending = true
	drop_timer = 0.0
	is_playing = true
	_update_status()

func _on_deck_input(event: InputEvent) -> void:
	var mp := deck_ctrl.get_local_mouse_position()
	if event is InputEventMouseMotion:
		hovered_rack = -1
		for i in range(track_names.size()):
			if mp.distance_to(_get_rack_center(i)) <= 33.0 or Rect2(Vector2(130, 26 + float(i) * 76.0), Vector2(165, 52)).has_point(mp):
				hovered_rack = i
				break
		if dragging_idx >= 0:
			drag_pos = mp
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if hovered_rack >= 0:
				var dir := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
				rack_spins[hovered_rack] += dir * 0.65
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var clicked_rack := -1
				for i in range(track_names.size()):
					if mp.distance_to(_get_rack_center(i)) <= 33.0 or Rect2(Vector2(130, 26 + float(i) * 76.0), Vector2(165, 52)).has_point(mp):
						clicked_rack = i
						break
				if clicked_rack >= 0:
					dragging_idx = clicked_rack
					drag_pos = mp
				elif mp.distance_to(_get_platter_center()) <= 118.0 or mp.distance_to(Vector2(610, 72)) <= 45.0:
					if drop_pending: return
					is_playing = not is_playing
					if is_playing:
						_place_disc(playing_idx)
					else:
						track_previewed.emit(-1)
						_update_status()
			elif dragging_idx >= 0:
				var drop_idx := dragging_idx
				dragging_idx = -1
				if mp.distance_to(_get_platter_center()) <= 145.0 or mp.distance_to(_get_rack_center(drop_idx)) <= 38.0:
					_place_disc(drop_idx)

func _draw_vinyl(c: Vector2, radius: float, rot: float, label_col: Color, active: bool) -> void:
	deck_ctrl.draw_circle(c, radius, Color(0.07, 0.08, 0.10))
	if active:
		deck_ctrl.draw_arc(c, radius + 2.5, 0.0, TAU, 48, Color(1.0, 0.90, 0.55), 2.0)
	for g_r in [radius * 0.82, radius * 0.66, radius * 0.50]:
		deck_ctrl.draw_arc(c, g_r, 0.0, TAU, 40, Color(0.16, 0.18, 0.22), 1.2)
	# Spinning shine line
	var p1 := c + Vector2(cos(rot), sin(rot)) * (radius * 0.38)
	var p2 := c + Vector2(cos(rot), sin(rot)) * (radius * 0.88)
	deck_ctrl.draw_line(p1, p2, Color(0.35, 0.40, 0.48, 0.65), 2.0)
	# Center label + spindle hole
	deck_ctrl.draw_circle(c, radius * 0.34, label_col)
	deck_ctrl.draw_circle(c, radius * 0.09, Color(0.08, 0.10, 0.12))

func _on_deck_draw() -> void:
	var font := ThemeDB.fallback_font
	# Left sorted rack background
	deck_ctrl.draw_rect(Rect2(Vector2(18, 8), Vector2(285, 314)), Color(0.06, 0.10, 0.15, 0.85), true)
	deck_ctrl.draw_rect(Rect2(Vector2(18, 8), Vector2(285, 314)), Color(0.28, 0.38, 0.48, 0.6), false, 1.5)

	for i in range(track_names.size()):
		var rc := _get_rack_center(i)
		var is_cur := (i == playing_idx)
		var is_hov := (i == hovered_rack)
		if is_cur or is_hov:
			deck_ctrl.draw_rect(Rect2(Vector2(24, 18 + float(i) * 76.0), Vector2(273, 68)), Color(0.14, 0.22, 0.30, 0.75 if is_cur else 0.45), true)
		_draw_vinyl(rc, 29.0, rack_spins[i], DISC_COLORS[i], is_cur)
		var tcol := Color(1.0, 0.92, 0.68) if is_cur else Color(0.86, 0.90, 0.94)
		deck_ctrl.draw_string(font, Vector2(132, 56 + float(i) * 76.0), track_names[i], HORIZONTAL_ALIGNMENT_LEFT, 160, 14, tcol)

	# Center turntable plinth
	var pc := _get_platter_center()
	deck_ctrl.draw_rect(Rect2(pc - Vector2(150, 140), Vector2(335, 280)), Color(0.26, 0.17, 0.12), true)
	deck_ctrl.draw_rect(Rect2(pc - Vector2(150, 140), Vector2(335, 280)), Color(0.45, 0.32, 0.22), false, 2.5)
	# Platter + active spinning vinyl
	deck_ctrl.draw_circle(pc, 118.0, Color(0.20, 0.24, 0.28))
	_draw_vinyl(pc, 108.0, disc_rot, DISC_COLORS[playing_idx], is_playing)
	# Tonearm base + articulated arm
	var pivot := pc + Vector2(138.0, -92.0)
	deck_ctrl.draw_circle(pivot, 20.0, Color(0.55, 0.60, 0.65))
	deck_ctrl.draw_circle(pivot, 11.0, Color(0.22, 0.26, 0.30))
	var rest_ang := PI * 0.56
	var play_ang := PI * 0.76
	var ang := lerpf(rest_ang, play_ang, arm_swing)
	var arm_len := 138.0
	var tip := pivot + Vector2(cos(ang), sin(ang)) * arm_len
	var shadow_off := Vector2(4.0, 10.0 * (1.0 - arm_drop * 0.7))
	deck_ctrl.draw_line(pivot + shadow_off, tip + shadow_off, Color(0.0, 0.0, 0.0, 0.35), 7.0)
	deck_ctrl.draw_line(pivot, tip, Color(0.82, 0.85, 0.88), 5.5)
	# Cartridge head
	var head_col := Color(0.95, 0.75, 0.30) if arm_drop > 0.7 else Color(0.45, 0.50, 0.56)
	deck_ctrl.draw_circle(tip, 7.5, head_col)
	deck_ctrl.draw_circle(tip, 3.0, Color(0.10, 0.12, 0.14))

	# Dragged vinyl following cursor
	if dragging_idx >= 0:
		_draw_vinyl(drag_pos, 42.0, rack_spins[dragging_idx], DISC_COLORS[dragging_idx], true)
