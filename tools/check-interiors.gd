extends SceneTree
const Interiors=preload("res://kanto_interiors.gd")

func _initialize(): run.call_deferred()

func audit(c,w):
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
	var count=0
	for id in w.maps:
		var meta=catalog[id]
		if meta.outdoor or meta.cave: continue
		var room=w.maps[id]
		var width=int(room.width)
		var events=w.events.catalog[id]
		var roles=Interiors.classify(id,room,meta,events,meta.stairs+meta.ladders)
		for i in roles:
			c.check((int(room.cells[i])&0xc00)!=0,"No decor on walkable floor "+id)
			c.check(not i in meta.stairs+meta.ladders,"Stairs stay clear "+id)
			c.check(int(events.behavior[i]) not in [0x67,0x69,0x83,0x97],"Preserve pads and terminals "+id)
		for warp in room.warps:
			c.check(not roles.has(int(warp.y)*width+int(warp.x)),"Preserve entrances "+id)
		for patch in events.get("patches",{}).values():
			for edit in patch:
				c.check(not roles.has(int(edit.y)*width+int(edit.x)),"Keep story patches clear "+id)
		if Interiors.theme(id)!="":
			count+=1
			c.check(roles.values().has("wall"),"Wall geometry "+id)
		if id=="MAP_SILPH_CO_2F":
			for x in range(7,29):
				c.check(roles.get(8*width+x)=="wall" and roles.get(9*width+x)=="wall","Continuous office partition")
			c.check(roles.get(10*width+18)=="plant" and roles.get(14*width+16)=="desk","Office fixtures")
		if id=="MAP_CELADON_CITY_CONDOMINIUMS_2F":
			c.check(roles.get(9*width+7)=="wall" and roles.get(9*width+8)=="wall","Hall partition")
			c.check(roles.get(6*width+2)=="sofa" and roles.get(10*width+2)=="conference","Lounge furniture")
	c.check(count>=32,"All themed interiors included")
	print("INTERIOR THEMES: ",count)

func snapshot(a, id, pos, tag):
	var w=a.world
	w.scenes.reset(); a.clear_ui(); a.dialog=""; a.visible=true
	w.current="MAP_"+id; w.events.refresh()
	a.position_world=w.walkable(pos*w.TILE,true); w.update_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.save_png("res://captures/interior-"+tag+".png")

func run():
	create_timer(100).timeout.connect(func(): push_error("Interiors timed out"); quit(2))
	var c=load("res://arena.tscn").instantiate()
	root.add_child(c)
	await process_frame
	c.set_process(false)
	c.campaign.writable=false
	c.frontend.layer.visible=false
	c.campaign.layer.visible=false
	c.selection_controls.visible=false
	var a=c.adventure
	a.loaded=true
	a.save_allowed=false
	a.data=a.INITIAL_DATA.duplicate(true)
	a.inventory.migrate()
	a.data.avatar=a.avatar.DEFAULT.duplicate(true)
	a.exploring=true
	var w=a.world
	w.enabled=true
	var render=DisplayServer.get_name()!="headless"
	w.view3d.enabled=render
	audit(c,w)
	if render:
		DirAccess.make_dir_recursive_absolute("res://captures")
		await snapshot(a,"CELADON_CITY_CONDOMINIUMS_2F",Vector2(5.5,10.5),"celadon")
		await snapshot(a,"SILPH_CO_2F",Vector2(29.5,4.5),"silph")
		await snapshot(a,"SILPH_CO_2F",Vector2(19.5,13.5),"office")
		await snapshot(a,"CELADON_CITY_DEPARTMENT_STORE_2F",Vector2(6.5,7.5),"store")
		await snapshot(a,"CELADON_CITY_GYM",Vector2(6.5,10.5),"garden")
		await snapshot(a,"SILPH_CO_11F",Vector2(9.5,10.5),"suite")
		await snapshot(a,"ROCKET_HIDEOUT_B1F",Vector2(13.5,13.5),"hideout")
		await snapshot(a,"CELADON_CITY_GAME_CORNER",Vector2(10.5,5.5),"game-corner")
		await snapshot(a,"CELADON_CITY_CONDOMINIUMS_ROOF",Vector2(10.5,8.5),"roof")
		await snapshot(a,"SAFFRON_CITY_GYM",Vector2(14.5,11.5),"pads")
		await snapshot(a,"CELADON_CITY_CONDOMINIUMS_ROOF_ROOM",Vector2(4.5,4.5),"roof-room")
	print("INTERIORS: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
