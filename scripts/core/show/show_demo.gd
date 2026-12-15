class_name ShowDemo
extends Node
## 모니터 연출 "한눈에 보기" 입니다. 가짜 선수 4명으로 연출을 차례대로 보여 주고
## 장면마다 화면을 PNG 로 저장해요. (settings/captures/show_01_turn.png …)
##   차례 시작 → 실패 → 보통 → 좋음 → 대박 → 전설 → 홀 스코어카드 → 우승 화면
## 세로 한 번, 가로 한 번 하고 끝나요. (가로 파일은 이름 끝에 _wide)
## 켜는 법: godot --path . -- --show-demo   또는 게임에서 F9
## 그동안 소리가 나서 소리 기록(settings/logs/sound_날짜.txt)에도 줄이 쌓여요.

signal finished

const SCENES := ["turn", "miss", "small", "good", "great", "legend", "card", "champion"]
const NAMES := ["토끼", "고양이", "곰", "여우"]

## main.gd (effects 와 _apply_layout 을 써요)
var main: Node
var interval := 2.0
var quit_when_done := false
var captures: Array[String] = []
var running := false


func run() -> void:
	if running or main == null:
		return
	running = true
	captures.clear()
	for portrait in [true, false]:
		main.call("_apply_layout", portrait, 0)
		await get_tree().process_frame
		await _play_scenes(portrait)
	var effects: ShowEffects = main.get("effects")
	effects.clear()
	running = false
	print("[show-demo] 끝. 캡처 %d장" % captures.size())
	finished.emit()
	if quit_when_done:
		get_tree().quit()
	else:
		main.call("_apply_window_mode")  # 원래 화면 배치로


func _play_scenes(portrait: bool) -> void:
	var effects: ShowEffects = main.get("effects")
	for i in SCENES.size():
		var scene: String = SCENES[i]
		effects.clear()
		_run_scene(effects, scene)
		await get_tree().create_timer(1.0).timeout  # 글자가 다 커진 때에 찍어요
		await _capture("show_%02d_%s%s" % [i + 1, scene, "" if portrait else "_wide"])
		await get_tree().create_timer(maxf(interval - 1.0, 0.1)).timeout


func _run_scene(effects: ShowEffects, scene: String) -> void:
	var theme := ShowTheme.current
	var info := fake_turn(0)
	match scene:
		"turn":
			effects.turn_start(info)
		"miss":
			effects.header.update_info(info)
			effects.tier_miss("앗! 파울", "다음에는 잘 할 수 있어요")
		"small":
			effects.header.update_info(info)
			effects.tier_small("7", "좋아요")
		"good":
			effects.header.update_info(info)
			effects.header.count_up([3, 5, 2], 1.6)
			effects.tier_good("3번 IN!", "굿 샷")
		"great":
			effects.header.update_info(info)
			effects.tier_great("대박!", "연속 2개")
		"legend":
			effects.header.update_info(info)
			effects.tier_legend("RUN OUT!", "전설의 한 판")
		"card":
			effects.hole_win(fake_card(theme))
		"champion":
			effects.champion(fake_champion(theme))


## 가짜 차례 데이터 (선수 4명)
static func fake_turn(who: int) -> Dictionary:
	var theme := ShowTheme.current
	var rows: Array = []
	for i in 4:
		var chips: Array = []
		for c in i + 1:
			chips.append({"color": Color.from_hsv(c * 0.15, 0.8, 0.95), "stripe": c % 2 == 1})
		rows.append({"name": NAMES[i], "color": theme.player_color(i), "text": "%d점" % (i * 2 + 1), "chips": chips})
	return {"face": "player%d" % who, "name": NAMES[who], "color": theme.player_color(who),
		"sub": "3번 홀 / 9홀 · 아마추어", "hint": "남은 기회 2번", "cell_count": 3,
		"cells": ["3", "5"], "sum": "합 8", "rows": rows, "active": who}


static func fake_card(theme: ShowTheme) -> Dictionary:
	var players: Array = []
	for i in 4:
		var cells: Array = []
		var wins: Array = []
		for h in 3:
			cells.append(str((i + h) % 4 + 2))
			if (i + h) % 4 == 0:
				wins.append(h)
		players.append({"name": NAMES[i], "color": theme.player_color(i), "face": "player%d" % i,
			"cells": cells, "wins": wins, "winner": i == 1, "score": str(i + 1)})
	return {"title": "3번 홀 결과 · 아마추어", "holes": 9, "score_title": "점수", "players": players}


static func fake_champion(theme: ShowTheme) -> Dictionary:
	return {"subtitle": "아마추어 · 9홀", "winners": [{"name": NAMES[1], "color": theme.player_color(1), "face": "player1"}],
		"lines": ["토끼 3점", "고양이 5점", "곰 2점", "여우 1점"], "footer": "새 기록이에요!"}


## 모니터 창 그림을 PNG 로 저장해요 (화면이 없는 headless 에서는 건너뛰어요)
func _capture(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		print("[show-demo] 화면이 없어서 캡처를 건너뛰어요: %s" % file_name)
		return
	var dir := SettingsStore.location().path_join("captures")
	if dir.begins_with("user://"):
		dir = ProjectSettings.globalize_path(dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(file_name + ".png")
	if image.save_png(path) == OK:
		captures.append(path)
		print("[show-demo] 캡처: %s" % path)
	else:
		print("[show-demo] 캡처 저장 실패: %s" % path)
