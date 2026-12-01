extends Control
class_name SettingsPanel
## 设置界面（深海石板 × 青金微光风格）：
##   · 音频：10 格可点击深海晶管进度条 + ± 立体微调按钮
##   · 手感/显示：分段立体切换键（震动三档 / 窗口全屏）
##   · 功能区：深海成就图鉴 & 重温开场独立石板动作钮
##   · 全键盘（↑↓←→ / Enter / ESC）+ 全鼠标支持

signal closed
signal replay_intro_requested
signal achievements_requested

const BASE_ROWS := [
	{"id": "bgm_volume", "name": "音乐音量"},
	{"id": "sfx_volume", "name": "音效音量"},
	{"id": "shake", "name": "屏幕震动"},
	{"id": "fullscreen", "name": "显示模式"},
]
const ACHIEVEMENTS_ROW := {"id": "achievements", "name": "成就图鉴"}
const REPLAY_ROW := {"id": "intro_replay", "name": "开场动画"}
const SHAKE_TEXTS := ["关", "50%", "100%"]
const SHAKE_VALUES := [0.0, 0.5, 1.0]

@export var allow_achievements := false
@export var allow_intro_replay := false


class VolumePipBar extends Control:
	signal pip_clicked(ratio: float)

	var ratio := 0.8:
		set(v):
			ratio = clampf(v, 0.0, 1.0)
			queue_redraw()
	var focused := false:
		set(v):
			focused = v
			queue_redraw()
	var tint := Color(0.28, 0.86, 0.98)

	func _init() -> void:
		custom_minimum_size = Vector2(170, 22)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var idx := clampi(int(floor(mb.position.x / maxf(1.0, size.x) * 10.0)) + 1, 1, 10)
				if mb.position.x < 8.0 and roundi(ratio * 10.0) == 1:
					idx = 0
				pip_clicked.emit(float(idx) * 0.1)
				get_viewport().set_input_as_handled()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.04, 0.08, 0.98))
		draw_rect(Rect2(2, 2, w - 4, h - 4), Color(0.05, 0.10, 0.18, 0.98))
		var border_col := Color(0.95, 0.78, 0.45, 0.92) if focused else Color(0.20, 0.36, 0.54, 0.88)
		draw_rect(Rect2(1, 1, w - 2, h - 2), border_col, false, 2.0)

		var n := 10
		var filled := roundi(ratio * 10.0)
		var pad := 5.0
		var gap := 3.0
		var cell_w := floorf((w - pad * 2.0 - gap * float(n - 1)) / float(n))
		var cell_h := h - 8.0
		for i in n:
			var cx := pad + float(i) * (cell_w + gap)
			var cy := 4.0
			if i < filled:
				var c_hi := Color(1.0, 0.92, 0.62) if focused else tint.lightened(0.22)
				var c_mid := Color(0.92, 0.70, 0.32) if focused else tint
				draw_rect(Rect2(cx, cy, cell_w, cell_h), c_mid)
				draw_rect(Rect2(cx, cy, cell_w, 3.0), c_hi)
				draw_rect(Rect2(cx, cy + cell_h - 2.0, cell_w, 2.0), c_mid.darkened(0.40))
			else:
				draw_rect(Rect2(cx, cy, cell_w, cell_h), Color(0.09, 0.16, 0.27, 0.92))


var _rows: Array[Dictionary] = []
var _sel := 0
var _names: Array[Label] = []
var _values: Array[Label] = []
var _row_cards: Array[PanelContainer] = []
var _pip_bars := {}
var _seg_btns := {}
var _action_btns := {}
var _body: Control
var _sb_row_norm: StyleBoxTexture
var _sb_row_sel: StyleBoxTexture


func _ready() -> void:
	_rows.clear()
	for r: Dictionary in BASE_ROWS:
		_rows.append(r)
	if allow_achievements:
		_rows.append(ACHIEVEMENTS_ROW)
	if allow_intro_replay:
		_rows.append(REPLAY_ROW)

	_sb_row_norm = DeepSeaTheme.slot_box("normal", 12.0, 7.0)
	_sb_row_sel = DeepSeaTheme.slot_box("selected", 12.0, 7.0)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_fit()
	get_viewport().size_changed.connect(_fit)
	_fit.call_deferred()

	_body = Control.new()
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.08, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	_body.add_child(dim)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(592, 0)
	panel.add_theme_stylebox_override("panel", DeepSeaTheme.panel_slate_box(28.0, 22.0, 20.0))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_body.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	panel.add_child(vb)

	# 顶部标题栏 + 右上关闭石板叉号
	var hdr := Control.new()
	hdr.custom_minimum_size = Vector2(0, 34)
	vb.add_child(hdr)

	var title := DeepSeaTheme.make_label("船舱设置", 24, Color(1.0, 0.90, 0.56), 4)
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "×"
	btn_close.custom_minimum_size = Vector2(30, 28)
	btn_close.anchor_left = 1.0
	btn_close.anchor_right = 1.0
	btn_close.offset_left = -30
	btn_close.offset_top = 2
	btn_close.offset_bottom = 30
	btn_close.add_theme_font_size_override("font_size", 16)
	DeepSeaTheme.apply_pixel_button(btn_close, "slate", 6.0, 2.0)
	btn_close.pressed.connect(close)
	hdr.add_child(btn_close)

	vb.add_child(DeepSeaTheme.make_divider())

	var action_hb: HBoxContainer = null
	for i in _rows.size():
		var row_id := String(_rows[i]["id"])
		var is_action := row_id == "intro_replay" or row_id == "achievements"

		if is_action:
			if action_hb == null:
				vb.add_child(DeepSeaTheme.make_divider())
				action_hb = HBoxContainer.new()
				action_hb.add_theme_constant_override("separation", 12)
				vb.add_child(action_hb)
			# 保留 _row_cards / _names / _values 索引对齐以兼容测试与键位导航
			var dummy_card := PanelContainer.new()
			dummy_card.visible = false
			vb.add_child(dummy_card)
			_row_cards.append(dummy_card)

			var nm_a := DeepSeaTheme.make_label(_rows[i]["name"], 15, Color(0.84, 0.92, 1.0), 3)
			nm_a.visible = false
			dummy_card.add_child(nm_a)
			_names.append(nm_a)

			var val_a := DeepSeaTheme.make_label("", 15, Color(1.0, 0.92, 0.68), 3)
			val_a.visible = false
			dummy_card.add_child(val_a)
			_values.append(val_a)

			var abtn := Button.new()
			abtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			abtn.custom_minimum_size = Vector2(0, 40)
			abtn.add_theme_font_size_override("font_size", 15)
			DeepSeaTheme.apply_pixel_button(abtn, "aqua" if row_id == "achievements" else "slate", 12.0, 6.0)
			abtn.mouse_entered.connect(_on_hover.bind(i))
			abtn.pressed.connect(_adjust.bind(i, 1))
			action_hb.add_child(abtn)
			_action_btns[row_id] = abtn
			continue

		var card := PanelContainer.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("panel", _sb_row_norm)
		card.mouse_entered.connect(_on_hover.bind(i))
		vb.add_child(card)
		_row_cards.append(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hb)

		var nm := DeepSeaTheme.make_label(_rows[i]["name"], 17, Color(0.80, 0.90, 0.98), 3)
		nm.custom_minimum_size = Vector2(118, 0)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(nm)
		_names.append(nm)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(spacer)

		if row_id == "bgm_volume" or row_id == "sfx_volume":
			var b_minus := Button.new()
			b_minus.text = "−"
			b_minus.custom_minimum_size = Vector2(28, 28)
			b_minus.add_theme_font_size_override("font_size", 15)
			DeepSeaTheme.apply_pixel_button(b_minus, "slate", 4.0, 2.0)
			b_minus.pressed.connect(_on_step_btn.bind(i, -1))
			hb.add_child(b_minus)

			var pips := VolumePipBar.new()
			pips.tint = Color(0.28, 0.86, 0.98) if row_id == "bgm_volume" else Color(0.46, 0.92, 0.72)
			pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pips.pip_clicked.connect(_on_pip_set.bind(i, row_id))
			hb.add_child(pips)
			_pip_bars[row_id] = pips

			var b_plus := Button.new()
			b_plus.text = "+"
			b_plus.custom_minimum_size = Vector2(28, 28)
			b_plus.add_theme_font_size_override("font_size", 15)
			DeepSeaTheme.apply_pixel_button(b_plus, "slate", 4.0, 2.0)
			b_plus.pressed.connect(_on_step_btn.bind(i, 1))
			hb.add_child(b_plus)

			var val := DeepSeaTheme.make_label("80%", 16, Color(0.94, 0.98, 1.0), 3)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			val.custom_minimum_size = Vector2(52, 0)
			val.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(val)
			_values.append(val)
		else:
			var seg_labels := SHAKE_TEXTS if row_id == "shake" else ["窗口", "全屏"]
			var seg_arr: Array[Button] = []
			for si in seg_labels.size():
				var sb_btn := Button.new()
				sb_btn.text = String(seg_labels[si])
				sb_btn.custom_minimum_size = Vector2(72 if row_id == "shake" else 108, 30)
				sb_btn.add_theme_font_size_override("font_size", 14)
				DeepSeaTheme.apply_pixel_button(sb_btn, "slate", 8.0, 3.0)
				sb_btn.pressed.connect(_on_seg_clicked.bind(i, row_id, si))
				hb.add_child(sb_btn)
				seg_arr.append(sb_btn)
			_seg_btns[row_id] = seg_arr

			var val_hid := DeepSeaTheme.make_label("", 14, Color(0.94, 0.98, 1.0), 2)
			val_hid.visible = false
			hb.add_child(val_hid)
			_values.append(val_hid)

	vb.add_child(_spacer(4))
	vb.add_child(DeepSeaTheme.make_keycap_footer([
		["↑↓", "选行", false],
		["←→", "调节", true],
		["Enter", "切换", false],
		["ESC", "返回", false],
	]))

	_refresh()


func _fit() -> void:
	size = get_viewport_rect().size


func open(initial_row_id: String = "") -> void:
	visible = true
	_body.visible = true
	_sel = 0
	if initial_row_id != "":
		for i in _rows.size():
			if String(_rows[i]["id"]) == initial_row_id:
				_sel = i
				break
	_refresh()
	AudioManager.play_sfx("ui_confirm", 0.0)


func close() -> void:
	if not visible:
		return
	_body.visible = true
	visible = false
	Settings.save_cfg()
	AudioManager.play_sfx("ui_confirm", -2.0)
	closed.emit()


# ---------------------------------------------------------------- 输入
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu_up") or event.is_action_pressed("menu_down"):
		_sel = wrapi(_sel + (1 if event.is_action_pressed("menu_down") else -1), 0, _rows.size())
		_refresh()
		AudioManager.play_sfx("ui_move", -4.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_left"):
		_adjust(_sel, -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_right"):
		_adjust(_sel, 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_confirm"):
		_adjust(_sel, 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back_to_menu"):
		close()
		get_viewport().set_input_as_handled()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			close()
			get_viewport().set_input_as_handled()


func _on_hover(i: int) -> void:
	if _sel == i:
		return
	_sel = i
	_refresh()


func _on_step_btn(i: int, dir: int) -> void:
	_sel = i
	_adjust(i, dir)


func _on_pip_set(new_ratio: float, i: int, row_id: String) -> void:
	_sel = i
	if row_id == "bgm_volume":
		Settings.bgm_volume = clampf(snappedf(new_ratio, 0.01), 0.0, 1.0)
	else:
		Settings.sfx_volume = clampf(snappedf(new_ratio, 0.01), 0.0, 1.0)
	Settings.apply_volume()
	Settings.save_cfg()
	_refresh()
	AudioManager.play_sfx("ui_move", -4.0)


func _on_seg_clicked(i: int, row_id: String, seg_idx: int) -> void:
	_sel = i
	if row_id == "shake":
		Settings.shake_scale = float(SHAKE_VALUES[clampi(seg_idx, 0, SHAKE_VALUES.size() - 1)])
	elif row_id == "fullscreen":
		Settings.fullscreen = (seg_idx == 1)
		Settings.apply_display()
	Settings.save_cfg()
	_refresh()
	AudioManager.play_sfx("ui_move", -3.0)


# ---------------------------------------------------------------- 值
func _adjust(i: int, dir: int) -> void:
	match _rows[i]["id"]:
		"bgm_volume":
			Settings.bgm_volume = clampf(snappedf(Settings.bgm_volume + 0.1 * float(dir), 0.01), 0.0, 1.0)
			Settings.apply_volume()
		"sfx_volume":
			Settings.sfx_volume = clampf(snappedf(Settings.sfx_volume + 0.1 * float(dir), 0.01), 0.0, 1.0)
			Settings.apply_volume()
		"shake":
			var idx := _shake_index()
			idx = wrapi(idx + dir, 0, SHAKE_VALUES.size())
			Settings.shake_scale = float(SHAKE_VALUES[idx])
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
			Settings.apply_display()
		"achievements":
			Settings.save_cfg()
			visible = false
			achievements_requested.emit()
			return
		"intro_replay":
			Settings.save_cfg()
			visible = false
			AudioManager.play_sfx("ui_confirm", -2.0)
			closed.emit()
			replay_intro_requested.emit()
			return
	Settings.save_cfg()
	_refresh()
	AudioManager.play_sfx("ui_move", -4.0)


func _shake_index() -> int:
	for i in SHAKE_VALUES.size():
		if absf(float(SHAKE_VALUES[i]) - Settings.shake_scale) < 0.01:
			return i
	return 0


func _refresh() -> void:
	for i in _rows.size():
		var rid := String(_rows[i]["id"])
		var on := i == _sel
		_row_cards[i].add_theme_stylebox_override("panel", _sb_row_sel if on else _sb_row_norm)
		_names[i].add_theme_color_override("font_color",
			Color(1.0, 0.90, 0.56) if on else Color(0.78, 0.88, 0.97))
		_values[i].add_theme_color_override("font_color",
			Color(1.0, 0.94, 0.72) if on else Color(0.86, 0.94, 1.0))
		_values[i].text = _value_text(rid)

		if _pip_bars.has(rid):
			var bar := _pip_bars[rid] as VolumePipBar
			bar.ratio = Settings.bgm_volume if rid == "bgm_volume" else Settings.sfx_volume
			bar.focused = on
		if _seg_btns.has(rid):
			var active_si := _shake_index() if rid == "shake" else (1 if Settings.fullscreen else 0)
			var seg_arr: Array = _seg_btns[rid]
			for si in seg_arr.size():
				var sb_btn := seg_arr[si] as Button
				DeepSeaTheme.apply_pixel_button(sb_btn, "amber" if si == active_si else "slate", 8.0, 3.0)
		if _action_btns.has(rid):
			var abtn := _action_btns[rid] as Button
			if rid == "achievements":
				var done_cnt := Progress.unlocked_achievement_count() if Progress != null else 0
				var tot_cnt := SkinCatalog.ACHIEVEMENTS.size()
				abtn.text = "成就图鉴 (%d/%d)" % [done_cnt, tot_cnt]
				DeepSeaTheme.apply_pixel_button(abtn, "amber" if on else "aqua", 12.0, 6.0)
			else:
				abtn.text = "重温开场动画"
				DeepSeaTheme.apply_pixel_button(abtn, "amber" if on else "slate", 12.0, 6.0)


func _value_text(id: String) -> String:
	match id:
		"bgm_volume":
			return "%d%%" % roundi(Settings.bgm_volume * 100.0)
		"sfx_volume":
			return "%d%%" % roundi(Settings.sfx_volume * 100.0)
		"shake":
			return SHAKE_TEXTS[_shake_index()]
		"fullscreen":
			return "全屏" if Settings.fullscreen else "窗口"
		"achievements":
			return "查看"
		"intro_replay":
			return "重温"
	return ""


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
