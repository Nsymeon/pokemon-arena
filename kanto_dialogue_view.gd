extends RefCounted

const WALK_PITCH=0.799
const CAVE_PITCH=0.942
var yaw=0.
var pitch=WALK_PITCH
var angle=0.
var elevation=WALK_PITCH
var partner=""
var player_speaks=false
var framing_offset=Vector3.ZERO

func reset():
	yaw=0.
	pitch=WALK_PITCH
	partner=""
	framing_offset=Vector3.ZERO

# Only visible character models can own a close-up. A sign, an item or a
# narrated cutscene should never inherit the last actor that happened to move.
func speaking_to(view) -> String:
	var w=view.w
	var scene=w.scenes
	var line=str(scene.subtitle if scene.active else view.a.dialog).strip_edges()
	if view.a.modal!="" or line.length()<2: return ""
	var name=line.get_slice(":",0).strip_edges().to_upper() if ":" in line else ""
	player_speaks=name!="" and name in ["PLAYER",str(view.a.data.get("player_name","RED")).to_upper()]
	var named={"BLUE":"blue","OAK":"oak","PROF. OAK":"oak","MOM":"mom"}.get(name,"")
	var other=w.speaker
	if scene.active:
		if name=="" and not scene.actor.has("key"): return ""
		if name=="" and str(scene.actor.get("key","")).begins_with("scene_"): return ""
		other=scene.positions.get(scene.actor.get("key",""),other)
	var nearest=""
	var distance=INF
	for key in view.actors:
		var node=view.actors[key]
		if key=="player" or not node.has_meta("identity"): continue
		var point=Vector2(node.position.x,node.position.z)*w.TILE
		var gap=point.distance_to(view.a.position_world)/w.TILE
		if gap<.45 or gap>9.: continue
		if named!="":
			if not named in str(node.get_meta("identity")).to_lower(): continue
			if str(key).begins_with("scene_"): return key
			if gap<distance: nearest=key; distance=gap
		elif point.distance_to(other)<w.TILE*.45:
			return key
	return nearest

func obstruction(view, point: Vector3, direction: Vector3) -> float:
	var room=view.w.room()
	var tiles=view.catalog[view.loaded].tiles
	var cost=0.
	for step in range(1,11):
		var d=step*.42
		var p=point+direction*d
		var x=floori(p.x); var z=floori(p.z)
		if x<0 or z<0 or x>=room.width or z>=room.height:
			cost+=2./d
			continue
		var i=z*int(room.width)+x
		var kind=tiles[i]
		if kind in ["foundation","tree","cliff","masonry"]: cost+=6./d
		elif (int(room.cells[i])&0xc00) and d<2.2: cost+=1./d
	for key in view.actors:
		if key=="player" or key==partner: continue
		var v=view.actors[key].position-point
		if v.dot(direction)>0. and v.dot(direction)<2. and absf(v.cross(direction).y)<.62: cost+=4.
	return cost

func choose_angle(view, player, npc):
	var axis=(player-npc).normalized()
	var side=Vector3(axis.z,0,-axis.x)
	var best=INF
	for sign_x in [-1,1]:
		for bias in [.43,.76,.08]:
			var dir=(side*sign_x+axis*bias).normalized()
			var blockers=obstruction(view,npc,dir)+obstruction(view,player,dir)
			var turn=atan2(dir.x,dir.z)
			var score=blockers+absf(turn)*.48+absf(bias-.43)*2.1+absf(angle_difference(yaw,turn))*.35
			if score<best:
				best=score
				angle=turn
				elevation=deg_to_rad(clampf(18.+blockers*1.35,18.,43.))

func update(view, player: Vector3, dt: float):
	var next=speaking_to(view)
	var target=player+Vector3(0,0,-1.4)
	var size=view.default_size
	var offset=Vector3.ZERO
	if next!="":
		var npc=view.actors[next].position
		var gap=npc.distance_to(player)
		if partner!=next:
			partner=next
			choose_angle(view,player,npc)
		var weight=.68 if gap<3. else .58
		# Allow headroom for hats when the two rigs are only one tile apart.
		# This is a presentation offset only. The tile and event positions stay fixed.
		offset=(player-npc).normalized()*maxf(0.,1.32-gap)
		target=(player+offset).lerp(npc,1.-weight if player_speaks else weight)+Vector3.UP*.79
		size=clampf(3.1+gap*.38,maxf(3.45,gap*.87),view.default_size*.94)
		# The display rigs turn toward each other without changing trainer
		# sight lines, grid movement or scripted facing.
		var facing=atan2(npc.x-player.x,npc.z-player.z)
		for key in ["player",partner]:
			var node=view.actors[key]
			var look=facing if key=="player" else facing+PI
			node.rotation.y=lerp_angle(node.rotation.y,look,1.-exp(-dt*17.))
	else:
		partner=""
		angle=0.
		elevation=CAVE_PITCH if view.catalog[view.loaded].cave else WALK_PITCH
	var blend=1.-exp(-dt*7.2)
	framing_offset=framing_offset.lerp(offset,blend)
	if view.actors.has("player"): view.actors.player.position+=framing_offset
	yaw=lerp_angle(yaw,angle,blend)
	pitch=lerpf(pitch,elevation,blend)
	view.focus=view.focus.lerp(target,1.-exp(-dt*9.))
	var camera=view.camera
	camera.size=lerpf(camera.size,size,blend)
	var axis=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	camera.position=view.focus+axis*30.7
	camera.look_at(view.focus)
