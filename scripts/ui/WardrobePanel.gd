extends Control
class_name WardrobePanel
## 主菜单「3 换装」深海衣橱面板（深海石板 × 青金微光风格）：
##   左侧：舷窗石框聚光试衣舞台（含已实装皮肤的迷你奔跑像素小人）+ 精简详情 + 水晶里程碑槽
##   右侧：2×3 挂牌相框墙（石板凹槽 / 琥珀金选框 / 青玉出战框）

signal closed()

const SILHOUETTE_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.035, 0.120, 0.235, 0.92);
void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, a * tint.a);
}
"""


class PixelProgressBar extends Control:
	var ratio := 0.0:
		set(v):
			ratio = clampf(v, 0.0, 1.0)
			queue_redraw()
	var completed := false:
		set(v):
			completed = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(0, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.04, 0.08, 0.98))
		draw_rect(Rect2(2, 2, w - 4, h - 4), Color(0.06, 0.11, 0.19, 0.96))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color(0.24, 0.42, 0.60, 0.85), false, 2.0)
		var fill_w := floorf((w - 6.0) * ratio)
		if fill_w > 0.0:
			var c_hi := Color(0.64, 0.98, 0.78) if completed else Color(0.56, 0.94, 1.0)
			var c_mid := Color(0.26, 0.78, 0.58) if completed else Color(0.20, 0.66, 0.88)
			draw_rect(Rect2(3, 3, fill_w, h - 6.0), c_mid)
			draw_rect(Rect2(3, 3, fill_w, 3.0), c_hi)


var _skins: Array[Dictionary] = []
var _sel := 0

var _summary_lbl: Label
var _preview_rect: TextureRect
var _mini_runner: TextureRect
var _mini_frames := {}
var _mini_t := 0.0
var _silhouette_mat: ShaderMaterial
var _badge_panel: PanelContainer
var _badge_lbl: Label
var _lock_stamp: PanelContainer
var _lock_lbl: Label
var _skin_title: Label
var _skin_desc: Label
var _cond_lbl: Label
var _prog_bar: PixelProgressBar
var _prog_lbl: Label
var _equip_btn: Button

var _card_panels: Array[PanelContainer] = []
var _card_avatars: Array[TextureRect] = []
var _card_names: Array[Label] = []
var _card_tags: Array[PanelContainer] = []
var _card_tag_lbls: Array[Label] = []
var _card_locks: Array[Label] = []

var _bubbles: Array[Dictionary] = []
var _tex_cache := {}

var _sb_card_norm: StyleBoxTexture
var _sb_card_sel: StyleBoxTexture
var _sb_card_eq: StyleBoxTexture
var _sb_tag_norm: StyleBoxTexture
var _sb_tag_eq: StyleBoxTexture
var _sb_tag_sel: StyleBoxTexture


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_fit()
	get_viewport().size_changed.connect(_fit)
	_fit.call_deferred()

	_sb_card_norm = DeepSeaTheme.slot_box("normal", 8.0, 8.0)
	_sb_card_sel = DeepSeaTheme.slot_box("selected", 8.0, 8.0)
	_sb_card_eq = DeepSeaTheme.slot_box("equipped", 8.0, 8.0)
	_sb_tag_norm = DeepSeaTheme.slot_box("normal", 6.0, 2.0)
	_sb_tag_eq = DeepSeaTheme.slot_box("equipped", 6.0, 2.0)
	_sb_tag_sel = DeepSeaTheme.slot_box("selected", 6.0, 2.0)

	var sh := Shader.new()
	sh.code = SILHOUETTE_SHADER
	_silhouette_mat = ShaderMaterial.new()
	_silhouette_mat.shader = sh

	_skins.clear()
	for art: Dictionary in SkinCatalog.ARTWORKS:
		_skins.append(art)
		if bool(art.get("playable", false)):
			var sdir := String(art.get("sprite_dir", ""))
			if sdir != "":
				var f_arr: Array[Texture2D] = []
				for fi in 6:
					var fp := "%s/run/run_%02d.png" % [sdir, fi]
					if ResourceLoader.exists(fp):
						f_arr.append(load(fp) as Texture2D)
				if not f_arr.is_empty():
					_mini_frames[String(art["id"])] = f_arr

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.08, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(900, 0)
	panel.add_theme_stylebox_override("panel", DeepSeaTheme.panel_slate_box(26.0, 22.0, 18.0))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	# 顶部栏：居中标题 + 左侧解锁进度石牌 + 右侧关闭按钮
	var hdr := Control.new()
	hdr.custom_minimum_size = Vector2(0, 34)
	root_vb.add_child(hdr)

	var title := DeepSeaTheme.make_label("深海换装衣橱", 26, DeepSeaTheme.COL_TITLE_JADE, 0, false)
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(title)

	var pill := PanelContainer.new()
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.anchor_left = 0.0
	pill.anchor_top = 0.5
	pill.anchor_bottom = 0.5
	pill.offset_top = -14
	pill.offset_bottom = 14
	pill.add_theme_stylebox_override("panel", DeepSeaTheme.slot_box("recessed", 10.0, 3.0))
	hdr.add_child(pill)

	_summary_lbl = DeepSeaTheme.make_label("", 13, DeepSeaTheme.COL_TEXT_BONE, 0, false)
	_summary_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(_summary_lbl)

	var btn_close := Button.new()
	btn_close.text = "×"
	btn_close.custom_minimum_size = Vector2(30, 28)
	btn_close.anchor_left = 1.0
	btn_close.anchor_right = 1.0
	btn_close.offset_left = -30
	btn_close.offset_top = 3
	btn_close.offset_bottom = 31
	DeepSeaTheme.apply_pixel_button(btn_close, "slate", 6.0, 2.0)
	DeepSeaTheme.style_button_font(btn_close, 14, false)
	btn_close.pressed.connect(close)
	hdr.add_child(btn_close)

	root_vb.add_child(DeepSeaTheme.make_divider())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	root_vb.add_child(body)

	# -------------------------------- 左侧：石板舷窗聚光试衣舞台 + 详情 + 换装钮
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(404, 0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(404, 258)
	stage.clip_contents = true
	left_col.add_child(stage)

	var stage_bg := Control.new()
	stage_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage_bg.offset_left = 10
	stage_bg.offset_top = 10
	stage_bg.offset_right = -10
	stage_bg.offset_bottom = -10
	stage_bg.clip_contents = true
	stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(stage_bg)

	var bg_grad := Gradient.new()
	bg_grad.colors = PackedColorArray([
		Color(0.075, 0.220, 0.365, 1.0),
		Color(0.042, 0.132, 0.238, 1.0),
		Color(0.024, 0.068, 0.135, 1.0),
	])
	bg_grad.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	var bg_tex := GradientTexture2D.new()
	bg_tex.gradient = bg_grad
	bg_tex.width = 16
	bg_tex.height = 128
	bg_tex.fill_from = Vector2(0.5, 0.0)
	bg_tex.fill_to = Vector2(0.5, 1.0)
	var bg_rect := TextureRect.new()
	bg_rect.texture = bg_tex
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(bg_rect)

	var spot_grad := Gradient.new()
	spot_grad.colors = PackedColorArray([
		Color(0.36, 0.80, 1.0, 0.30),
		Color(0.20, 0.56, 0.82, 0.10),
		Color(0.10, 0.30, 0.50, 0.0),
	])
	spot_grad.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	var spot_tex := GradientTexture2D.new()
	spot_tex.gradient = spot_grad
	spot_tex.fill = GradientTexture2D.FILL_RADIAL
	spot_tex.fill_from = Vector2(0.5, 0.38)
	spot_tex.fill_to = Vector2(0.5, 0.94)
	spot_tex.width = 128
	spot_tex.height = 128
	var spot_rect := TextureRect.new()
	spot_rect.texture = spot_tex
	spot_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	spot_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spot_rect.stretch_mode = TextureRect.STRETCH_SCALE
	spot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(spot_rect)

	# 沉船石板台阶台面
	var floor_rect := ColorRect.new()
	floor_rect.anchor_left = 0.0
	floor_rect.anchor_right = 1.0
	floor_rect.anchor_top = 1.0
	floor_rect.anchor_bottom = 1.0
	floor_rect.offset_top = -38
	floor_rect.color = Color(0.052, 0.105, 0.185, 0.98)
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(floor_rect)

	var floor_top_face := ColorRect.new()
	floor_top_face.anchor_left = 0.0
	floor_top_face.anchor_right = 1.0
	floor_top_face.anchor_top = 1.0
	floor_top_face.anchor_bottom = 1.0
	floor_top_face.offset_top = -38
	floor_top_face.offset_bottom = -24
	floor_top_face.color = Color(0.11, 0.24, 0.38, 0.98)
	floor_top_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(floor_top_face)

	var floor_rim := ColorRect.new()
	floor_rim.anchor_left = 0.0
	floor_rim.anchor_right = 1.0
	floor_rim.anchor_top = 1.0
	floor_rim.anchor_bottom = 1.0
	floor_rim.offset_top = -40
	floor_rim.offset_bottom = -38
	floor_rim.color = Color(0.38, 0.82, 0.98, 0.65)
	floor_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(floor_rim)

	if ResourceLoader.exists("res://sprites/fx/bubble.png"):
		var b_tex: Texture2D = load("res://sprites/fx/bubble.png")
		for bi in 6:
			var b := TextureRect.new()
			b.texture = b_tex
			b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var sz := 9.0 + float((bi * 5) % 10)
			b.size = Vector2(sz, sz)
			var bx := 28.0 + float(bi) * 60.0
			var by := 30.0 + float((bi * 57) % 175)
			b.position = Vector2(bx, by)
			b.modulate = Color(0.76, 0.94, 1.0, 0.24 + 0.05 * float(bi % 3))
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage_bg.add_child(b)
			_bubbles.append({"node": b, "base_x": bx, "y": by, "spd": 16.0 + float(bi % 3) * 6.0, "phase": float(bi) * 1.3})

	_preview_rect = TextureRect.new()
	_preview_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_rect.offset_top = 4
	_preview_rect.offset_bottom = -28
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_child(_preview_rect)

	# 已实装实机跑酷的皮肤在舞台左下显示迷你像素小跑动画
	_mini_runner = TextureRect.new()
	_mini_runner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mini_runner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mini_runner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mini_runner.position = Vector2(18, 152)
	_mini_runner.size = Vector2(68, 68)
	_mini_runner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_runner.visible = false
	stage_bg.add_child(_mini_runner)

	_lock_stamp = PanelContainer.new()
	_lock_stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lock_stamp.set_anchors_preset(Control.PRESET_CENTER)
	_lock_stamp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lock_stamp.grow_vertical = Control.GROW_DIRECTION_BOTH
	_lock_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_stamp.add_theme_stylebox_override("panel", DeepSeaTheme.slot_box("normal", 14.0, 6.0))
	stage_bg.add_child(_lock_stamp)

	_lock_lbl = DeepSeaTheme.make_label("尚未解锁 · 神秘剪影", 12, DeepSeaTheme.COL_TEXT_BONE, 0, true, 1)
	_lock_stamp.add_child(_lock_lbl)

	_badge_panel = PanelContainer.new()
	_badge_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_badge_panel.anchor_left = 1.0
	_badge_panel.anchor_right = 1.0
	_badge_panel.anchor_top = 0.0
	_badge_panel.anchor_bottom = 0.0
	_badge_panel.offset_right = -10
	_badge_panel.offset_top = 8
	_badge_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge_panel.add_theme_stylebox_override("panel", _sb_tag_norm)
	stage_bg.add_child(_badge_panel)

	_badge_lbl = DeepSeaTheme.make_label("", 12, DeepSeaTheme.COL_TEXT_BONE, 0, false, 1)
	_badge_panel.add_child(_badge_lbl)

	# 舷窗石框蒙在最上层形成真·内嵌舞台框
	var stage_rim := Panel.new()
	stage_rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_rim.add_theme_stylebox_override("panel", DeepSeaTheme.stage_frame_box())
	stage.add_child(stage_rim)

	_skin_title = DeepSeaTheme.make_label("", 22, DeepSeaTheme.COL_ACCENT_GOLD, 0, false, 2)
	left_col.add_child(_skin_title)

	_skin_desc = DeepSeaTheme.make_label("", 13, DeepSeaTheme.COL_TEXT_BONE, 0, false, 1)
	_skin_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skin_desc.custom_minimum_size = Vector2(396, 36)
	left_col.add_child(_skin_desc)

	var cond_slot := PanelContainer.new()
	cond_slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cond_slot.add_theme_stylebox_override("panel", DeepSeaTheme.slot_box("recessed", 10.0, 6.0))
	left_col.add_child(cond_slot)

	var cond_vb := VBoxContainer.new()
	cond_vb.add_theme_constant_override("separation", 5)
	cond_slot.add_child(cond_vb)

	var cond_row := HBoxContainer.new()
	cond_row.add_theme_constant_override("separation", 8)
	cond_vb.add_child(cond_row)

	_cond_lbl = DeepSeaTheme.make_label("", 13, DeepSeaTheme.COL_TEXT_MUTED, 0, false, 1)
	_cond_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cond_row.add_child(_cond_lbl)

	_prog_lbl = DeepSeaTheme.make_label("", 13, DeepSeaTheme.COL_TEXT_BONE, 0, false, 1)
	cond_row.add_child(_prog_lbl)

	_prog_bar = PixelProgressBar.new()
	cond_vb.add_child(_prog_bar)

	_equip_btn = Button.new()
	_equip_btn.custom_minimum_size = Vector2(236, 40)
	_equip_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_equip_btn.pressed.connect(_on_equip_pressed)
	DeepSeaTheme.apply_pixel_button(_equip_btn, "amber", 14.0, 6.0)
	left_col.add_child(_equip_btn)

	# -------------------------------- 右侧：2×3 挂牌相框网格
	var right_wrap := VBoxContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_wrap.add_theme_constant_override("separation", 10)
	body.add_child(right_wrap)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right_wrap.add_child(grid)

	for i in _skins.size():
		var card := PanelContainer.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.custom_minimum_size = Vector2(138, 158)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("panel", _sb_card_norm)
		card.mouse_entered.connect(_on_card_hover.bind(i))
		card.gui_input.connect(_on_card_input.bind(i))
		grid.add_child(card)
		_card_panels.append(card)

		var cvb := VBoxContainer.new()
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_theme_constant_override("separation", 5)
		card.add_child(cvb)

		var av_box := PanelContainer.new()
		av_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		av_box.custom_minimum_size = Vector2(118, 110)
		av_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		av_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_box.add_theme_stylebox_override("panel", DeepSeaTheme.slot_box("recessed", 4.0, 4.0))
		cvb.add_child(av_box)

		var av_holder := Control.new()
		av_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		av_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_box.add_child(av_holder)

		var av_rect := TextureRect.new()
		av_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		av_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		av_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_holder.add_child(av_rect)
		_card_avatars.append(av_rect)

		var lk := DeepSeaTheme.make_label("🔒", 20, DeepSeaTheme.COL_TEXT_BONE, 1, false, 1)
		lk.set_anchors_preset(Control.PRESET_CENTER)
		lk.grow_horizontal = Control.GROW_DIRECTION_BOTH
		lk.grow_vertical = Control.GROW_DIRECTION_BOTH
		lk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av_holder.add_child(lk)
		_card_locks.append(lk)

		# 右上角微型状态章
		var ctag := PanelContainer.new()
		ctag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ctag.anchor_left = 1.0
		ctag.anchor_right = 1.0
		ctag.anchor_top = 0.0
		ctag.offset_right = -2
		ctag.offset_top = 2
		ctag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		ctag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctag.add_theme_stylebox_override("panel", _sb_tag_norm)
		av_holder.add_child(ctag)
		_card_tags.append(ctag)

		var ctag_lbl := DeepSeaTheme.make_label("", 10, DeepSeaTheme.COL_TEXT_BONE, 0, false, 1)
		ctag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctag.add_child(ctag_lbl)
		_card_tag_lbls.append(ctag_lbl)

		var nm := DeepSeaTheme.make_label("", 12, DeepSeaTheme.COL_TEXT_BONE, 0, true, 1)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(nm)
		_card_names.append(nm)

	root_vb.add_child(DeepSeaTheme.make_keycap_footer([
		["方向键", "挑选造型", false],
		["E / Enter", "换上出战", true],
		["ESC", "返回", false],
	]))

	Progress.skin_changed.connect(func(_id): if visible: refresh())
	Progress.achievement_unlocked.connect(func(_a, _r): if visible: refresh())
	refresh()


func _fit() -> void:
	size = get_viewport_rect().size


func _process(delta: float) -> void:
	if not visible:
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	for item: Dictionary in _bubbles:
		var node := item["node"] as TextureRect
		var y := float(item["y"]) - float(item["spd"]) * delta
		if y < -18.0:
			y = 250.0
		item["y"] = y
		node.position = Vector2(float(item["base_x"]) + sin(t * 1.4 + float(item["phase"])) * 6.0, y)
	if _preview_rect != null:
		_preview_rect.offset_top = 4.0 + sin(t * 2.1) * 3.0
		_preview_rect.offset_bottom = -28.0 + sin(t * 2.1) * 3.0
	if _mini_runner != null and _mini_runner.visible and _sel >= 0 and _sel < _skins.size():
		var cur_id := String(_skins[_sel]["id"])
		if _mini_frames.has(cur_id):
			var arr: Array = _mini_frames[cur_id]
			_mini_t += delta * 9.0
			_mini_runner.texture = arr[int(floor(_mini_t)) % arr.size()] as Texture2D


func open(initial_skin_id: String = "") -> void:
	visible = true
	var target := initial_skin_id if initial_skin_id != "" else Progress.equipped_skin
	for i in _skins.size():
		if String(_skins[i]["id"]) == target:
			_sel = i
			break
	refresh()
	AudioManager.play_sfx("ui_confirm", 0.0)


func close() -> void:
	if not visible:
		return
	visible = false
	AudioManager.play_sfx("ui_confirm", -2.0)
	closed.emit()


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path) and ResourceLoader.exists(path):
		_tex_cache[path] = load(path)
	return _tex_cache.get(path, null)


func refresh() -> void:
	var done_ach := Progress.unlocked_achievement_count()
	var total_ach := SkinCatalog.ACHIEVEMENTS.size()
	var unlocked_skins := 0
	for art: Dictionary in _skins:
		if Progress.is_skin_unlocked(String(art["id"])):
			unlocked_skins += 1
	_summary_lbl.text = "造型 %d/%d · 成就 %d/%d" % [unlocked_skins, _skins.size(), done_ach, total_ach]

	_sel = clampi(_sel, 0, _skins.size() - 1)
	for i in _skins.size():
		var art: Dictionary = _skins[i]
		var sid := String(art["id"])
		var req := int(art.get("unlock_achievements", 0))
		var unlocked := Progress.is_skin_unlocked(sid)
		var playable := SkinCatalog.is_skin_playable(sid)
		var equipped := (Progress.equipped_skin == sid)
		var is_sel := (i == _sel)

		var av_path := String(art.get("avatar", art["preview"]))
		_card_avatars[i].texture = _load_tex(av_path)
		_card_avatars[i].material = null if unlocked else _silhouette_mat
		_card_locks[i].visible = not unlocked

		_card_names[i].text = String(art["name"]) if unlocked else "???"
		if is_sel:
			_card_panels[i].add_theme_stylebox_override("panel", _sb_card_sel)
			_card_names[i].add_theme_color_override("font_color", DeepSeaTheme.COL_ACCENT_GOLD)
		elif equipped:
			_card_panels[i].add_theme_stylebox_override("panel", _sb_card_eq)
			_card_names[i].add_theme_color_override("font_color", DeepSeaTheme.COL_TITLE_JADE)
		else:
			_card_panels[i].add_theme_stylebox_override("panel", _sb_card_norm)
			_card_names[i].add_theme_color_override("font_color",
				DeepSeaTheme.COL_TEXT_BONE if unlocked else DeepSeaTheme.COL_TEXT_MUTED)

		if not unlocked:
			_card_tags[i].add_theme_stylebox_override("panel", _sb_tag_norm)
			_card_tag_lbls[i].text = "%d成就" % req
			_card_tag_lbls[i].add_theme_color_override("font_color", DeepSeaTheme.COL_TEXT_MUTED)
		elif equipped:
			_card_tags[i].add_theme_stylebox_override("panel", _sb_tag_eq)
			_card_tag_lbls[i].text = "★出战"
			_card_tag_lbls[i].add_theme_color_override("font_color", DeepSeaTheme.COL_TITLE_JADE)
		elif playable:
			_card_tags[i].add_theme_stylebox_override("panel", _sb_tag_sel)
			_card_tag_lbls[i].text = "实机"
			_card_tag_lbls[i].add_theme_color_override("font_color", DeepSeaTheme.COL_ACCENT_GOLD)
		else:
			_card_tags[i].add_theme_stylebox_override("panel", _sb_tag_norm)
			_card_tag_lbls[i].text = "预览"
			_card_tag_lbls[i].add_theme_color_override("font_color", DeepSeaTheme.COL_TEXT_BONE)

	# 刷新左侧大舞台
	var cur: Dictionary = _skins[_sel]
	var cur_id := String(cur["id"])
	var cur_req := int(cur.get("unlock_achievements", 0))
	var cur_unlocked := Progress.is_skin_unlocked(cur_id)
	var cur_playable := SkinCatalog.is_skin_playable(cur_id)
	var equipped := (Progress.equipped_skin == cur_id)

	_preview_rect.texture = _load_tex(String(cur["preview"]))
	_preview_rect.material = null if cur_unlocked else _silhouette_mat
	_lock_stamp.visible = not cur_unlocked
	_mini_runner.visible = cur_unlocked and cur_playable and _mini_frames.has(cur_id)

	if not cur_unlocked:
		_badge_panel.add_theme_stylebox_override("panel", _sb_tag_norm)
		_badge_lbl.text = "🔒 未解锁"
		_badge_lbl.add_theme_color_override("font_color", DeepSeaTheme.COL_TEXT_MUTED)
		_skin_title.text = "神秘深海造型"
		_skin_desc.text = "解锁条件：累计达成 %d 项成就后显形。" % cur_req
		_cond_lbl.text = "成就里程碑"
	else:
		if equipped:
			_badge_panel.add_theme_stylebox_override("panel", _sb_tag_eq)
			_badge_lbl.text = "★ 当前出战"
			_badge_lbl.add_theme_color_override("font_color", DeepSeaTheme.COL_TITLE_JADE)
		elif cur_playable:
			_badge_panel.add_theme_stylebox_override("panel", _sb_tag_sel)
			_badge_lbl.text = "✓ 已实装实机"
			_badge_lbl.add_theme_color_override("font_color", DeepSeaTheme.COL_ACCENT_GOLD)
		else:
			_badge_panel.add_theme_stylebox_override("panel", _sb_tag_norm)
			_badge_lbl.text = "❖ 造型预览"
			_badge_lbl.add_theme_color_override("font_color", DeepSeaTheme.COL_TEXT_BONE)
		_skin_title.text = String(cur["name"])
		_skin_desc.text = String(cur["desc"])
		_cond_lbl.text = "初始伙伴" if cur_req == 0 else "成就条件已达成"

	var denom := maxi(1, cur_req)
	var ratio := 1.0 if cur_unlocked else clampf(float(done_ach) / float(denom), 0.0, 1.0)
	_prog_bar.ratio = ratio
	_prog_bar.completed = cur_unlocked
	_prog_lbl.text = "%d / %d" % [done_ach, cur_req] if cur_req > 0 else "已就绪"
	_prog_lbl.add_theme_color_override("font_color",
		DeepSeaTheme.COL_TITLE_JADE if cur_unlocked else DeepSeaTheme.COL_TEXT_BONE)

	if not cur_unlocked:
		_equip_btn.disabled = true
		_equip_btn.text = "还差 %d 项成就解锁" % maxi(1, cur_req - done_ach)
		DeepSeaTheme.apply_pixel_button(_equip_btn, "slate", 14.0, 6.0)
	elif not cur_playable:
		_equip_btn.disabled = true
		_equip_btn.text = "实机动作制作中"
		DeepSeaTheme.apply_pixel_button(_equip_btn, "slate", 14.0, 6.0)
	elif equipped:
		_equip_btn.disabled = true
		_equip_btn.text = "✓ 当前已穿戴"
		DeepSeaTheme.apply_pixel_button(_equip_btn, "aqua", 14.0, 6.0)
	else:
		_equip_btn.disabled = false
		_equip_btn.text = "换上这套出战"
		DeepSeaTheme.apply_pixel_button(_equip_btn, "amber", 14.0, 6.0)
	DeepSeaTheme.style_button_font(_equip_btn, 18, false, true)


func _on_equip_pressed() -> void:
	if _sel < 0 or _sel >= _skins.size():
		return
	var sid := String(_skins[_sel]["id"])
	if Progress.set_equipped_skin(sid):
		AudioManager.play_sfx("ui_confirm", 0.0)
		refresh()


func _on_card_hover(i: int) -> void:
	if not visible or _sel == i:
		return
	_sel = i
	refresh()
	AudioManager.play_sfx("ui_move", -4.0)


func _on_card_input(event: InputEvent, i: int) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _sel == i and not _equip_btn.disabled:
				_on_equip_pressed()
			else:
				_sel = i
				refresh()
				AudioManager.play_sfx("ui_move", -2.0)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var cols := 3
	if event.is_action_pressed("menu_left"):
		_sel = wrapi(_sel - 1, 0, _skins.size())
		refresh()
		AudioManager.play_sfx("ui_move", -2.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_right"):
		_sel = wrapi(_sel + 1, 0, _skins.size())
		refresh()
		AudioManager.play_sfx("ui_move", -2.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_up"):
		_sel = wrapi(_sel - cols, 0, _skins.size())
		refresh()
		AudioManager.play_sfx("ui_move", -2.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_down"):
		_sel = wrapi(_sel + cols, 0, _skins.size())
		refresh()
		AudioManager.play_sfx("ui_move", -2.0)
		get_viewport().set_input_as_handled()
	elif (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E) \
			or event.is_action_pressed("menu_confirm"):
		if not _equip_btn.disabled:
			_on_equip_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back_to_menu"):
		close()
		get_viewport().set_input_as_handled()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		close()
		get_viewport().set_input_as_handled()
