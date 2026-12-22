extends SceneTree

func _initialize(): run.call_deferred()

func snapshot(c,name):
	if DisplayServer.get_name()=="headless": return
	c.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://captures")
	root.get_texture().get_image().save_png("res://captures/grove-"+name+".png")

func run():
	var c=load("res://arena.tscn").instantiate()
	root.add_child(c)
	await process_frame
	c.set_process(false)
	c.adventure.save_allowed=false
	c.campaign.writable=false
	c.frontend.show_title()
	await snapshot(c,"title")
	c.frontend.show_modes()
	await snapshot(c,"modes")
	c.frontend.layer.visible=false
	c.selection_controls.visible=false
	c.pick(25,9)
	var w=c.adventure.world
	w.enabled=true
	c.adventure.position_world=Vector2(.5,.5)*w.TILE
	for spec in [["MAP_VIRIDIAN_FOREST",6],["MAP_CERULEAN_CAVE_2F",0],["MAP_VIRIDIAN_CITY",7],["MAP_ROUTE1",2],["MAP_SEAFOAM_ISLANDS_B1F",5]]:
		w.current=spec[0]
		c.check(c.fields.adventure_field(c.adventure,"wild")==spec[1],"Battle biome "+spec[0])
	c.check(c.fields.adventure_field(c.adventure,"wild",true)==9,"Fishing in cave from land")
	w.current="MAP_SEAFOAM_ISLANDS_B3F"
	c.adventure.position_world=Vector2(15.5,5.5)*w.TILE
	c.check(c.fields.adventure_field(c.adventure,"wild")==9,"Cave surf")
	w.current="MAP_ROUTE19"
	c.adventure.position_world=Vector2(.5,9.5)*w.TILE
	c.check(c.fields.adventure_field(c.adventure,"wild")==4,"Sea surf")
	w.current="MAP_ROUTE1"
	c.adventure.position_world=Vector2(.5,.5)*w.TILE
	c.adventure.field.riding=true
	c.check(c.fields.adventure_field(c.adventure,"wild")==2,"Bike stays on land")
	c.adventure.field.riding=false
	w.enabled=false
	for id in 10:
		c.fields.reset(c,id)
		c.check(c.rocks.all(func(o):return o.has("tree")== (id==6)),"Cover type "+str(id))
		c.arena_overview=true
		await snapshot(c,"overview-"+str(id))
		c.arena_overview=false
		if id in [2,4,6,7]: await snapshot(c,"battle-"+str(id))
	c.fields.reset(c,6)
	c.check(c.rocks.size()==6,"Six trunks")
	var oak=c.rocks[4]
	c.player.pos=oak.pos-Vector2(70,0)
	c.move_fighter(c.player,Vector2(45,0))
	c.check(is_equal_approx(c.player.pos.distance_to(oak.pos),46.),"Trunk blocks movement")
	c.player.pos=oak.pos-Vector2(0,84)
	await snapshot(c,"behind")
	c.player.pos=oak.pos-Vector2(120,0)
	c.enemy.pos=oak.pos+Vector2(105,0)
	var health=c.enemy.hp
	for damage in [20,36]:
		c.projectile(c.player.pos,Vector2.RIGHT,800,damage,6,true,Color.WHITE)
		for i in 20: c.update_projectiles(1./60.)
		c.check(c.shots.is_empty() and c.enemy.hp==health,"Tree absorbs shot")
		if damage==20: c.check(oak.hp==35,"Cover takes damage once")
	c.check(oak.hp<=0 and c.particles.any(func(p):return p.get("shape","")=="leaf"),"Tree breaks into leaves")
	c.update_effects(.25)
	await snapshot(c,"stump")
	c.move_fighter(c.player,Vector2(120,0))
	c.check(c.player.pos==oak.pos,"Broken tree leaves path open")
	c.fields.reset(c,6)
	c.check(c.rocks.all(func(o):return o.hp==55),"Trees reset")
	c.player.pos=oak.pos-Vector2(120,0)
	c.projectile(c.player.pos,Vector2.RIGHT,2400,20,6,true,Color.WHITE)
	c.update_projectiles(.09)
	c.check(c.rocks[4].hp==35 and c.enemy.hp==health,"Fast shot hits cover before the opponent")
	c.enemy.pos=oak.pos-Vector2(55,0)
	c.projectile(c.player.pos,Vector2.RIGHT,2400,20,6,true,Color.WHITE)
	c.update_projectiles(.09)
	c.check(c.rocks[4].hp==35 and c.enemy.hp<health,"Opponent in front of cover gets hit first")
	c.player.action_lock=.6
	await snapshot(c,"cooldown")
	c.enemy.pos=oak.pos+Vector2(105,0)
	c.enemy.inv=0
	var remaining=c.enemy.hp
	c.skills.launch(c,c.player,c.enemy,{"id":"icebeam","type":"Ice","damage":12.,"category":"Special"},Vector2.RIGHT,true)
	for i in 45: c.update_projectiles(1./60.)
	c.check(c.rocks[4].hp==23 and c.enemy.hp<remaining,"Beam hits tree only once and reaches target behind it")
	await snapshot(c,"beam")
	print("FIELD SCENERY: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
