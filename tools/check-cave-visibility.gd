extends SceneTree

func _initialize(): run.call_deferred()

func audit(c,w):
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
	var caves=0; var ladders=0; var exits=0; var lips=0
	for id in catalog:
		var meta=catalog[id]
		if not meta.cave: continue
		caves+=1
		var room=w.maps[id]
		var width=int(room.width)
		var events=w.events.catalog[id]
		var modeled=meta.ladders.map(func(value):return int(value))
		for door in room.warps:
			var i=int(door.y)*width+int(door.x)
			var code=int(events.behavior[i])
			if code not in [0x61,0x65]: continue
			c.check((int(room.cells[i])&0xc00)==0,"Open trigger "+id)
			if code==0x61:
				c.check(i in modeled,"Modeled ladder "+id)
				ladders+=1
			else: exits+=1
			if i+width>=room.cells.size() or meta.tiles[i+width]!="cliff": continue
			var scale_y=w.view3d.cave_height(meta,events,i+width,width)
			# Allow the maximum relief of the stone top. The projected lip
			# must leave at least 80% of the tile exposed even before approaching.
			c.check(scale_y*1.58/tan(w.view3d.dialogue_view.CAVE_PITCH)<.2,"Unobstructed passage "+id)
			if code==0x61: lips+=1
	c.check(caves==87 and ladders==142 and exits==43 and lips==41,"All cave routes audited")
	print("CAVE AUDIT: ",caves," maps / ",ladders," ladders / ",lips," behind walls / ",exits," south exits")

func render_ladders(c,a,w):
	var sheet=Image.create(12*80,12*100,false,Image.FORMAT_RGB8)
	var count=0
	var view=w.view3d
	for id in view.catalog:
		var meta=view.catalog[id]
		if not meta.cave or meta.ladders.is_empty(): continue
		w.scenes.reset(); w.current=id; w.events.refresh()
		var width=int(w.room().width)
		for value in meta.ladders:
			var cell=Vector2i(int(value)%width,int(value)/width)
			var tile=(Vector2(cell)+Vector2(.5,.5))*w.TILE
			for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				if not w.blocked(tile+dir*w.TILE):
					a.position_world=tile+dir*w.TILE
					break
			w.update_camera()
			view.focus=Vector3(cell.x+.5,0,cell.y-.9)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			c.check(view.loaded==id and view.terrain.get_meta("ready",false),"Complete scene upon arrival "+id)
			var pos=Vector2i(view.screen_point(tile).round())-Vector2i(0,90)
			var image=view.viewport.get_texture().get_image().get_region(Rect2i(pos-Vector2i(40,70),Vector2i(80,100)))
			image.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(image,Rect2i(0,0,80,100),Vector2i(count%12*80,int(count/12)*100))
			# Count the warm wooden rungs, excluding HUD labels and adjacent tiles.
			var pixels=0
			for y in range(10,90,2):
				for x in range(19,61,2):
					var color=image.get_pixel(x,y)
					if color.r>.43 and color.r-color.b>.16 and color.g>color.b+.065 and color.g>color.r*.55: pixels+=1
			c.check(pixels>25,"Ladder visible "+id+" "+str(cell)+" pixels "+str(pixels))
			count+=1
	sheet.save_png("res://captures/cave-ladders.png")
	c.check(count==142,"Rendered all cave ladders")
	print("RENDERED LADDERS: ",count)

func run():
	var c=load("res://arena.tscn").instantiate()
	root.add_child(c)
	await process_frame
	c.set_process(false); c.selecting=false; c.campaign.writable=false
	c.selection_controls.visible=false; c.frontend.layer.visible=false; c.campaign.layer.visible=false
	var a=c.adventure
	a.loaded=true; a.save_allowed=false
	a.data=a.INITIAL_DATA.duplicate(true); a.data.starter=4; a.data.rival=true
	a.data.party=[a.new_mon(4,12)]; a.inventory.migrate()
	a.exploring=true; a.visible=true; a.in_battle=false
	var w=a.world
	w.enabled=true
	w.view3d.enabled=DisplayServer.get_name()!="headless"
	audit(c,w)
	var prefix="cave-after-"
	if w.view3d.enabled:
		DirAccess.make_dir_recursive_absolute("res://captures")
		for spec in [["CERULEAN_CAVE_2F",11,4,"corridor"],["VICTORY_ROAD_1F",4,2,"climb"],["NAVEL_ROCK_BASE_PATH_B1F",3,4,"landing"],["SEAFOAM_ISLANDS_B1F",26,18,"pair"],["MT_MOON_1F",18,36,"exit"],["ROCK_TUNNEL_1F",41,2,"dark"],["MT_EMBER_RUBY_PATH_B1F",6,2,"alcove"]]:
			w.scenes.reset(); w.current="MAP_"+spec[0]; w.events.refresh()
			a.position_world=w.walkable(Vector2(spec[1]+.5,spec[2]+.5)*w.TILE,true)
			w.update_camera()
			await process_frame
			await create_timer(.48).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://captures/"+prefix+spec[3]+".png")
			c.check(not w.blocked(a.position_world),"Clear player cell "+spec[0])
			c.check(w.view3d.ground_point(w.view3d.screen_point(a.position_world)).distance_to(a.position_world)<.1,"Mouse projection "+spec[0])
		await render_ladders(c,a,w)
	print("CAVE VISIBILITY: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
