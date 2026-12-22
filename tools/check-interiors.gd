extends SceneTree
const Interiors=preload("res://kanto_interiors.gd")

func _initialize(): run.call_deferred()

func audit(c,w):
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
	var count=0
	var total=0
	var classified=0
	var exits=0
	var jambs=0
	var missed={}
	for id in w.maps:
		var meta=catalog[id]
		if meta.outdoor or meta.cave: continue
		total+=1
		var room=w.maps[id]
		var width=int(room.width)
		var events=w.events.catalog[id]
		var roles=Interiors.classify(id,room,meta,events,meta.stairs+meta.ladders)
		var reserved={}
		for i in meta.stairs+meta.ladders: reserved[int(i)]=true
		for display in meta.exhibits:
			for y in range(int(display[1]),int(display[1]+display[3])):
				for x in range(int(display[0]),int(display[0]+display[2])):
					reserved[y*width+x]=true
					c.check(not roles.has(y*width+x),"Exhibit footprint "+id)
		for i in roles:
			c.check((int(room.cells[i])&0xc00)!=0,"No decor on walkable floor "+id)
			c.check(not i in meta.stairs+meta.ladders,"Stairs stay clear "+id)
			c.check(int(events.behavior[i]) not in [0x67,0x69,0x83,0x97],"Preserve pads and terminals "+id)
		for warp in room.warps:
			reserved[int(warp.y)*width+int(warp.x)]=true
			c.check(not roles.has(int(warp.y)*width+int(warp.x)),"Preserve entrances "+id)
			if int(warp.y)!=int(room.height)-2 or int(events.behavior[int(warp.y)*width+int(warp.x)])!=0x65: continue
			exits+=1
			c.check(w.center_door(warp,id),"Marked doorway is active "+id)
			c.check((int(room.cells[(int(warp.y)-1)*width+int(warp.x)])&0xc00)==0,"Clear landing "+id)
			for dx in [-1,0,1]:
				var backing=(int(room.height)-1)*width+int(warp.x)+dx
				c.check((int(room.cells[backing])&0xc00)!=0,"Frame never covers walkable floor "+id)
			for other in room.warps:
				if other==warp or not w.same_exit(other,warp): continue
				jambs+=1
				c.check(not w.center_door(other,id),"No exit through frame "+id+" "+str(other.x))
		for patch in events.get("patches",{}).values():
			for edit in patch:
				reserved[int(edit.y)*width+int(edit.x)]=true
				c.check(not roles.has(int(edit.y)*width+int(edit.x)),"Keep story patches clear "+id)
		for i in room.cells.size():
			if meta.tiles[i] not in ["wall","furniture","table"] or reserved.has(i): continue
			var tile=int(room.cells[i])&1023
			if tile in [0x1a,0x1b,0x1c] or int(events.behavior[i]) in [0x67,0x69]: continue
			if i>=room.cells.size()-width and tile in [0x175,0x299,0x29b,0x28e]: continue
			if id=="MAP_VIRIDIAN_CITY_SCHOOL" and int(i/width) in [0,1,4,7]: continue
			if roles.has(i): classified+=1
			else: missed[id+":"+String.num_int64(tile,16)]=true
		if id=="MAP_FIVE_ISLAND_ROCKET_WAREHOUSE":
			c.check(not Interiors.Rooms.home(id) and roles.values().has("crate"),"Warehouse has distinct cargo and walls")
		if id=="MAP_CERULEAN_CITY_HOUSE3":
			c.check(roles.get(width+4)=="wall" and roles.get(width+6)=="wall","Wall behind the television")
		if id=="MAP_CINNABAR_ISLAND_POKEMON_LAB_ENTRANCE":
			c.check(roles.get(4*width+15)=="wall" and roles.get(5*width+12)=="wall","Connected laboratory hall")
		if id=="MAP_VIRIDIAN_CITY_POKEMON_CENTER_1F":
			c.check(roles.get(3*width+7)=="counter" and roles.get(width+1)=="plant","Clinic counter and plant")
		if id=="MAP_SSANNE_1F_ROOM1":
			c.check(roles.get(5*width+4)=="bed" and roles.get(6*width+4)=="bed_foot","Cabin bed without duplicate base")
		if id=="MAP_VERMILION_CITY_GYM": c.check(roles.values().count("bin")==15,"Fifteen puzzle bins")
		if id=="MAP_FUCHSIA_CITY_GYM": c.check(roles.values().has("maze"),"Fuchsia puzzle floor")
		if id=="MAP_VIRIDIAN_CITY_MART": c.check(roles.values().has("stock") and roles.values().has("counter"),"Shop stock and sales counter")
		if id=="MAP_PALLET_TOWN_PROFESSOR_OAKS_LAB":
			for x in range(8,11): c.check(roles.get(4*width+x)=="counter","Starter display")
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
	c.check(total>=256 and missed.is_empty(),"Missing room roles "+str(missed.keys().slice(0,12)))
	print("ROOM AUDIT: ",total," interiors / ",classified," assigned tiles / ",missed.size()," unresolved")
	print("INTERIOR THEMES: ",count)
	c.check(exits==150 and jambs>150,"All marked front doors and their side tiles")
	print("DOOR AUDIT: ",exits," front exits / ",jambs," inactive side tiles")

# Optional visual pass. Frame each whole room, including corners outside the
# normal follow camera. Each 4x8 contact sheet has a matching map index.
func overview(a):
	var w=a.world
	var view=w.view3d
	var sheet=Image.create(1152,1280,false,Image.FORMAT_RGB8)
	var maps=[]
	w.scenes.reset(); a.clear_ui(); a.visible=true; a.dialog=""
	await process_frame
	for id in w.maps:
		if view.catalog[id].outdoor or view.catalog[id].cave: continue
		w.current=id; w.events.refresh()
		var mid=Vector3(float(w.room().width)*.5,0,float(w.room().height)*.5)
		a.position_world=w.walkable(Vector2(mid.x,mid.z)*w.TILE,true)
		w.update_camera()
		await process_frame
		await process_frame
		view.set_process(false)
		view.camera.size=maxf(mid.x*1.10,mid.z*1.45)+1.4
		view.camera.position=mid+Vector3(0,46,44)
		view.camera.look_at(mid)
		await RenderingServer.frame_post_draw
		var image=view.viewport.get_texture().get_image()
		image.resize(286,158,Image.INTERPOLATE_BILINEAR)
		image.convert(Image.FORMAT_RGB8)
		var slot=maps.size()%32
		sheet.blit_rect(image,Rect2i(0,0,286,158),Vector2i((slot%4)*288,int(slot/4)*160))
		maps.append(id)
		if slot==31:
			sheet.save_png("res://captures/rooms-%02d.png"%int((maps.size()-1)/32))
			sheet.fill(Color.BLACK)
		view.set_process(true)
	if maps.size()%32!=0: sheet.save_png("res://captures/rooms-%02d.png"%int(maps.size()/32))
	a.c.check(maps.size()>=256,"Full map overview")
	var index_file=FileAccess.open("res://captures/rooms-index.txt",FileAccess.WRITE)
	index_file.store_string("\n".join(maps))
	print("ROOM VIEWS: ",maps.size())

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
	create_timer(240).timeout.connect(func(): push_error("Interiors timed out"); quit(2))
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
		await snapshot(a,"VIRIDIAN_CITY_POKEMON_CENTER_1F",Vector2(7.5,5.5),"clinic")
		await snapshot(a,"VIRIDIAN_CITY_MART",Vector2(5.5,4.5),"mart")
		await snapshot(a,"PALLET_TOWN_PROFESSOR_OAKS_LAB",Vector2(6.5,6.5),"lab")
		await snapshot(a,"CERULEAN_CITY_HOUSE1",Vector2(5.5,4.5),"house")
		await snapshot(a,"PALLET_TOWN_PLAYERS_HOUSE_1F",Vector2(6.5,5.5),"home")
		await snapshot(a,"CELADON_CITY_DEPARTMENT_STORE_1F",Vector2(6.5,11.5),"store-entrances")
		await snapshot(a,"VERMILION_CITY_GYM",Vector2(5.5,11.5),"vermilion")
		await snapshot(a,"SSANNE_1F_ROOM1",Vector2(3.5,4.5),"cabin")
		await snapshot(a,"CINNABAR_ISLAND_POKEMON_LAB_ENTRANCE",Vector2(14.5,7.5),"cinnabar")
		await snapshot(a,"POKEMON_LEAGUE_AGATHAS_ROOM",Vector2(6.5,8.5),"league")
		await snapshot(a,"PEWTER_CITY_MUSEUM_1F",Vector2(13.5,5.5),"museum")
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
		if "--rooms-overview" in OS.get_cmdline_user_args(): await overview(a)
	print("INTERIORS: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
