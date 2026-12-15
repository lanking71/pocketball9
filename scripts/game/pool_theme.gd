class_name PoolTheme
extends RefCounted
## 포켓볼 모니터 테마 (하네스 ShowTheme 한 묶음). 짙은 당구장: 어두운 초록빛 바탕, 노란 조명, 분홍 네온.
## 게임 시작할 때 한 번 PoolTheme.apply() 를 불러요.

const PLAYER_COLORS: Array[Color] = [Color(1.0, 0.45, 0.4), Color(0.45, 0.7, 1.0), Color(1.0, 0.85, 0.35), Color(0.6, 0.95, 0.55)]
const NEON_PINK := Color(1.0, 0.36, 0.62)


static func make() -> ShowTheme:
	var theme := ShowTheme.new()
	theme.top = Color(0.045, 0.1, 0.075)
	theme.bottom = Color(0.012, 0.03, 0.022)
	theme.accent = Color(1.0, 0.85, 0.3)
	theme.neon = Color(1.0, 0.82, 0.35)
	theme.glow = Color(0.18, 0.62, 0.3)
	theme.lights = [Color(1.0, 0.9, 0.5), Color(0.6, 0.95, 0.7), Color(1.0, 0.85, 0.45), Color(1.0, 0.6, 0.75)]
	theme.players = PLAYER_COLORS.duplicate()
	theme.pattern = "pool"
	theme.stage_dark = 0.0
	return theme


static func apply() -> void:
	ShowTheme.current = make()
