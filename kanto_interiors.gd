extends RefCounted
# Visual interpretation of solid metatiles. IDs above 0x280 are local to
# a tileset: a plant in one building can be a wall in the next.
const TOWER="MAP_SILPH_CO_"
const CONDO="MAP_CELADON_CITY_CONDOMINIUMS_"
const STORE="MAP_CELADON_CITY_DEPARTMENT_STORE_"
const HOTEL="MAP_CELADON_CITY_HOTEL"
const CAFE="MAP_CELADON_CITY_RESTAURANT"
const GARDEN="MAP_CELADON_CITY_GYM"
const ARCADE="MAP_CELADON_CITY_GAME_CORNER"

static func theme(id: String) -> String:
	if id.begins_with(TOWER): return "office"
	if id.begins_with(CONDO): return "residence"
	if id.begins_with(STORE): return "shop"
	if id.begins_with("MAP_ROCKET_HIDEOUT_B"): return "hideout"
	if id in [HOTEL,CAFE,GARDEN,ARCADE]: return "city"
	return ""

static func floor_style(id: String) -> int:
	if id.begins_with(TOWER) or id.begins_with("MAP_ROCKET_HIDEOUT_B"): return 0
	if id.begins_with(CONDO): return 1
	if id in [HOTEL,ARCADE]: return 2
	if id==GARDEN: return 3
	return 4

static func office_tile(tile: int) -> String:
	match tile:
		0x272,0x273,0x276,0x277,0x27a,0x27b,0x27e,0x27f,0x352,0x353,0x358,0x359,0x35a,0x35b,0x360,0x361: return "sill"
		0x355,0x356: return "plant"
		0x343,0x344,0x34b,0x34c,0x38a,0x38b,0x38c,0x38d: return "glass"
		0x37b,0x37c,0x385: return "files"
		0x2b8,0x2b9,0x2ba,0x2bb,0x31c,0x31d,0x323,0x324,0x325,0x36d,0x36e,0x36f,0x388,0x389: return "desk"
		0x3ad,0x3ae,0x3af,0x3b5,0x3b6,0x3b7,0x3bd,0x3be,0x3bf,0x3a8: return "conference"
		0x39d,0x39e,0x39f: return "sofa"
		0x3a2,0x3a4: return "bed"
		0x3de,0x3df: return "fountain"
		0x310,0x311,0x318,0x319,0x392,0x393,0x394,0x395,0x99: return "crate"
		0x397,0x398: return "files"
	return "wall"

static func residence_tile(tile: int) -> String:
	match tile:
		0x2a2,0x2a3,0x2aa,0x2ab,0x2b6,0x2b7,0x2be,0x2bf,0x308,0x309,0x30c,0x30d,0x310,0x311,0x314,0x315: return "sill"
		0x2d0,0x2d1: return "plant"
		0x2e5,0x2e6,0x2e7: return "sofa"
		0x2cd,0x2ce,0x2cf,0x2d5,0x2d6,0x2d7,0x2dd,0x2de,0x2df: return "conference"
		0x29d,0x29e,0x29f: return "desk"
		0x99,0x2b5: return "crate"
	return "wall"

static func city_tile(id: String, tile: int, z: int) -> String:
	match id:
		HOTEL:
			if tile==0x289: return "plant"
			if tile in [0x292,0x293,0x29a,0x29b]: return "dining"
			if tile in [0x298,0x299]: return "sill"
			if tile==0x288: return "counter"
		CAFE:
			if tile in [0x2e1,0x2e7]: return "counter"
			if z>1: return "dining"
		GARDEN:
			if tile in [0x28d,0x295,0x2be,0x2bf]: return "hedge"
			if tile==0x2b9: return "stone"
			if tile==0x175: return "base"
		ARCADE:
			if tile in [0x2b8,0x2b9,0x2c0,0x2c1]: return "arcade"
			if tile in [0x29b,0x2a3,0x2a5,0x2a6,0x2a7,0x2ad,0x2ae,0x2af,0x2cf,0x2d7]: return "counter"
			if z>1: return "plant"
	return "wall"

static func hideout_tile(tile: int) -> String:
	if tile in [0x308,0x309]: return "plant"
	if tile in [0x99,0x310,0x311,0x318,0x319]: return "crate"
	if tile in [0x320,0x321,0x322]: return "sofa"
	if tile in [0x305,0x306,0x307]: return "files"
	if tile>=0x313 and tile<=0x32f or tile>=0x2b8 and tile<=0x2bb: return "desk"
	if tile>=0x251 and tile<=0x278: return "sill"
	return "wall"

static func structural_tile(id: String, tile: int) -> String:
	# Non-interactive wall panels and columns in other large indoor tilesets.
	if id.begins_with("MAP_POKEMON_MANSION_"):
		if tile>=0x2a0 and tile<=0x2b4 or tile in [0x2bd,0x378,0x379]: return "wall"
		if tile in [0x303,0x304,0x2f3,0x2f4,0x2fb,0x2fc]: return "wall"
	if id.begins_with("MAP_POKEMON_TOWER_"):
		if tile in [0x291,0x293,0x296]: return "memorial"
		if tile in [0x288,0x28a,0x28b,0x28c,0x28d,0x290,0x298,0x2a0]: return "wall"
	if id.begins_with("MAP_SSANNE_") and id.ends_with("_CORRIDOR"):
		if tile>=0x283 and tile<=0x295 or tile in [0x2a6,0x2a7,0x2ad]: return "wall"
	if id.begins_with("MAP_UNDERGROUND_PATH_") and id.ends_with("_TUNNEL"):
		if tile in [0x28d,0x293,0x28f,0x2a4,0x2a5,0x2a6]: return "wall"
	if id=="MAP_SAFFRON_CITY_GYM" and tile!=0x28e: return "wall"
	if id=="MAP_VIRIDIAN_CITY_GYM" and tile>=0x298 and tile<=0x2a8: return "wall"
	if id=="MAP_CINNABAR_ISLAND_GYM" and tile>=0x285 and tile<=0x2b0: return "wall"
	if id=="MAP_POWER_PLANT" and tile>=0x289 and tile<=0x2ae: return "wall"
	return ""

static func role(style: String, id: String, tile: int, kind: String, z: int) -> String:
	if kind=="table" and style!="": return "counter"
	if kind=="cabinet" and style=="shop": return "stock"
	if kind not in ["wall","furniture"]: return ""
	if style!="" and "ELEVATOR" in id: return "wall"
	if id==STORE+"ROOF":
		if tile in [0x325,0x32d]: return "vending"
		if tile in [0x34b,0x34c,0x353,0x354]: return "dining"
		if z>=10 or z==0: return "base"
		return "wall" if tile in [0x336,0x337,0x33f,0x33d,0x33c,0x33e,0x345,0x344,0x346] else "sill"
	if id==CONDO+"ROOF":
		if tile in [0x348,0x349,0x34a,0x34b]: return "plant"
		if z>=19 or z==0: return "base"
		return "wall" if (tile>=0x31d and tile<=0x31f) or tile in [0x325,0x326,0x327,0x330,0x331,0x332,0x333,0x338,0x33a,0x33b,0x337] else "sill"
	if id==CONDO+"ROOF_ROOM":
		if tile==0x2ac: return "desk"
		return "wall" if z<=1 else "cabinet"
	match style:
		"office": return office_tile(tile)
		"hideout": return hideout_tile(tile)
		"residence": return residence_tile(tile)
		"city": return city_tile(id,tile,z)
		"shop":
			if tile in [0x2c6,0x2c7,0x323]: return "plant"
			if tile in [0x2fb,0x313,0x314]: return "counter"
			if tile in [0x30d,0x30e,0x30f,0x2df,0x2f7]: return "glass"
			if z>=2 and tile not in [0x2b0,0x2b1]: return "sill"
			return "wall"
	return "wall" if kind=="wall" else ""

static func classify(id,room,meta,events,excluded: Array) -> Dictionary:
	var roles={}
	if meta.outdoor or meta.cave: return roles
	var style=theme(id)
	var width=int(room.width)
	var reserved={}
	for index in excluded: reserved[int(index)]=true
	for warp in room.warps: reserved[int(warp.y)*width+int(warp.x)]=true
	for edits in events.get("patches",{}).values():
		for edit in edits: reserved[int(edit.y)*width+int(edit.x)]=true
	for i in room.cells.size():
		if reserved.has(i) or not int(room.cells[i])&0xc00: continue
		var tile=int(room.cells[i])&1023
		if tile in [0x1a,0x1b,0x1c]: continue
		var kind=meta.tiles[i]
		var z=int(i/width)
		var name=role(style,id,tile,kind,z)
		# Other tilesets keep their bespoke furnishings. Join plain rear
		# wall panels only when backed by a known wall and free of actions.
		if style=="" and kind=="furniture" and int(events.behavior[i]) in [0,8]:
			name=structural_tile(id,tile)
			if z==1 and meta.tiles[i-width]=="wall" and name=="":
				if not ("LAB" in id or "MART" in id or "MUSEUM" in id or "GYM" in id): name="wall"
		if name!="": roles[i]=name
	return roles


static func build(kit,id,room,roles: Dictionary):
	var width=int(room.width)
	var style=theme(id)
	var cool=style in ["office","hideout"] or id=="MAP_POWER_PLANT"
	var trim="33616e" if cool else "526e56" if style=="residence" or id==GARDEN else "755b59"
	var accent="67d1cd" if cool else "ebbb6a"
	var used={}
	var parts=roles.duplicate()
	# Recess the far edge of two-tile dividers so the first walkable row
	# behind them remains visible from the fixed overhead camera.
	for i in roles:
		if roles[i]=="wall" and roles.get(i+width)=="wall" and roles.get(i-width)!="wall":
			if i>=2*width and (int(room.cells[i-width])&0xc00)==0:
				parts[i]="ledge"
	# One continuous solid per rectangle, and one molding per exposed edge.
	# In particular, interior corners have no seams between individual tiles.
	for index in roles:
		if used.has(index): continue
		var name=parts[index]
		var x=index%width
		var z=int(index/width)
		var span=1
		var depth=1
		while x+span<width and parts.get(index+span)==name and not used.has(index+span): span+=1
		while true:
			var full=true
			for dx in span:
				var next=index+depth*width+dx
				if used.has(next) or parts.get(next)!=name:
					full=false
					break
			if not full: break
			depth+=1
		for dz in depth:
			for dx in span: used[index+dz*width+dx]=true
		var p=Vector3(x+span*.5,0,z+depth*.5)
		var size=Vector2(span,depth)
		if name in ["wall","sill","base","ledge"]:
			var h=1.48 if name=="wall" else .28 if name=="sill" else .13 if name=="base" else .72
			if id=="MAP_SAFFRON_CITY_GYM" and name=="ledge": h=.12
			var body="plaster_bdd1d3" if cool else "plaster_e1d5b9"
			kit.stamp("box",p+Vector3.UP*(h-.09)*.5,Vector3(span,h-.09,depth),body)
			var cap="668493" if cool else "wood_a8805c"
			if name=="base": cap=trim
			if name=="ledge": cap="587685" if cool else "wood_87634b"
			kit.stamp("box",p+Vector3.UP*(h-.045),Vector3(span,.09,depth),cap)
			if name=="ledge":
				kit.stamp("box",p+Vector3(0,h+.016,-depth*.5+.1),Vector3(span,.032,.12),accent)
		else:
			fixture(kit,id,name,p,size,trim,accent)
	for i in roles:
		if parts[i]!="wall": continue
		var x=i%width
		var face=Vector3(x+.5,0,int(i/width)+1.)
		for side in [-1,1]:
			if x+side>=0 and x+side<width and parts.get(i+side)=="wall": continue
			var post=face+Vector3(side*.43,1.494,-.5)
			kit.stamp("box",post,Vector3(.14,.032,1.),trim)
			kit.stamp("box",post-Vector3.RIGHT*side*.1,Vector3(.038,.031,1.),accent)
		if parts.get(i-width)!="wall":
			kit.stamp("box",face+Vector3(0,1.49,-.93),Vector3(1,.018,.14),trim)
		if parts.get(i+width)=="wall": continue
		decorate(kit,id,face,int(room.cells[i])&1023,trim,accent)
		if x>0 and parts.get(i-1)=="wall" and parts.get(i+width-1)!="wall": continue
		var length=1
		while x+length<width and parts.get(i+length)=="wall" and parts.get(i+width+length)!="wall": length+=1
		var edge=face+Vector3.RIGHT*(length-1)*.5
		kit.stamp("box",edge+Vector3(0,.19,.014),Vector3(length,.38,.032),trim)
		kit.stamp("box",edge+Vector3(0,.39,.025),Vector3(length,.045,.055),accent)
		kit.stamp("box",edge+Vector3(0,.06,.034),Vector3(length,.12,.07),"354858" if cool else "604b3f")
		kit.stamp("box",edge+Vector3(0,1.37,.024),Vector3(length,.12,.055),trim)
		kit.stamp("box",edge+Vector3(0,1.45,-.04),Vector3(length,.075,.19),"d7e5df" if cool else "f1d8a6")
		kit.stamp("box",edge+Vector3(0,1.494,-.19),Vector3(length,.025,.11),trim)
		if length>=4:
			for side in [-1,1]:
				kit.stamp("box",edge+Vector3(side*(length*.5-.07),.87,.02),Vector3(.12,.94,.06),trim)
			# Narrow recessed lights break up the long corporate corridors.
			if cool:
				for bay in int(length/4):
					var light=edge+Vector3((bay+.5)*length/int(length/4)-length*.5,1.31,.075)
					kit.stamp("box",light,Vector3(1.35,.105,.15),"476575")
					kit.stamp("box",light+Vector3(0,-.015,.08),Vector3(1.22,.07,.02),"b9ffff")

static func decorate(kit,id,p,tile,trim,accent):
	var office=id.begins_with(TOWER)
	var condo=id.begins_with(CONDO)
	var shop=id.begins_with(STORE)
	var pt=p+Vector3(0,.86,.062)
	if (office and tile==0x342) or (shop and tile==0x285 and not id.ends_with("ROOF")):
		# The doors sit against the back wall, behind the actual elevator trigger.
		kit.stamp("box",pt+Vector3.DOWN*.16,Vector3(1.35,1.40,.11),trim)
		for side in [-1,1]:
			kit.stamp("box",pt+Vector3(side*.27,-.23,.068),Vector3(.52,1.24,.05),"8aa3b0")
			kit.stamp("box",pt+Vector3(side*.08,-.27,.1),Vector3(.045,.65,.025),"cfdfdf")
		kit.stamp("box",pt+Vector3(0,.45,.08),Vector3(.5,.12,.04),accent)
	elif (condo and tile in [0x2f9,0x2c2,0x2c3]) or (id==GARDEN and tile==0x28c) or (id==HOTEL and tile in [0x28a,0x28b]) or (id==CAFE and tile==0x2d0):
		kit.home_window(pt)
	elif (office and tile in [0x365,0x366]) or (condo and tile==0x2c0):
		var length=.81 if tile==0x365 else 1.63
		if length>1: pt.x+=.5
		kit.stamp("box",pt,Vector3(length,.78,.09),trim)
		kit.stamp("box",pt+Vector3(0,0,.052),Vector3(length-.06,.72,.025),accent)
		kit.stamp("box",pt+Vector3(0,0,.069),Vector3(length-.15,.63,.015),"76b7cf")
		kit.stamp("ball",pt+Vector3(length*.16,.115,.084),Vector3(.2,.2,.025),"ffe1a0")
		kit.stamp("ball",pt+Vector3(-length*.1,-.12,.088),Vector3(length*.59,.32,.022),"407d74")
		kit.stamp("ball",pt+Vector3(length*.13,-.19,.099),Vector3(length*.53,.22,.02),"96b765")
	elif id==ARCADE and tile==0x2bf:
		pt.y+=.36
		kit.stamp("box",pt+Vector3.UP*.15,Vector3(.88,1.08,.085),"ede0bf")
		kit.stamp("box",pt+Vector3(0,.15,.051),Vector3(.76,.97,.025),"a52e41")
		kit.stamp("ball",pt+Vector3(0,.31,.076),Vector3(.53,.53,.03),"f3ca69")
		for row in 2: kit.stamp("box",pt+Vector3(0,-.04-.12*row,.08),Vector3(.56,.052,.025),"fff2d6")
	elif (office and tile in [0x387,0x271]) or (condo and tile in [0x293,0x2fb,0x33b]) or (shop and tile in [0x28f,0x344]) or (id.begins_with("MAP_ROCKET_HIDEOUT_B") and tile==0x293):
		kit.stamp("box",pt,Vector3(.68,.65,.08),trim)
		kit.stamp("box",pt+Vector3(0,0,.052),Vector3(.57,.54,.04),"faf0d7")
		for line in 3: kit.stamp("box",pt+Vector3(0,.13-line*.13,.08),Vector3(.4,.055,.022),accent if line==0 else trim)

static func fixture(kit,id,name,p,size,trim,accent):
	var w=size.x
	var d=size.y
	match name:
		"counter": kit.counter(p,size,id)
		"dining": kit.dining_table(p,size)
		"stock":
			if d==1: kit.shop_shelf(p,w)
			else:
				for row in int(d): kit.shop_shelf(p+Vector3(0,0,row-(d-1)*.5),w)
		"sofa":
			var fabric="bd6e47" if id.begins_with(TOWER) else "44799d"
			kit.stamp("softbox",p+Vector3.UP*.18,Vector3(w-.05,.32,.82),trim)
			kit.stamp("softbox",p+Vector3(0,.66,-.32),Vector3(w-.05,.69,.27),fabric)
			for side in [-1,1]: kit.stamp("softbox",p+Vector3(side*(w*.5-.135),.48,0),Vector3(.25,.42,.89),fabric)
			for cushion in int(w):
				kit.stamp("softbox",p+Vector3((cushion+.5-w*.5)*(w-.52)/w,.41,.13),Vector3((w-.55)/w,.2,.68),"e79460" if id.begins_with(TOWER) else "87b8c5")
		"desk","conference","glass":
			var top="wood_d9ac69" if name=="conference" else "aacbcf" if name=="glass" else "dddbc9"
			for side in [-1,1]:
				kit.stamp("box",p+Vector3(side*(w*.5-.22),.34,0),Vector3(.16,.68,d-.32),trim)
			kit.stamp("softbox",p+Vector3.UP*.68,Vector3(w-.08,.15,d-.08),trim)
			kit.stamp("softbox",p+Vector3.UP*.79,Vector3(w-.05,.09,d-.05),top)
			if name=="desk" and w>=2:
				var station=p+Vector3(-w*.5+.65,.84,-d*.5+.33)
				kit.stamp("box",station+Vector3.UP*.17,Vector3(.13,.34,.1),trim)
				kit.stamp("softbox",station+Vector3.UP*.42,Vector3(.83,.58,.12),"314251")
				kit.stamp("box",station+Vector3(0,.42,.065),Vector3(.71,.46,.02),"69acbe")
				kit.stamp("box",station+Vector3(0,.04,.42),Vector3(.64,.07,.29),trim)
				for row in 3: kit.stamp("box",station+Vector3(0,.08,.33+.08*row),Vector3(.56,.012,.04),"aec2bd")
				kit.stamp("box",p+Vector3(w*.5-.48,.853,.1),Vector3(.54,.035,.68),"f6f1dc",.16)
				kit.stamp("box",p+Vector3(w*.5-.48,.88,.13),Vector3(.38,.025,.06),accent,.16)
			elif name=="conference":
				kit.stamp("softbox",p+Vector3.UP*.85,Vector3(w*.58,.03,d*.68),trim)
				kit.furnishing(p+Vector3.UP*.86,"plant")
			elif name=="glass":
				kit.stamp("box",p+Vector3.UP*.84,Vector3(w-.24,.035,d-.24),"7fb3c7")
				kit.stamp("box",p+Vector3.UP*.86,Vector3(w*.5,.014,.07),"d3ecec",.24)
		"crate":
			kit.stamp("box",p+Vector3.UP*.38,Vector3(w-.07,.76,d-.07),"wood_b17c4c")
			for side in [-1,1]: kit.stamp("box",p+Vector3(side*w*.3,.4,0),Vector3(.09,.81,d-.04),"79553b")
		"fountain":
			kit.stamp("box",p+Vector3.UP*.028,Vector3(w,.05,d),"489eaf")
			kit.stamp("cylinder",p+Vector3.UP*.2,Vector3(.78,.4,.78),"81c2d0")
			kit.stamp("cylinder",p+Vector3.UP*.56,Vector3(.24,.62,.24),"bce9ec")
			kit.stamp("ball",p+Vector3.UP*.85,Vector3(.64,.22,.64),"94d8e6")
		_:
			for dx in int(w):
				for dz in int(d):
					var at=p+Vector3(dx-(w-1)*.5,0,dz-(d-1)*.5)
					match name:
						"hedge": kit.tree(at,dx+dz,true)
						"memorial":
							kit.stamp("box",at+Vector3.UP*.1,Vector3(.8,.2,.65),"625b79")
							kit.stamp("softbox",at+Vector3.UP*.48,Vector3(.57,.72,.34),"958ca6")
							kit.stamp("box",at+Vector3(0,.52,.18),Vector3(.34,.26,.025),"655f79")
						"stone":
							kit.stamp("box",at+Vector3.UP*.3,Vector3(.74,.6,.74),"878a83")
							kit.stamp("ball",at+Vector3.UP*.89,Vector3(.71,.76,.71),"b3b8ad")
						"arcade":
							var side=1 if (dx==1 or at.x<1) else -1
							kit.stamp("softbox",at+Vector3.UP*.4,Vector3(.94,.8,.93),"51384c")
							kit.stamp("softbox",at+Vector3.UP*.83,Vector3(.95,.12,.94),"b65654")
							kit.stamp("softbox",at+Vector3(-side*.16,1.01,0),Vector3(.52,.3,.86),"374353")
							kit.stamp("box",at+Vector3(-side*.16,1.17,0),Vector3(.37,.03,.69),"ffdf95")
							for row in 3:
								kit.stamp("ball",at+Vector3(-side*.16,1.2,(row-1)*.21),Vector3(.17,.05,.17),["c54d54","4b9d93","6470b1"][posmod(row+dz,3)])
								kit.stamp("cylinder",at+Vector3(side*.31,.91,(row-1)*.18),Vector3(.1,.045,.1),"ffda71")
						"files","vending":
							kit.stamp("softbox",at+Vector3.UP*.63,Vector3(.96,1.26,.9),trim)
							kit.stamp("box",at+Vector3(0,1,.46),Vector3(.83,.37,.025),"8cc9ce")
							for bar in 3:
								kit.stamp("box",at+Vector3((bar-1)*.23,1,.48),Vector3(.15,.23,.02),["f7e4b6","c4ebde","ee9b7c"][bar])
							kit.stamp("box",at+Vector3(0,.57,.46),Vector3(.56,.08,.04),accent)
						_: kit.furnishing(at,name,dx+dz,id)
