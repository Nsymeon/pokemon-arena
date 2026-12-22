extends SceneTree
const Stairs=preload("res://kanto_stairs.gd")
const Kit=preload("res://kanto_model_kit.gd")
# Exercise the physical tile at the end of each rendered flight, in both directions.
func _initialize(): run.call_deferred()

func audit(c, w, catalog):
	var paths={}
	var stair_count=0; var ladder_count=0; var down_count=0; var singles=0
	for id in w.maps:
		paths[id]=Stairs.routes(id,w.maps[id],w.events.catalog[id],true)
	for id in w.maps:
		var room=w.maps[id]; var routes=paths[id]; var meta=catalog[id]
		if routes.is_empty() and meta.flights.is_empty() and meta.ladders.is_empty(): continue
		var kit=Kit.new(); var seen={}; var holes=[]
		for f in Stairs.flights(meta,routes,id):
			var cell=Vector2i(f[0],f[1])
			c.check(not seen.has(cell) and not routes[cell].ladder,"Unique stair anchor "+id)
			seen[cell]=true; stair_count+=1
			var span=int(f[3])
			if span==1: singles+=1
			var bounds=Rect2(cell.x+mini(0,int(f[2])*(span-1)),cell.y,span,1)
			kit.batches.clear()
			var cut=kit.staircase(Vector3(f[0],0,f[1]),f[2],f[3],f[4],routes[cell].down,"HOUSE" in id,"POKEMON_CENTER" in id)
			# Check actual geometry, including the angled rails, not just the input dimensions.
			for batch in kit.batches.values():
				for pose in batch:
					var box=pose*AABB(-Vector3.ONE*.5,Vector3.ONE)
					var footprint=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
					c.check(bounds.encloses(footprint),"Stair inside its tiles "+id+" "+str(cell))
			for other in routes:
				if other!=cell and cell.distance_to(other)<=5:
					c.check(span==1,"Compact neighboring stairs "+id)
			c.check(cut.has_area()==routes[cell].down,"Only downward stairs cut the floor "+id)
			if cut.has_area():
				c.check(bounds.encloses(cut),"Recess inside staircase "+id)
				holes.append(cut)
		for value in meta.ladders:
			var i=int(value); var cell=Vector2i(i%int(room.width),int(i/int(room.width)))
			c.check(not seen.has(cell) and routes[cell].ladder,"Unique ladder anchor "+id)
			seen[cell]=true; ladder_count+=1
			var cut=kit.ladder(Vector3(cell.x+.5,0,cell.y+.5),routes[cell].down)
			c.check(cut.has_area()==routes[cell].down,"Only downward ladders cut the floor "+id)
			if cut.has_area(): holes.append(cut)
		c.check(seen.size()==routes.size(),"One model per stair or ladder "+id)
		for door in room.warps:
			var cell=Vector2i(door.x,door.y)
			if not routes.has(cell): continue
			var route=routes[cell]
			c.check(w.center_door(door,id),"The rendered entrance is active "+id)
			var back=w.maps[route.dest].warps[int(door.dest_warp_id)]
			var other=paths[route.dest].get(Vector2i(back.x,back.y),{})
			if route.dest not in ["MAP_ROUTE4","MAP_ROUTE10"]:
				c.check(other.get("dest")==id and other.down!=route.down,"Opposite direction on the return trip "+id)
			var contains=holes.any(func(rect):return rect.has_point(Vector2(cell)+Vector2(.5,.5)))
			c.check(contains==route.down,"Opening matches its entrance "+id)
		if holes.is_empty(): continue
		down_count+=holes.size()
		var size=Vector2(room.width,room.height); var expected=size.x*size.y
		for hole in holes:
			c.check(Rect2(Vector2.ZERO,size).encloses(hole),"Cut stays in map "+id)
			expected-=hole.get_area()
		var mesh=Stairs.floor_mesh(kit,size,holes,"a9a18e")
		var vertices=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var area=0.
		for index in range(0,vertices.size(),3):
			var cross=(vertices[index+1]-vertices[index]).cross(vertices[index+2]-vertices[index])
			c.check(cross.y<0,"Floor triangles face up "+id)
			area+=cross.length()*.5
		c.check(absf(area-expected)<.01,"No missing floor or overlapping cuts "+id)
	c.check(stair_count==162 and ladder_count==142 and down_count==151,"All floor changes present")
	c.check(singles==158,"Only home and museum floors use a second tile")
	print("STAIR AUDIT: ",stair_count," stairs / ",ladder_count," ladders / ",down_count," openings")

func check_landings(c,w,catalog):
	var a=c.adventure
	var rendering=w.view3d.enabled
	var previous=w.current
	w.view3d.enabled=true
	var checked=0
	for id in catalog:
		var meta=catalog[id]
		if not meta.flights.any(func(f):return f[3]>1.): continue
		w.current=id
		w.events.refresh()
		var room=w.maps[id]
		# Check the reserved tiles immediately outside the modeled stair run.
		# The back wall and the tunnel perimeter remain solid.
		for f in meta.flights:
			if f[3]<=1.: continue
			var start=Vector2i(f[0],f[1])
			for value in meta.stairs:
				var cell=Vector2i(int(value)%int(room.width),int(value)/int(room.width))
				var along=(cell.x-start.x)*int(f[2])
				if cell.y<2 or along<1 or along>=roundi(f[3]): continue
				var floor_tile=(Vector2(cell)+Vector2.ONE*.5)*w.TILE
				var off_stair=cell.y!=start.y or along>=2 or f[3]<2
				if off_stair:
					c.check(not w.terrain_blocked(floor_tile),"Clear landing "+id+" "+str(cell))
					if int(room.cells[int(value)])&0xc00: checked+=1
				else:
					c.check(w.terrain_blocked(floor_tile),"Solid stair body "+id+" "+str(cell))
	c.check(checked==60,"All old and newly exposed stair margins covered")
	for spec in [["MAP_PEWTER_CITY_MUSEUM_1F",10,6,1],["MAP_PEWTER_CITY_MUSEUM_2F",9,6,-1],
		["MAP_PALLET_TOWN_PLAYERS_HOUSE_2F",7,3,1],["MAP_VIRIDIAN_CITY_POKEMON_CENTER_2F",0,5,0]]:
		w.current=spec[0]; w.scenes.reset(); w.events.refresh()
		w.stepping=false; w.warp_latch=""
		a.position_world=Vector2(spec[1]+.5,spec[2]+.5)*w.TILE
		var dest=a.position_world+(Vector2.DOWN if spec[3]==0 else Vector2(spec[3],0))*w.TILE
		c.check(w.click_destination_allowed(dest),"Clickable landing "+spec[0])
		c.click_destination=dest; c.click_move=true
		for frame in 5: w.tick(.05)
		c.check(a.position_world==dest and w.current==spec[0],"Move onto landing "+spec[0])
		c.click_move=false
		w.view3d.enabled=false
		c.check(w.terrain_blocked(dest),"Classic stair drawing stays solid "+spec[0])
		w.view3d.enabled=true
	w.current="MAP_PEWTER_CITY_MUSEUM_1F"
	w.events.refresh()
	a.position_world=Vector2(10.5,6.5)*w.TILE
	for step in [[KEY_D,11.5,6.5],[KEY_S,11.5,7.5],[KEY_D,12.5,7.5],
		[KEY_A,11.5,7.5],[KEY_S,11.5,8.5],[KEY_A,10.5,8.5],[KEY_A,10.5,8.5]]:
		var code=step[0]
		var event=InputEventKey.new()
		event.keycode=code; event.physical_keycode=code; event.pressed=true
		Input.parse_input_event(event)
		await process_frame
		for frame in 4: w.tick(.05)
		var released=event.duplicate()
		released.pressed=false
		Input.parse_input_event(released)
		await process_frame
		var target=Vector2(step[1],step[2])*w.TILE
		c.check(a.position_world==target,"Museum keyboard step "+str(code))
	w.current=previous; w.events.refresh()
	w.view3d.enabled=rendering
	print("STAIR MARGINS: ",checked)

func check_close_pairs(c,w,catalog):
	var a=c.adventure
	var count=0
	for id in catalog:
		var flights=catalog[id].flights
		if flights.size()<2: continue
		for f in flights:
			var cell=Vector2i(f[0],f[1])
			if not flights.any(func(other):
				var distance=cell.distance_to(Vector2i(other[0],other[1]))
				return distance>0 and distance<=5): continue
			w.current=id; w.scenes.reset(); w.events.refresh()
			a.clear_ui(); a.dialog=""; w.warp_latch=""
			var dest=w.stair_routes(id)[cell].dest
			a.position_world=Vector2(f[0],f[1])*w.TILE
			c.check(not w.blocked(a.position_world),"Accessible paired stair "+id+" "+str(cell))
			c.check(w.try_warp() and w.current==dest,"Correct paired stair "+id+" "+str(cell))
			c.check(not w.blocked(a.position_world),"Open arrival from "+id+" "+str(cell))
			count+=1
	c.check(count==24,"All nearby stair routes exercised")
	print("CLOSE STAIR CROSSINGS: ",count)

func snapshot(a, id, pos, name):
	var w=a.world
	w.scenes.reset(); a.clear_ui(); a.dialog=""; a.visible=true
	w.current=id; w.events.refresh()
	a.position_world=w.walkable(pos*w.TILE,true); w.update_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/stair-hud-"+name+".png")

func run():
	create_timer(90).timeout.connect(func(): push_error("Stair test timed out"); quit(2))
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
	# Exercise modern movement in CI without building a dummy GPU viewport.
	w.view3d.set_process(render)
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
	audit(c,w,catalog)
	await check_landings(c,w,catalog)
	check_close_pairs(c,w,catalog)
	DirAccess.make_dir_recursive_absolute("res://captures")
	var count=0
	for building in ["PALLET_TOWN_PLAYERS_HOUSE","VIRIDIAN_CITY_POKEMON_CENTER","PEWTER_CITY_MUSEUM"]:
		for floor_index in [1,2]:
			var id="MAP_"+building+"_"+str(floor_index)+"F"
			var dest="MAP_"+building+"_"+str(3-floor_index)+"F"
			w.scenes.reset()
			a.clear_ui()
			a.dialog=""
			w.current=id
			w.events.refresh()
			var flight=catalog[id].flights[0]
			var tile=Vector2(flight[0],flight[1])*w.TILE
			a.position_world=w.walkable(tile+Vector2(-flight[2]*2,0)*w.TILE)
			if render:
				for i in 6: await process_frame
				await RenderingServer.frame_post_draw
				w.view3d.viewport.get_texture().get_image().save_png("res://captures/stair-"+id+".png")
			a.position_world=tile
			w.warp_latch=""
			c.check(w.try_warp() and w.current==dest,"Stair landing opens the matching floor: "+id)
			c.check(not w.blocked(a.position_world),"Free arrival after using stairs: "+id)
			count+=1
	if render:
		w.scenes.reset()
		w.current="MAP_CERULEAN_CITY"
		w.events.refresh()
		a.position_world=Vector2(23.5,6.5)*w.TILE
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		w.view3d.viewport.get_texture().get_image().save_png("res://captures/stair-cerulean.png")
		await snapshot(a,"MAP_PALLET_TOWN_PLAYERS_HOUSE_2F",Vector2(7.5,4.5),"home")
		await snapshot(a,"MAP_PEWTER_CITY_MUSEUM_1F",Vector2(11.5,6.5),"museum-1f")
		await snapshot(a,"MAP_PEWTER_CITY_MUSEUM_2F",Vector2(8.5,6.5),"museum-2f")
		await snapshot(a,"MAP_VIRIDIAN_CITY_POKEMON_CENTER_2F",Vector2(3.5,6.5),"center")
		await snapshot(a,"MAP_SILPH_CO_2F",Vector2(29.5,4.5),"silph")
		await snapshot(a,"MAP_CELADON_CITY_CONDOMINIUMS_2F",Vector2(12.5,5.5),"celadon")
		await snapshot(a,"MAP_MT_MOON_1F",Vector2(7.5,8.5),"cave")
		await snapshot(a,"MAP_MT_MOON_B1F",Vector2(4.5,4.5),"climb")
		await snapshot(a,Stairs.HIDEOUT,Vector2(13.5,2.5),"hidden")
		c.check(w.view3d.terrain.get_meta("stair_count")==0,"Secret stair starts hidden")
	c.check(w.stair_routes(Stairs.HIDEOUT).is_empty(),"No marker for hidden passage")
	w.events.finish("poster")
	c.check(w.stair_routes(Stairs.HIDEOUT).size()==1,"Poster reveals one stair")
	if render:
		await snapshot(a,Stairs.HIDEOUT,Vector2(13.5,2.5),"revealed")
		c.check(w.view3d.terrain.get_meta("stair_count")==1,"One unlocked flight replaces flat patch")
	print("STAIR ROUTES: ",c.test_failures," / ",count," crossings")
	quit(0 if c.test_failures.is_empty() else 1)
