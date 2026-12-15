extends SceneTree
## assets/characters/src/*.svg 를 512x512 투명 PNG 로 바꿔요. (make_characters.py 가 불러요)

func _initialize() -> void:
	var src := ProjectSettings.globalize_path("res://assets/characters/src")
	var out := ProjectSettings.globalize_path("res://assets/characters")
	var failed := 0
	for file in DirAccess.get_files_at(src):
		if file.get_extension() != "svg":
			continue
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(src.path_join(file))) != OK \
				or image.save_png(out.path_join(file.get_basename() + ".png")) != OK:
			print("실패: ", file)
			failed += 1
	quit(1 if failed > 0 else 0)
