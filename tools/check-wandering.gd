extends SceneTree
var c
var a
var w
var wild
var render=false

func _initialize(): run.call_deferred()

func fixture(id: String, tile: Vector2i):
	w.scenes.reset(); a.clear_ui(); a.dialog=""; a.in_battle=false; a.exploring=true; a.visible=true
	a.data=a.INITIAL_DATA.duplicate(true); a.data.starter=7; a.data.rival=true
	a.data.party=[a.new_mon(7,15)]; a.inventory.migrate()
	c.selecting=true; c.paused=false; c.result=""
	c.frontend.layer.visible=false; c.campaign.layer.visible=false; c.selection_controls.visible=false
	w.enabled=true; w.current=id; w.events.refresh(); w.stepping=false; w.speaker=Vector2.INF
	a.position_world=wild.center(tile); w.update_camera()
	wild.reset(); wild.rng.seed=1234; w.scenes.random.seed=942

func populate(kind: String):
	for i in 90: wild.tick(.05)
	c.check(not wild.population.is_empty() and wild.population.size()<=5,"Bounded population in "+w.current)
	c.check(not a.in_battle,"No forced combat while stationary")
	var reserved={}
	for p in wild.population:
		c.check(p.kind==kind and p.kind==w.scenes.habitat_at(p.dest),"Stay in habitat")
		c.check(not w.blocked(p.pos) and not reserved.has(p.dest),"Avoid walls and other wilds")
		c.check(w.scenes.pool(kind).any(func(s):return int(s.id)==p.mon.id and p.mon.level>=s.min and p.mon.level<=s.max),"Legal species and level")
		reserved[p.dest]=true

func snap(key: String):
	if not render: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/wander-"+key+".png")

func arrange(tile: Vector2i):
	var p=wild.population[0]
	p.cell=tile; p.dest=tile; p.pos=wild.center(tile); p.wait=0.; p.retreated=false
	wild.population=[p]; wild.refill=30.
	return p

func run():
	create_timer(110).timeout.connect(func():push_error("Wandering test timeout"); quit(2))
	render=DisplayServer.get_name()!="headless"
	c=load("res://arena.tscn").instantiate(); root.add_child(c); await process_frame; c.set_process(false)
	a=c.adventure; a.loaded=true; a.save_allowed=false; c.campaign.writable=false
	w=a.world; wild=w.wander; w.view3d.enabled=render
	DirAccess.make_dir_recursive_absolute("res://captures")
	fixture("MAP_ROUTE1",Vector2i(14,11))
	populate("land_mons")
	await snap("route")
	wild.show_names=true
	await snap("names")
	wild.show_names=false
	if render: c.check(w.view3d.wild_nodes.size()==wild.population.size(),"Render every wild")
	var shop="PewterCity_Mart_EventScript_Clerk"
	c.check("fieldrepel" in a.inventory.stock(shop) and "repel" in a.inventory.stock(shop),"Mart sells both scents")
	a.inventory.shop_script=shop
	a.inventory.buy("fieldrepel",350); a.inventory.targets("fieldrepel"); a.dialog=""
	c.check(a.data.get("field_repel_steps",0)==100 and a.data.bag.fieldrepel==0,"Buy and use Repel")
	a.position_world=wild.center(Vector2i(14,8))
	var p=arrange(Vector2i(15,8))
	for i in 130: wild.tick(.05)
	c.check(p.cell==Vector2i(16,8) and p.dest==p.cell and p.retreated,"One retreat, then wait")
	c.check(a.extras.valid(JSON.parse_string(JSON.stringify(a.data))),"Repel round trip")
	w.step_target=wild.center(Vector2i(15,8)); w.stepping=true
	for i in 5:
		if w.stepping: w.tick(.05)
	c.check(not a.in_battle and a.data.field_repel_steps==99,"No fight beside Repelled wild")
	p.mon.shiny=true
	w.step_target=p.pos; w.stepping=true
	for i in 5:
		if w.stepping: w.tick(.05)
	c.check(a.in_battle and c.enemy.data.id==p.mon.id and c.enemy.data.level==p.mon.level and c.enemy.data.shiny and c.enemy.data.ivs==p.mon.ivs,"Player-initiated encounter preserves identity")
	c.check(wild.population.is_empty() and a.data.field_repel_steps==98,"Contact consumes only selected wild")
	c.countdown=0; c.player.action_lock=0; c.player.charge_left=0
	a.flee()
	c.check(not a.in_battle and not wild.contact(),"Flee cannot immediately retrigger")
	a.dialog=""; a.data.bag.repel=1; a.extras.targets("repel"); a.dialog=""
	c.check(a.data.repel_steps==100 and a.data.field_repel_steps==0 and w.scenes.horde_eligible(),"Lure replaces Repel and keeps grass hordes")
	wild.refill=0.; populate("land_mons")
	p=arrange(Vector2i(11,8))
	for i in 360: wild.tick(.05)
	c.check(p.pos.distance_to(a.position_world)>=2*w.TILE and p.pos.distance_to(a.position_world)<5*w.TILE and not a.in_battle,"Lure approaches without contact")
	# Force a successful horde roll using the encounter RNG without changing the game rate.
	var roll_state=w.scenes.random.state
	while w.scenes.random.randf()>=.2: roll_state=w.scenes.random.state
	w.scenes.random.state=roll_state
	a.position_world=p.pos; a.data.repel_steps=1; w.step_target=p.pos; w.stepping=true; w.advance_step(.05)
	c.check(c.horde.active(c) and c.enemy_party[0].ivs==p.mon.ivs and a.data.repel_steps==0,"Last Lure step keeps the selected lead and four horde allies")
	fixture("MAP_MT_MOON_1F",Vector2i(8,9))
	populate("land_mons")
	await snap("cave")
	c.check(not w.scenes.horde_eligible(),"No cave hordes")
	p=arrange(Vector2i(9,9)); a.position_world=p.pos
	c.check(wild.contact() and a.in_battle and c.enemy.data.id==p.mon.id,"Cave contact starts a battle")
	fixture("MAP_ROUTE19",Vector2i(12,21))
	wild.tick(.05)
	c.check(wild.population.is_empty(),"No water spawns before Surf")
	a.Finale.state(a).soul=true; a.Finale.state(a).surf=true; a.data.party[0].moves=["surf"]
	populate("water_mons")
	await snap("surf")
	p=arrange(Vector2i(13,21)); a.position_world=p.pos
	c.check(wild.contact() and a.in_battle and c.enemy.data.id==p.mon.id,"Surf contact starts a battle")
	fixture("MAP_SAFARI_ZONE_CENTER",Vector2i(14,9))
	a.services.state().safari=true; a.services.state().safari_steps=120; a.services.state().safari_balls=20
	populate("land_mons")
	p=arrange(Vector2i(15,9)); a.position_world=p.pos
	c.check(wild.contact() and not a.in_battle and a.services.safari_mon.ivs==p.mon.ivs,"Safari contact uses same individual")
	fixture("MAP_VIRIDIAN_CITY_POKEMON_CENTER_1F",Vector2i(7,4))
	w.heading=Vector2.UP; wild.tick(.1)
	c.check(wild.population.is_empty(),"No wilds in Center")
	await snap("before")
	w.interact()
	c.check(w.conversation_target().is_finite(),"Nurse conversation focuses both actors")
	if render:
		await create_timer(.76).timeout
		await snap("dialogue")
		c.check(w.view3d.camera.size<w.view3d.default_size*.85,"Camera zooms in")
	a.advance_dialogue(); w.tick(.01)
	if render:
		await create_timer(.82).timeout
		c.check(absf(w.view3d.camera.size-w.view3d.default_size)<.08,"Camera eases back")
	c.check(not w.conversation_target().is_finite(),"No stale speaker")
	w.view3d.enabled=false
	w.interact(); w.tick(.55)
	c.check(w.flat_zoom>1.18,"Classic camera follows conversations too")
	a.advance_dialogue(); w.tick(.9)
	c.check(absf(w.flat_zoom-1.)<.01,"Classic camera returns after dialogue")
	print("WANDERING CHECK: ",c.test_failures)
	quit(0 if c.test_failures.is_empty() else 1)
