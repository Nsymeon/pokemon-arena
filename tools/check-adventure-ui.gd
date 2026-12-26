extends SceneTree
var c
var a
var render=false

func _initialize(): run.call_deferred()

func snap(label):
	await process_frame
	await process_frame
	if not render: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/adventure-ui-"+label+".png")

func hit(parent,caption):
	for b in parent.find_children("*","Button",true,false):
		if not b.visible or b.disabled or b.is_queued_for_deletion(): continue
		var found=b.text==caption
		for child in b.get_children():
			if child is Label and child.text==caption: found=true
		if found:
			b.pressed.emit()
			return
	c.check(false,"Button missing "+caption)

# Route clicks through the viewport, independent of the desktop pointer.
func click_at(point):
	var motion=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=pressed
		root.push_input(event,true)

func run():
	create_timer(100).timeout.connect(func():push_error("Adventure UI test timed out"); quit(2))
	c=load("res://arena.tscn").instantiate()
	root.add_child(c)
	await process_frame
	c.set_process(false)
	c.campaign.writable=false
	render=DisplayServer.get_name()!="headless"
	a=c.adventure
	a.loaded=true
	a.save_allowed=false
	a.world.view3d.enabled=false
	a.data=a.INITIAL_DATA.duplicate(true)
	a.data.player_name="Alex"
	a.data.avatar=a.avatar.DEFAULT.duplicate(true)
	a.inventory.migrate()
	a.data.starter=4
	for id in [4,16,19,10,25,56]: a.data.party.append(a.new_mon(id,12))
	a.data.party[1].hp=.35
	a.data.party[2].hp=.13
	a.data.bag.greatball=3
	a.data.bag.potion=4
	a.data.bag.antidote=2
	a.data.balls=5
	a.data.bag.repel=1
	a.data.bag.rarecandy=3
	a.data.money=2600
	a.collection.sync()
	var slots=c.save_slots
	var stem="user://ui-test-"+str(Time.get_ticks_usec())
	slots.paths=[stem+"1.json",stem+"2.json",stem+"3.json"]
	var file=FileAccess.open(slots.paths[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(a.data)); file.close()
	slots.show()
	await snap("slots")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slots.paths[0]))
	c.frontend.layer.visible=false
	a.enter()
	a.dialog=""
	if render:
		a.world.enabled=true; a.world.view3d.enabled=true
		a.world.current="MAP_PALLET_TOWN"; a.world.events.refresh()
		a.position_world=Vector2(12.5,10.5)*a.world.TILE
		for i in 12: await process_frame
		await snap("field")
		var view=a.world.view3d
		var point=Vector2(0,0)
		for x in range(80,1240,40):
			var candidate=Vector2(x,845)
			if a.world.click_destination_allowed(view.ground_point(candidate)):
				point=candidate
				break
		var move=InputEventMouseButton.new()
		move.button_index=MOUSE_BUTTON_RIGHT; move.position=point; move.pressed=true
		c._unhandled_input(move)
		c.check(c.click_move and view.screen_point(c.click_destination).distance_to(point)<1,"Expanded map accepts right click at the projected position")
		c.click_move=false
		a.show_dialogue("Welcome to Pallet Town! This is where your journey begins.")
		await snap("dialog")
		a.dialog=""
	a.avatar.show_creator(a)
	await snap("create")
	a.menu()
	await snap("menu")
	hit(a.ui,"Bag")
	c.check(a.inventory.item_pocket("smokeball")=="Other items","Held Smoke Ball stays out of capture pocket")
	await snap("bag")
	hit(a.ui,"Medicine")
	await snap("medicine")
	hit(a.ui,"Potion")
	c.check("CHOOSE POKEMON" in a.modal,"Item opens targets")
	a.back_ui()
	c.check(a.modal.begins_with("BAG"),"Back to Bag")
	a.back_ui()
	c.check(a.modal=="ADVENTURE MENU","Back to main menu")
	await process_frame
	hit(a.ui,"Pokédex")
	await snap("dex")
	var scroll=a.ui.find_children("*","ScrollContainer",false,false)[0]
	scroll.scroll_vertical=250
	await process_frame
	var offset=scroll.scroll_vertical
	c.check(offset>0,"Dex scrolls")
	hit(a.ui,a.mon_name(10))
	await process_frame
	a.back_ui()
	await process_frame
	await process_frame
	var restored=a.ui.find_children("*","ScrollContainer",false,false)[0]
	c.check(restored.scroll_vertical==offset,"Dex restores the last browsing position")
	hit(a.ui,"Caught   ·   6")
	await snap("caught")
	hit(a.ui,a.mon_name(4))
	c.check("#004" in a.modal,"Dex entry opens")
	await snap("entry")
	a.back_ui()
	await process_frame
	c.check("POKEDEX" in a.modal,"Return to Dex")
	a.back_ui()
	await process_frame
	hit(a.ui,"Pokémon")
	await snap("team")
	hit(a.ui,a.mon_name(16))
	c.check(a.data.party[0].id==16,"Team card swaps lead")
	a.collection.summary("party",0)
	await snap("summary")
	hit(a.ui,"EDIT MOVESET")
	await snap("moves")
	a.back_ui()
	c.check("Lv." in a.modal,"Moves return to partner summary")
	a.inventory.shop("qa")
	await snap("mart")
	var money=a.data.money
	var balls=a.data.balls
	hit(a.ui,"Poké Ball")
	c.check(a.data.money==money-200 and a.data.balls==balls+1,"One purchase only")
	await process_frame
	hit(a.ui,"Sell items")
	await snap("sell")
	money=a.data.money
	hit(a.ui,"Potion")
	c.check(a.data.money>money and a.data.bag.potion==3,"Sell one item")
	a.expansion.journal()
	await snap("journal")
	for id in [63,54,10,99,15,28]:
		a.data.storage.append(a.new_mon(id,15))
	a.collection.pc()
	await snap("pc")
	a.adventure_options()
	await snap("options")
	a.management_menu()
	await snap("manage")
	a.confirm_reset()
	await snap("reset")
	a.collection.dex_entry(4,false,true)
	await snap("first")
	a.clear_ui()
	await create_timer(.8).timeout
	a.menu()
	await process_frame
	click_at(Vector2(670,307))
	c.check("POKEDEX" in a.modal,"Menu icon opens Pokédex through the viewport")
	await process_frame
	click_at(Vector2(1002,785))
	c.check(a.modal=="ADVENTURE MENU","Back button returns to the pause menu")
	await process_frame
	click_at(Vector2(990,675))
	await process_frame
	c.check(not a.exploring and c.frontend.layer.visible and c.frontend.page=="modes","Save & Main Menu returns to modes")
	c.frontend.layer.visible=false
	a.enter(); a.dialog=""
	var key=InputEventKey.new()
	key.pressed=true; key.keycode=KEY_ESCAPE; key.physical_keycode=KEY_ESCAPE
	c._unhandled_input(key)
	c.check(a.modal=="ADVENTURE MENU","Esc from exploration opens menu")
	hit(a.ui,"Pokémon")
	hit(a.ui,a.mon_name(4))
	c.check(a.data.party[0].id==4,"Esc to Pokémon sets the lead")
	a.clear_ui()
	a.begin_battle("wild",[19],[5])
	c.countdown=0; c.player.hp=0; c.finish_round()
	c._process(c.FAINT_RESULT_TIME+.3)
	await snap("replacement")
	c.check(c.forced_slot==0 and c.switch_menu,"Wild encounter pauses for a replacement")
	click_at(c.switch_card(0).get_center())
	c.check(c.forced_slot==0,"Clicking the fainted Pokémon does nothing")
	click_at(c.switch_card(4).get_center())
	c.check(not c.switch_menu and c.player_active==4 and c.countdown==c.SEND_OUT_TIME,"Click chooses the fifth teammate")
	c.countdown=0; c.player.hp=0; c.finish_round()
	c._process(c.FAINT_RESULT_TIME+.3)
	key.keycode=KEY_6; key.physical_keycode=KEY_6
	c._unhandled_input(key)
	c.check(c.player_active==5 and not c.switch_menu,"Number key chooses the sixth teammate")
	a.in_battle=false; a.exploring=true
	a.begin_battle("wild",[19,19,19,19,19],[5,5,5,5,5])
	c.countdown=0; c.player.hp=0; c.finish_round()
	c.enemy.hp=0
	c._process(c.FAINT_RESULT_TIME+.3)
	c.check(c.switch_menu and c.enemy.hp>0 and c.horde.living(c).size()==4 and c.request_switch(3),"Late horde knockout keeps the surviving wild opponents in battle")
	c.sound.stop(); c.sound.stream=null
	await process_frame
	print("ADVENTURE UI: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
