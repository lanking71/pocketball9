extends SceneTree
## 매트 180도 돌림: 처음엔 꺼짐(섯다와 같게) + 저장값을 억지로 안 바꿈 + F2 로 끄고 켠 값은 저장돼요.
## 실행: godot --headless -s res://tests/test_default_rotation.gd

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


func _boot() -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 6:
		await process_frame
	return main


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://").path_join("_test_rot_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	# 1) 처음 켬 (저장값 없음): 꺼짐 (섯다와 같게). 돌림 값의 주인은 공용 매트 파일이에요
	var main := await _boot()
	check(not main.display.mat_rotate_180, "처음 켜면 매트 180도는 꺼짐 (섯다와 같게)")
	main.display.mat_rotate_180 = true
	main.display.save()
	main._apply_window_mode()
	check(not main.mat_window.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "켜면 매트 창 그림이 돌아요")
	check(main.live_table.rotated, "모니터의 작은 당구대도 같이 돌아요")
	# 2) F2 에서 끄면 저장되고, 다음에 켜도 꺼진 채로 (새 기본이 다시 덮지 않아요)
	main.display.mat_rotate_180 = false
	main.display.save()
	main.queue_free()
	await process_frame
	main = await _boot()
	check(not main.display.mat_rotate_180, "F2 에서 끈 값이 다음 실행에도 남아요")
	check(main.mat_window.canvas_transform.is_equal_approx(Transform2D.IDENTITY) and not main.live_table.rotated, "끄면 매트도 작은 당구대도 바로 서요")
	main.display.mat_rotate_180 = true
	main.display.save()
	main.queue_free()
	await process_frame
	main = await _boot()
	check(main.display.mat_rotate_180, "다시 켠 값도 저장돼요")
	main.queue_free()
	await process_frame
	# 3) 저장된 '안 돌림' 값은 억지로 바꾸지 않아요
	SettingsStore.reset()
	var tmp2 := ProjectSettings.globalize_path("user://").path_join("_test_rot2_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp2.path_join("settings"), tmp2.path_join("user"))
	SettingsStore.set_values("display", {"mat_rotate_180": false})
	main = await _boot()
	check(not main.display.mat_rotate_180, "저장된 '안 돌림' 값을 그대로 써요")
	main.queue_free()
	await process_frame
	for dir in [tmp, tmp2]:
		OS.move_to_trash(dir)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
