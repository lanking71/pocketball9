extends SceneTree
## 매트 180도 돌림이 기본값 + 예전 저장값이 덮지 않음 + F2 로 끄고 켠 값은 저장돼요.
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
	# 1) 처음 켬 (저장값 없음): 돌려져 있어요. 당구대·연출(매트 창)과 모니터 작은 당구대가 같이 돌아요
	var main := await _boot()
	check(main.display.mat_rotate_180, "처음 켜면 매트 180도가 기본")
	check(not main.mat_window.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "매트 창 그림이 돌아 있어요")
	check(main.live_table.rotated, "모니터의 작은 당구대도 같이 돌아 있어요")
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
	# 3) 예전 저장값(false, 새 키 없음)은 새 기본을 덮지 못해요
	SettingsStore.reset()
	var tmp2 := ProjectSettings.globalize_path("user://").path_join("_test_rot2_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp2.path_join("settings"), tmp2.path_join("user"))
	SettingsStore.set_values("display", {"mat_rotate_180": false})
	main = await _boot()
	check(main.display.mat_rotate_180, "예전에 저장된 '안 돌림' 값이 새 기본을 덮지 않아요")
	main.queue_free()
	await process_frame
	for dir in [tmp, tmp2]:
		OS.move_to_trash(dir)
	SettingsStore.reset()
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)
