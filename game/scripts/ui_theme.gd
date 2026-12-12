extends RefCounted

## Shared UI theme for ONE MORE DAY: warm dark panels, amber accents, styled buttons.
## Built once and applied to the HUD root so every menu, button and label inherits it.

static var _theme: Theme
static var _tex_cache: Dictionary = {}

static func tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path]
	var full := "res://assets/ui/" + rel_path
	if ResourceLoader.exists(full):
		var loaded: Texture2D = load(full) as Texture2D
		_tex_cache[rel_path] = loaded
		return loaded
	return null

static func tex_box(rel_path: String, margin: int = 14, tint: Color = Color.WHITE, pad_x: int = 12, pad_y: int = 8) -> StyleBox:
	var t := tex(rel_path)
	if t == null:
		return _box(COL_BG_SOFT, COL_ACCENT_DIM, 10, 2, pad_y)
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	sb.modulate_color = tint
	return sb

static func style_btn_asset(btn: Button, normal_rel: String, hover_rel: String = "", margin: int = 14, tint: Color = Color.WHITE, pad_x: int = 14, pad_y: int = 8) -> void:
	var n := tex_box(normal_rel, margin, tint, pad_x, pad_y)
	var h_rel := hover_rel if hover_rel != "" else normal_rel
	var h := tex_box(h_rel, margin, tint.lightened(0.14), pad_x, pad_y)
	var p := tex_box(normal_rel, margin, tint.darkened(0.16), pad_x, pad_y)
	var d := tex_box(normal_rel, margin, Color(tint.r * 0.55, tint.g * 0.55, tint.b * 0.55, 0.72), pad_x, pad_y)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.84))
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.1, 0.95))
	btn.add_theme_constant_override("outline_size", 4)

static func make_icon(rel_path: String, size_px: int = 24, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex(rel_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size_px, size_px)
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

const COL_BG := Color(0.09, 0.11, 0.16, 0.97)
const COL_BG_SOFT := Color(0.13, 0.16, 0.22, 0.97)
const COL_ACCENT := Color(0.98, 0.82, 0.42)
const COL_ACCENT_DIM := Color(0.72, 0.6, 0.32, 0.85)
const COL_TEXT := Color(0.94, 0.95, 0.98)
const COL_TEXT_DIM := Color(0.68, 0.73, 0.82)

static func build() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()

	# --- Buttons ---
	var normal := _box(COL_BG_SOFT, COL_ACCENT_DIM, 10, 10, 6)
	normal.set_content_margin_all(8)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	var hover := _box(Color(0.2, 0.26, 0.36, 1.0), COL_ACCENT, 10, 10, 6)
	hover.set_content_margin_all(8)
	hover.content_margin_left = 18
	hover.content_margin_right = 18
	var pressed := _box(Color(0.16, 0.2, 0.28, 1.0), COL_ACCENT, 10, 10, 6)
	pressed.set_content_margin_all(8)
	pressed.content_margin_left = 18
	pressed.content_margin_right = 18
	var disabled := _box(Color(0.1, 0.12, 0.16, 0.9), Color(0.3, 0.34, 0.4, 0.6), 10, 10, 6)
	disabled.set_content_margin_all(8)
	disabled.content_margin_left = 18
	disabled.content_margin_right = 18

	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.95, 0.85))
	t.set_color("font_pressed_color", "Button", COL_ACCENT)
	t.set_color("font_disabled_color", "Button", COL_TEXT_DIM)
	t.set_font_size("font_size", "Button", 15)

	# --- Labels ---
	t.set_color("font_color", "Label", COL_TEXT)
	t.set_font_size("font_size", "Label", 15)

	# --- Panels (PanelContainer default) ---
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.08, 0.1, 0.14, 0.94), Color(0.3, 0.4, 0.55, 0.6), 12, 1, 12))

	# --- RichTextLabel ---
	t.set_color("default_color", "RichTextLabel", COL_TEXT)

	_theme = t
	return t

static func _box(bg: Color, border: Color, radius: int, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

## Card style for menus (kept for HUD code that builds its own panels).
static func card_style(bg: Color = COL_BG, border: Color = COL_ACCENT_DIM, radius: int = 14, pad_x: int = 26, pad_y: int = 20) -> StyleBoxFlat:
	var s := _box(bg, border, radius, 1, pad_y)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	return s
