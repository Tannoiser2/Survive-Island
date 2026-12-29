class_name Tema
extends RefCounted
## Aspetto dell'interfaccia: pergamena, fasce viola e mare blu come sugli aiuti e sul regolamento del gioco.
## Font: Luckiest Guy (titoli, come il logo), Permanent Marker (fasce e pulsanti, come i titoli del regolamento),
## Patrick Hand (testi, come la grafia del regolamento).

const PERGAMENA := Color("f3e3b5")
const PERGAMENA_SCURA := Color("e2c98d")
const BORDO := Color("6b4520")
const INCHIOSTRO := Color("2c1d14")
const VIOLA := Color("5b3486")
const VIOLA_CHIARO := Color("7a4fb0")
const MARE := Color("0f2a63")
const MARE_CHIARO := Color("1d4fa0")
const ORO := Color("ffc93c")
const ROSSO := Color("c8283a")
const VERDE := Color("2f9a3a")

static var titolo: Font
static var pennarello: Font
static var mano: Font
static var _pronto := false


static func prepara() -> void:
	if _pronto:
		return
	_pronto = true
	titolo = load("res://assets/font/LuckiestGuy-Regular.ttf")
	pennarello = load("res://assets/font/PermanentMarker-Regular.ttf")
	mano = load("res://assets/font/PatrickHand-Regular.ttf")


static func tema() -> Theme:
	prepara()
	var t := Theme.new()
	t.default_font = mano
	t.default_font_size = 26
	t.set_color("font_color", "Label", INCHIOSTRO)
	t.set_color("default_color", "RichTextLabel", INCHIOSTRO)
	t.set_font("normal_font", "RichTextLabel", mano)
	t.set_font("bold_font", "RichTextLabel", pennarello)
	t.set_font_size("normal_font_size", "RichTextLabel", 26)
	t.set_font_size("bold_font_size", "RichTextLabel", 24)
	# pulsanti: fascia viola con scritta bianca a pennarello
	t.set_font("font", "Button", pennarello)
	t.set_font_size("font_size", "Button", 26)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(st, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.45))
	t.set_stylebox("normal", "Button", scatola(VIOLA, Color("3a1f5c"), 14, 3))
	t.set_stylebox("hover", "Button", scatola(VIOLA_CHIARO, Color("3a1f5c"), 14, 3))
	t.set_stylebox("pressed", "Button", scatola(Color("44246a"), Color("2a1545"), 14, 3))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", scatola(Color("6d5e80"), Color("4a3d5a"), 14, 3))
	# campi di testo
	t.set_font("font", "LineEdit", mano)
	t.set_font_size("font_size", "LineEdit", 26)
	t.set_color("font_color", "LineEdit", INCHIOSTRO)
	t.set_stylebox("normal", "LineEdit", scatola(Color("fff6dc"), BORDO, 8, 2))
	t.set_stylebox("focus", "LineEdit", scatola(Color("fffaf0"), VIOLA, 8, 3))
	# menu a tendina
	t.set_font("font", "OptionButton", pennarello)
	t.set_font_size("font_size", "OptionButton", 22)
	t.set_stylebox("normal", "OptionButton", scatola(Color("8a6a3a"), BORDO, 10, 2))
	t.set_stylebox("hover", "OptionButton", scatola(Color("9c7a46"), BORDO, 10, 2))
	t.set_stylebox("pressed", "OptionButton", scatola(Color("7a5c30"), BORDO, 10, 2))
	t.set_font("font", "PopupMenu", mano)
	t.set_font_size("font_size", "PopupMenu", 26)
	t.set_stylebox("panel", "PopupMenu", scatola(PERGAMENA, BORDO, 8, 2))
	t.set_color("font_color", "PopupMenu", INCHIOSTRO)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_stylebox("hover", "PopupMenu", scatola(VIOLA, VIOLA, 4, 0))
	t.set_font("font", "CheckBox", mano)
	t.set_font_size("font_size", "CheckBox", 25)
	t.set_color("font_color", "CheckBox", INCHIOSTRO)
	t.set_color("font_hover_color", "CheckBox", VIOLA)
	t.set_color("font_pressed_color", "CheckBox", INCHIOSTRO)
	t.set_color("font_focus_color", "CheckBox", INCHIOSTRO)
	t.set_color("font_hover_pressed_color", "CheckBox", VIOLA)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var e := StyleBoxFlat.new()
		e.bg_color = Color(1, 1, 1, 0.0) if st != "hover" and st != "hover_pressed" else Color(1, 1, 1, 0.35)
		e.set_corner_radius_all(8)
		e.content_margin_left = 6
		e.content_margin_right = 6
		e.content_margin_top = 4
		e.content_margin_bottom = 4
		t.set_stylebox(st, "CheckBox", e)
	t.set_stylebox("panel", "PanelContainer", carta())
	t.set_stylebox("panel", "Panel", carta())
	t.set_stylebox("panel", "TooltipPanel", scatola(PERGAMENA, BORDO, 6, 2))
	t.set_color("font_color", "TooltipLabel", INCHIOSTRO)
	return t


static func scatola(fondo: Color, bordo: Color, raggio := 12, spessore := 3, margine := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_corner_radius_all(raggio)
	s.content_margin_left = margine + 4
	s.content_margin_right = margine + 4
	s.content_margin_top = margine * 0.55
	s.content_margin_bottom = margine * 0.55
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	return s


## Pannello di pergamena (bordi scuri, angoli morbidi).
static func carta(margine := 14) -> StyleBoxFlat:
	var s := scatola(PERGAMENA, BORDO, 16, 3, margine)
	s.content_margin_top = margine
	s.content_margin_bottom = margine
	s.shadow_size = 8
	s.shadow_color = Color(0, 0, 0, 0.35)
	return s


static func etichetta(testo: String, size := 26, colore := INCHIOSTRO, font: Font = null) -> Label:
	prepara()
	var l := Label.new()
	l.text = testo
	l.add_theme_font_override("font", font if font else mano)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colore)
	return l


## Titolo a fascia viola (come «1. AZIONI» sugli aiuti).
static func fascia(testo: String, size := 30) -> PanelContainer:
	prepara()
	var p := PanelContainer.new()
	var s := scatola(VIOLA, Color("3a1f5c"), 6, 0, 10)
	s.skew = Vector2(-0.12, 0)
	s.content_margin_left = 26
	s.content_margin_right = 26
	p.add_theme_stylebox_override("panel", s)
	var l := etichetta(testo, size, Color.WHITE, pennarello)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func pulsante(testo: String, cb: Callable, size := 26) -> Button:
	var b := Button.new()
	b.text = testo
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	return b


## Pulsante secondario (marrone come il legno delle zattere).
static func legno(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", scatola(Color("8a5a2b"), Color("4a2c12"), 12, 3))
	b.add_theme_stylebox_override("hover", scatola(Color("a06b35"), Color("4a2c12"), 12, 3))
	b.add_theme_stylebox_override("pressed", scatola(Color("6e461f"), Color("4a2c12"), 12, 3))
	return b


static func testo_ricco(bb: String, size := 26) -> RichTextLabel:
	prepara()
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	r.add_theme_font_override("normal_font", mano)
	r.add_theme_font_override("bold_font", pennarello)
	r.add_theme_font_override("italics_font", mano)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", int(size * 0.92))
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_color_override("default_color", INCHIOSTRO)
	r.custom_minimum_size.x = 200
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r
