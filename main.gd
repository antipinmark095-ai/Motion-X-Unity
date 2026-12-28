extends Control
var body: VBoxContainer
var layers: Array = []
var selected := -1
var preview: TextureRect
var video: VideoStreamPlayer
var overlay: Label
var cached_path := ""
var timeline: VBoxContainer
var position_slider: HSlider
var time_label: Label
var playing := false
var cursor := 0.0
var project_name := "Новый проект"
func _ready():
	var theme_new := Theme.new()
	theme_new.default_font_size = 17
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#202329")
	style.set_corner_radius_all(10)
	theme_new.set_stylebox("normal", "Button", style)
	var active := style.duplicate() as StyleBoxFlat
	active.bg_color = Color("#287d70")
	theme_new.set_stylebox("pressed", "Button", active)
	theme_new.set_stylebox("hover", "Button", active)
	theme = theme_new
	menu()
func button(parent: Node, title: String, action: Callable):
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 48
	parent.add_child(b)
	b.pressed.connect(action)
	return b
func label(parent: Node, title: String):
	var l := Label.new()
	l.text = title
	parent.add_child(l)
	return l
func reset():
	playing = false
	for c in get_children():
		remove_child(c)
		c.queue_free()
	body = VBoxContainer.new()
	add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 14
	body.offset_right = -14
	body.offset_top = 24
	body.offset_bottom = -16
	body.add_theme_constant_override("separation", 10)
func menu():
	reset()
	label(body, "MOTION X  /  " + str(ProjectSettings.get_setting("application/config/version")))
	label(body, "Создавай • Анимируй • Монтируй")
	label(body, "ВАШИ ПРОЕКТЫ")
	button(body, "+ Новый проект", func(): layers.clear(); selected = -1; cursor = 0; editor())
	button(body, "Открыть сохранённый", load_project)
	button(body, "Настройки", func(): reset(); label(body, "Настройки"); label(body, "Язык: русский"); label(body, "Тема: тёмная"); button(body, "Назад", menu))
	button(body, "Помощь", func(): reset(); label(body, "Добавьте медиа, выберите слой и настройте его свойства."); button(body, "Назад", menu))
func editor():
	reset()
	var bar := HBoxContainer.new()
	body.add_child(bar)
	button(bar, "‹ Проекты", leave_editor)
	button(bar, "Сохранить", save_project)
	label(body, project_name)
	cached_path = ""
	preview = TextureRect.new()
	preview.custom_minimum_size.y = 230
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(preview)
	video = VideoStreamPlayer.new()
	video.expand = true
	video.hide()
	preview.add_child(video)
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay = Label.new()
	preview.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var controls := HBoxContainer.new()
	body.add_child(controls)
	button(controls, "+ Медиа", import_image)
	button(controls, "▶ / II", func(): playing = not playing; if_video_play())
	button(controls, "Удалить", remove_layer)
	time_label = label(body, "0.00 с")
	position_slider = HSlider.new()
	position_slider.max_value = 30
	position_slider.step = 0.01
	body.add_child(position_slider)
	position_slider.value_changed.connect(func(v): cursor = v; refresh_preview())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 150
	body.add_child(scroll)
	timeline = VBoxContainer.new()
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(timeline)
	var tools := HBoxContainer.new()
	body.add_child(tools)
	button(tools, "◇ Ключ", add_key)
	button(tools, "Эффекты", effects)
	button(tools, "Слой", properties)
	button(tools, "+ Текст", add_text)
	refresh_layers()
func import_image():
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.ogv ; Медиа", "*.ogv ; Видео Ogg Theora"])
	add_child(dialog)
	dialog.files_selected.connect(func(paths: PackedStringArray):
		for path in paths:
			var ext: String = str(path).get_extension().to_lower()
			var local: String = "user://media_" + str(Time.get_ticks_usec()) + "." + ext
			if DirAccess.copy_absolute(path, local) != OK:
				continue
			layers.append({"path":local,"name":path.get_file(),"keys":[],"gray":false,"kind":"video" if ext == "ogv" else "image"})
		selected = layers.size()-1
		refresh_layers())
	dialog.popup_centered_ratio(0.9)
func refresh_layers():
	for c in timeline.get_children():
		timeline.remove_child(c)
		c.queue_free()
	for i in range(layers.size()):
		var index := i
		button(timeline, ("● " if selected == i else "○ ") + str(layers[i]["name"]), func(): selected = index; refresh_layers())
	refresh_preview()
func refresh_preview():
	if not is_instance_valid(preview) or not is_instance_valid(time_label):
		return
	time_label.text = "%.2f с" % cursor
	if selected < 0 or selected >= layers.size():
		preview.texture = null
		video.stop()
		video.hide()
		overlay.text = ""
		cached_path = ""
		return
	var layer: Dictionary = layers[selected]
	var path: String = layer.get("path", "")
	var kind: String = layer.get("kind", "image")
	overlay.text = str(layer.get("text", "")) if kind == "text" else ""
	if cached_path != path:
		cached_path = path
		video.stop()
		video.hide()
		preview.texture = null
		if kind == "video":
			var stream := VideoStreamTheora.new()
			stream.file = path
			video.stream = stream
			video.show()
		elif kind == "image":
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				preview.texture = ImageTexture.create_from_image(img)
	var tint := Color(str(layer.get("tint", "#ffffff")))
	if layer.get("gray", false):
		tint = Color(0.65, 0.65, 0.65)
	tint.a = float(layer.get("opacity", 1.0))
	preview.modulate = tint
func remove_layer():
	if selected >= 0 and selected < layers.size():
		layers.remove_at(selected)
		selected = layers.size()-1
		refresh_layers()
func add_key():
	if selected >= 0 and selected < layers.size():
		layers[selected]["keys"].append(cursor)
		time_label.text = "Ключевой кадр: %.2f с" % cursor
func toggle_effect():
	if selected >= 0 and selected < layers.size():
		layers[selected]["gray"] = not layers[selected]["gray"]
		cached_path = ""
		refresh_preview()
func save_project():
	var f := FileAccess.open("user://project.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(layers))
		time_label.text = "Проект сохранён"
func load_project():
	if FileAccess.file_exists("user://project.json"):
		var data = JSON.parse_string(FileAccess.get_file_as_string("user://project.json"))
		if data is Array:
			layers = data
	selected = layers.size()-1
	editor()
func _process(delta):
	if playing and is_instance_valid(position_slider) and position_slider.is_inside_tree():
		cursor = fmod(cursor + delta, 30.0)
		position_slider.set_value_no_signal(cursor)
		time_label.text = "%.2f с" % cursor

func if_video_play():
	if video.visible:
		if playing:
			if not video.is_playing():
				video.play()
			video.paused = false
		else:
			video.paused = true
func leave_editor():
	var d := ConfirmationDialog.new()
	d.dialog_text = "Сохранить изменения?"
	d.ok_button_text = "Сохранить"
	d.cancel_button_text = "Не сохранять"
	add_child(d)
	d.confirmed.connect(func(): save_project(); menu())
	d.canceled.connect(menu)
	d.popup_centered()
func add_text():
	var d := AcceptDialog.new()
	d.title = "Добавить текст"
	var field := LineEdit.new()
	field.placeholder_text = "Ваш текст"
	d.add_child(field)
	add_child(d)
	d.confirmed.connect(func():
		layers.append({"path":"text_" + str(Time.get_ticks_usec()),"name":field.text,"text":field.text,"kind":"text","keys":[],"gray":false})
		selected = layers.size()-1
		refresh_layers())
	d.popup_centered(Vector2i(320,150))
func effects():
	if selected < 0 or selected >= layers.size():
		return
	var d := AcceptDialog.new()
	d.title = "Библиотека эффектов"
	var v := VBoxContainer.new()
	d.add_child(v)
	add_child(d)
	for item in [["Оригинал","#ffffff"],["Тёплый","#ffd1a0"],["Холодный","#a0caff"],["Красный","#ff7777"],["Фиолетовый","#d1a0ff"]]:
		var color: String = item[1]
		button(v, item[0], func(): layers[selected]["tint"] = color; layers[selected]["gray"] = false; refresh_preview())
	d.popup_centered(Vector2i(320,400))
func properties():
	if selected < 0 or selected >= layers.size():
		return
	var d := AcceptDialog.new()
	d.title = "Свойства слоя"
	var v := VBoxContainer.new()
	d.add_child(v)
	add_child(d)
	label(v, "Прозрачность")
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = float(layers[selected].get("opacity", 1.0))
	v.add_child(slider)
	slider.value_changed.connect(func(value): layers[selected]["opacity"] = value; refresh_preview())
	button(v, "Дублировать", func(): layers.append(layers[selected].duplicate(true)); selected = layers.size()-1; refresh_layers(); d.hide())
	button(v, "Удалить", func(): remove_layer(); d.hide())
	d.popup_centered(Vector2i(320,260))
