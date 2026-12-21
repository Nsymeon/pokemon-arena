extends RefCounted

# Only the current map owns a population. A wild individual is rolled once,
# before it is drawn, and is handed to combat or Safari on player contact.
const LIMIT=5
const DIRECTIONS=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var world_ref: WeakRef
var w:
	get: return world_ref.get_ref()
var a
var population=[]
var map_id=""
var next_id=0
var refill=0.0
var show_names=false
var rng=RandomNumberGenerator.new()

func install(world):
	world_ref=weakref(world); a=world.a; rng.randomize()

func reset():
	map_id=w.current
	population.clear()
	refill=0.

func center(cell: Vector2i) -> Vector2:
	return (Vector2(cell)+Vector2(.5,.5))*w.TILE

func can_enter(cell: Vector2i, habitat: String, occupied: Dictionary) -> bool:
	if occupied.has(cell) or w.scenes.habitat_at(cell)!=habitat: return false
	for door in w.room().warps:
		if Vector2i(door.x,door.y)==cell: return false
	for other in population:
		if cell==other.dest or cell==other.cell: return false
	return not w.terrain_blocked(center(cell))

func spawn_one(occupied: Dictionary) -> bool:
	var origin=Vector2i((a.position_world/w.TILE).floor())
	# Visit a small rectangle in a randomized order, without scanning the map.
	var offset=rng.randi_range(0,164)
	var probes=0
	for i in 165:
		var index=(offset+i*37)%165
		var cell=origin+Vector2i(index%15-7,index/15-5)
		var distance=center(cell).distance_to(a.position_world)/w.TILE
		if distance<2.5 or distance>7.5: continue
		var habitat=w.scenes.habitat_at(cell)
		if habitat=="": continue
		var slots=w.scenes.pool(habitat)
		if slots.is_empty(): continue
		if habitat=="water_mons" and not a.field.can_use("surf"): continue
		if population.any(func(p):return p.dest.distance_squared_to(cell)<4): continue
		probes+=1
		if probes>12: break
		if not can_enter(cell,habitat,occupied): continue
		var r=a.postgame.state().roamer
		var special=not r.is_empty() and not r.ended and r.map==map_id and not population.any(func(p):return p.roamer) and rng.randi_range(0,3)==0
		var roll=w.scenes.roll(slots)
		if roll.is_empty(): return false
		var mon=r.mon if special else a.new_mon(roll.id,roll.level)
		next_id+=1
		population.append({"key":next_id,"mon":mon,"cell":cell,"dest":cell,"pos":center(cell),
			"kind":habitat,"roamer":special,"age":0.,"wait":rng.randf_range(.45,2.1),
			"life":rng.randf_range(24.,42.),"heading":Vector2.DOWN,"retreated":false})
		return true
	return false

func plan_step(p: Dictionary, occupied: Dictionary):
	var distance=p.pos.distance_to(a.position_world)/w.TILE
	var repel=int(a.data.get("field_repel_steps",0))>0
	var lure=int(a.data.get("repel_steps",0))>0
	var flee=repel and distance<=3.1
	if not repel or distance>5.: p.retreated=false
	# Never kite the player around the map. One retreat per approach.
	if p.retreated: return
	if (lure and distance<=2.25) or (not flee and distance<=1.5): return
	if w.stepping and p.pos.is_equal_approx(w.step_target): return
	var pull=lure and distance<6.5 and rng.randf()<.55
	var score=-INF
	var target=p.cell
	for dir in DIRECTIONS:
		var cell=p.cell+dir
		var next=center(cell)
		var d=next.distance_to(a.position_world)/w.TILE
		if d<1.4 or (lure and d<2.) or (flee and d<=distance): continue
		if w.stepping and next==w.step_target: continue
		if not can_enter(cell,p.kind,occupied): continue
		var value=d if flee else -d if pull else rng.randf()
		if value>score: score=value; target=cell
	if flee: p.retreated=true
	if target==p.cell: return
	p.dest=target
	p.heading=Vector2(target-p.cell)

func tick(dt: float):
	if map_id!=w.current: reset()
	if not w.scenes.encounters.has(map_id) or a.data.party.is_empty(): return
	if not a.data.party.any(func(m):return m.hp>0 and not m.get("is_egg",false)): return
	var occupied
	refill-=dt
	for p in population.duplicate():
		p.age+=dt
		var distance=p.pos.distance_to(a.position_world)/w.TILE
		if distance>11. or (p.age>p.life and distance>4. and not p.roamer and not p.mon.get("shiny",false)):
			population.erase(p)
			continue
		if p.cell!=p.dest:
			p.pos=p.pos.move_toward(center(p.dest),w.TILE*dt*(3.2 if p.retreated else 1.65))
			if p.pos.is_equal_approx(center(p.dest)): p.cell=p.dest
			continue
		p.wait-=dt
		if p.wait>0 and not (distance<=3.1 and not p.retreated and int(a.data.get("field_repel_steps",0))>0): continue
		if occupied==null: occupied=w.occupied_tiles()
		plan_step(p,occupied)
		p.wait=rng.randf_range(1.3,3.2)
	if refill<=0 and population.size()<LIMIT:
		if occupied==null: occupied=w.occupied_tiles()
		var placed=spawn_one(occupied)
		refill=.32 if placed and population.size()<3 else 1.35

func contact() -> bool:
	if map_id!=w.current or a.in_battle or w.scenes.active or a.modal!="" or a.dialog!="": return false
	for p in population:
		if p.pos.distance_to(a.position_world)>w.TILE*.62 or p.kind!=w.scenes.habitat(): continue
		population.erase(p)
		w.pending_interact=false
		a.c.click_move=false
		refill=2.
		return w.scenes.meet_wild(p.mon,p.roamer)
	return false

func frame(p: Dictionary) -> Dictionary:
	return a.c.art.frame({"data":p.mon,"walk_time":1. if p.cell!=p.dest else 0.,
		"anim_age":p.age+p.key*.17,"heading":p.heading,"face":1.,"flash":0.})

func label(p: Dictionary) -> String:
	return ("* " if p.mon.get("shiny",false) else "")+a.mon_name(p.mon.id)+"  Lv."+str(p.mon.level)
