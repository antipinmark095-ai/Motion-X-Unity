extends Control
var body: VBoxContainer
var layers: Array = []
var selected := -1
var preview: TextureRect
var timeline: VBoxContainer
var position_slider: HSlider
var time_label: Label
var playing := false
var cursor := 0.0
var project_name := "Новый проект"
func _ready():
	var theme_new := Theme.new()
	theme_new.default_font_size = 19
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
	label(body, "Ваши проекты")
	button(body, "+ Новый проект", func(): layers.clear(); selected = -1; cursor = 0; editor())
	button(body, "Открыть сохранённый", load_project)
func editor():
	reset()
	var bar := HBoxContainer.new()
	body.add_child(bar)
	button(bar, "‹ Проекты", menu)
	button(bar, "Сохранить", save_project)
	label(body, project_name)
	preview = TextureRect.new()
	preview.custom_minimum_size.y = 230
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(preview)
	var controls := HBoxContainer.new()
	body.add_child(controls)
	button(controls, "+ Фото", import_image)
	button(controls, "▶ / II", func(): playing = not playing)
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
	button(body, "Добавить ключевой кадр", add_key)
	button(body, "Эффект: чёрно-белый", toggle_effect)
	refresh_layers()
func import_image():
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Изображения"])
	add_child(dialog)
	dialog.file_selected.connect(func(path):
		var img := Image.load_from_file(path)
		if img == null or img.is_empty():
			return
		var local := "user://media_" + str(Time.get_ticks_usec()) + ".png"
		if img.save_png(local) != OK:
			return
		layers.append({"path":local,"name":path.get_file(),"keys":[],"gray":false})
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
	preview.texture = null
	if selected >= 0 and selected < layers.size():
		var img := Image.load_from_file(layers[selected]["path"])
		if img != null and not img.is_empty():
			if layers[selected]["gray"]:
				img.convert(Image.FORMAT_L8)
			preview.texture = ImageTexture.create_from_image(img)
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
