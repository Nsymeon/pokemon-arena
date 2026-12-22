extends RefCounted

# Six isolated props in two rows. Anchor at the feet, not the sprite center.
const ROOTS=[.88,.89,.88,.84,.83,.83]
var atlas: Texture2D
var meadow: Texture2D
var paving: Texture2D
var surfaces: Texture2D

func load_art(path):
	var image=Image.load_from_file("res://assets/"+path+".png")
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func prop(c,kind:int,p:Vector2,size:float,tint=Color.WHITE):
	if not atlas: atlas=load_art("field-grove")
	var cell=atlas.get_size()/Vector2(3,2)
	var region=Rect2(Vector2(kind%3,kind/3)*cell,cell)
	var target=Rect2(p-Vector2(.5,ROOTS[kind])*size,Vector2.ONE*size)
	c.draw_texture_rect_region(atlas,target,region,tint)

func plaza(c):
	if not paving: paving=load_art("field-plaza")
	c.draw_texture_rect(paving,c.FIELD,false,Color("d9d3c8"))
	for x in [142,2258]:
		for y in [394,908]:
			prop(c,0 if y==394 else 2,Vector2(x,y),176)
			prop(c,5,Vector2(x+37,y+12),84)
	var center=c.FIELD.get_center()
	for radius in [116,134,168]:
		c.draw_arc(center,radius,0,TAU,90,Color("9b543c94"),5,true)
	for i in 32:
		var ray=Vector2.from_angle(i*TAU/32.)
		c.draw_line(center+ray*139,center+ray*163,Color("91504368"),12,true)

func court(c,active):
	if not surfaces: surfaces=load_art("field-surfaces")
	var cell=surfaces.get_size()*.5
	var source=Vector2.ZERO
	var tint=Color.WHITE
	match active:
		1:
			source=cell
			tint=Color("82b297")
		3,8:
			source.y=cell.y
			tint=Color("cdb99e") if active==3 else Color("f09479")
		5:
			source.x=cell.x
			tint=Color("d9edf9")
		4,9: tint=Color("abd4e1") if active==4 else Color("799ba7")
	var region=Rect2(source,cell).grow(-3)
	var court_rect=Rect2(240,170,1920,860)
	c.draw_texture_rect_region(surfaces,court_rect,region,tint)
	if active==1:
		for x in range(240,2160,240):
			c.draw_rect(Rect2(x,170,120,860),Color("defbc51c"))
	if active in [4,9]:
		for i in 96:
			var t=c.clock_time*1.9+i*2.39
			var p=Vector2(268+(i*751)%1860+sin(t)*12,190+(i*307)%820)
			var alpha=pow(maxf(0.,sin(t)),5.)
			c.draw_line(p-Vector2(6,0),p+Vector2(6,0),Color(1,1,1,alpha*.8),2,true)
			c.draw_line(p-Vector2(0,4),p+Vector2(0,4),Color(1,1,1,alpha*.55),1,true)
		for p in c.fields.islands(): shores(c,p,active==4)

func clearing(c,forest:bool):
	if not meadow: meadow=load_art("field-clearing")
	c.draw_texture_rect(meadow,c.FIELD,false,Color("bdd9ae") if forest else Color.WHITE)
	# All perimeter trunks are outside the playable rectangle. The bottom
	# crowns end below the white line so they can't cover a landing zone.
	for i in 19:
		var x=72+i*126
		var kind=[1,0,1,1,2,0,1][i%7] if forest else [0,0,2,0][i%4]
		if forest or i%3!=1:
			prop(c,kind,Vector2(x,126+sin(i*3.2)*15),170+(i*19)%53)
			prop(c,kind,Vector2(x+22,1199),148+(i*11)%34)
		for y in [135,1064]:
			prop(c,5,Vector2(x+sin(i*12+y)*34,y+10),57+(i*17)%30)
	for x in [125,2275]:
		for y in [300,442,892,1020]:
			prop(c,1 if forest else 0,Vector2(x,y),174+(y%43))
			prop(c,5,Vector2(x+46,y+6),86)
	for i in range(32 if forest else 18):
		var t=c.clock_time*(.55+(i%5)*.11)+i*13.7
		var p=Vector2(fposmod(i*719+t*32,2240)+80,fposmod(i*331+t*54+sin(t)*19,1040)+80)
		var v=Vector2.from_angle(t*.9)*4
		c.draw_line(p-v,p+v,Color("ffe39199") if i%3==0 else Color("b0cd5199"),2.6,true)

func cover(c,obstacle):
	var p:Vector2=obstacle.pos
	var tree=obstacle.has("tree")
	if obstacle.hp<=0:
		c.draw_ellipse(p,Vector2(29,10),Color("19281b4d"))
		if tree: prop(c,3,p,59)
		else:
			for i in 4: prop(c,4,p+Vector2(i*12-18,sin(i*5)*8),12+(i*7)%11)
		return
	var flash=clampf(1.-(c.clock_time-obstacle.get("struck",-1.))*5.,0.,1.)
	var shift=Vector2(sin(flash*10)*flash*5,0)
	c.draw_ellipse(p+Vector2(8,6),Vector2(40,15),Color("13272e47"))
	if tree:
		c.draw_ellipse(p+Vector2(36,15),Vector2(78,26),Color("1a361b38"))
		var opacity=1.
		for fighter in c.allies()+c.foes():
			var delta:Vector2=fighter.pos-p
			if delta.y<10 and delta.y> -174:
				opacity=minf(opacity,lerpf(.36,1.,smoothstep(56.,122.,absf(delta.x))))
		prop(c,obstacle.tree,p+shift,177,Color(1.+flash*.5,1.,1.,opacity))
		c.draw_arc(p,25,.15,PI-.15,18,Color("ffe7a4c4"),2,true)
	else:
		prop(c,4,p+shift,79,Color(1.+flash*.5,1.,1.))
	if obstacle.hp<55:
		c.bar(p+Vector2(-22,24),44,obstacle.hp/55.,Color("ffcc6d"),4)

func shores(c,center,grass:bool):
	var wave=sin(c.clock_time*2.2+center.x*.3+center.y)
	for layer in [1,0]:
		var r=Vector2(149,103)+Vector2.ONE*(wave*3+layer*7)
		c.draw_ellipse(center,r,Color("7ee3e748") if layer==1 else Color("ddfffda3"))
	c.draw_ellipse(center,Vector2(145,100),Color("e6cc97") if grass else Color("b6a58b"))
	# Only the inner vegetation varies. The sand follows the exact safe ellipse.
	var points=PackedVector2Array()
	var uvs=PackedVector2Array()
	for i in 48:
		var ray=Vector2.from_angle(i*TAU/48.)
		var offset=ray*(1.+.026*sin(i*1.7+center.x)+.031*sin(i*.8))
		points.append(center-Vector2(0,3)+offset*Vector2(130,86))
		uvs.append(Vector2(.75 if grass else .25,.75)+offset*.21)
	c.draw_polygon(points,PackedColorArray([Color("b2cba8") if grass else Color("b4a78e")]),uvs,surfaces)
	for i in 10:
		var p=center+Vector2.from_angle(i*2.4)*Vector2(132,91)
		c.draw_ellipse(p,Vector2(3+i%3,2),Color("fff3dc94"))
	if grass: prop(c,5,center+Vector2(-72,-55),52)

func perimeter(c,active):
	for i in 10:
		var x=350+i*190
		for y in [152,1080]:
			match active:
				1:
					c.draw_rect(Rect2(x-75,y-8,150,14),Color("13394c"))
					for j in 9:
						var glow=.6+.4*sin(c.clock_time*3+j*.35+i)
						c.draw_rect(Rect2(x-71+j*16,y-6,13,10),Color(.52,.96,1.,glow))
				3,8,9: prop(c,4,Vector2(x,y),72+(i*13)%24,Color("ffbd94") if active==8 else Color.WHITE)
				4: prop(c,5,Vector2(x,y),78)
				5: prop(c,1,Vector2(x,y),96,Color(.86,1.,1.5))
