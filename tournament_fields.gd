extends RefCounted

const LABELS = ["Crystal cavern", "Indigo stadium", "Grass field", "Rock field", "Water field", "Ice field", "Forest field", "Town field", "Wasteland", "Water & rock", "League / field change"]
const HINTS = ["Original cave", "Open championship court", "Open meadow and flower beds", "Breakable rock cover", "Water slows land Pokémon; islands are safe", "Ice types move 15% faster", "Trunks block shots until broken. Wide attacks pass through.", "Open town plaza", "Cracked earth and rubble", "Water channels with rocky islands", "Random classic field; changes after 3 KOs on either team"]
var active = 0
var rotating = false
var changed = false
var transition = false
var scenery=preload("res://field_scenery.gd").new()

func reset(c, choice: int):
	rotating = choice == 10
	changed = false
	transition = false
	active = c.rng.randi_range(2,5) if rotating else choice
	configure(c)

func configure(c):
	c.rocks.clear()
	var points = []
	if active == 0: points = [Vector2(960,384),Vector2(1440,824),Vector2(1840,240),Vector2(544,944)]
	if active in [3,6,8,9]:
		points = [Vector2(600,340),Vector2(1800,340),Vector2(600,860),Vector2(1800,860),Vector2(1080,430),Vector2(1320,770)]
	for i in points.size():
		var cover={"pos":points[i],"hp":55.0}
		if active==6: cover["tree"]=[1,0,2,1,0,1][i]
		c.rocks.append(cover)

func adventure_field(a,kind:String,fishing:bool=false) -> int:
	if kind=="misty": return 4
	if kind=="brock": return 3
	if not a.world.enabled: return 0 if a.data.map==6 else 6 if a.data.map==3 else 2
	var id=a.world.current
	var zone=a.world.room().type
	if fishing or a.world.scenes.habitat()=="water_mons": return 9 if zone=="MAP_TYPE_UNDERGROUND" else 4
	if "ICEFALL" in id or "SEAFOAM_ISLANDS_" in id: return 5
	if zone=="MAP_TYPE_UNDERGROUND": return 0
	if zone=="MAP_TYPE_INDOOR": return 1
	if "FOREST" in id or "THICKET" in id: return 6
	if zone=="MAP_TYPE_TOWN": return 7
	return 2

func hit_cover(c,obstacle,damage,impact,color,amount):
	if obstacle.hp<=0: return
	obstacle.hp-=damage
	obstacle["struck"]=c.clock_time
	if obstacle.has("tree"):
		c.burst(impact,Color("d4a166") if obstacle.hp<=0 else Color("92c552"),amount)
		if obstacle.hp<=0:
			# Visual-only leaf scatter must not advance the battle RNG.
			for i in 22:
				var speed=Vector2.from_angle(i*2.4)*(55+(i*29)%110)
				c.particles.append({"pos":obstacle.pos-Vector2(0,68),"vel":speed,"life":.65,"max_life":.65,"size":4.,"shape":"leaf","color":Color("f7c55a") if obstacle.tree==2 else Color("78b849")})
	else: c.burst(impact,color,amount)

func intermission(c):
	if not rotating or changed: return
	var lost = 0
	for member in c.player_states:
		if member.hp <= 0: lost += 1
	if lost < 3 and c.enemy_bench.states.filter(func(f):return f.hp<=0).size() < 3: return
	var choices = [2,3,4,5]
	choices.erase(active)
	active = choices[c.rng.randi_range(0,choices.size()-1)]
	changed = true
	transition = true
	configure(c)
	# A new surface appears only after all committed attacks and recalls settle.
	c.player.pos = c.FIELD.size * Vector2(0.34,0.5)
	c.enemy.pos = c.FIELD.size * Vector2(0.66,0.5)
	c.scars.clear()
	c.impacts.clear()
	c.notice = "FIELD CHANGE / " + LABELS[active].to_upper()
	c.notice_time = 4.0

func islands() -> Array:
	return [Vector2(816,600),Vector2(1584,600),Vector2(1200,320),Vector2(1200,880),Vector2(500,330),Vector2(1900,870)]

func in_water(p: Vector2) -> bool:
	if active not in [4,9] or not Rect2(240,170,1920,860).has_point(p): return false
	for center in islands():
		if ((p-center)/Vector2(145,100)).length_squared() <= 1: return false
	return true

func movement(f) -> float:
	var types = preload("res://status_rules.gd").types(f)
	if in_water(f.pos) and "Water" not in types and "Flying" not in types: return 0.78
	if active == 5 and "Ice" in types: return 1.15
	return 1.0

func draw(c):
	match active:
		2,6: scenery.clearing(c,active==6)
		7: scenery.plaza(c)
		_:
			c.draw_rect(c.FIELD,Color("293b50"))
			c.draw_rect(Rect2(140,130,2120,940),Color("446477"))
			scenery.court(c,active)
	# Pale boundary paint and central Poké Ball are shared tournament landmarks.
	var white = Color(0.95,0.96,0.88,0.6)
	c.draw_rect(Rect2(240,170,1920,860),white,false,4)
	c.draw_line(Vector2(1200,170),Vector2(1200,1030),Color(white,0.23),3)
	c.draw_arc(Vector2(1200,600),120,0,TAU,64,Color(white,0.3),4,true)
	c.draw_arc(Vector2(1200,600),25,0,TAU,32,Color(white,0.4),4,true)
	c.draw_line(Vector2(1080,600),Vector2(1175,600),Color(white,0.3),4)
	c.draw_line(Vector2(1225,600),Vector2(1320,600),Color(white,0.3),4)
	if active in [2,6,7]: return
	# Crowd tiers, LED ribbons and protected trainer decks stay on the perimeter.
	for y in [15,46,77,1110,1141,1172]:
		c.draw_rect(Rect2(150,y,2100,26),Color("35465e"))
		for x in range(170,2230,23):
			var col = [Color("b8c9bd"),Color("699fa6"),Color("d3ad8b"),Color("9c8db0")][(x/23+y)%4]
			c.draw_circle(Vector2(x,y+7),3.5,col)
			c.draw_rect(Rect2(x-4,y+12,8,7),col.darkened(0.25))
	for y in [135,1060]:
		c.draw_rect(Rect2(145,y,2110,6),Color("73c8d4"))
	scenery.perimeter(c,active)
	for x in [77,2323]:
		c.draw_rect(Rect2(x-45,575,90,120),Color("a8b9c1"))
		c.draw_rect(Rect2(x-40,580,80,108),Color("4b6077"))
		c.draw_line(Vector2(x-35,690),Vector2(x+35,690),Color("e2d4a5"),4)

func tests(c):
	for choice in range(11):
		reset(c,choice)
		c.check(active>=0 and active<10,"Every arena choice resolves to a playable field")
		for rock in c.rocks:
			c.check(rock.pos.distance_to(Vector2(816,600))>100 and rock.pos.distance_to(Vector2(1584,600))>100,"Terrain leaves spawn positions clear")
	active = 4
	c.check(not in_water(Vector2(816,600)) and in_water(Vector2(1200,600)),"Water islands and channels match their visual areas")
	var f = {"pos":Vector2(1200,600),"data":{"types":["Fire"]}}
	c.check(movement(f)==0.78,"Land Pokémon wade slower")
	f.data.types = ["Water"]
	c.check(movement(f)==1.0,"Water Pokémon swim freely")
	active = 5
	f.data.types = ["Ice"]
	c.check(movement(f)==1.15,"Ice types have ice field mobility")
	c.pick(25,7)
	c.team_mode = true
	c.start_match()
	reset(c,10)
	var first = active
	c.enemy_bench.states[0].hp=0
	c.enemy_bench.states[2].hp=0
	c.enemy_bench.activate(c,5)
	intermission(c)
	c.check(active==first and not changed,"No early field change")
	c.enemy_bench.states[5].hp=0
	c.enemy_bench.activate(c,1)
	intermission(c)
	c.check(active!=first and changed,"Three knockouts trigger a different field")
	first = active
	intermission(c)
	c.check(active==first,"Only one halftime change per match")
	c.team_mode = true
	c.start_match()
	reset(c,10)
	first = active
	c.enemy_active = 0
	for i in range(3): c.player_states[i].hp = 0
	intermission(c)
	c.check(active!=first and changed,"Player losses also trigger halftime")
	c.arena_choice.select(4)
	c.start_match()
	c.check(active==4 and c.rocks.is_empty(),"Menu selection loads the water field without hidden rocks")
	c.arena_choice.select(10)
	c.start_match()
	first = active
	for i in range(3):
		c.enemy.hp = 0
		c.finish_round()
		c.shots.clear()
		c.result_time = c.FAINT_RESULT_TIME
		c.advance_team()
	c.check(changed and active!=first and c.enemy.hp>0,"Full team battle changes field at the third knockout")
	c.arena_choice.select(0)
	c.pick(25,7)
	reset(c,0)
