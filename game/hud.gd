extends Control
# HUD rysowany jak wpięte w akta karteczki: teczka badacza, zegar, bęben rewolweru, wyposażenie.

const Data = preload("res://data.gd")
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

var game: Node
var serif: Font
var mono: Font
var grain: Texture2D
var _rot := 0.0
var _hp_lag := 100.0


func _process(dt: float) -> void:
	if game == null:
		return
	_rot = lerp_angle(_rot, -(6 - game.ammo) * TAU / 6.0, 1.0 - exp(-dt * 18.0))
	_hp_lag = maxf(game.hp, _hp_lag - dt * 30.0)
	queue_redraw()


func _sheet(r: Rect2, alpha := 1.0) -> void:
	draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.35 * alpha))
	draw_rect(r, Color(Data.PAPER, alpha))
	draw_texture_rect(grain, r, true, Color(0.35, 0.28, 0.2, 0.22 * alpha))
	draw_rect(r, Color(Data.SEPIA, alpha), false, 1.5)


func _text(f: Font, p: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(f, p, s, align, w, px, c)


func _bar(p: Vector2, w: float, frac: float, col: Color, lag := -1.0) -> void:
	var r := Rect2(p, Vector2(w, 13))
	draw_rect(r, Color(Data.INK, 0.14))
	if lag > frac:
		draw_rect(Rect2(p, Vector2(w * lag, 13)), Color(Data.PAPER_DARK.darkened(0.25), 0.9))
	draw_rect(Rect2(p, Vector2(w * clampf(frac, 0.0, 1.0), 13)), col)
	for i in range(1, 10):
		draw_line(p + Vector2(w * i / 10.0, 9), p + Vector2(w * i / 10.0, 13), Color(Data.INK, 0.45), 1.0)
	draw_rect(r, Data.INK, false, 1.5)


func _draw() -> void:
	if game == null:
		return
	var W := size.x
	var H := size.y
	# ślady do awansu: cienka miara u góry
	draw_rect(Rect2(0, 0, W, 9), Data.INK)
	draw_rect(Rect2(0, 0, W * float(game.xp) / game.xp_need(), 7), Color(0.6, 0.86, 1.0))
	# teczka badacza
	draw_set_transform(Vector2(30, 30), deg_to_rad(-1.2))
	_sheet(Rect2(0, 0, 440, 132))
	_text(mono, Vector2(18, 26), "BADACZ · AKTA 1928/D", 13, Data.SEPIA)
	_text(serif, Vector2(18, 58), "Insp. J. R. Legrasse", 31, Data.INK)
	_text(mono, Vector2(18, 82), "ZDROWIE", 12, Data.SEPIA)
	_bar(Vector2(140, 71), 196, game.hp / game.hp_max, Data.BLOOD, _hp_lag / game.hp_max)
	_text(mono, Vector2(18, 108), "POCZYTALNOŚĆ", 12, Data.SEPIA)
	var sc := Color(0.2, 0.42, 0.36).lerp(Data.VIOLET.darkened(0.2), 1.0 - game.sanity / 100.0)
	_bar(Vector2(140, 97), 196, game.sanity / 100.0, sc)
	draw_line(Vector2(352, 16), Vector2(352, 116), Color(Data.SEPIA, 0.5), 1.0)
	_text(mono, Vector2(352, 30), "POZIOM", 12, Data.SEPIA, HORIZONTAL_ALIGNMENT_CENTER, 88)
	_text(serif, Vector2(352, 96), str(game.level), 62, Data.INK, HORIZONTAL_ALIGNMENT_CENTER, 88)
	# zegar
	draw_set_transform(Vector2(W / 2.0 - 120, 24), deg_to_rad(0.8))
	_sheet(Rect2(0, 0, 240, 92))
	var left: float = maxf(game.RUN_TIME - game.t, 0.0)
	_text(mono, Vector2(0, 54), "%02d:%02d" % [int(left) / 60, int(left) % 60], 50, Data.INK if left > 20.0 else Data.BLOOD, HORIZONTAL_ALIGNMENT_CENTER, 240)
	_text(mono, Vector2(0, 78), "DO ŚWITU · ZABITYCH %d" % game.kills, 12, Data.SEPIA, HORIZONTAL_ALIGNMENT_CENTER, 240)
	# bęben rewolweru
	draw_set_transform(Vector2.ZERO)
	var c := Vector2(128, H - 128)
	draw_circle(c + Vector2(4, 6), 80, Color(0, 0, 0, 0.4))
	draw_circle(c, 80, Data.INK)
	draw_circle(c, 74, Color(0.23, 0.23, 0.25))
	draw_arc(c, 68, 0, TAU, 48, Color(0.33, 0.33, 0.36), 2.0)
	for i in 6:
		var a := _rot + i * TAU / 6.0 - PI / 2.0
		var p := c + Vector2(cos(a), sin(a)) * 44.0
		draw_circle(p, 18, Data.INK)
		if i < game.ammo:
			draw_circle(p, 15, Data.BRASS)
			draw_circle(p, 6, Data.BRASS.darkened(0.3))
			draw_arc(p, 15, -2.4, -0.8, 8, Data.BRASS.lightened(0.4), 2.0)
		else:
			draw_circle(p, 15, Color(0.07, 0.065, 0.06))
	draw_circle(c, 11, Data.INK)
	if game.reload_t > 0.0:
		var fr: float = 1.0 - game.reload_t / game.reload_len
		draw_arc(c, 90, -PI / 2.0, -PI / 2.0 + TAU * fr, 48, Data.PAPER, 6.0)
		_text(mono, Vector2(28, H - 26), "ŁADOWANIE BĘBNA", 13, Data.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 200)
	else:
		_text(mono, Vector2(28, H - 26), "REWOLWER · %s" % ROMAN[game.lvl("rewolwer")], 13, Color(Data.PAPER, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 200)
	# unik
	var rc := Vector2(250, H - 66)
	var rf: float = 1.0 - clampf(game.roll_cd / 1.5, 0.0, 1.0)
	draw_arc(rc, 24, 0, TAU, 32, Color(Data.INK, 0.7), 6.0)
	draw_arc(rc, 24, -PI / 2.0, -PI / 2.0 + TAU * rf, 32, Data.PAPER if rf >= 1.0 else Color(Data.PAPER, 0.45), 4.0)
	_text(mono, rc + Vector2(-40, 48), "UNIK", 12, Color(Data.PAPER, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 80)
	# wyposażenie
	var weapons: Array = []
	var arts: Array = []
	for id in game.items:
		if Data.ITEMS[id].rodzaj == "BROŃ":
			weapons.append(id)
		else:
			arts.append(id)
	_slots(Vector2(W - 30 - 4 * 86, H - 206), weapons, "BROŃ")
	_slots(Vector2(W - 30 - 4 * 86, H - 106), arts, "ARTEFAKTY")


func _slots(p: Vector2, ids: Array, caption: String) -> void:
	_text(mono, p + Vector2(0, -8), caption, 12, Color(Data.PAPER, 0.75))
	for i in 4:
		var r := Rect2(p + Vector2(i * 86, 0), Vector2(76, 76))
		if i < ids.size():
			_sheet(r)
			draw_icon(self, ids[i], r.get_center() + Vector2(0, -4), 0.42)
			_text(mono, r.position + Vector2(0, 70), ROMAN[game.lvl(ids[i])], 13, Data.BLOOD, HORIZONTAL_ALIGNMENT_CENTER, 76)
		else:
			draw_rect(r, Color(Data.PAPER, 0.08))
			draw_rect(r, Color(Data.PAPER, 0.3), false, 1.0)


# Ilustracje przedmiotów: kreska tuszem, jak w katalogu dowodów. `s` = 1 to ok. 150 px.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var ink := Data.INK
	var w := maxf(3.0 * s, 1.4)
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v in pts:
			out.append(c + Vector2(v[0], v[1]) * s)
		return out
	match id:
		"rewolwer":
			ci.draw_colored_polygon(P.call([[-70, -22], [18, -22], [18, -8], [-70, -8]]), ink)
			ci.draw_colored_polygon(P.call([[10, -30], [50, -30], [58, -10], [50, 14], [10, 14]]), Color(0.28, 0.27, 0.27))
			ci.draw_polyline(P.call([[10, -30], [50, -30], [58, -10], [50, 14], [10, 14], [10, -30]]), ink, w)
			for y in [-20, -8, 4]:
				ci.draw_line(c + Vector2(14, y) * s, c + Vector2(48, y) * s, ink, w * 0.6)
			ci.draw_colored_polygon(P.call([[44, 10], [66, 4], [84, 56], [60, 62]]), Color(0.36, 0.2, 0.1))
			ci.draw_polyline(P.call([[44, 10], [66, 4], [84, 56], [60, 62], [44, 10]]), ink, w)
			ci.draw_arc(c + Vector2(30, 22) * s, 14 * s, 0.2, PI - 0.2, 10, ink, w)
			ci.draw_line(c + Vector2(-70, -26) * s, c + Vector2(-64, -34) * s, ink, w)
		"busola":
			ci.draw_circle(c, 60 * s, Color(0.72, 0.6, 0.3))
			ci.draw_arc(c, 60 * s, 0, TAU, 40, ink, w)
			ci.draw_circle(c, 48 * s, Data.PAPER)
			ci.draw_arc(c, 48 * s, 0, TAU, 40, ink, w * 0.7)
			for i in 16:
				var a := i * TAU / 16.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * 48 * s, c + Vector2(cos(a), sin(a)) * (36 if i % 4 == 0 else 42) * s, ink, w * 0.6)
			ci.draw_colored_polygon(P.call([[-8, 6], [26, -34], [8, -6]]), Data.BLOOD)
			ci.draw_colored_polygon(P.call([[-8, 6], [-26, 34], [8, -6]]), ink)
			ci.draw_circle(c, 5 * s, ink)
		"metronom":
			ci.draw_colored_polygon(P.call([[-18, -64], [18, -64], [44, 56], [-44, 56]]), Color(0.42, 0.25, 0.13))
			ci.draw_polyline(P.call([[-18, -64], [18, -64], [44, 56], [-44, 56], [-18, -64]]), ink, w)
			ci.draw_colored_polygon(P.call([[-10, -52], [10, -52], [22, 30], [-22, 30]]), Data.PAPER_DARK)
			ci.draw_line(c + Vector2(0, 30) * s, c + Vector2(26, -58) * s, ink, w)
			ci.draw_colored_polygon(P.call([[10, -22], [24, -18], [20, -4], [6, -8]]), Data.BRASS)
			ci.draw_line(c + Vector2(-52, 60) * s, c + Vector2(52, 60) * s, ink, w * 1.6)
		"znak":
			ci.draw_circle(c, 62 * s, Color(0.42, 0.5, 0.42))
			ci.draw_arc(c, 62 * s, 0, TAU, 40, ink, w)
			var star := PackedVector2Array()
			for i in 11:
				var a := -PI / 2.0 + i * TAU / 10.0
				star.append(c + Vector2(cos(a), sin(a)) * (46.0 if i % 2 == 0 else 19.0) * s)
			ci.draw_polyline(star, ink, w)
			ci.draw_arc(c, 9 * s, 0, TAU, 16, ink, w)
			ci.draw_circle(c, 3.5 * s, ink)
		"dziennik":
			ci.draw_colored_polygon(P.call([[-46, -60], [46, -60], [46, 60], [-46, 60]]), Color(0.2, 0.16, 0.13))
			ci.draw_colored_polygon(P.call([[-38, -54], [44, -54], [44, 54], [-38, 54]]), Data.PAPER)
			ci.draw_polyline(P.call([[-46, -60], [46, -60], [46, 60], [-46, 60], [-46, -60]]), ink, w)
			for y in [-34, -18, -2, 14, 30]:
				ci.draw_line(c + Vector2(-26, y) * s, c + Vector2(32 - absf(y) * 0.3, y) * s, Color(ink, 0.7), w * 0.6)
			ci.draw_line(c + Vector2(-38, -54) * s, c + Vector2(-38, 54) * s, ink, w)
			ci.draw_colored_polygon(P.call([[18, -60], [30, -60], [30, -20], [24, -28], [18, -20]]), Data.BLOOD)
		_:
			ci.draw_colored_polygon(P.call([[-10, -64], [10, -64], [10, -40], [26, -22], [26, 58], [-26, 58], [-26, -22], [-10, -40]]), Color(0.3, 0.4, 0.34))
			ci.draw_polyline(P.call([[-10, -64], [10, -64], [10, -40], [26, -22], [26, 58], [-26, 58], [-26, -22], [-10, -40], [-10, -64]]), ink, w)
			ci.draw_colored_polygon(P.call([[-20, -6], [20, -6], [20, 36], [-20, 36]]), Data.PAPER)
			ci.draw_line(c + Vector2(-12, 8) * s, c + Vector2(12, 8) * s, ink, w * 0.6)
			ci.draw_line(c + Vector2(-12, 22) * s, c + Vector2(6, 22) * s, ink, w * 0.6)
			ci.draw_colored_polygon(P.call([[-8, -76], [8, -76], [10, -64], [-10, -64]]), Color(0.5, 0.36, 0.2))
