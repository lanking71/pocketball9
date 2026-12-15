extends SceneTree
## 모니터 연출 부품 시험: 테마 기본값, 연출 세기, 등급별 소리 이름, 무음 금지, 소리 기록 줄 모양.
## 실행: godot --headless -s res://tests/test_show.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_show_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	_test_theme()
	_test_fx()
	_test_count_up()
	_test_log_line()
	await _test_tiers(tmp)
	await _test_no_files_still_sound()
	_remove_all(tmp)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _test_theme() -> void:
	var theme := ShowTheme.new()
	check(theme.pattern == "felt", "기본 무늬는 초록 펠트")
	check(theme.lights.size() == 4 and theme.players.size() == 4, "조명 4색, 선수 4색")
	check(theme.top.g > theme.top.r and theme.top.g > theme.top.b, "기본 배경은 초록 계열")
	check(theme.player_color(5) == theme.players[1], "선수 번호가 넘치면 처음부터 돌아요")
	check(ShowTheme.current != null, "현재 테마가 있어요")
	var mine := ShowTheme.new()
	mine.pattern = "bricks"
	ShowTheme.current = mine
	check(ShowTheme.current.pattern == "bricks", "테마 바꿔 끼우기")
	ShowTheme.reset_default()
	check(ShowTheme.current.pattern == "felt", "기본 테마로 되돌리기")


func _test_fx() -> void:
	check(Fx.level() == "normal" and is_equal_approx(Fx.amount(), 1.0), "연출 세기 기본은 보통")
	Fx.set_level("fancy")
	check(Fx.on() and is_equal_approx(Fx.amount(), 2.2), "화려하게 = 2.2배")
	Fx.set_level("off")
	check(not Fx.on() and is_equal_approx(Fx.amount(), 0.0), "끄기 = 0")
	Fx.set_level("엉뚱한값")
	check(Fx.level() == "off", "잘못된 값은 저장하지 않아요 (끄기 그대로)")
	SettingsStore.set_values("show", {"fx": "엉뚱한값"})
	check(Fx.level() == "normal", "저장 파일이 이상하면 보통")
	Fx.set_level("normal")


func _test_count_up() -> void:
	var count := CountUp.new()
	check(not count.running() and count.shown_sum() == 0, "처음에는 안 세는 중")
	count.values = [3, 5, 2]
	check(count.shown_sum() == 10, "다 세고 나면 합 10")
	count.t = 0.5
	check(count.shown_sum() == 0, "첫 점수가 도착하기 전에는 0")
	count.t = 1.0
	check(count.shown_sum() == 3, "첫 점수가 도착하면 3")
	count._arrived = 0
	var arrived: Array[int] = []
	count.chip_arrived.connect(func(i: int): arrived.append(i))
	count._set_t(2.1)
	check(arrived == [0, 1], "도착 신호는 번호 순서대로 (%s)" % str(arrived))


func _test_log_line() -> void:
	var line := SoundBoard.log_line("12:00:01", "hit_good", "flip.wav", -3.25, "대신함")
	var regex := RegEx.create_from_string("^\\d\\d:\\d\\d:\\d\\d\\t\\S+ → \\S+ -?\\d+\\.\\ddB (ok|대신함|파일없음|꺼짐)$")
	check(regex.search(line) != null, "소리 기록 줄 모양: " + line)
	check(SoundBoard.log_line("12:00:01", "x", "", 0.0, "파일없음").contains("→ -"), "파일이 없으면 - 로 적어요")


## 등급 함수마다 알맞은 소리 이름이 나오는지
func _test_tiers(tmp: String) -> void:
	var host := Node.new()
	root.add_child(host)
	var sounds := SoundBoard.new()
	sounds.log_folder = tmp.path_join("logs")
	host.add_child(sounds)
	var effects := ShowEffects.new()
	effects.sounds = sounds
	effects.setup_nodes(host)
	effects.apply_layout(Vector2(1080, 1920), Transform2D.IDENTITY, Rect2(40, 1060, 1000, 400))
	await process_frame
	var heard: Array[String] = []
	sounds.played.connect(func(n: String): heard.append(n))
	for pair in [["miss", ["miss"]], ["small", ["hit_small"]], ["good", ["hit_good"]],
			["great", ["hit_great", "cheer"]], ["legend", ["legend", "cheer"]]]:
		heard.clear()
		effects.call("tier_" + pair[0], "글자", "작은 글자")
		check(heard == pair[1], "tier_%s 소리 %s (%s)" % [pair[0], str(pair[1]), str(heard)])
		effects.clear()
	heard.clear()
	effects.hole_win(ShowDemo.fake_card(ShowTheme.current))
	check(heard == ["hole_win"] and effects.cards.mode == "card", "홀 승자: hole_win 소리 + 스코어카드 (%s)" % str(heard))
	heard.clear()
	effects.champion(ShowDemo.fake_champion(ShowTheme.current))
	check(heard == ["champion"] and effects.cards.mode == "champion", "최종: champion 소리 + 우승 화면 (%s)" % str(heard))
	effects.clear()
	# 연출 끄기: 그림은 없고 소리는 그대로
	Fx.set_level("off")
	heard.clear()
	effects.tier_legend("끝판왕")
	check(heard == ["legend", "cheer"] and not effects.banner.visible, "연출 끄기: 소리는 나고 큰 글자는 없음")
	Fx.set_level("normal")
	effects.tier_good("좋아요")
	check(effects.banner.visible, "연출 보통: 큰 글자가 떠요")
	# 소리 기록 파일에 줄이 남았는지
	check(sounds.log_path != "" and FileAccess.file_exists(sounds.log_path), "소리 기록 파일이 만들어졌어요")
	var text := FileAccess.get_file_as_string(sounds.log_path)
	check(text.contains("# 소리 장치") and text.contains("# Master 볼륨") and text.contains("# 빠진 소리 파일"), "시작 줄: 소리 장치, Master 볼륨, 빠진 파일")
	check(text.contains("hit_good →") and (text.contains(" ok") or text.contains(" 대신함")), "소리 한 줄이 기록돼요")
	host.queue_free()
	await process_frame


## 소리 파일이 하나도 없어도 공통 이름은 모두 소리 이름이 비지 않아야 해요 (flip, win 만 있다고 치고)
func _test_no_files_still_sound() -> void:
	var only := func(n: String) -> bool: return n in ["flip", "win"]
	for sound_name in SoundBoard.NAMES:
		var found := SoundBoard.resolve(sound_name, only)
		check(found[0] != "", "%s: 파일이 없어도 이름이 비지 않음 (%s)" % [sound_name, found[0]])
	await process_frame


func _remove_all(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_remove_all(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
