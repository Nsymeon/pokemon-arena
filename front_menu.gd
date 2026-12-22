extends RefCounted

var c
var page="title"
var layer: CanvasLayer
var horizon: Texture2D

func install(context):
	c = context
	layer = CanvasLayer.new()
	layer.layer = 60
	c.add_child(layer)
	layer.visible = false
	if OS.get_cmdline_user_args().is_empty(): show_title()

func label(value,at,size=24,color=Color("e7eee2")):
	var item = Label.new()
	item.text = value
	item.position = at
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",color)
	layer.add_child(item)
	return item

func button(value,rect,action):
	var item = Button.new()
	item.text = value
	item.position = rect.position
	item.size = rect.size
	item.add_theme_font_size_override("font_size",24)
	item.pressed.connect(action)
	layer.add_child(item)
	return item

func portrait(id,rect):
	var item = TextureRect.new()
	item.texture = c.portraits[id]
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.position = rect.position
	item.size = rect.size
	layer.add_child(item)

func background():
	c.audio.preview_music=false
	for child in layer.get_children(): child.queue_free()
	c.campaign.layer.visible = false
	c.selection_controls.visible = false
	c.selecting = true
	c.paused = false
	layer.visible = true
	var bg = ColorRect.new()
	bg.color = Color("0b1726")
	bg.size = Vector2(1280,960)
	layer.add_child(bg)
	if page in ["title","modes"]:
		if not horizon:
			var image=Image.load_from_file("res://assets/stadium-horizon.png")
			image.generate_mipmaps()
			horizon=ImageTexture.create_from_image(image)
		var sky=TextureRect.new()
		sky.texture=horizon
		sky.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sky.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		sky.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sky.size=bg.size
		if page=="modes": sky.modulate=Color(1,1,1,.28)
		layer.add_child(sky)
		return
	for i in range(9):
		var stripe = ColorRect.new()
		stripe.position = Vector2(0,105+i*100)
		stripe.size = Vector2(1280,2)
		stripe.color = Color("193747")
		layer.add_child(stripe)

func heading(text,y,size,color):
	var title=label(text,Vector2(0,y),size,color)
	title.size.x=1280
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color",Color("092c4d"))
	title.add_theme_constant_override("outline_size",maxi(3,size/10))
	title.add_theme_color_override("font_shadow_color",Color("05243ed6"))
	title.add_theme_constant_override("shadow_offset_y",size/13)

func menu_button(text,rect,action,primary=false):
	var b=button(text,rect,action)
	for state in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("ffcd59") if primary else Color("07243cf5")
		if state=="hover": style.bg_color=Color("ffe994") if primary else Color("195776")
		if state=="pressed": style.bg_color=style.bg_color.darkened(.16)
		style.border_color=Color("fff4b7") if primary else Color("80cbda")
		style.set_border_width_all(2)
		style.set_corner_radius_all(roundi(rect.size.y*.48))
		style.shadow_color=Color("031a318f")
		style.shadow_size=5
		style.shadow_offset=Vector2(0,4)
		if state=="focus":
			style.draw_center=false
			style.border_color=Color.WHITE
			style.shadow_size=0
		b.add_theme_stylebox_override(state,style)
	b.add_theme_font_size_override("font_size",32 if primary else 20)
	for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("112f4c") if primary else Color("f5fbff"))

func show_title():
	page="title"
	background()
	heading("POKÉMON",48,94,Color("ffda63"))
	heading("ARENA ADVENTURES",163,42,Color("fffdf0"))
	menu_button("PLAY",Rect2(440,690,400,80),show_modes,true)
	menu_button("INSTRUCTIONS",Rect2(330,790,300,55),show_instructions)
	menu_button("SETTINGS",Rect2(650,790,300,55),show_settings)
	if OS.has_feature("web"):
		heading("UNOFFICIAL FAN GAME  /  FREE TO PLAY",880,18,Color("daeee8"))
		JavaScriptBridge.eval("window.arenaReady?.()",true)
	else:
		menu_button("QUIT",Rect2(545,873,190,45),c.get_tree().quit)

func show_modes():
	page="modes"
	background()
	heading("CHOOSE YOUR MODE",115,46,Color("f9d86b"))
	var names = ["Adventure","Gym Leaders","Free Battles"]
	var descriptions = ["Explore Kanto, catch Pokemon,\ngain XP and earn badges.\nYour adventure autosaves.","Daily random team, Lv.50.\nEight gyms, Elite Four and Blue.\nFixed full opponent teams.","Choose Pokemon and trainers,\ncustomize teams and arenas.\nPractice without progression."]
	for i in range(3):
		var x = 65+i*390
		var card = Panel.new()
		card.position = Vector2(x,245)
		card.size = Vector2(370,490)
		var style=StyleBoxFlat.new()
		style.bg_color=Color("0d263ced")
		style.set_corner_radius_all(24)
		style.set_border_width_all(2)
		style.border_color=[Color("71d5ae"),Color("ffcd59"),Color("75bde6")][i]
		card.add_theme_stylebox_override("panel",style)
		layer.add_child(card)
		portrait([1,95,94][i],Rect2(x+80,275,210,210))
		label(descriptions[i],Vector2(x+25,510),19)
		menu_button(names[i],Rect2(x+25,640,320,65),choose.bind(i))
	menu_button("BACK",Rect2(490,805,300,55),show_title)

func choose(mode):
	layer.visible = false
	match mode:
		0: c.save_slots.show()
		1: c.campaign.show_hub()
		2: c.campaign.free_battle()

func show_instructions():
	page="instructions"
	background()
	label("HOW TO PLAY",Vector2(430,65),42,Color("f9d86b"))
	var sections=[
		["ADVENTURE", "Walk through doors automatically. Trainers spot you and approach to battle.\nWalk into wild Pokemon to battle. E shows names and levels. Repel and Lure change how they move.\nChoose a starter, earn eight badges and become Champion. Your journey autosaves."],
		["GYM LEADERS", "Daily challenge: your random six change at 00:00 UTC. Lv.50; locked nature and ability; no held items.\nLeaders, Elite Four and Blue keep fixed full teams. Customize your moves.\nDaily progress saves separately from Adventure."],
		["FREE BATTLES", "Choose Pokemon, moves, opponents and arenas for practice matches.\nExperiment with team combinations without changing Adventure progress."],
		["REAL-TIME COMBAT", "Aim with the mouse. Use four moves, sprint and switch Pokemon.\nMoves have energy costs and cooldowns: normally 1 second between attacks.\nAfter casting, walking/sprint pauses for 0.4 seconds. Sprint gives no invulnerability.\nHoming attacks can chase for 3 seconds: sprint sideways to evade them."],
		["CONTROLS", "Settings changes keyboard/mouse bindings; Controller shows gamepad controls.\nGamepad: left stick moves, right stick aims, A/B/X/Y cast four battle moves.\nMenus use a stick-controlled pointer: A clicks, B goes back, Y opens text entry."]
	]
	var y=145
	for section in sections:
		label(section[0],Vector2(100,y),24,Color("77e2b0"))
		label(section[1],Vector2(100,y+38),19)
		y+=155 if section[0]=="REAL-TIME COMBAT" else 140
	button("BACK",Rect2(490,875,300,50),show_title)

func show_settings():
	page="settings"
	background()
	label("SETTINGS",Vector2(465,50),42,Color("f9d86b"))
	button("GRAPHICS",Rect2(900,45,200,44),show_graphics)
	label("Click a key, then press its replacement. Settings save automatically.",Vector2(220,110),20)
	label("Esc: cancel   /   Backspace: clear   /   Conflicting keys in the same mode are rejected.",Vector2(160,145),18,Color("77e2b0"))
	var scroll=ScrollContainer.new()
	scroll.position=Vector2(165,195)
	scroll.size=Vector2(950,450)
	layer.add_child(scroll)
	var grid=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",8)
	scroll.add_child(grid)
	for heading in ["Action","Mode","Primary","Alternate"]:
		var title=Label.new()
		title.text=heading
		grid.add_child(title)
	for def in c.controls.DEFINITIONS:
		var name_label=Label.new()
		name_label.text=def[1]
		name_label.custom_minimum_size=Vector2(270,43)
		name_label.add_theme_font_size_override("font_size",20)
		grid.add_child(name_label)
		var context=Label.new()
		context.text={1:"Battle",2:"Adventure",3:"Both"}[def[2]]
		context.custom_minimum_size=Vector2(120,43)
		grid.add_child(context)
		for slot in range(2):
			var key=Button.new()
			key.text=c.controls.key_name(c.controls.bindings[def[0]][slot])
			key.custom_minimum_size=Vector2(225,43)
			key.pressed.connect(capture_key.bind(def[0],slot,def[1],key))
			grid.add_child(key)
	var running=OptionButton.new(); running.position=Vector2(180,655); running.size=Vector2(500,40)
	running.add_item("RUN: Hold key"); running.add_item("RUN: Toggle on / off")
	running.selected=1 if c.controls.run_toggle else 0
	running.item_selected.connect(func(index): c.controls.set_run_toggle(index==1)); layer.add_child(running)
	audio_slider("MASTER",Vector2(180,710),c.audio.volume,c.audio.set_volume)
	audio_slider("POKEMON CRIES",Vector2(180,750),c.audio.cry_volume,c.audio.set_cry_volume)
	audio_slider("MUSIC",Vector2(180,790),c.audio.music_volume,c.audio.set_music_volume)
	button("PREVIEW MUSIC",Rect2(730,790,330,35),func(): c.audio.preview_music=not c.audio.preview_music)
	button("PREVIEW CRY",Rect2(730,750,330,35),func(): c.audio.cry(25))
	var mode=OptionButton.new(); mode.position=Vector2(730,705); mode.size=Vector2(330,40)
	for value in c.difficulty.NAMES: mode.add_item("DIFFICULTY: "+value)
	mode.selected=c.difficulty.level; mode.item_selected.connect(c.difficulty.choose); layer.add_child(mode)
	button("RESTORE DEFAULTS",Rect2(290,845,350,60),func(): c.controls.reset_defaults(); c.gamepad.reset_defaults(); c.audio.set_volume(c.audio.DEFAULT_VOLUME); c.audio.set_cry_volume(c.audio.DEFAULT_CRY_VOLUME); c.audio.set_music_volume(c.audio.DEFAULT_MUSIC_VOLUME); c.difficulty.choose(1); show_settings())
	button("CONTROLLER",Rect2(730,655,330,40),c.gamepad.show_settings)
	button("BACK",Rect2(675,845,250,60),show_title)

func audio_slider(title,pos,value,callback):
	label(title,pos,18)
	var slider=HSlider.new(); slider.min_value=0; slider.max_value=1; slider.step=0.05
	slider.value=value; slider.position=pos+Vector2(190,2); slider.size=Vector2(250,25); layer.add_child(slider)
	var percent=Label.new(); percent.position=pos+Vector2(455,0); percent.text=str(roundi(value*100))+"%"; layer.add_child(percent)
	slider.value_changed.connect(func(amount): callback.call(amount); percent.text=str(roundi(amount*100))+"%")

func capture_key(action,slot,title,key_button):
	var shade=ColorRect.new()
	shade.color=Color(0,0,0,0.8)
	shade.size=Vector2(1280,960)
	layer.add_child(shade)
	var box=Panel.new()
	box.position=Vector2(290,330)
	box.size=Vector2(700,260)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("142b3b")
	style.border_color=Color("77e2b0")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	box.add_theme_stylebox_override("panel",style)
	shade.add_child(box)
	var message=Label.new()
	message.position=Vector2(25,30)
	message.size=Vector2(650,210)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",23)
	message.text="Bind: "+title+"\n\nPress a keyboard key or mouse button.\nEsc cancels / Backspace clears"
	box.add_child(message)
	c.controls.capturing=action
	c.controls.capture_slot=slot
	c.controls.callback=func(error):
		if error!="":
			message.text=error+"\n\nTry another key. Esc cancels."
		else:
			key_button.text=c.controls.key_name(c.controls.bindings[action][slot])
			shade.queue_free()

func show_graphics():
	page="graphics"; background()
	label("WORLD GRAPHICS",Vector2(370,100),40,Color("f9d86b"))
	label("Choose the Adventure map appearance.",Vector2(345,200),23)
	var modern=c.adventure.world.view3d.enabled
	button(("[SELECTED] " if modern else "")+"MODERN 3D KANTO",Rect2(300,300,680,75),func():c.adventure.world.view3d.set_enabled(true);show_graphics())
	label("3D scenery, animated trainers, sunlight and shadows.",Vector2(320,400),21)
	button(("[SELECTED] " if not modern else "")+"CLASSIC 2D KANTO",Rect2(300,485,680,75),func():c.adventure.world.view3d.set_enabled(false);show_graphics())
	label("Original tiles. A lighter option for older computers.",Vector2(320,585),21)
	label("Both appearances share the same saves, maps, events and controls.",Vector2(250,690),21)
	button("BACK",Rect2(480,790,320,65),show_settings)
