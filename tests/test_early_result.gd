extends SceneTree
## 재현 시험: 첫 공을 치기 전에 온 볼트래커 RESULT 가 친 공으로 세어지던 문제 (가짜 볼트래커 tools/mock_golf_tracker.py 와 같은 줄 모양).
## 가짜 볼트래커의 b1 같은 명령은 INIT → ARMED → TRACK START → STATUS TRACKING… → RESULT 를 3초쯤 걸려 보내요.
## 처음 메뉴에서 공을 치고 바로 "게임 시작"을 누르면 그 RESULT 가 시작 직후에 도착해요.
## 실행: godot --headless -s res://tests/test_early_result.gd

var passed := 0
var failed := 0
var main: Node
var tracker: GolfTrackerClient


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func line(d: Dictionary) -> void:
	tracker.handle_line(JSON.stringify(d))


func putt_lines(stop: Vector2, with_track := true) -> void:
	line({"cmd": "INIT", "event": "AUTO", "x": 340.0, "y": 500.0})
	line({"cmd": "STATUS", "state": "ARMED", "x": 340.0, "y": 500.0})
	if with_track:
		line({"cmd": "TRACK", "event": "START", "ts": 1})
	for i in 5:
		var p := Vector2(340.0, 500.0).lerp(stop, (i + 1) / 5.0)
		line({"cmd": "STATUS", "state": "TRACKING", "x": p.x, "y": p.y, "t": 0.04 * (i + 1)})


func result_line(stop: Vector2, reason := "STOP") -> void:
	line({"cmd": "STATUS", "state": "FINISHED", "x": stop.x, "y": stop.y})
	line({"cmd": "RESULT", "reason": reason, "hole": null, "ts": 2, "start": [340.0, 500.0],
		"stop": [stop.x, stop.y], "distance_mm": 900.0, "duration": 1.5, "avg_speed": 600.0, "max_speed": 900.0})


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 12:
		await process_frame
	tracker = main.tracker_client
	tracker.mapping.set_mat_mm(Vector2(3000, 1000))
	tracker.mapping.start_zone = {"x_mm": 340.0, "y_mm": 500.0, "radius_mm": 150.0}
	var game: PocketballGame = main.game
	main.setup.set_count(2)
	main.setup.toggle("penguin")
	main.setup.toggle("seal")

	# 1) 처음 메뉴에서 공을 쳤는데 게임 시작 직후에 RESULT 가 도착
	putt_lines(Vector2(1200, 500))  # 처음 메뉴에서 굴림 시작
	check(not main._track_live, "처음 메뉴에서 시작한 굴림은 친 공이 아니에요")
	main.setup.start()
	await process_frame
	check(game.is_intro_running(), "시작 연출 중이에요")
	var rack_before: Dictionary = game.balls.duplicate()
	result_line(Vector2(1200, 500))
	check(_shots(game) == 0 and game.balls == rack_before, "시작 직후 도착한 RESULT 는 친 공이 아니에요 (공이 그대로예요)")
	check(game.is_intro_running(), "시작 연출도 안 끊겨요")

	# 2) 시작 연출 중에 시작한 굴림 + 연출이 끝난 뒤 도착한 RESULT
	putt_lines(Vector2(1200, 500))
	await create_timer(3.2).timeout
	check(not game.is_intro_running(), "연출이 끝났어요")
	result_line(Vector2(1200, 500))
	check(_shots(game) == 0, "연출 중에 시작한 굴림의 RESULT 는 버려요")

	# 3) 굴림(TRACK START) 없이 온 RESULT
	putt_lines(Vector2(1200, 500), false)
	result_line(Vector2(1200, 500))
	check(_shots(game) == 0, "TRACK START 없이 온 RESULT 는 버려요")

	# 4) 출발 원 안에서 멈춘 공은 친 것으로 안 세요
	putt_lines(Vector2(360, 520))
	check(main._track_live, "연출이 끝난 뒤 시작한 굴림은 받아요")
	result_line(Vector2(360, 520))
	check(_shots(game) == 0, "출발 원 안에서 멈춘 공은 친 걸로 안 세요")

	# 5) 진짜 친 공: 준비됨 → 굴림 시작 → RESULT
	putt_lines(Vector2(1200, 500))
	check(main._track_live, "진짜 굴림은 받아요")
	result_line(Vector2(1200, 500))
	check(_shots(game) > 0, "굴림 뒤에 온 RESULT 는 친 공으로 받아요")

	# 6) 남은 신호 줄 비우기: 새 홀·처음부터 때 TRACKING 점과 굴림 표시가 비워져요
	putt_lines(Vector2(900, 400))
	check(tracker.filter.accepted.size() > 0, "굴러오던 점이 쌓여 있어요")
	game.effect.emit("NEXT_HOLE", {})
	check(tracker.filter.accepted.is_empty() and not main._track_live, "새 홀이 되면 남은 신호가 비워져요")
	putt_lines(Vector2(900, 400))
	main._restart()
	check(tracker.filter.accepted.is_empty() and not main._track_live, "처음부터 다시 하면 남은 신호가 비워져요")

	# 7) LOST 도 같은 규칙
	main._on_setup_start(2, ["penguin", "seal"])
	line({"cmd": "TRACK", "event": "START", "ts": 3})
	result_line(Vector2(2995, 300), "LOST")
	check(_shots(game) == 0, "시작 연출 중 시작한 굴림의 LOST 도 버려요")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


## 지금까지 친 횟수 (모든 사람 합)
func _shots(game: PocketballGame) -> int:
	var total := 0
	for n in game.rules.shots:
		total += n
	return total
