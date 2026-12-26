extends Node
signal stream_step
# The 3D scene is a view of kanto_world; all authoritative state stays in 2D tiles.
const Kit=preload("res://kanto_model_kit.gd")
const Stairs=preload("res://kanto_stairs.gd")
const Interiors=preload("res://kanto_interiors.gd")
const GROUND_Y=0.005
const CUTAWAY_RIM_TOP=0.08
const BASE_TOP=-0.03
var w
var a
var viewport: SubViewport
var camera: Camera3D
var stage: Node3D
var terrain: Node3D
var people: Node3D
var props: Node3D
var kit=Kit.new()
var catalog: Dictionary={}
var loaded=""
var patch_key=""
var props_key=""
var actors={}
var labels=[]
var wild_nodes={}
var default_size=14.
var age=0.0
var character_pose=preload("res://kanto_character_models.gd").new()
var dialogue_view=preload("res://kanto_dialogue_view.gd").new()
var scenery=preload("res://kanto_scenery.gd").new()
var map_cache={}
var neighbors=[]
var keep_focus=false
var preloading=false
var max_stream_slice_us=0
var image_thread: Thread
var closing=false

func load_ground(path: String) -> Image:
	var pixels=Image.load_from_file(path); pixels.generate_mipmaps(); return pixels

func _exit_tree():
	closing=true; stream_step.emit()
	if image_thread!=null and image_thread.is_started(): image_thread.wait_to_finish()

func connection_offset(from_id: String, link: Dictionary) -> Vector3:
	var source=w.maps[from_id]; var target=w.maps[link.map]; var offset=float(link.offset)
	match link.direction:
		"up": return Vector3(offset,0,-float(target.height))
		"down": return Vector3(offset,0,float(source.height))
		"left": return Vector3(-float(target.width),0,offset)
		"right": return Vector3(float(source.width),0,offset)
	return Vector3.ZERO

func rebase(from_id: String, link: Dictionary):
	if not viewport: return
	var offset=connection_offset(from_id,link)
	focus-=offset; camera.position-=offset; keep_focus=true

func preload_neighbor():
	if closing or preloading or neighbors.is_empty(): return
	preloading=true
	var next=neighbors.pop_front()
	# A cold start directly on a border exposes the neighbour in the camera.
	# Give just that visible map a larger slice before the player crosses.
	var at_edge=next.get("distance",INF)<=4.0
	if not map_cache.has(next.id): await build_terrain(next.id,true,6000 if at_edge else 2500)
	if closing: preloading=false; return
	if is_instance_valid(map_cache.get(next.id)):
		scenery.ready_map(next.id)
		var wanted=w.room().connections.filter(func(link):return link.map==next.id)
		if loaded==next.id: map_cache[next.id].position=Vector3.ZERO; map_cache[next.id].visible=true
		elif not wanted.is_empty(): map_cache[next.id].position=connection_offset(loaded,wanted[0]); map_cache[next.id].visible=true
	preloading=false

func queue_nearby_doors():
	# Gatehouses, forests and indoor warps have no map connections. Start their
	# hidden scene while the player is still walking towards the entrance.
	var candidates=w.room().warps.filter(func(door):return catalog.has(door.dest_map) and door.dest_map!=loaded and not map_cache.has(door.dest_map))
	candidates.sort_custom(func(left,right):return w.events.point(left).distance_squared_to(a.position_world)<w.events.point(right).distance_squared_to(a.position_world))
	for door in candidates:
		if w.events.point(door).distance_to(a.position_world)>w.TILE*6: break
		if neighbors.any(func(job):return job.id==door.dest_map): continue
		neighbors.append({"id":str(door.dest_map)})
		if neighbors.size()>=6: break

var refresh_clock=0.0
var active=false
var enabled=true
var map_build_ms=0
var focus=Vector3.ZERO
var sun: DirectionalLight3D
var environment: Environment

func install(world):
	w=world; a=w.a
	name="Kanto3D"
	a.add_child(self)
	var settings=ConfigFile.new()
	if settings.load("user://world-graphics.cfg")==OK: enabled=bool(settings.get_value("graphics","modern",true))
	# Load lazily: battles/menu and the headless gameplay suite do not build a world.
	set_process(true)

func initialize():
	catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/world-3d.json"))
	viewport=SubViewport.new(); viewport.size=Vector2i(a.MAP_VIEW.size)
	viewport.own_world_3d=true; viewport.transparent_bg=false
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	stage=Node3D.new(); viewport.add_child(stage)
	camera=Camera3D.new(); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=16; camera.far=180; camera.current=true; stage.add_child(camera)
	var world_environment=WorldEnvironment.new(); var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("a7c6bd")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("dce8f0"); env.ambient_light_energy=.42
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	world_environment.environment=env; environment=env; stage.add_child(world_environment)
	sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-65,-28,0); sun.light_color=Color("fff8eb"); sun.light_energy=.58
	sun.shadow_enabled=true; sun.directional_shadow_max_distance=65; sun.shadow_bias=.035; sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	stage.add_child(sun)
	people=Node3D.new(); stage.add_child(people)
	props=Node3D.new(); stage.add_child(props)

func _process(dt):
	stream_step.emit()
	active=enabled and a.exploring and w.enabled and not a.in_battle and not a.c.frontend.layer.visible
	if not active:
		if viewport: viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	if not viewport: initialize()
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	age+=dt
	var patches=JSON.stringify(w.events.patches)
	if loaded!=w.current or patches!=patch_key:
		build(); patch_key=patches
	elif not neighbors.is_empty(): preload_neighbor()
	var target=Vector3(a.position_world.x/w.TILE,0,a.position_world.y/w.TILE)
	kit.update_player(target)
	scenery.follow(target)
	refresh_clock-=dt
	if refresh_clock<=0:
		refresh_clock=.12; sync_actors(); sync_props(); queue_nearby_doors()
	sync_wild()
	if actors.has("player"):
		move_actor(actors.player,a.position_world,w.heading,w.stepping or w.events.spin!=Vector2.ZERO)
		if w.jumping: actors.player.position.y=sin(clampf(a.position_world.distance_to(w.jump_start)/(2*w.TILE),0,1)*PI)*.65
	if w.scenes.active:
		var scene_key=str(w.scenes.actor.get("key",""))
		for key in actors:
			if key=="player" or scene_key=="" or not str(key).begins_with(scene_key): continue
			if w.scenes.positions.has(scene_key): move_actor(actors[key],w.scenes.positions[scene_key],w.scenes.actor.get("look",Vector2.DOWN),w.scenes.actor.get("walking",false))
	dialogue_view.update(self,target,dt)
	if catalog[loaded].cave:
		var player=target+dialogue_view.framing_offset
		var other=actors[dialogue_view.partner].position if dialogue_view.partner!="" else player
		var direction=Vector2(sin(dialogue_view.yaw),cos(dialogue_view.yaw))
		for key in ["cave_wall","cave_roof"]:
			if not kit.materials.has(key): continue
			var mat=kit.materials[key]
			mat.set_shader_parameter("player",Vector2(player.x,player.z))
			mat.set_shader_parameter("observer",Vector2(other.x,other.z))
			mat.set_shader_parameter("toward_camera",direction)
	a.queue_redraw()

func build():
	var started=Time.get_ticks_msec()
	var patch_changed=map_cache.has(w.current) and map_cache[w.current].get_meta("patches","{}")!=JSON.stringify(w.events.patches)
	if patch_changed and map_cache.has(w.current):
		map_cache[w.current].set_meta("cancelled",true); map_cache[w.current].queue_free(); map_cache.erase(w.current)
	for node in people.get_children(): node.free()
	wild_nodes.clear()
	actors.clear(); loaded=w.current; props_key=""; labels.clear()
	var meta=catalog[loaded]; var outside=bool(meta.outdoor); var cave=bool(meta.cave)
	sun.light_energy=.65 if outside else .42
	environment.ambient_light_energy=.31 if outside else .43
	environment.background_color=Color("a2bca3") if outside else Color("37474b")
	default_size=(12. if outside or cave else clampf(w.room().height*.69,9.5,13.8))*a.MAP_VIEW.size.y/700.
	scenery.reset(self)
	dialogue_view.reset()
	if cave: dialogue_view.pitch=dialogue_view.CAVE_PITCH
	camera.size=default_size
	for node in map_cache.values(): node.visible=false
	if not map_cache.has(loaded): build_terrain(loaded); map_cache[loaded]=terrain
	terrain=map_cache[loaded]; terrain.position=Vector3.ZERO; terrain.visible=true
	neighbors.clear()
	var wanted=[loaded]
	if outside:
		for link in w.room().connections:
			if not catalog.has(link.map) or not catalog[link.map].outdoor: continue
			wanted.append(link.map)
			var offset=connection_offset(loaded,link)
			if map_cache.has(link.map) and map_cache[link.map].get_meta("ready",false):
				map_cache[link.map].position=offset; map_cache[link.map].visible=true
			else:
				scenery.preview(self,link.map,offset)
				var pos=a.position_world/w.TILE-Vector2(offset.x,offset.z)
				var adjacent=w.maps[link.map]
				var distance=pos.distance_squared_to(pos.clamp(Vector2.ZERO,Vector2(adjacent.width,adjacent.height)))
				neighbors.append({"id":link.map,"offset":offset,"distance":distance})
		neighbors.sort_custom(func(l,r):return l.distance<r.distance)
	for id in map_cache.keys():
		if id not in wanted and map_cache.size()>7 and map_cache[id].get_meta("ready",false): map_cache[id].queue_free(); map_cache.erase(id)
	if not keep_focus: focus=Vector3(a.position_world.x/w.TILE,0,a.position_world.y/w.TILE-1.4)
	keep_focus=false
	sync_actors(); sync_props()
	map_build_ms=Time.get_ticks_msec()-started

# Retain a visible stone boundary on the near side of a passage. Keep a
# lower lip at ladders and exits even when the player is still far away.
static func cave_height(meta,events,index:int,width:int) -> float:
	if index<width: return 1.
	var behind=index-width
	if int(events.behavior[behind]) in [0x61,0x65]: return .12
	if meta.tiles[behind] not in ["cliff","void"]: return .52
	return 1.

func build_terrain(map_id: String, cooperative: bool=false, slice_us: int=2500):
	# Each pending map owns its stamp list. It can yield between small chunks
	# without mixing geometry with live actors, props or another map build.
	var kit=Kit.new(); kit.meshes=self.kit.meshes; kit.materials=self.kit.materials; kit.art=self.kit.art
	var terrain=Node3D.new(); terrain.visible=not cooperative; stage.add_child(terrain)
	map_cache[map_id]=terrain
	if not cooperative: self.terrain=terrain
	var slice_started=Time.get_ticks_usec()
	terrain.set_meta("patches",JSON.stringify(w.events.patches) if map_id==w.current else "{}")
	var loaded=map_id
	var room=w.maps[map_id]; var meta=catalog[map_id]; var width=int(room.width); var height=int(room.height)
	var outside=bool(meta.outdoor); var cave=bool(meta.cave)
	var stairs=meta.get("stairs",[]).map(func(index):return int(index))
	var ladders=meta.get("ladders",[]).map(func(index):return int(index))
	var home=not outside and not cave and Interiors.Rooms.home(loaded)
	var routes=w.stair_routes(loaded)
	var flights=Stairs.flights(meta,routes,loaded)
	var stair_sills={}
	var openings=[]
	for flight in flights:
		var entry=Vector2i(flight[0],flight[1])
		var down=routes[entry].down
		var hole=kit.staircase(Vector3(flight[0],0,flight[1]),flight[2],flight[3],flight[4],down,home,"POKEMON_CENTER" in loaded)
		if hole.has_area(): openings.append(hole)
		stairs.append(entry.y*width+entry.x)
		# Solid alcove tiles beside a single entrance stay part of the wall.
		# Never replace these with furniture or leave an invisible obstacle.
		if not outside and not cave and flight[3]==1 and routes[entry].has("side"):
			for offset in [1,2]:
				var index=entry.y*width+entry.x+int(flight[2])*offset
				stairs.append(index)
				stair_sills[index]="sill"
		if loaded==Stairs.HIDEOUT:
			# Preserve the blocked front wall, but keep the stairwell in view.
			for offset in 3: stairs.append((entry.y+1)*width+entry.x+offset)
			var sill=Vector3(entry.x+1.5,0,entry.y+1.5)
			kit.stamp("box",sill+Vector3.UP*.055,Vector3(3,.11,.93),"635574")
			kit.stamp("softbox",sill+Vector3.UP*.13,Vector3(3,.055,.94),"9688a0")
			kit.stamp("box",sill+Vector3(0,.15,-.4),Vector3(2.94,.035,.045),"d9ab71")
	for i in ladders:
		var cell=Vector2i(i%width,int(i/width))
		if not routes.has(cell): continue
		var alcove=cell.y>0 and cell.x>0 and cell.x<width-1 and meta.tiles[i-width]=="cliff" and meta.tiles[i-1]=="cliff" and meta.tiles[i+1]=="cliff"
		var hole=kit.ladder(Vector3(cell.x+.5,0,cell.y+.5),routes[cell].down,alcove)
		if hole.has_area(): openings.append(hole)
	if cave:
		for door in room.warps:
			if int(w.events.catalog[loaded].behavior[int(door.y)*width+int(door.x)])==0x65:
				kit.cave_threshold(Vector3(door.x+.5,0,door.y+.5))
	terrain.set_meta("stair_count",flights.size())
	terrain.set_meta("openings",openings)
	var base="6e9867" if outside else "6f7569" if cave else "a9a18e"
	var extent=Vector2(width,height)
	var flooring=Stairs.floor_mesh(kit,extent,openings,base)
	# A low landscape apron hides empty space along map borders, without collisions.
	if outside: kit.stamp("box",Vector3(width*.5,-.48,height*.5),Vector3(width,.25,height),"739a6d")
	var ground_image: Image
	if cooperative:
		image_thread=Thread.new(); image_thread.start(load_ground.bind(str(meta.ground)))
		# Once the player enters this map, finish the pending preload before
		# build() exposes the cached node, including its ladder and wall batches.
		while image_thread.is_alive() and map_id!=w.current:
			await stream_step
			if closing:
				image_thread.wait_to_finish(); image_thread=null; return
		ground_image=image_thread.wait_to_finish(); image_thread=null
		if not is_instance_valid(terrain) or terrain.get_meta("cancelled",false): return
		slice_started=Time.get_ticks_usec()
	else: ground_image=load_ground(str(meta.ground))
	var ground=MeshInstance3D.new(); ground.name="MapFloor"
	var surface=StandardMaterial3D.new(); surface.albedo_texture=ImageTexture.create_from_image(ground_image); surface.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; surface.roughness=1
	ground.mesh=flooring; ground.material_override=kit.art.ground(surface.albedo_texture) if home else surface; ground.position=Vector3(width*.5,GROUND_Y,height*.5); terrain.add_child(ground)
	if outside or cave: ground.material_override=kit.art.terrain_finish(surface.albedo_texture,extent,cave)
	elif not home and not ("ROOF" in loaded or "ELEVATOR" in loaded) and Interiors.floor_style(loaded)>=0:
		ground.material_override=kit.art.interior_floor(extent,Interiors.floor_style(loaded))
	# Exhibit footprints come from the source museum layout.
	var exhibit_cells={}
	for display in meta.get("exhibits",[]):
		kit.exhibit(Vector3(display[0]+display[2]*.5,0,display[1]+display[3]*.5),Vector2(display[2],display[3]),display[4])
		for zz in range(int(display[1]),int(display[1]+display[3])):
			for xx in range(int(display[0]),int(display[0]+display[2])): exhibit_cells[zz*width+xx]=true
	# Build contiguous service counters once, rather than a grid of padded cubes.
	var merged={}
	var exit_trim={}
	var original_tiles={}
	if not outside and not cave:
		for door in room.warps:
			if not w.front_exit(door,map_id): continue
			var center=(height-1)*width+int(door.x)
			for dx in [-1,0,1]: exit_trim[center+dx]=true
			kit.front_door(Vector3(float(door.x)+.5,0,height-.5),"MART" in loaded or "POKEMON_CENTER" in loaded,home)
		if loaded!="MAP_VIRIDIAN_CITY_SCHOOL":
			var reserved=stairs+ladders+exit_trim.keys()
			# Only the rear wall, not a second stair, occupies row one behind the bedroom steps.
			if home: reserved=reserved.filter(func(i):return i<width or i>=2*width)
			merged=Interiors.classify(loaded,room,meta,w.events.catalog[loaded],reserved)
			merged.merge(stair_sills)
			Interiors.build(kit,loaded,room,merged)
			for edits in w.events.catalog[loaded].get("patches",{}).values():
				for edit in edits: original_tiles[int(edit.y)*width+int(edit.x)]=true
	for i in room.cells.size():
		if cooperative and map_id!=w.current and i%24==0 and Time.get_ticks_usec()-slice_started>slice_us:
			max_stream_slice_us=maxi(max_stream_slice_us,Time.get_ticks_usec()-slice_started)
			await stream_step
			if closing or not is_instance_valid(terrain) or terrain.get_meta("cancelled",false): return
			slice_started=Time.get_ticks_usec()
		var x=i%width; var z=int(i/width); var p=Vector3(x+.5,0,z+.5); var kind=str(meta.tiles[i]); var tile=int(room.cells[i])&1023
		if exit_trim.has(i): continue
		if not outside and not cave and tile in [0x1a,0x1b,0x1c]: continue
		var patch=w.events.patches.get(Vector2i(x,z),{}) if loaded==w.current else {}
		# Viridian's removable questionnaire sits on a permanent glass counter.
		# Only the paper disappears when the story patch is applied.
		if loaded=="MAP_VIRIDIAN_CITY_MART" and tile==0x2b1:
			if patch.is_empty():
				kit.stamp("box",p+Vector3.UP*.89,Vector3(.51,.025,.66),"fff3d4")
				for line in 4: kit.stamp("box",p+Vector3(0,.91,line*.11-.2),Vector3(.38,.01,.03),"758d93")
			continue
		# The unlocked Game Corner patch also contains five flat stair tiles.
		# Its collision stays active, but only the single 3D flight is visible.
		if loaded==Stairs.HIDEOUT and not flights.is_empty() and i in stairs: continue
		if not patch.is_empty():
			# Patched doors/ice/spinners retain their exact source artwork and collision.
			patch_plane(p,patch.image,terrain)
			continue
		if merged.has(i) or exhibit_cells.has(i): continue
		# The school's second source row is a wall with windows/blackboard,
		# not ten individual padded furniture blocks.
		if loaded=="MAP_VIRIDIAN_CITY_SCHOOL":
			if z==1:
				kit.stamp("box",p+Vector3(0,.7,0),Vector3(1,1.4,.4),"plaster_c3cec5")
				if x==4: kit.school_board(p+Vector3(.5,0,.23))
				if x in [1,2,7]:
					kit.stamp("softbox",p+Vector3(0,1.06,.23),Vector3(.86,.89,.1),"e9ddba")
					kit.stamp("box",p+Vector3(0,1.06,.29),Vector3(.68,.7,.02),"99c9ce")
					kit.stamp("box",p+Vector3(0,1.06,.31),Vector3(.035,.7,.025),"f1e6c7")
				continue
			if z==4 and x in [4,5]:
				if x==4:
					kit.dining_table(p+Vector3(.5,0,0),Vector2(1.9,.85))
					kit.stamp("box",p+Vector3(.25,.86,0),Vector3(.44,.025,.5),"f0e7cc")
				continue
			if z==7 and x in [0,9]: kit.furnishing(p,"plant"); continue
		if i in ladders:
			continue
		if i in stairs and kind!="stairs":
			if home and z==1 and int(room.cells[i])&0xc00: kind="wall"
			else: continue
		# Idle event doors and puzzle beams retain their original clue until
		# the patch above replaces it. Never fill them with generic furniture.
		if not outside and not cave and kind=="furniture": continue
		match kind:
			"masonry":
				# Also tolerate old metadata without putting false walls on paths.
				if not int(room.cells[i])&0xc00: continue
				kit.stamp("box",p+Vector3(0,.45,0),Vector3(1,.9,1),"plaster_c3cec5")
				kit.stamp("softbox",p+Vector3(0,.93,0),Vector3(1.02,.1,1.02),"a39178")
			"waterfall":
				kit.stamp("box",p+Vector3(0,.7,-.3),Vector3(1.01,1.4,.13),"waterfall")
				kit.stamp("ball",p+Vector3(0,.07,.1),Vector3(1,.12,.65),"b2dcd6")
			"water":
				kit.stamp("contact_plane",p+Vector3(0,.025,0),Vector3(1.01,1,1.01),"489eaf")
				for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var next=Vector2i(x,z)+direction
					if next.x<0 or next.y<0 or next.x>=width or next.y>=height: continue
					if meta.tiles[next.y*width+next.x] in ["water","waterfall"]: continue
					kit.shore(p,direction)
			"tree":
				pass
			"lawn":
				if outside: scenery.meadow(kit,meta,room,p,i)
			"shrub": kit.tree(p,x+z,true)
			"grass":
				for j in range(2):
					var angle=j*2.39996+float((x*17+z*31)%11)*.12
					var offset=Vector3(cos(angle)*.27,0,sin(angle)*.27) if j>0 else Vector3.ZERO
					kit.stamp("blade_tuft",p+offset,Vector3(.92,.82+float((x+z+j)%3)*.035,.92),["grass_5b9631","grass_76ac37","grass_81b640"][posmod(x+z+j,3)],angle)
			"flowers":
				for j in range(4):
					var offset=Vector3((j%2-.5)*.4,.16,(int(j/2)-.5)*.4)
					kit.flower(p+offset-Vector3(0,.16,0),"e58caa" if (x+z)%2==0 else "eae4c9")
			"path": pass
			"floor":
				pass # Original floor/rug/stair pattern is baked into the ground.
			"sand": pass
			"cliff":
				# Contiguous layered rock faces, with recessed joints and turf caps.
				var rock="cave_wall" if cave else "cliff_outdoor"
				var h=cave_height(meta,w.events.catalog[loaded],i,width) if cave else 1.
				kit.stamp("box",p+Vector3(0,.59*h,0),Vector3(1.0,1.18*h,1.0),rock)
				for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var next=Vector2i(x,z)+direction
					if next.x<0 or next.y<0 or next.x>=width or next.y>=height: continue
					if meta.tiles[next.y*width+next.x]=="cliff": continue
					kit.stamp_pose("cliff_face",Transform3D(Basis(Vector3.UP,atan2(direction.x,direction.y))*Basis.from_scale(Vector3(1.,1.18*h,1.)),p),rock)
				kit.stamp("box",p+Vector3(0,1.2*h,0),Vector3(1.0,.14*h,1.0),"turf" if not cave else rock)
				if outside: scenery.plateau(kit,meta,room,x,z)
				if cave:
					kit.stamp("rock_surface",p+Vector3(0,1.27*h,0),Vector3(1,h,1),"cave_roof")
			"stairs":
				if x>0 and meta.tiles[i-1]=="stairs": continue
				var span=1
				while x+span<width and meta.tiles[i+span]=="stairs": span+=1
				kit.stone_steps(p+Vector3((span-1)*.5,0,0),span)
			"ledge":
				var behavior=int(w.events.catalog[loaded].behavior[i])
				var axis=Vector3(.32,.22,1) if behavior in [0x38,0x39] else Vector3(1,.22,.32)
				kit.stamp("box",p+Vector3(0,.1,0),axis,"997044")
				kit.stamp("box",p+Vector3(0,.22,0),axis*Vector3(1.01,.15,1.01),"turf")
			"fence":
				var connections=[]
				for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var next=Vector2i(x,z)+direction
					if next.x<0 or next.y<0 or next.x>=width or next.y>=height: continue
					if meta.tiles[next.y*width+next.x]!="fence": continue
					connections.append(direction)
				kit.fence(p,connections)
			"sign": kit.sign(p)
			"wall":
				# Front-wall center metatiles are a cutaway doorway, not a striped
				# wallpaper cube standing in the opening.
				if not outside and tile in [0x1a,0x1b,0x1c]: continue
				var wall_height=.28 if z>height*.65 else 1.5
				kit.stamp("box",p+Vector3(0,wall_height*.5,0),Vector3(1.01,wall_height,1),"wallpaper" if home else "plaster_c3cec5")
				if home and wall_height>1.:
					kit.stamp("box",p+Vector3(0,.16,.51),Vector3(1.01,.3,.06),"wood_987957")
					kit.stamp("box",p+Vector3(0,1.47,.51),Vector3(1.01,.09,.07),"wood_c5af86")
					if tile in [0x29,0x2a]: kit.home_window(p+Vector3(0,.85,.53))
			"cabinet", "plant", "computer", "table", "bed", "chair":
				if home and tile==0x35: kit.furnishing(p,"television",x+z,loaded)
				elif home and tile in [0x31,0x32,0x36,0x37]: kit.furnishing(p,"kitchen",tile,loaded)
				else: kit.furnishing(p,kind,x+z,loaded)
			"void":
				# The old top was exactly GROUND_Y: the floor and cutaway wall
				# competed for depth as the follow camera moved (visible flicker).
				kit.stamp("box",p+Vector3(0,(CUTAWAY_RIM_TOP+BASE_TOP)*.5,0),Vector3(1,CUTAWAY_RIM_TOP-BASE_TOP,1),"404e4e")
	# Source floor art on important pads preserves visual puzzle clues.
	var image: Image
	for i in room.cells.size():
		var behavior=int(w.events.catalog[loaded].behavior[i])
		var idle_event=original_tiles.has(i) and meta.tiles[i]=="furniture" and not merged.has(i) and i not in stairs and loaded!="MAP_VIRIDIAN_CITY_MART"
		if idle_event and loaded==w.current and w.events.patches.has(Vector2i(i%width,int(i/width))): continue
		if idle_event or behavior in [0x20,0x23,0x26,0x27,0x66,0x67,0x68] or (behavior>=0x40 and behavior<=0x58):
			if image==null: image=Image.load_from_file(room.image)
			var x=i%width; var z=int(i/width)
			var crop=image.get_region(Rect2i(x*16,z*16,16,16))
			floor_art(Vector3(x+.5,.035,z+.5),ImageTexture.create_from_image(crop),terrain)
	for b in meta.buildings:
		var rect=Rect2(float(b[0]),float(b[1]),float(b[2]),float(b[3]))
		var doors=room.warps.filter(func(d):return rect.grow(.5).has_point(Vector2(d.x,d.y)))
		kit.building(rect,str(b[4]),str(b[5]),doors)
	for tree in meta.get("trees",[]):
		kit.tree(Vector3(float(tree[0]),0,float(tree[1])),int(tree[0])+int(tree[1]),bool(tree[2]))
		if cooperative and map_id!=w.current and Time.get_ticks_usec()-slice_started>slice_us:
			max_stream_slice_us=maxi(max_stream_slice_us,Time.get_ticks_usec()-slice_started)
			await stream_step
			if closing or not is_instance_valid(terrain) or terrain.get_meta("cancelled",false): return
			slice_started=Time.get_ticks_usec()
	for batch in kit.batches.keys():
		kit.flush_batch(terrain,batch)
		if cooperative and map_id!=w.current and Time.get_ticks_usec()-slice_started>slice_us:
			max_stream_slice_us=maxi(max_stream_slice_us,Time.get_ticks_usec()-slice_started)
			await stream_step
			if closing or not is_instance_valid(terrain) or terrain.get_meta("cancelled",false): return
			slice_started=Time.get_ticks_usec()
	# Entrances use a clear doorstep marker, matching the original warp tile exactly.
	for door in room.warps:
		if not outside:
			if w.front_exit(door,map_id): continue
			if not w.center_door(door,map_id) or int(door.y)*width+int(door.x) in stairs+ladders or cave: continue
			if int(door.y)==height-1 and int(room.cells[int(door.y)*width+int(door.x)])&1023 in [0x1a,0x1c]: continue
			# Teleport pads already have floor art. Elevators have their own doors.
			var behavior=int(w.events.catalog[loaded].behavior[int(door.y)*width+int(door.x)])
			if behavior==0x67 or (behavior==0x69 and Interiors.theme(loaded)!=""): continue
			var p=Vector3(float(door.x)+.5,.045,float(door.y)+.5)
			if behavior==0x60 and door.y==1: kit.rear_passage(p)
			else: kit.doorway(p,not ("MART" in loaded or "POKEMON_CENTER" in loaded),.94)
	for batch in kit.batches.keys():
		kit.flush_batch(terrain,batch)
		if cooperative and map_id!=w.current and Time.get_ticks_usec()-slice_started>slice_us:
			max_stream_slice_us=maxi(max_stream_slice_us,Time.get_ticks_usec()-slice_started)
			await stream_step
			if closing or not is_instance_valid(terrain) or terrain.get_meta("cancelled",false): return
			slice_started=Time.get_ticks_usec()

	terrain.set_meta("ready",true)

func floor_art(at: Vector3, texture: Texture2D, target: Node3D=null):
	if target==null: target=terrain
	var plane=MeshInstance3D.new(); var mesh=PlaneMesh.new(); mesh.size=Vector2.ONE
	var mat=StandardMaterial3D.new(); mat.albedo_texture=texture; mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; mat.roughness=.9
	plane.mesh=mesh; plane.material_override=mat; plane.position=at; target.add_child(plane)

func patch_plane(at: Vector3, path: String, target: Node3D=null):
	floor_art(at+Vector3(0,.04,0),ImageTexture.create_from_image(Image.load_from_file(path)),target)

func ensure_actor(key: String, pos: Vector2, identity: String, look: Vector2, walking: bool=false, player: bool=false):
	var config=a.avatar.config() if player else {"shirt":["739db5","b88284","8caa79","c7aa6d"][posmod(identity.hash(),4)],"pants":"596b7b","hair":"71513c"}
	var signature=JSON.stringify(config)+identity
	if actors.has(key) and actors[key].get_meta("appearance","")!=signature:
		actors[key].free(); actors.erase(key)
	if not actors.has(key):
		var node=kit.trainer(config,identity); node.set_meta("appearance",signature); people.add_child(node); actors[key]=node
		node.set_meta("identity",identity)
	move_actor(actors[key],pos,look,walking)

func move_actor(node: Node3D, pos: Vector2, look: Vector2, walking: bool):
	var now=age
	var dt=clampf(now-float(node.get_meta("stride_time",now)),0,.15)
	var previous: Vector2=node.get_meta("stride_position",pos)
	var distance=previous.distance_to(pos)/w.TILE
	var phase=float(node.get_meta("stride_phase",0.0))
	if distance<1.5: phase=fmod(phase+distance*TAU/2.4,TAU)
	var blend=move_toward(float(node.get_meta("stride_blend",0.0)),1.0 if walking or distance>0.002 and distance<1.5 else 0.0,dt*12)
	node.set_meta("stride_phase",phase); node.set_meta("stride_blend",blend)
	node.set_meta("stride_position",pos); node.set_meta("stride_time",now)
	node.position=Vector3(pos.x/w.TILE,0,pos.y/w.TILE)
	var in_conversation=dialogue_view.partner!="" and (node==actors.get("player") or node==actors.get(dialogue_view.partner))
	if look!=Vector2.ZERO and not in_conversation:
		var target=atan2(look.x,look.y)
		node.rotation.y=lerp_angle(node.rotation.y,target,1.0-exp(-dt*24)) if node.has_meta("facing_ready") else target
		node.set_meta("facing_ready",true)
	character_pose.pose(node,phase,blend)

func item_height(item) -> float:
	if not catalog[loaded].outdoor and not catalog[loaded].cave:
		var cell=int(item.y)*int(w.room().width)+int(item.x)
		if (int(w.room().cells[cell])&0xc00)!=0: return 1.07
	return .22

func sync_actors():
	var alive={"player":true}; labels.clear()
	ensure_actor("player",a.position_world,"player",w.heading,w.stepping or (w.scenes.active and not w.scenes.sequence.is_empty() and w.scenes.sequence[w.scenes.index].has("player_from")),true)
	for npc in w.actors():
		var identity=str(npc.get("graphics_id","")); var key=str(npc.get("script",identity))+str(npc.get("local_id",""))
		if identity=="0" and npc.get("movement_type","")=="MOVEMENT_TYPE_INVISIBLE": continue
		if identity.contains("TOWN_MAP"):
			alive[key]=true
			if not actors.has(key):
				var node=Node3D.new(); people.add_child(node); actors[key]=node; kit.town_map(node)
			actors[key].position=Vector3(npc.pos.x/w.TILE,0,npc.pos.y/w.TILE)
			continue
		if identity.contains("METEORITE"):
			key+="_"+str(a.postgame.state().triangle); alive[key]=true
			if not actors.has(key):
				var node=Node3D.new(); people.add_child(node); actors[key]=node
				var color=Color("515b72").lerp(Color("ed4338"),float(a.postgame.state().triangle)/10)
				kit.shape(node,"canopy",Vector3(0,.32,0),Vector3(.65,.65,.65),color.to_html(false))
			actors[key].position=Vector3(npc.pos.x/w.TILE,0,npc.pos.y/w.TILE)
			continue
		if identity.contains("LUGIA") or identity.contains("HO_OH"):
			alive[key]=true
			if not actors.has(key):
				var node=Sprite3D.new(); node.texture=a.c.portraits[249 if identity.contains("LUGIA") else 250]; node.pixel_size=.035; node.billboard=BaseMaterial3D.BILLBOARD_ENABLED; people.add_child(node); actors[key]=node
			actors[key].position=Vector3(npc.pos.x/w.TILE,1,npc.pos.y/w.TILE)
			continue
		alive[key]=true
		if identity.contains("POKEDEX") or identity.contains("FOSSIL") or identity.contains("OLD_AMBER") or identity.contains("ITEM_BALL") or identity.contains("SNORLAX") or identity.contains("ARTICUNO") or identity.contains("ZAPDOS") or identity.contains("MOLTRES") or identity.contains("MEWTWO"):
			if not actors.has(key):
				var node=Node3D.new(); people.add_child(node); actors[key]=node
				var species=143 if identity.contains("SNORLAX") else 144 if identity.contains("ARTICUNO") else 145 if identity.contains("ZAPDOS") else 146 if identity.contains("MOLTRES") else 150 if identity.contains("MEWTWO") else 0
				if species>0:
					var sprite=Sprite3D.new(); sprite.texture=a.c.portraits[species]; sprite.pixel_size=.025; sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED; sprite.position.y=.7; node.add_child(sprite)
				elif identity.contains("POKEDEX"):
					kit.shape(node,"softbox",Vector3(0,.92,0),Vector3(.48,.12,.65),"cc5866")
					kit.shape(node,"softbox",Vector3(0,.99,-.1),Vector3(.36,.025,.32),"344752")
					kit.shape(node,"softbox",Vector3(0,1.006,-.1),Vector3(.28,.015,.24),"8ac3c1")
					kit.shape(node,"ball",Vector3(-.13,1,.21),Vector3(.08,.035,.08),"e8dfa1")
					kit.shape(node,"box",Vector3(.11,1,.2),Vector3(.12,.015,.03),"344752")
					kit.shape(node,"box",Vector3(.11,1,.2),Vector3(.03,.015,.12),"344752")
				elif identity.contains("ITEM_BALL"):
					kit.pokeball(Vector3(0,1.07 if "OAKS_LAB" in loaded else item_height(npc),0),.36); kit.flush(node)
				else:
					kit.shape(node,"rock",Vector3(0,.19,0),Vector3(.55,.32,.48),"c4a173" if not identity.contains("AMBER") else "d79947")
					for mark in 14:
						var t=float(mark)/13; var angle=t*TAU*1.5
						kit.shape(node,"ball",Vector3(cos(angle)*t*.18,.365,sin(angle)*t*.15),Vector3(.055,.025,.055),"846546")
			actors[key].position=Vector3(npc.pos.x/w.TILE,0,npc.pos.y/w.TILE)
		else:
			ensure_actor(key,npc.pos,identity,w.scenes.trainer_direction(npc),w.scenes.active and str(w.scenes.actor.get("key",""))==str(npc.get("script","")) and w.scenes.actor.get("walking",false))
		if a.vs_seeker.ready(str(npc.get("script",""))): labels.append([npc.pos,"!! / REMATCH"])
		elif w.can_talk(npc.pos): labels.append([npc.pos,a.c.controls.text("interact")+" / TALK"])
	for npc in w.quest_actors():
		var key="quest:"+str(npc[2]); alive[key]=true
		var identity=str(npc[2])
		if npc.size()>3:
			for original in w.room().objects:
				if original.get("local_id","")==npc[3]: identity=str(original.graphics_id); break
		ensure_actor(key,npc[0],identity,Vector2.DOWN)
		if w.can_talk(npc[0]): labels.append([npc[0],a.c.controls.text("interact")+" / "+str(npc[1])])
	if w.scenes.active:
		for key in ["scene_blue","scene_oak"]:
			if not w.scenes.positions.has(key): continue
			var moving=w.scenes.actor.get("key","")==key
			alive[key]=true
			ensure_actor(key,w.scenes.positions[key],"blue" if key=="scene_blue" else "prof_oak",w.scenes.actor.get("look",Vector2.DOWN) if moving else Vector2.ZERO,moving and w.scenes.actor.get("walking",false))
	for key in actors.keys():
		if not alive.has(key): actors[key].free(); actors.erase(key)

func sync_wild():
	if wild_nodes.is_empty() and w.wander.population.is_empty(): return
	var alive={}
	for p in w.wander.population:
		var frame=w.wander.frame(p)
		if frame.is_empty(): continue
		alive[p.key]=true
		if not wild_nodes.has(p.key):
			var body=Node3D.new(); people.add_child(body)
			var image=Sprite3D.new(); body.add_child(image)
			image.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			image.region_enabled=true
			image.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
			image.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
			image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if p.kind=="water_mons":
				kit.shape(body,"contact_plane",Vector3(0,.048,0),Vector3(1.35,1,1.),"swim_ripple")
			else: kit.shape(body,"contact_plane",Vector3(0,.045,0),Vector3(1.0,1,.65),"contact_shadow")
			wild_nodes[p.key]=body
		var node=wild_nodes[p.key]
		node.position=Vector3(p.pos.x/w.TILE,0,p.pos.y/w.TILE)
		node.scale=Vector3.ONE*lerpf(.18,1.,smoothstep(0.,.26,p.age))
		var sprite: Sprite3D=node.get_child(0)
		sprite.texture=frame.texture
		sprite.region_rect=frame.region
		sprite.pixel_size=frame.size.x/frame.region.size.x*.012
		var tile=Vector2i(p.pos/w.TILE)
		var grass=catalog[loaded].tiles[tile.y*int(w.room().width)+tile.x]=="grass"
		sprite.position.y=(.78 if grass else .27 if p.kind=="water_mons" else .49)+.035*sin(p.age*4.)
	for key in wild_nodes.keys():
		if not alive.has(key): wild_nodes[key].free(); wild_nodes.erase(key)

func sync_props():
	var signature=loaded+JSON.stringify(w.events.state())
	if signature==props_key: return
	props_key=signature
	for node in props.get_children(): node.free()
	for o in w.room().objects:
		var p=Vector3(float(o.x)+.5,0,float(o.y)+.5)
		if "CUT_TREE" in str(o.graphics_id) and not w.events.done(loaded+"tree"+str(o.x)+":"+str(o.y)): kit.cut_tree(p)
		if "ROCK_SMASH_ROCK" in str(o.graphics_id) and not w.events.done(a.field.smash_key(o)):
			kit.stamp("rock",p+Vector3(0,.24,0),Vector3(.72,.48,.65),"stone",float(o.x+o.y))
	for rock in w.events.rocks(): kit.stamp("rock",Vector3(float(rock.x)+.5,.38,float(rock.y)+.5),Vector3(.87,.76,.84),"stone",float(rock.x+rock.y))
	if "POKEMON_CENTER_1F" in loaded:
		for npc in w.room().objects:
			if not "NURSE" in str(npc.graphics_id): continue
			var at=Vector3(float(npc.x)-1.,0,float(npc.y)+.5)
			var cell=Vector2i(floori(at.x),floori(at.z))
			if cell.x<0 or cell.y<0 or not (int(w.room().cells[cell.y*int(w.room().width)+cell.x])&0xc00): continue
			kit.stamp("softbox",at+Vector3(0,.55,0),Vector3(1.35,1.1,.85),"e3d9ca")
			kit.stamp("softbox",at+Vector3(0,1.13,0),Vector3(1.25,.13,.78),"779da6")
			for slot in 6: kit.pokeball(at+Vector3(-.35+(slot%3)*.35,1.26,-.18+int(slot/3)*.36),.22)
			kit.stamp("softbox",at+Vector3(0,.82,.445),Vector3(.55,.2,.035),"81c7bf")
	for item in w.events.catalog[loaded].items:
		if w.events.done(loaded+"item"+str(item.id)): continue
		var p=Vector3(float(item.x)+.5,item_height(item),float(item.y)+.5)
		kit.pokeball(p,.42)
	kit.flush(props)

func screen_point(point: Vector2, elevation: float=0) -> Vector2:
	if camera==null: return point-a.camera+Vector2(0,90)
	return camera.unproject_position(Vector3(point.x/w.TILE,elevation,point.y/w.TILE))+Vector2(0,90)

func ground_point(point: Vector2) -> Vector2:
	if camera==null: return point-Vector2(0,90)+a.camera
	var local=point-Vector2(0,90); var origin=camera.project_ray_origin(local); var ray=camera.project_ray_normal(local)
	var hit=origin+ray*(-origin.y/ray.y)
	return Vector2(hit.x,hit.z)*w.TILE

func draw():
	if viewport==null: return
	a.draw_texture_rect(viewport.get_texture(),a.MAP_VIEW,false)
	if a.dialog!="" or w.scenes.active: return
	var hints=labels.duplicate()
	for wild in w.wander.population:
		if w.wander.show_names or wild.mon.get("shiny",false):
			hints.append([wild.pos,w.wander.label(wild) if w.wander.show_names else "✦",1.65])
	for label in hints:
		var p=screen_point(label[0],label[2] if label.size()>2 else 2.05)
		if Rect2(10,115,1260,a.MAP_VIEW.size.y-70).has_point(p):
			var text=str(label[1]); var width=a.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			a.draw_style_box(bubble(),Rect2(p-Vector2(width*.5+10,23),Vector2(width+20,31)))
			a.words(text,p-Vector2(width*.5,1),15,Color("fff4d8"))
	if a.c.click_move:
		var p=screen_point(a.c.click_destination,.05); a.draw_arc(p,10,0,TAU,24,Color("fff0bd"),2,true)

func bubble() -> StyleBoxFlat:
	var style=StyleBoxFlat.new(); style.bg_color=Color(.08,.18,.19,.9)
	style.set_corner_radius_all(8)
	return style

func set_enabled(value: bool):
	enabled=value
	if OS.get_cmdline_user_args().is_empty():
		var settings=ConfigFile.new(); settings.set_value("graphics","modern",enabled); settings.save("user://world-graphics.cfg")
	a.queue_redraw()
