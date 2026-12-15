class_name BallArt
extends RefCounted
## 당구공 그림 한 개: 매트(mm → 화면 번역 거치기)와 모니터(그냥 픽셀)가 똑같은 함수를 써요.
## 흰 테두리(8번은 두껍게) + 공 색 + 띠공 흰 띠 + 가운데 작은 흰 동그라미 + 어두운 숫자.

## 진짜 당구공 색 (1~7, 8). 9~15 는 1~7 과 같은 색 + 흰 띠.
const COLORS := {
	1: Color(1.0, 0.85, 0.1), 2: Color(0.1, 0.3, 0.85), 3: Color(0.9, 0.1, 0.1),
	4: Color(0.5, 0.15, 0.7), 5: Color(1.0, 0.5, 0.05), 6: Color(0.05, 0.6, 0.25),
	7: Color(0.5, 0.15, 0.1), 8: Color(0.04, 0.04, 0.04)}
const WHITE := Color.WHITE
const NUMBER_COLOR := Color(0.07, 0.07, 0.1)
## 숫자 칸 (흰 동그라미) 크기: 공 반지름의 이만큼
const DISC := 0.52
const POINTS := 40


static func color_of(n: int) -> Color:
	return COLORS[n if n <= 8 else n - 8]


## canvas 에 n 번 공을 그려요. center 와 r 은 "그리는 자리 단위"(매트는 mm, 모니터는 픽셀),
## to_px 는 그 단위를 화면 픽셀로 바꾸는 함수 (모니터는 빈 Callable = 그대로), px_per_unit 은 단위 하나가 몇 픽셀인지.
static func draw(canvas: CanvasItem, n: int, center: Vector2, r: float, alpha: float, to_px: Callable, px_per_unit: float) -> void:
	var base := color_of(n)
	var rim := r * (0.16 if n == 8 else 0.08)
	_poly(canvas, _circle(center, r), _fade(WHITE, alpha), to_px)
	_poly(canvas, _circle(center, r - rim), _fade(base, alpha), to_px)
	if n > 8:
		_poly(canvas, _stripe(center, r - rim), _fade(WHITE, alpha), to_px)
	var disc := r * DISC
	_poly(canvas, _circle(center, disc), _fade(WHITE, alpha), to_px)
	if n > 8:
		var ring := PackedVector2Array()
		for p in _circle(center, disc):
			ring.append(_map(p, to_px))
		ring.append(ring[0])
		canvas.draw_polyline(ring, _fade(Color(0.3, 0.3, 0.35), alpha * 0.8), 2.0)
	var layout := number_layout(n, r, px_per_unit)
	var font := ThemeDB.fallback_font
	var text := str(n)
	var font_size: int = layout["font_px"]
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := _map(center, to_px) + Vector2(-text_size.x / 2.0, font.get_ascent(font_size) - text_size.y / 2.0)
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _fade(NUMBER_COLOR, alpha))


## 공 번호 글자 크기: 흰 동그라미(지름 disc_px) 안에 한 자리·두 자리 모두 들어가게 (최소 10px)
static func number_layout(n: int, radius: float, px_per_unit: float) -> Dictionary:
	var disc_px := radius * DISC * 2.0 * px_per_unit
	var font_px := disc_px * (0.80 if str(n).length() == 1 else 0.62)
	return {"disc_px": disc_px, "font_px": int(maxf(10.0, font_px))}


static func _stripe(center: Vector2, r: float) -> PackedVector2Array:
	var half := asin(0.5)
	var band := PackedVector2Array()
	for i in range(0, 11):
		var a := -half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	for i in range(0, 11):
		var a := PI - half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	return band


static func _circle(center: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in POINTS:
		var a := TAU * i / POINTS
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


static func _map(p: Vector2, to_px: Callable) -> Vector2:
	return to_px.call(p) if to_px.is_valid() else p


static func _poly(canvas: CanvasItem, points: PackedVector2Array, color: Color, to_px: Callable) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(_map(p, to_px))
	canvas.draw_colored_polygon(out, color)


static func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)
