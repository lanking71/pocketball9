class_name PoolBackdrop
extends ThemedBackdrop
## 어두운 당구장 배경 (하네스 ThemedBackdrop 위에 당구 무늬를 얹었어요):
## 위에 초록 갓 조명 3개(줄에 매달려 살짝 흔들리고 노란 빛 원뿔), 가운데 초록 천 빛 번짐,
## 아래쪽 나무 허리벽 + 금색 띠, 오른쪽 위 분홍 네온 "8 BALL"(천천히 깜빡), 은은한 반짝임 방울(부모가 그려요).

const NEON_TEXT := "8 BALL"

## 무대 상자를 그릴지 (이 게임은 상자를 안 그려요. 처음 메뉴가 예전처럼 끌 수 있게 이름만 남겨 둬요)
var show_stage := false
## 아래쪽 나무 허리벽 + 금색 띠를 그릴지 (처음 메뉴에서는 버튼이 가려지니 끄요)
var show_wall := true


func _draw_pattern() -> void:
	var w := SCREEN.x
	var h := SCREEN.y
	var wide := w > h
	var theme := ShowTheme.current
	# 가운데 초록 천 빛 번짐
	var center := STAGE.get_center() if not wide else Vector2(w * 0.3, h * 0.45)
	for i in 10:
		draw_circle(center, 620.0 - i * 52.0, Color(theme.glow, 0.035))
	# 아래쪽 나무 허리벽 + 금색 띠
	var wall_y := h * (0.6 if not wide else 0.7)
	if not show_wall:
		wall_y = h + 10.0
	draw_rect(Rect2(0, wall_y, w, h - wall_y), Color(0.1, 0.055, 0.03))
	var x := 0.0
	var plank := 0
	while x < w and show_wall:
		draw_rect(Rect2(x, wall_y, 108, h - wall_y), Color(0.3, 0.16, 0.07, 0.18 if plank % 2 == 0 else 0.07))
		draw_line(Vector2(x, wall_y), Vector2(x, h), Color(0, 0, 0, 0.5), 3.0)
		x += 108.0
		plank += 1
	if show_wall:
		draw_rect(Rect2(0, wall_y - 3, w, 8), Color(theme.accent, 0.85))
		draw_rect(Rect2(0, wall_y + 5, w, 18), Color(0, 0, 0, 0.35))
	_draw_lamps(w, h, wide)
	_draw_neon(w, h, wide)


## 초록 갓 조명 3개: 줄에 매달려 천천히 살짝 흔들리고, 노란 빛 원뿔이 아래로 퍼져요
func _draw_lamps(w: float, h: float, wide: bool) -> void:
	var spots := [0.2, 0.5, 0.8] if not wide else [0.15, 0.4, 0.65]
	for i in 3:
		var sway := sin(_time * 0.55 + i * 1.7) * 8.0
		var top_x: float = w * spots[i]
		var shade_y := 66.0 if not wide else 48.0
		var at := Vector2(top_x + sway, shade_y)
		var half := 90.0 if not wide else 70.0
		# 빛 원뿔
		var reach := h * (0.5 if not wide else 0.7)
		draw_polygon(PackedVector2Array([at + Vector2(-half * 0.7, 30), at + Vector2(half * 0.7, 30),
			at + Vector2(half * 2.4 + sway, reach), at + Vector2(-half * 2.4 + sway, reach)]),
			PackedColorArray([Color(1.0, 0.92, 0.5, 0.17), Color(1.0, 0.92, 0.5, 0.17), Color(1.0, 0.92, 0.5, 0.0), Color(1.0, 0.92, 0.5, 0.0)]))
		draw_line(Vector2(top_x, -10), at + Vector2(0, -34), Color(0.05, 0.05, 0.05), 4.0)
		# 갓 (초록 반원)
		var shade := PackedVector2Array()
		for k in 25:
			var a := PI + PI * k / 24.0
			shade.append(at + Vector2(cos(a) * half, sin(a) * 38.0 + 4.0))
		draw_colored_polygon(shade, Color(0.08, 0.42, 0.22))
		draw_polyline(shade, Color(0.5, 0.95, 0.65, 0.6), 2.0)
		draw_rect(Rect2(at.x - half, at.y + 4, half * 2.0, 6), Color(0.04, 0.2, 0.1))
		draw_circle(at + Vector2(0, 16), 16, Color(1.0, 0.95, 0.6, 0.95))
		draw_circle(at + Vector2(0, 16), 36, Color(1.0, 0.92, 0.5, 0.2))


## 오른쪽 위 분홍 네온 "8 BALL" (조금 기울어 있고 천천히 깜빡여요)
func _draw_neon(w: float, h: float, wide: bool) -> void:
	var blink := 0.8 + 0.2 * sin(_time * 3.0)
	if fmod(_time, 7.0) > 6.6:
		blink = 0.35  # 가끔 깜빡
	var font := ThemeDB.fallback_font
	var size := 62 if not wide else 46
	var at := Vector2(w * 0.84 - 150.0, 196.0) if not wide else Vector2(w * 0.9 - 150.0, 150.0)
	draw_set_transform(at, -0.12, Vector2.ONE)
	var color := PoolTheme.NEON_PINK
	for g in 3:
		draw_string_outline(font, Vector2.ZERO, NEON_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 300, size, 18 - g * 6, Color(color, 0.12 * blink))
	draw_string(font, Vector2.ZERO, NEON_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 300, size, Color(color.lightened(0.25), blink))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 조명은 갓 조명(위 무늬)이 대신해요
func _draw_lights(_theme: ShowTheme) -> void:
	pass


## 무대 상자는 안 그리고, 맥박 뛰는 테두리만 그려요
func _draw_stage(theme: ShowTheme) -> void:
	var pulse := 0.75 + 0.25 * sin(_time * 2.0)
	var frame := Rect2(Vector2(14, 14), SCREEN - Vector2(28, 28))
	draw_rect(frame, Color(theme.accent, 0.12 * pulse), false, 12.0)
	draw_rect(frame, Color(theme.accent, 0.6 * pulse), false, 3.0)
