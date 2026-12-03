extends RefCounted
class_name DeepSeaTheme
## 深海石板 × 青金微光 统一 UI 主题工厂（与 HUD 沉船石板完全同源）。

const TEX_PANEL_FRAME := preload("res://sprites/ui/panel_frame.png")
const TEX_STAT_SLOT := preload("res://sprites/ui/stat_slot.png")
const TEX_SLOT_SLATE := preload("res://sprites/ui/slot_slate.png")
const TEX_SLOT_SELECTED := preload("res://sprites/ui/slot_slate_selected.png")
const TEX_SLOT_EQUIPPED := preload("res://sprites/ui/slot_slate_equipped.png")
const TEX_STAGE_FRAME := preload("res://sprites/ui/stage_frame.png")
const TEX_SHOP_WOOD := preload("res://sprites/ui/shop_beam_wood.png")
const TEX_TRAY_NORM := preload("res://sprites/ui/shop_tray_slot.png")
const TEX_TRAY_LIT := preload("res://sprites/ui/shop_tray_slot_lit.png")
const TEX_TRAY_CRISP := preload("res://sprites/ui/shop_tray_slot_crisp.png")
const TEX_KEYCAP := preload("res://sprites/ui/keycap_frame.png")
const TEX_KEYCAP_CYAN := preload("res://sprites/ui/keycap_cyan_frame.png")

const FONT_DISPLAY_BASE := preload("res://fonts/ZCOOLKuaiLe-Regular.ttf")
const FONT_BODY_BASE := preload("res://fonts/LXGWMarkerGothic-Regular.ttf")

## 圆润萌系 · 深海石板 × 温润奶油白 × 琥珀金 × 清透海萤青
const COL_TEXT_BONE := Color(0.96, 0.98, 0.96)      # #f5faf5 温润奶油白
const COL_TEXT_BRIGHT := Color(1.0, 1.0, 0.96)      # #fffff5 悬停高亮白
const COL_TITLE_JADE := Color(0.49, 0.94, 0.87)     # #7df0de 标题清透海萤青
const COL_ACCENT_GOLD := Color(1.0, 0.85, 0.42)     # #ffd96b 重点/选中琥珀金
const COL_TEXT_MUTED := Color(0.69, 0.82, 0.85)     # #b0d1d9 说明柔海青灰
const COL_TEXT_DANGER := Color(1.0, 0.48, 0.50)     # #ff7a80 警示珊瑚红
const COL_SHADOW_HARD := Color(0.02, 0.05, 0.08, 0.90)
const COL_OUTLINE_HARD := Color(0.02, 0.04, 0.07, 0.94)

static var _fv_disp_norm: FontVariation
static var _fv_disp_wide: FontVariation
static var _fv_body_norm: FontVariation
static var _fv_body_wide: FontVariation


static func _make_fv(base_font: FontFile, glyph_sp: int, fallback: FontFile = null) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base_font
	fv.spacing_glyph = glyph_sp
	if fallback != null:
		var fb: Array[Font] = [fallback]
		fv.fallbacks = fb
	return fv


static func font_display(wide: bool = false) -> FontVariation:
	if wide:
		if _fv_disp_wide == null:
			_fv_disp_wide = _make_fv(FONT_DISPLAY_BASE, 1, FONT_BODY_BASE)
		return _fv_disp_wide
	if _fv_disp_norm == null:
		_fv_disp_norm = _make_fv(FONT_DISPLAY_BASE, 0, FONT_BODY_BASE)
	return _fv_disp_norm


static func font_body(wide: bool = false) -> FontVariation:
	if wide:
		if _fv_body_wide == null:
			_fv_body_wide = _make_fv(FONT_DISPLAY_BASE, 2, FONT_BODY_BASE)
		return _fv_body_wide
	if _fv_body_norm == null:
		_fv_body_norm = _make_fv(FONT_DISPLAY_BASE, 1, FONT_BODY_BASE)
	return _fv_body_norm


static func font_10(wide: bool = false) -> FontVariation:
	return font_body(wide)


static func font_12(wide: bool = false) -> FontVariation:
	return font_body(wide)


## 全员软萌体：站酷快乐体统一全界面（缺失符号由霞鹜漫黑自动兜底，小字号保底 12px 留呼吸间距）
static func pick_ui_font(req_size: int, wide: bool = false, force_display: bool = false) -> Dictionary:
	if force_display or req_size >= 18:
		return {"font": font_display(wide), "size": req_size}
	return {"font": font_body(wide), "size": maxi(12, req_size)}


static func pick_pixel_font(req_size: int, wide: bool = false) -> Dictionary:
	return pick_ui_font(req_size, wide)


static func apply_text_style(
	ctrl: Control,
	req_size: int,
	col: Color,
	outline: int = 0,
	shadow_y: int = 2,
	wide: bool = false,
	shadow_x: int = 0
) -> void:
	var pf := pick_ui_font(req_size, wide)
	ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ctrl.add_theme_font_override("font", pf["font"] as Font)
	ctrl.add_theme_font_size_override("font_size", int(pf["size"]))
	ctrl.add_theme_color_override("font_color", col)
	ctrl.add_theme_color_override("font_outline_color", COL_OUTLINE_HARD)
	ctrl.add_theme_constant_override("outline_size", maxi(0, outline))
	ctrl.add_theme_color_override("font_shadow_color", COL_SHADOW_HARD)
	ctrl.add_theme_constant_override("shadow_offset_x", shadow_x)
	ctrl.add_theme_constant_override("shadow_offset_y", shadow_y)
	ctrl.add_theme_constant_override("shadow_outline_size", 0)

const BTN_TEX := {
	"slate": {
		"normal": preload("res://sprites/ui/btn_slate_normal.png"),
		"hover": preload("res://sprites/ui/btn_slate_hover.png"),
		"pressed": preload("res://sprites/ui/btn_slate_pressed.png"),
	},
	"aqua": {
		"normal": preload("res://sprites/ui/btn_aqua_normal.png"),
		"hover": preload("res://sprites/ui/btn_aqua_hover.png"),
		"pressed": preload("res://sprites/ui/btn_aqua_pressed.png"),
	},
	"amber": {
		"normal": preload("res://sprites/ui/btn_amber_normal.png"),
		"hover": preload("res://sprites/ui/btn_amber_hover.png"),
		"pressed": preload("res://sprites/ui/btn_amber_pressed.png"),
	},
	"jade": {
		"normal": preload("res://sprites/ui/btn_jade_normal.png"),
		"hover": preload("res://sprites/ui/btn_jade_hover.png"),
		"pressed": preload("res://sprites/ui/btn_jade_pressed.png"),
	},
	"crimson": {
		"normal": preload("res://sprites/ui/btn_crimson_normal.png"),
		"hover": preload("res://sprites/ui/btn_crimson_hover.png"),
		"pressed": preload("res://sprites/ui/btn_crimson_pressed.png"),
	},
}


static func make_9slice(tex: Texture2D, ml: float, mt: float, mr: float, mb: float,
		cl: float = -1.0, ct: float = -1.0, cr: float = -1.0, cb: float = -1.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = ml
	sb.texture_margin_top = mt
	sb.texture_margin_right = mr
	sb.texture_margin_bottom = mb
	sb.content_margin_left = ml if cl < 0.0 else cl
	sb.content_margin_top = mt if ct < 0.0 else ct
	sb.content_margin_right = mr if cr < 0.0 else cr
	sb.content_margin_bottom = mb if cb < 0.0 else cb
	return sb


static func panel_slate_box(pad_h: float = 28.0, pad_top: float = 24.0, pad_bot: float = 22.0) -> StyleBoxTexture:
	return make_9slice(TEX_PANEL_FRAME, 28.0, 28.0, 28.0, 28.0, pad_h, pad_top, pad_h, pad_bot)


static func slot_box(state: String = "normal", pad_h: float = 10.0, pad_v: float = 8.0) -> StyleBoxTexture:
	match state:
		"selected":
			return make_9slice(TEX_SLOT_SELECTED, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)
		"equipped":
			return make_9slice(TEX_SLOT_EQUIPPED, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)
		"recessed":
			return make_9slice(TEX_STAT_SLOT, 12.0, 12.0, 12.0, 12.0, pad_h, pad_v, pad_h, pad_v)
		_:
			return make_9slice(TEX_SLOT_SLATE, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)


static func stage_frame_box() -> StyleBoxTexture:
	return make_9slice(TEX_STAGE_FRAME, 14.0, 14.0, 14.0, 14.0, 0.0, 0.0, 0.0, 0.0)


static func wood_beam_box(pad_h: float = 12.0, pad_v: float = 8.0) -> StyleBoxTexture:
	return make_9slice(TEX_SHOP_WOOD, 12.0, 12.0, 12.0, 12.0, pad_h, pad_v, pad_h, pad_v)


static func tray_slot_box(state: String = "normal", pad_h: float = 8.0, pad_v: float = 6.0) -> StyleBoxTexture:
	match state:
		"crisp":
			return make_9slice(TEX_TRAY_CRISP, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)
		"lit":
			return make_9slice(TEX_TRAY_LIT, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)
		_:
			return make_9slice(TEX_TRAY_NORM, 10.0, 10.0, 10.0, 10.0, pad_h, pad_v, pad_h, pad_v)


static func apply_pixel_button(btn: Button, family: String = "slate", pad_h: float = 14.0, pad_v: float = 6.0) -> void:
	var fam: Dictionary = BTN_TEX.get(family, BTN_TEX["slate"])
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb_n := make_9slice(fam["normal"], 10.0, 10.0, 10.0, 12.0, pad_h, pad_v, pad_h, pad_v + 2.0)
	var sb_h := make_9slice(fam["hover"], 10.0, 10.0, 10.0, 12.0, pad_h, pad_v, pad_h, pad_v + 2.0)
	var sb_p := make_9slice(fam["pressed"], 10.0, 10.0, 10.0, 12.0, pad_h, pad_v + 2.0, pad_h, pad_v)
	var sb_d := make_9slice(BTN_TEX["slate"]["pressed"], 10.0, 10.0, 10.0, 12.0, pad_h, pad_v + 1.0, pad_h, pad_v + 1.0)
	sb_d.modulate_color = Color(0.68, 0.74, 0.82, 0.72)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_font_override("font", font_body(false))
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE_HARD)
	btn.add_theme_constant_override("outline_size", 0)
	btn.add_theme_color_override("font_shadow_color", COL_SHADOW_HARD)
	btn.add_theme_constant_override("shadow_offset_x", 0)
	btn.add_theme_constant_override("shadow_offset_y", 2)
	btn.add_theme_constant_override("shadow_outline_size", 0)
	match family:
		"amber":
			btn.add_theme_color_override("font_color", COL_ACCENT_GOLD)
			btn.add_theme_color_override("font_hover_color", COL_TEXT_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color(0.84, 0.70, 0.34))
		"aqua":
			btn.add_theme_color_override("font_color", COL_TITLE_JADE)
			btn.add_theme_color_override("font_hover_color", COL_TEXT_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color(0.38, 0.74, 0.68))
		"jade":
			btn.add_theme_color_override("font_color", Color(0.76, 0.96, 0.80))
			btn.add_theme_color_override("font_hover_color", COL_TEXT_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color(0.56, 0.78, 0.62))
		"crimson":
			btn.add_theme_color_override("font_color", Color(1.0, 0.80, 0.78))
			btn.add_theme_color_override("font_hover_color", COL_TEXT_BRIGHT)
			btn.add_theme_color_override("font_pressed_color", Color(0.82, 0.58, 0.56))
		_:
			btn.add_theme_color_override("font_color", COL_TEXT_BONE)
			btn.add_theme_color_override("font_hover_color", COL_ACCENT_GOLD)
			btn.add_theme_color_override("font_pressed_color", COL_TEXT_MUTED)
	btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.56, 0.58))


static func style_button_font(btn: Button, req_size: int = 14, wide: bool = false, force_display: bool = false) -> void:
	var pf := pick_ui_font(req_size, wide, force_display)
	btn.add_theme_font_override("font", pf["font"] as Font)
	btn.add_theme_font_size_override("font_size", int(pf["size"]))


static func make_label(text: String, size: int, col: Color, outline: int = 0, wide: bool = false, shadow_y: int = 2) -> Label:
	var l := Label.new()
	l.text = text
	apply_text_style(l, size, col, outline, shadow_y, wide)
	return l


static func make_keycap(key_txt: String, cyan: bool = false, font_sz: int = 12) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", make_9slice(
		TEX_KEYCAP_CYAN if cyan else TEX_KEYCAP,
		10.0, 10.0, 10.0, 12.0, 8.0, 3.0, 8.0, 5.0
	))
	var lbl := make_label(key_txt, font_sz, COL_TITLE_JADE if cyan else COL_TEXT_BONE, 0, false, 1)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(lbl)
	return cap


static func make_keycap_footer(items: Array) -> HBoxContainer:
	"""items = [[key_str, desc_str, is_cyan], ...]"""
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(make_keycap(String(entry[0]), bool(entry[2]) if entry.size() > 2 else false, 12))
		var lbl := make_label(String(entry[1]), 13, COL_TEXT_MUTED, 0, false, 1)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pair.add_child(lbl)
		row.add_child(pair)
	return row


static func make_divider() -> Control:
	var div := Control.new()
	div.custom_minimum_size = Vector2(0, 10)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	div.draw.connect(func():
		var w := div.size.x
		var y := floorf(div.size.y * 0.5)
		div.draw_line(Vector2(6, y - 1), Vector2(w - 6, y - 1), Color(0.03, 0.06, 0.11, 0.9), 2.0)
		div.draw_line(Vector2(6, y + 1), Vector2(w - 6, y + 1), Color(0.26, 0.48, 0.68, 0.55), 1.0)
		var cx := floorf(w * 0.5)
		var pts := PackedVector2Array([
			Vector2(cx, y - 4), Vector2(cx + 5, y), Vector2(cx, y + 4), Vector2(cx - 5, y)
		])
		div.draw_colored_polygon(pts, Color(0.95, 0.78, 0.45, 0.95))
	)
	return div
