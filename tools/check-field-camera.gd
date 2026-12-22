extends SceneTree

var c
var a
var w
var view

func _initialize(): run.call_deferred()

func visit(id,cell):
	w.scenes.reset()
	w.speaker=Vector2.INF
	a.dialog=""
	w.current="MAP_"+id
	w.events.refresh()
	a.position_world=(Vector2(cell)+Vector2(.5,.5))*w.TILE
	w.update_camera()
	await process_frame
	await process_frame

func picture(label):
	await create_timer(.85).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/camera-"+label+".png")
	var at=view.screen_point(a.position_world)
	c.check(view.ground_point(at).distance_to(a.position_world)<.1,"Mouse projection "+label)
	print("CAMERA ",label," ",view.dialogue_view.partner," size ",view.camera.size," yaw ",view.dialogue_view.yaw)

func run():
	if DisplayServer.get_name()=="headless":
		push_error("Camera checks require a renderer"); quit(2); return
	DirAccess.make_dir_recursive_absolute("res://captures")
	c=load("res://arena.tscn").instantiate()
	root.add_child(c)
	await process_frame
	c.set_process(false); c.selecting=false; c.campaign.writable=false
	c.selection_controls.visible=false; c.frontend.layer.visible=false; c.campaign.layer.visible=false
	a=c.adventure; a.loaded=true; a.save_allowed=false
	a.data=a.INITIAL_DATA.duplicate(true); a.data.starter=4; a.data.rival=true
	a.data.party=[a.new_mon(4,12)]; a.inventory.migrate()
	a.exploring=true; a.visible=true; a.in_battle=false
	w=a.world; w.enabled=true; view=w.view3d; view.enabled=true
	for spec in [["ROUTE2",2,6,"forest"],["ROUTE19",3,30,"sea"],["VIRIDIAN_CITY",8,6,"ridge"],["MT_MOON_1F",2,10,"cave"]]:
		await visit(spec[0],Vector2i(spec[1],spec[2]))
		await picture(spec[3])
		if spec[0]=="ROUTE2":
			var neighbor="MAP_PEWTER_CITY"
			c.check(view.scenery.previews.has(neighbor) or (view.map_cache.has(neighbor) and view.map_cache[neighbor].visible),"Connected edge has terrain during loading")
			for i in 120:
				if not view.scenery.previews.has(neighbor): break
				await process_frame
			c.check(not view.scenery.previews.has(neighbor) and view.map_cache.has(neighbor) and view.map_cache[neighbor].visible,"Actual neighbour replaces preview")
			await picture("forest-loaded")
		c.check(view.camera.size<14. and view.camera.size>11.,"Moderate walking zoom")
		c.check(view.scenery.chunks.size()>0 and view.scenery.chunks.size()<=16,"Bounded scenery "+spec[0])
		for group in view.scenery.chunks.values():
			for batch in group.get_children():
				for i in batch.multimesh.instance_count:
					var pos=batch.multimesh.get_instance_transform(i).origin
					var cell=Vector2i(floori(pos.x),floori(pos.z))
					for source in view.scenery.footprints:
						c.check(not source.rect.has_point(cell),"No scenery inside "+spec[0])
	await visit("PALLET_TOWN",Vector2i(4,10))
	w.heading=Vector2.LEFT
	w.interact()
	await picture("outside")
	c.check(view.camera.size<5. and view.dialogue_view.partner!="","Street conversation")
	a.dialog=""; w.speaker=Vector2.INF
	await picture("walk")
	c.check(absf(view.dialogue_view.yaw)<.04 and absf(view.camera.size-view.default_size)<.1,"Walking view restored")
	await visit("PALLET_TOWN_PROFESSOR_OAKS_LAB",Vector2i(6,4))
	c.check(view.scenery.root==null,"No outdoor scenery inside")
	w.scenes.pokedex_delivery()
	w.scenes.tick(2.1); w.scenes.tick(.35); w.scenes.tick(.01)
	await picture("professor")
	c.check(view.dialogue_view.partner=="quest:oak","Professor speaking after rival movement")
	w.scenes.tick(2.9)
	while w.scenes.index<w.scenes.sequence.size()-1: w.scenes.tick(4.)
	w.scenes.tick(.01)
	await picture("rival")
	c.check(view.dialogue_view.partner=="scene_blue","Refocus on rival")
	w.scenes.reset()
	a.dialog="A sign on the wall."
	await create_timer(.86).timeout
	c.check(view.dialogue_view.partner=="" and absf(view.camera.size-view.default_size)<.1,"Narration keeps the field view")
	print("FIELD CAMERA: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
