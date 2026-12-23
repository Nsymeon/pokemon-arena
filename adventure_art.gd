extends Control
# Resolution independent illustrations for the Adventure screens.
var design=""
var tint=Color.WHITE

func _draw():
	if design=="valley":
		draw_set_transform(Vector2.ZERO,0,size/Vector2(1280,960))
		valley()
		return
	draw_set_transform(Vector2.ZERO,0,size/64.)
	match design:
		"book":
			rounded(Rect2(10,6,44,52),8,"bf4057")
			rounded(Rect2(10,5,44,49),8,"fa6570")
			draw_line(Vector2(19,5),Vector2(19,54),Color("c6374e"),3)
			rounded(Rect2(24,13,24,16),4,"183e59")
			rounded(Rect2(27,16,18,10),2,"85e3ea")
			draw_circle(Vector2(30,40),4,Color.WHITE)
			draw_circle(Vector2(43,40),4,Color("ffdf73"))
		"bag":
			rounded(Rect2(22,4,20,19),6,"925129")
			rounded(Rect2(6,29,52,25),6,"c27038")
			rounded(Rect2(11,10,42,49),12,"faad44")
			rounded(Rect2(11,10,42,21),8,"ffcf5f")
			rounded(Rect2(17,35,30,18),5,"d87235")
			draw_line(Vector2(19,40),Vector2(45,40),Color("ffdf95"),3)
			rounded(Rect2(28,24,8,11),2,"fff2bd")
		"journal":
			rounded(Rect2(11,8,43,50),6,"257b85")
			rounded(Rect2(11,5,43,49),6,"45c7ac")
			rounded(Rect2(18,10,30,38),3,"fffbeb")
			for y in [16,25,34,43]: draw_line(Vector2(8,y),Vector2(21,y),Color("174760"),4)
			for y in [18,25,32]: draw_line(Vector2(26,y),Vector2(43,y),Color("42aa9a"),2.5)
			draw_colored_polygon([Vector2(35,37),Vector2(44,37),Vector2(44,55),Vector2(39,51),Vector2(35,55)],Color("fe705f"))
		"save":
			rounded(Rect2(8,7,48,50),7,"356aa8")
			rounded(Rect2(8,5,48,48),7,"599ded")
			rounded(Rect2(17,5,27,19),2,"1e506f")
			rounded(Rect2(32,7,8,14),1,"b7e0f7")
			rounded(Rect2(17,30,30,23),3,"fffbed")
			for y in [37,44]: draw_line(Vector2(21,y),Vector2(43,y),Color("79b6dd"),2)
		"gear":
			for i in 8:
				var p=Vector2.from_angle(i*PI/4)
				draw_line(Vector2(32,32)+p*16,Vector2(32,32)+p*28,Color("889ade"),11)
			draw_circle(Vector2(32,32),22,Color("889ade"))
			draw_circle(Vector2(32,32),13,Color("505c99"))
			draw_circle(Vector2(32,32),9,Color("e9edff"))
		"mart":
			rounded(Rect2(9,20,46,36),4,"277daf")
			rounded(Rect2(15,31,16,14),2,"b9f4f4")
			rounded(Rect2(36,31,13,25),2,"153e5e")
			for i in 5:
				var x=4.+11.2*i
				var shade=Color("f86d69") if i%2==0 else Color("fff3db")
				draw_colored_polygon([Vector2(10+i*8.8,8),Vector2(18.8+i*8.8,8),Vector2(x+11.2,21),Vector2(x,21)],shade)
				draw_circle(Vector2(x+5.6,21),5.6,shade)
		"med":
			rounded(Rect2(22,5,20,15),3,"39799a")
			rounded(Rect2(13,16,38,43),9,"459fc4")
			rounded(Rect2(15,24,34,26),5,"effafe")
			draw_line(Vector2(32,28),Vector2(32,46),Color("f85868"),6)
			draw_line(Vector2(23,37),Vector2(41,37),Color("f85868"),6)
		"disc":
			draw_circle(Vector2(32,32),26,Color("5981c4"))
			draw_circle(Vector2(32,30),24,Color("8dd9fa"))
			draw_arc(Vector2(32,30),17,PI,PI*1.52,12,Color.WHITE,7,true)
			draw_circle(Vector2(32,30),8,Color("275775"))
		"plus":
			draw_circle(Vector2(32,32),28,tint)
			draw_line(Vector2(32,18),Vector2(32,46),Color.WHITE,5)
			draw_line(Vector2(18,32),Vector2(46,32),Color.WHITE,5)
		"badge":
			var pts=PackedVector2Array()
			for i in 6: pts.append(Vector2(32,32)+Vector2.from_angle(i*PI/3-PI/2)*29)
			draw_colored_polygon(pts,tint)
			draw_polyline([Vector2(12,21),Vector2(32,10),Vector2(52,21)],Color(1,1,1,.6),3,true)
			draw_line(Vector2(32,19),Vector2(32,45),Color(1,1,1,.8),5)
			draw_line(Vector2(22,32),Vector2(42,32),Color(1,1,1,.8),4)
		"ball":
			var p=Vector2(32,32)
			draw_circle(p,28,Color("19405b"),true,-1,true)
			draw_circle(p,24,Color("fff8e9"),true,-1,true)
			var cap=PackedVector2Array()
			for i in 25: cap.append(p+Vector2.from_angle(PI+i*PI/24)*24)
			draw_colored_polygon(cap,tint)
			draw_line(Vector2(6,32),Vector2(58,32),Color("19405b"),5)
			draw_circle(p,11,Color("19405b"),true,-1,true)
			draw_circle(p,7,Color.WHITE,true,-1,true)
			draw_arc(p,17,3.54,4.29,10,Color(1,1,1,.65),3,true)

func rounded(rect:Rect2,r:int,hex:String):
	var style=StyleBoxFlat.new()
	style.bg_color=Color(hex)
	style.set_corner_radius_all(r)
	draw_style_box(style,rect)

func valley():
	# Layered ridgelines, coastal water and a foreground meadow.
	draw_polygon([Vector2.ZERO,Vector2(1280,0),Vector2(1280,580),Vector2(0,580)],
		[Color("249dd9"),Color("42badf"),Color("fff4bd"),Color("ecffe7")])
	var sun=Vector2(1085,157)
	for r in [170,126,97,77]: draw_circle(sun,r,Color(1,.98,.79,.13))
	draw_circle(sun,60,Color("fff4b8"))
	for cloud in [Vector2(85,145),Vector2(250,220),Vector2(900,70),Vector2(1160,210),Vector2(520,115)]:
		for shape in [Vector3(-70,0,29),Vector3(-25,-15,47),Vector3(24,-6,38),Vector3(64,7,22)]:
			draw_circle(cloud+Vector2(shape.x,shape.y),shape.z,Color("e5f9fa"))
		rounded(Rect2(cloud.x-122,cloud.y+5,250,27),13,"e5f9fa")
	for layer in 3:
		var points=PackedVector2Array([Vector2(0,580)])
		for i in 65:
			var h=320+layer*81+sin(i*.28+layer*3)*49+cos(i*.49+layer)*23+sin(i*.89)*9
			points.append(Vector2(i*20,h))
		points.append(Vector2(1280,580))
		draw_colored_polygon(points,Color(["8fd4cc","5cb7bb","378d96"][layer]))
	draw_rect(Rect2(0,550,1280,410),Color("4fc6d9"))
	var rng=RandomNumberGenerator.new()
	rng.seed=417
	for i in 105:
		var point=Vector2(rng.randf_range(0,1270),rng.randf_range(550,830))
		draw_line(point,point+Vector2(rng.randf_range(15,126),0),Color(1,1,1,.38),3)
	for layer in 3:
		var points=PackedVector2Array([Vector2(0,960)])
		for i in 65:
			var h=610+layer*108+sin(i*.078+layer*3)*65+sin(i*.22)*17
			points.append(Vector2(i*20,h))
		points.append(Vector2(1280,960))
		draw_colored_polygon(points,Color(["9cd765","57bc71","329c72"][layer]))
	for i in 28:
		var x=rng.randf_range(-32,216)
		if i%2==0: x=1280-x
		var p=Vector2(x,735+i*7)
		var h=rng.randf_range(84,230)
		draw_line(p,p+Vector2(0,-h*.5),Color("296870"),h*.09)
		for j in 3:
			var top=p+Vector2(0,-h*(.6+j*.22))
			var d=h*(.25-j*.038)
			draw_colored_polygon([top,top+Vector2(-d,d*2),top+Vector2(d,d*2)],Color(["19706b","278872","3ca477"][j]))
	for i in 185:
		var p=Vector2(rng.randf_range(0,1280),rng.randf_range(838,960))
		draw_line(p,p+Vector2(-5,-11),Color("75c76a"),3)
		if i%3==0: draw_circle(p-Vector2(4,11),rng.randf_range(3,6),Color("ffdf72") if i%2 else Color("fffbdf"))
