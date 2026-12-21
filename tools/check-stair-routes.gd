extends SceneTree
# Exercise the physical tile at the end of each rendered flight, in both directions.
func _initialize(): run.call_deferred()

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
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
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
	print("STAIR ROUTES: ",c.test_failures," / ",count," crossings")
	quit(0 if c.test_failures.is_empty() else 1)
