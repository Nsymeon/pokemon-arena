extends RefCounted

# The warp is the entrance, even when several tiles depict the same staircase.
const HIDEOUT="MAP_CELADON_CITY_GAME_CORNER"
const ROOF="MAP_CELADON_CITY_DEPARTMENT_STORE_ROOF"

# Only the old 2D stair illustrations occupy these margins. In 3D the
# treads and rails end before them. Do not clear matching wall tiles
# elsewhere or change the entrance that triggers the floor transition.
const OPEN_MARGINS={
	"MAP_PEWTER_CITY_MUSEUM_1F":[Vector2i(11,6),Vector2i(9,7),Vector2i(10,7),Vector2i(11,7),
		Vector2i(10,8),Vector2i(11,8),Vector2i(9,9),Vector2i(10,9),Vector2i(11,9)],
	"MAP_PEWTER_CITY_MUSEUM_2F":[Vector2i(8,6),Vector2i(8,7),Vector2i(9,7),Vector2i(10,7),
		Vector2i(8,8),Vector2i(9,8),Vector2i(8,9),Vector2i(9,9),Vector2i(10,9)],
	"MAP_PALLET_TOWN_PLAYERS_HOUSE_1F":[Vector2i(12,2)],
	"MAP_PALLET_TOWN_PLAYERS_HOUSE_2F":[Vector2i(8,2),Vector2i(8,3),Vector2i(9,3)]
}

static func open_margin(id: String, cell: Vector2i, tile: int) -> bool:
	# Pokémon Centers share the same two stair end tiles at different heights.
	if cell.x==0 and tile in [0x2d8,0x2e3] and "_POKEMON_CENTER_" in id: return true
	return OPEN_MARGINS.has(id) and cell in OPEN_MARGINS[id]

static func floor_label(id: String) -> String:
	for part in id.split("_"):
		if part.ends_with("F") and part.trim_suffix("F").trim_prefix("B").is_valid_int():
			return part
	if id.ends_with("_ROOF"): return "Roof"
	if id.ends_with("_LOBBY"): return "Lobby"
	return ""

static func routes(id: String, room: Dictionary, events: Dictionary, poster: bool) -> Dictionary:
	var result={}
	for door in room.warps:
		var cell=Vector2i(door.x,door.y)
		var i=cell.y*int(room.width)+cell.x
		var code=int(events.behavior[i])
		var ladder=code==0x61
		var roof_exit=id==ROOF and door.dest_map=="MAP_CELADON_CITY_DEPARTMENT_STORE_5F"
		if not ladder and not roof_exit and code not in [0x6a,0x6b,0x6c,0x6d,0x6e,0x6f]: continue
		if id==HIDEOUT and not poster: continue
		# The local tile also resolves non-numbered landings and the two
		# differently named intermediate stair rooms at Mt. Ember.
		var down=(int(room.cells[i])&1023) in [0x285,0x2af] if ladder else roof_exit or code in [0x6b,0x6e,0x6f]
		var label=floor_label(door.dest_map)
		if label=="" or "_STAIRS" in door.dest_map: label="Down" if down else "Up"
		var route={"dest":door.dest_map,"label":label,"down":down,"ladder":ladder}
		# Side stairs use a single entrance plus two solid tiles. The
		# direction of the run is independent of the change in elevation.
		if code in [0x6c,0x6d,0x6e,0x6f]:
			var side=-1 if code in [0x6d,0x6f] else 1
			var far=cell.x+side*2
			if far>=0 and far<int(room.width) and (int(room.cells[i+side])&0xc00) and (int(room.cells[i+side*2])&0xc00):
				# The Mansion also has a blocked duplicate of the same warp.
				var occupied=room.warps.any(func(other):
					if other.y!=cell.y or int(other.x-cell.x)*side not in [1,2]: return false
					return other.dest_map!=door.dest_map or other.dest_warp_id!=door.dest_warp_id)
				if not occupied: route["side"]=side
		result[cell]=route
	return result

static func flights(meta: Dictionary, routes_by_cell: Dictionary, id: String) -> Array:
	var result=[]
	var seen={}
	for flight in meta.flights:
		var cell=Vector2i(flight[0],flight[1])
		if seen.has(cell) or not routes_by_cell.has(cell): continue
		seen[cell]=true
		# A flight starts on its actual warp. Only the broad museum and
		# bedroom sprites have a second tile for the stair body.
		var span=2 if flight[3]>=2 else 1
		var direction=routes_by_cell[cell].get("side",flight[2])
		result.append([flight[0],flight[1],direction,span,.86 if span==2 else .80])
	# The roof uses an ordinary door code for the return trip to 5F.
	if id==ROOF:
		for cell in routes_by_cell:
			if not seen.has(cell): result.append([cell.x+.5,cell.y+.5,1,1,.80])
	return result

static func subtract(rect: Rect2, opening: Rect2, out: Array):
	var cut=rect.intersection(opening)
	if not cut.has_area():
		out.append(rect)
		return
	for section in [
		Rect2(rect.position.x,rect.position.y,rect.size.x,cut.position.y-rect.position.y),
		Rect2(rect.position.x,cut.end.y,rect.size.x,rect.end.y-cut.end.y),
		Rect2(rect.position.x,cut.position.y,cut.position.x-rect.position.x,cut.size.y),
		Rect2(cut.end.x,cut.position.y,rect.end.x-cut.end.x,cut.size.y)]:
		if section.size.x>.0001 and section.size.y>.0001: out.append(section)

# Cut through both the textured floor and its backing slab. All remaining
# pieces use the original map UVs and share one surface.
static func floor_mesh(kit, size: Vector2, holes: Array, base: String) -> Mesh:
	if holes.is_empty():
		kit.stamp("box",Vector3(size.x*.5,-.24,size.y*.5),Vector3(size.x+.2,.42,size.y+.2),base)
		var plane=PlaneMesh.new()
		plane.size=size
		return plane
	var sections=[Rect2(Vector2.ZERO,size)]
	for hole in holes:
		var remaining=[]
		for section in sections: subtract(section,hole,remaining)
		sections=remaining
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect in sections:
		var left=rect.position.x; var right=rect.end.x
		var back=rect.position.y; var front=rect.end.y
		for point in [Vector2(left,back),Vector2(right,back),Vector2(left,front),
				Vector2(left,front),Vector2(right,back),Vector2(right,front)]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(point/size)
			surface.add_vertex(Vector3(point.x-size.x*.5,0,point.y-size.y*.5))
		if left==0.: left-=.1
		if right==size.x: right+=.1
		if back==0.: back-=.1
		if front==size.y: front+=.1
		kit.stamp("box",Vector3((left+right)*.5,-.24,(back+front)*.5),Vector3(right-left,.42,front-back),base)
	return surface.commit()
