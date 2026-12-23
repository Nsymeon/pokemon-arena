extends RefCounted

const DEFAULT = {"gender":"boy","shirt":"e65050","shoes":"eeeeee","hair":"684638","pants":"477ba8"}
const PARTS = ["shirt","shoes","hair","pants"]
var cache = {}
var draft = {}
var previews = []
var a
var name_input: LineEdit

func valid(value) -> bool:
	if not value is Dictionary or value.get("gender") not in ["boy","girl"]: return false
	for part in PARTS:
		var color = value.get(part)
		if not color is String or color.length()!=6 or not Color.html_is_valid(color): return false
	return true

func texture(config: Dictionary, battle: bool=false, flipped: bool=false) -> Texture2D:
	var key = str(battle)+str(flipped)+JSON.stringify(config)
	if cache.has(key): return cache[key]
	var gender = config.get("gender","boy")
	var source = ("res://assets/trainers/red.png" if gender=="boy" else "res://assets/avatar/girl-battle.png") if battle else "res://assets/kanto/actors/"+("red" if gender=="boy" else "green")+"_normal.png"
	var pixels = Image.load_from_file(source)
	var mask = Image.load_from_file("res://assets/avatar/"+gender+("-battle" if battle else "-world")+"-mask.png")
	for y in pixels.get_height():
		for x in pixels.get_width():
			var region = mask.get_pixel(x,y)
			if region.a==0: continue
			var color = Color.html(config.get(PARTS[region.r8-1],DEFAULT[PARTS[region.r8-1]]))
			var shade = region.g8/180.0
			pixels.set_pixel(x,y,Color(clampf(color.r*shade,0,1),clampf(color.g*shade,0,1),clampf(color.b*shade,0,1),pixels.get_pixel(x,y).a))
	if flipped: pixels.flip_x()
	var result = ImageTexture.create_from_image(pixels)
	# Color pickers emit continuously; retain only a small working set.
	if cache.size()>24: cache.clear()
	cache[key] = result
	return result

func config() -> Dictionary:
	return a.data.get("avatar",DEFAULT)

func show_creator(context):
	a = context
	draft = config().duplicate(true)
	a.world.scenes.reset()
	a.dialog = ""
	var s=a.skin
	a.panel("CREATE YOUR TRAINER",Callable(),"Create your trainer","bag","Kanto   /   New adventure")
	# The creator must be completed or explicitly left.
	for child in a.ui.get_children():
		if child is Button: child.queue_free()
	s.panel(a.ui,Rect2(170,230,426,464),"194968",18)
	s.text(a.ui,"TRAINER NAME",Rect2(193,246,380,29),16,s.MINT,true)
	name_input=LineEdit.new()
	name_input.position=Vector2(193,285)
	name_input.size=Vector2(380,49)
	name_input.max_length=12
	name_input.placeholder_text="Your name"
	name_input.text=str(a.data.get("player_name",""))
	s.input(name_input)
	a.ui.add_child(name_input)
	a.ui_button("BOY",Vector2(193,351),Vector2(180,48),set_gender.bind("boy"))
	a.ui_button("GIRL",Vector2(393,351),Vector2(180,48),set_gender.bind("girl"))
	for i in PARTS.size():
		var part=PARTS[i]
		var y=423+i*63
		s.text(a.ui,part.capitalize(),Rect2(194,y,152,45),20,"ffffff",true)
		var picker=ColorPickerButton.new()
		picker.position=Vector2(369,y)
		picker.size=Vector2(203,45)
		picker.add_theme_stylebox_override("normal",s.style("ecfaff",9))
		picker.add_theme_stylebox_override("hover",s.style(s.SUN,9))
		picker.set_meta("part",part)
		picker.edit_alpha = false
		picker.color = Color.html(draft[part])
		picker.color_changed.connect(change_color.bind(part))
		a.ui.add_child(picker)
	var backdrop=s.panel(a.ui,Rect2(621,230,483,464),"dff9f4",18)
	backdrop.clip_contents=true
	s.graphic(backdrop,"valley",Rect2(0,0,483,359))
	s.panel(backdrop,Rect2(0,327,483,137),"dff9f4",0)
	s.text(backdrop,"FIELD PREVIEW",Rect2(20,333,155,98),15,s.INK,true)
	previews.clear()
	for i in range(3):
		var view = TextureRect.new()
		view.position=Vector2(794+i*101,560)
		view.size=Vector2(66,131)
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a.ui.add_child(view)
		previews.append(view)
	var portrait = TextureRect.new()
	portrait.position=Vector2(729,255)
	portrait.size=Vector2(268,268)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	a.ui.add_child(portrait)
	previews.append(portrait)
	s.button(a.ui,"Back to menu",Rect2(180,761,229,49),a.leave,"navy",18)
	s.button(a.ui,"Save & start adventure",Rect2(668,761,437,49),confirm,"gold",19)
	refresh()

func set_gender(gender):
	draft.gender = gender
	refresh()

func change_color(color: Color, part: String):
	draft[part] = color.to_html(false)
	refresh()

func refresh():
	for i in range(3):
		var atlas = AtlasTexture.new()
		atlas.atlas = texture(draft)
		atlas.region = Rect2(i*16,0,16,32)
		previews[i].texture = atlas
	var portrait = AtlasTexture.new()
	portrait.atlas = texture(draft,true)
	portrait.region = portrait.atlas.get_image().get_used_rect()
	previews[3].texture = portrait
	for child in a.ui.get_children():
		if child is ColorPickerButton: child.color=Color.html(draft[child.get_meta("part")])
		if child is Button and child.text in ["BOY","GIRL"]:
			child.modulate = Color("83efbb") if child.text.to_lower()==draft.gender else Color.WHITE

func confirm():
	var previous = a.data.get("avatar")
	var previous_name=a.data.get("player_name","RED")
	a.data["player_name"]=name_input.text.strip_edges() if is_instance_valid(name_input) and name_input.text.strip_edges()!="" else ("RED" if draft.gender=="boy" else "LEAF")
	a.data["avatar"] = draft.duplicate(true)
	if not a.save():
		a.data.player_name=previous_name
		if previous==null: a.data.erase("avatar")
		else: a.data.avatar = previous
		a.ui_label("Could not save. Check storage and try again.",Vector2(180,705),18)
		return
	a.clear_ui()
	previews.clear()
	a.world.scenes.entrance()

func tests(context):
	a = context
	a.c.check(valid(DEFAULT) and not valid({"gender":"other"}),"Avatar validates profile")
	var bad = DEFAULT.duplicate(); bad.hair = "invalid"
	a.c.check(not valid(bad),"Avatar rejects malformed colors")
	for gender in ["boy","girl"]:
		var profile = DEFAULT.duplicate(); profile.gender = gender
		for battle in [false,true]:
			var original = texture(profile,battle).get_image()
			for part in PARTS:
				var changed = profile.duplicate(); changed[part] = "00ff00"
				a.c.check(texture(changed,battle).get_image().get_data()!=original.get_data(),"Avatar "+gender+" "+part+" changes "+str(battle))
	a.c.check(valid(JSON.parse_string(JSON.stringify(DEFAULT))),"Avatar JSON round trip")

	var previous = a.data.duplicate(true)
	var previous_path = a.save_path
	var previous_allowed = a.save_allowed
	var previous_error = a.save_error
	var previous_loaded = a.loaded
	var previous_position = a.position_world
	a.save_path = "user://avatar-regression.json"
	a.save_allowed = true
	a.data = a.INITIAL_DATA.duplicate(true)
	a.inventory.migrate()
	a.position_world = Vector2(a.data.x,a.data.y)
	show_creator(a)
	set_gender("girl")
	change_color(Color("31b875"),"shirt")
	var escape = InputEventKey.new(); escape.keycode=KEY_ESCAPE; escape.pressed=true
	a.handle_input(escape)
	a.c.check(a.modal=="CREATE YOUR TRAINER" and not a.data.has("avatar"),"Creator cannot be bypassed by Escape")
	confirm()
	a.c.check(a.modal=="" and a.data.avatar==draft,"Creator confirms and saves chosen colors")
	a.data.erase("avatar")
	a.load_save()
	a.c.check(a.data.avatar.gender=="girl" and a.data.avatar.shirt=="31b875","Avatar persists after loading save")
	a.data.erase("avatar")
	a.c.check(a.valid(a.data),"Existing saves without avatars remain valid")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(a.save_path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(a.save_path+suffix))
	a.world.scenes.reset()
	a.data=previous; a.save_path=previous_path; a.save_allowed=previous_allowed; a.save_error=previous_error; a.loaded=previous_loaded; a.position_world=previous_position
