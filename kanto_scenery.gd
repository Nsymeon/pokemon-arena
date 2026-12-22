extends RefCounted

# Only the active view owns scenery. Cached maps may share a boundary but
# must never bring a second forest into the neighbouring playable area.
const Kit=preload("res://kanto_model_kit.gd")
const CHUNK=8
const RANGE=16
var chunks={}
var previews={}
var footprints=[]
var last=Vector2i(-999,-999)
var cave=false
var root: Node3D
var kit=Kit.new()

func reset(view):
	if root: root.free()
	root=null
	chunks.clear()
	previews.clear()
	footprints.clear()
	last=Vector2i(-999,-999)
	var meta=view.catalog[view.loaded]
	cave=meta.cave
	if not meta.outdoor and not cave: return
	root=Node3D.new()
	root.name="Landscape"
	view.stage.add_child(root)
	kit.meshes=view.kit.meshes
	kit.materials=view.kit.materials
	kit.art=view.kit.art
	add_map(view,view.loaded,Vector3.ZERO)
	if meta.outdoor:
		for link in view.w.room().connections:
			if view.catalog.has(link.map) and view.catalog[link.map].outdoor:
				add_map(view,link.map,view.connection_offset(view.loaded,link))
	# A low base also covers the short interval while a neighbour streams in.
	var size=footprints[0].rect.size
	kit.stamp("box",Vector3(size.x*.5,-.83,size.y*.5),Vector3(size.x+RANGE*2,.15,size.y+RANGE*2),"stone" if cave else "turf")
	kit.flush(root)

# Draw the first visible strip immediately on a cold load. The full
# neighbouring map replaces it as soon as its last batch is ready.
func preview(view,id,offset):
	if not root or previews.has(id): return
	var origin=Vector2i(int(offset.x),int(offset.z))
	var center=Vector2i(view.a.position_world/view.w.TILE)-origin
	var room=view.w.maps[id]
	var area=Rect2i(center-Vector2i(14,13),Vector2i(29,25)).intersection(Rect2i(0,0,int(room.width),int(room.height)))
	if not area.has_area(): return
	var meta=view.catalog[id]
	var group=Node3D.new()
	previews[id]=group
	root.add_child(group)
	group.position=offset
	var pixels=Image.create(area.size.x*4,area.size.y*4,false,Image.FORMAT_RGB8)
	pixels.fill(Color("729854"))
	for z in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var kind=meta.tiles[z*int(room.width)+x]
			var p=Vector3(x+.5,0,z+.5)
			match kind:
				"water","waterfall": kit.stamp("contact_plane",p+Vector3.UP*.025,Vector3.ONE,"489eaf")
				"cliff": kit.stamp("box",p+Vector3.UP*.53,Vector3(1,1.48,1),"turf")
				"path": pixels.fill_rect(Rect2i((Vector2i(x,z)-area.position)*4,Vector2i(4,4)),Color("ac9466"))
	var ground=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(area.size)
	ground.mesh=plane
	ground.position=Vector3(area.position.x+plane.size.x*.5,.005,area.position.y+plane.size.y*.5)
	ground.material_override=kit.art.terrain_finish(ImageTexture.create_from_image(pixels),plane.size,false)
	group.add_child(ground)
	for tree in meta.trees:
		if area.has_point(Vector2i(tree[0],tree[1])):
			kit.tree(Vector3(tree[0],0,tree[1]),int(tree[0])+int(tree[1]),tree[2])
	kit.flush(group)

func ready_map(id):
	if previews.has(id):
		previews[id].free()
		previews.erase(id)

func add_map(view,id,offset):
	var room=view.w.maps[id]
	var rect=Rect2i(int(offset.x),int(offset.z),int(room.width),int(room.height))
	footprints.append({"rect":rect,"tiles":view.catalog[id].tiles})

func follow(pos: Vector3):
	if not root: return
	var center=Vector2i(roundi(pos.x/CHUNK),roundi((pos.z-1.6)/CHUNK))*CHUNK
	if center==last: return
	last=center
	var area=Rect2i(center-Vector2i.ONE*RANGE,Vector2i.ONE*RANGE*2)
	for key in chunks.keys():
		if not area.has_point(key):
			chunks[key].free()
			chunks.erase(key)
	for z in range(area.position.y,area.end.y,CHUNK):
		for x in range(area.position.x,area.end.x,CHUNK):
			var key=Vector2i(x,z)
			if chunks.has(key): continue
			var rect=Rect2i(x,z,CHUNK,CHUNK)
			if footprints.any(func(f):return f.rect.encloses(rect)): continue
			var group=Node3D.new()
			chunks[key]=group
			root.add_child(group)
			for j in range(z,z+CHUNK,2):
				for i in range(x,x+CHUNK,2): patch(Vector2i(i,j),2)
			kit.flush(group)

func patch(cell: Vector2i, span: int):
	var rect=Rect2i(cell,Vector2i.ONE*span)
	var best=INF
	var kind="tree"
	var sample=cell+Vector2i.ONE*(span-1)
	for source in footprints:
		var bounds: Rect2i=source.rect
		if bounds.encloses(rect): return
		if bounds.intersects(rect):
			for dz in span:
				for dx in span: patch(cell+Vector2i(dx,dz),1)
			return
		var near=sample.clamp(bounds.position,bounds.end-Vector2i.ONE)
		var distance=sample.distance_squared_to(near)
		if distance<best:
			best=distance
			var local=near-bounds.position
			kind=source.tiles[local.y*bounds.size.x+local.x]
	var p=Vector3(cell.x+span*.5,0,cell.y+span*.5)
	var noise=posmod(hash(cell),997)/997.
	var side=float(span)
	if not cave and kind in ["water","waterfall"]:
		kit.stamp("contact_plane",p+Vector3.UP*.025,Vector3(side,1,side),"489eaf")
		return
	if cave or kind=="cliff":
		var rise=1.10+minf(1.7,sqrt(best)*.18)
		var rock="stone" if cave else "cliff_outdoor"
		kit.stamp("box",p+Vector3.UP*(rise*.5-.22),Vector3(side,rise+.44,side),rock)
		ridge(kit,p+Vector3.UP*rise,noise,side,cave)
		return
	kit.stamp("box",p-Vector3.UP*.23,Vector3(side,.46,side),"turf")
	var scale=(.87+noise*.27) if span==2 else .53
	p+=Vector3(noise-.5,0,sin(noise*39))*.34
	kit.stamp("cylinder",p+Vector3.UP*.54*scale,Vector3(.46,1.14,.46)*scale,"wood_a57a46")
	for tier in 3:
		var width=2.19-tier*.44
		kit.stamp("crown",p+Vector3.UP*(.88+tier*.65)*scale,Vector3(width,1.36-tier*.08,width)*scale,"foliage",noise*TAU+tier*.21)

static func ridge(batch,p: Vector3,noise: float,side: float,dark: bool):
	var material="cave_cap" if dark else "cliff_outdoor"
	var tilt=Basis(Vector3.UP,noise*5.)*Basis(Vector3.RIGHT,noise*.66-.33)
	var peak=side*(.35+noise*.59)
	var rock=Basis.from_scale(Vector3(side*1.38,peak,side*1.19))
	batch.stamp_pose("rock",Transform3D(tilt*rock,p+Vector3(noise-.5,.08,sin(noise*22)*.28)),material)
	var chip=p+Vector3(.32,.08,-.28)*side
	batch.stamp("rock",chip,Vector3(.81,.48,.75)*side,material,noise*3.)

# Scatter low vegetation along field margins, leaving doors and paths clear.
# Use grid coordinates so revisiting a map never reshuffles the plants.
static func meadow(batch,meta,room,p:Vector3,i:int):
	var seed_value=posmod(hash(Vector2i(int(p.x),int(p.z))),1009)
	if seed_value>340: return
	var width=int(room.width)
	if i<width or i+width>=room.cells.size() or i%width in [0,width-1]: return
	var margin=false
	for neighbor in [i-1,i+1,i-width,i+width]:
		match meta.tiles[neighbor]:
			"tree","shrub","cliff","fence","water","flowers": margin=true
			"foundation","stairs","sign","ledge": return
	if not margin and seed_value>55: return
	var angle=seed_value*.73
	var at=p+Vector3(sin(angle),0,cos(angle))*.24
	batch.stamp("blade_tuft",at,Vector3(.42,.21,.42),"grass_76ac37",angle)
	if margin and seed_value%3==0:
		batch.flower(at+Vector3(.16,0,.08),["fff6d0","f5b858","d9b8ff"][(seed_value/3)%3])
		batch.flower(at+Vector3(-.12,0,-.17),"fff7d9")
	elif seed_value%4==0:
		batch.stamp("rock",at+Vector3(.2,.03,.1),Vector3(.19,.13,.23),"918c70",angle)

# Dress only wide, solid plateaus. Narrow ledges, stairs and their
# approaches keep the original silhouette and unobstructed walking space.
static func plateau(batch,meta,room,x:int,z:int):
	if x<1 or z<1 or x+1>=room.width or z+1>=room.height: return
	var width=int(room.width)
	var noise=posmod(hash(Vector2i(x,z)),997)/997.
	# Narrow terraces get low plants, never full trees above a path.
	if x%2 or z%2 or x+2>=width or z+2>=room.height:
		if noise<.38 and meta.tiles[z*width+x-width]=="cliff" and int(room.cells[z*width+x])&0xc00:
			var top=Vector3(x+.5+sin(noise*74.)*.19,1.27,z+.5+cos(noise*52.)*.21)
			batch.stamp("blade_tuft",top,Vector3(.72,.39,.72)*(.58+noise*1.35),"grass_81b640",noise*12.)
			if noise<.14: batch.flower(top+Vector3(.26,0,.13),"ffdf96")
		return
	for dz in range(-1,3):
		for dx in range(-1,3):
			var i=(z+dz)*width+x+dx
			if meta.tiles[i]!="cliff" or not (int(room.cells[i])&0xc00): return
	var p=Vector3(x+1.,1.27,z+1.)
	if noise<.44: batch.tree(p,roundi(noise*31),noise<.26)
	elif noise<.83: ridge(batch,p,noise,1.69,false)
	else: batch.stamp("rock",p,Vector3(1.4,.51,1.22),"stone",noise)
