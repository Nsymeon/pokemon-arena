extends RefCounted

const Art=preload("res://adventure_art.gd")
const INK="133655"
const TEAL="087978"
const MUTED="456883"
const SUN="ffda62"
const MINT="77f1cf"
var bold:FontVariation
var hud={}

func draw_field(a,location,wild):
	if hud.is_empty():
		hud={"card":style("1c4b69",14),"lead":style("1a5d6b",14,"5ad6be"),
			"chip":style("245575",12),"key":style("d7f5f2",7),"dialog":style("effbff",22,"70d8c6",7)}
	var keys=a.c.controls
	a.draw_rect(Rect2(0,0,1280,90),Color("103550"))
	a.draw_rect(Rect2(0,87,1280,3),Color("65d9c5"))
	var safari=a.services.state()
	var place=str(location).replace("_"," / ").capitalize()
	a.draw_string(a.font,Vector2(29,38),place,HORIZONTAL_ALIGNMENT_LEFT,608,26,Color.WHITE)
	var hint="KANTO     •     "+keys.text("map")+"   Local map"
	if safari.safari: hint="SAFARI     •     %d steps     •     %d balls"%[safari.safari_steps,safari.safari_balls]
	elif wild: hint+="     •     Walk into a wild Pokémon to battle"
	a.draw_string(a.font,Vector2(30,68),hint,HORIZONTAL_ALIGNMENT_LEFT,590,16,Color(MINT))
	var status=["%d / 8 badges"%a.Finale.badges(a),"%d Poké Balls"%a.data.balls,"$%d"%a.data.money]
	for i in status.size():
		var x=661+i*199
		a.draw_style_box(hud.chip,Rect2(x,15,184,42))
		a.draw_string(a.font,Vector2(x,43),status[i],HORIZONTAL_ALIGNMENT_CENTER,184,18,Color(SUN if i==2 else "ffffff"))
	var repel=int(a.data.get("field_repel_steps",0))
	var lure=int(a.data.get("repel_steps",0))
	var effect=("Repel" if repel else "Lure")+"    •    %d steps left"%(repel+lure)
	if repel+lure>0: a.draw_string(a.font,Vector2(660,78),effect,HORIZONTAL_ALIGNMENT_RIGHT,580,15,Color(SUN))
	else:
		var move=""
		for action in ["up","left","down","right"]: move+=keys.text(action).get_slice(" / ",0)
		a.draw_string(a.font,Vector2(660,78),"Move    "+move+"   /   "+keys.text("click_move"),HORIZONTAL_ALIGNMENT_RIGHT,580,15,Color("cbe4f3"))
	a.draw_rect(Rect2(0,790,1280,170),Color("103550"))
	for i in a.data.party.size():
		var mon=a.data.party[i]
		var x=18+209*i
		a.draw_style_box(hud.lead if i==0 else hud.card,Rect2(x,800,199,89))
		a.draw_texture_rect(a.c.portrait(mon),Rect2(x+8,808,51,51),false)
		a.draw_string(a.font,Vector2(x+66,827),a.collection.title(mon),HORIZONTAL_ALIGNMENT_LEFT,127,16,Color.WHITE)
		if mon.get("is_egg",false):
			a.words("Walk to hatch",Vector2(x+66,850),14,Color(MINT))
			continue
		a.words("Lv.%d    HP %d%%"%[mon.level,roundi(mon.hp*100)],Vector2(x+66,850),14,Color("d6ecf9"))
		for bar in 2:
			var progress=mon.hp if bar==0 else a.xp_ratio(mon)
			var color="79baff" if bar==1 else ("64edbf" if mon.hp>.5 else "ffbc53" if mon.hp>.2 else "ff737a")
			a.draw_rect(Rect2(x+12,863+bar*11,175,5),Color("0a2945"))
			a.draw_rect(Rect2(x+12,863+bar*11,175*progress,5),Color(color))
	if a.data.party.is_empty():
		a.words(a.objective(),Vector2(31,853),21,Color("ffffff"))
	var actions=[["sprint","Run"],["interact","Talk"],["encounter","Wild names"],["party","Team"],["bag","Bag"],["save","Save"],["","Menu"]]
	for i in actions.size():
		var x=24+i*178
		var key=keys.text(actions[i][0]) if i<6 else "Esc"
		var width=clampf(a.font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+22,40,82)
		a.draw_style_box(hud.key,Rect2(x,901,width,31))
		a.draw_string(a.font,Vector2(x,922),key,HORIZONTAL_ALIGNMENT_CENTER,width,15,Color(INK))
		a.words(actions[i][1],Vector2(x+width+9,922),15,Color.WHITE)
	if a.save_error!="": a.words(a.save_error,Vector2(24,953),14,Color("ff9999"))
	if a.dialog!="":
		a.draw_style_box(hud.dialog,Rect2(80,613,1120,161))
		a.draw_multiline_string(a.font,Vector2(107,648),a.wrapped(a.dialog),HORIZONTAL_ALIGNMENT_LEFT,1060,20,4,Color(INK))
		a.draw_string(a.font,Vector2(862,756),keys.text("interact")+"   /   "+("Next" if not a.dialog_pages.is_empty() else "Close"),HORIZONTAL_ALIGNMENT_RIGHT,303,16,Color(TEAL))

func style(fill,r=15,border="",shadow=0):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(fill)
	s.set_corner_radius_all(r)
	if r>32: s.corner_detail=24
	if border!="":
		s.border_color=Color(border)
		s.set_border_width_all(2)
	if shadow>0:
		s.shadow_size=shadow
		s.shadow_color=Color("05234442")
		s.shadow_offset=Vector2(0,4)
	return s

func place(parent,item,rect):
	item.position=rect.position
	item.size=rect.size
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func panel(parent,rect,fill,r=18,border="",shadow=0):
	var node=Panel.new()
	node.add_theme_stylebox_override("panel",style(fill,r,border,shadow))
	return place(parent,node,rect)

func strong(item):
	if not bold:
		bold=FontVariation.new()
		bold.base_font=ThemeDB.fallback_font
		bold.variation_embolden=.65
	item.add_theme_font_override("font",bold)

func text(parent,value,rect,size=18,color="ffffff",weight=false,align=HORIZONTAL_ALIGNMENT_LEFT,wrap=false):
	var label=Label.new()
	label.text=str(value)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	if weight: strong(label)
	label.horizontal_alignment=align
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if wrap: label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	return place(parent,label,rect)

func graphic(parent,kind,rect,color="fa636b"):
	var art=Art.new()
	art.design=kind
	art.tint=Color(color)
	return place(parent,art,rect)

func picture(parent,texture,rect):
	var node=TextureRect.new()
	node.texture=texture
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	return place(parent,node,rect)

func trainer(parent,a,config,rect):
	var atlas=AtlasTexture.new()
	atlas.atlas=a.avatar.texture(config,true)
	atlas.region=atlas.atlas.get_image().get_used_rect()
	picture(parent,atlas,rect)

func paint_button(b,mode="light",size=17):
	var colors={
		"light":["f8fdff","fff2bd","ffdb72",INK],
		"gold":[SUN,"ffed97","ffbf53",INK],
		"navy":["204d70","30789a","12304e","ffffff"],
		"mint":["96efda","c9fff1","67d3bd",INK],
		"danger":["ffe4e0","ffc4bb","ffada5","9d293d"]
	}[mode]
	for i in 4:
		var s=style(colors[i] if i<3 else "ccdee7",13,"ffbe42" if i==1 else "")
		s.content_margin_left=10
		s.content_margin_right=10
		b.add_theme_stylebox_override(["normal","hover","pressed","disabled"][i],s)
	var focus=style("00000000",13,"ffb43b")
	b.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,Color(colors[3]))
	b.add_theme_color_override("font_disabled_color",Color("3e5b72"))
	b.add_theme_font_size_override("font_size",size)
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.clip_text=true

func input(field):
	for state in ["normal","focus"]:
		var skin=style("f2fbff",12,"ffbd43" if state=="focus" else "96d9e1")
		skin.content_margin_left=15
		skin.content_margin_right=12
		field.add_theme_stylebox_override(state,skin)
	field.add_theme_color_override("font_color",Color(INK))
	field.add_theme_color_override("font_placeholder_color",Color(MUTED))
	field.add_theme_color_override("caret_color",Color(TEAL))
	field.add_theme_font_size_override("font_size",18)

func button(parent,value,rect,action,mode="light",size=17):
	var b=Button.new()
	b.text=value
	paint_button(b,mode,size)
	b.position=rect.position
	b.size=rect.size
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func gauge(parent,rect,progress,color):
	panel(parent,rect,"c8dde5",5)
	if progress>0:
		var bar=rect
		bar.size.x=maxf(rect.size.y,rect.size.x*minf(progress,1))
		panel(parent,bar,color,5)

func sheet(a,title,icon="journal",detail=""):
	var ui=a.ui
	panel(ui,Rect2(0,0,1280,960),"051d37a6",0)
	panel(ui,Rect2(126,120,1028,720),"103550",30,"5ecacb",12)
	panel(ui,Rect2(138,132,1004,78),"195274",21)
	panel(ui,Rect2(153,144,54,54),"dffaf6",16)
	graphic(ui,icon,Rect2(160,151,40,40))
	var width=888 if detail=="" else 520
	var size=30
	while size>15 and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width-22: size-=1
	text(ui,title,Rect2(225,138,width,64),size,"ffffff",true)
	if detail!="": text(ui,detail,Rect2(747,141,365,60),20,"acffec",true,HORIZONTAL_ALIGNMENT_RIGHT)
	panel(ui,Rect2(160,747,960,2),"30607d",0)

func scroll(parent,rect):
	var box=ScrollContainer.new()
	box.position=rect.position
	box.size=rect.size
	box.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	box.follow_focus=true
	var rail=style("214b67",5)
	rail.content_margin_left=7
	rail.content_margin_right=7
	box.get_v_scroll_bar().add_theme_stylebox_override("scroll",rail)
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var thumb=style(MINT if state=="grabber" else SUN,6)
		thumb.content_margin_left=6
		thumb.content_margin_right=6
		thumb.content_margin_top=12
		thumb.content_margin_bottom=12
		box.get_v_scroll_bar().add_theme_stylebox_override(state,thumb)
	parent.add_child(box)
	var list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	box.add_child(list)
	return list

func row(list,title,action,disabled=false):
	var b=Button.new()
	b.text=title
	b.disabled=disabled
	b.custom_minimum_size=Vector2(0,52)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	paint_button(b,"light",17)
	if title!="":
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.clip_text=false
		b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		for state in ["normal","hover","disabled","pressed"]:
			var skin=b.get_theme_stylebox(state)
			skin.content_margin_left=19
			skin.content_margin_right=19
			skin.content_margin_top=9
			skin.content_margin_bottom=9
	b.pressed.connect(action)
	list.add_child(b)
	return b
