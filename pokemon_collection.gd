extends RefCounted

var a
const BOX_COUNT=14
const BOX_SIZE=30
const STORAGE_CAPACITY=BOX_COUNT*BOX_SIZE
const NAMES=["Hardy","Lonely","Brave","Adamant","Naughty","Bold","Docile","Relaxed","Impish","Lax","Timid","Hasty","Serious","Jolly","Naive","Modest","Mild","Quiet","Bashful","Rash","Calm","Gentle","Sassy","Careful","Quirky"]
const ORDER=["atk","def","spe","spa","spd"]
var entries: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/kanto/pokedex-entries.json"))
var pc_box=0
var search=""
var shiny_only=false

func full_picture(mon) -> Texture2D:
	if mon.get("is_egg",false): return a.breeding.picture()
	var animation=a.c.art.entry_for(mon).get("Idle",{})
	if animation.is_empty(): return a.c.portrait(mon)
	var picture=AtlasTexture.new(); picture.atlas=animation.texture
	picture.region=Rect2(0,0,int(animation.width),int(animation.height))
	return picture

func assign(mon, fresh=false):
	if not mon.has("ot"): mon["ot"]=str(a.data.get("trainer_id","player"))
	if not mon.has("friendship"): mon.friendship=70
	if not mon.has("personality"): mon.personality=a.c.ivs.random.randi_range(0,2147483647)
	a.c.forms.assign(mon,fresh)
	if not mon.has("nature"): mon["nature"]=NAMES[a.c.ivs.random.randi_range(0,24)] if fresh else "Hardy"
	if not mon.has("box"): mon["box"]=0

func factor(nature,stat) -> float:
	var index=NAMES.find(nature)
	if index<0 or index/5==index%5: return 1.0
	if stat==ORDER[index/5]: return 1.1
	if stat==ORDER[index%5]: return 0.9
	return 1.0

func nature_text(mon) -> String:
	var n=str(mon.get("nature","Hardy")); var changes=[]
	for stat in ORDER:
		if factor(n,stat)!=1.0: changes.append(("+10% " if factor(n,stat)>1 else "-10% ")+stat.to_upper())
	return n+" / "+(", ".join(changes) if not changes.is_empty() else "neutral")

func owned() -> Array:
	var result=a.data.party+a.data.storage
	var care=a.data.get("services",{}).get("daycare",{})
	if not care.is_empty(): result.append(care.mon)
	for entry in a.data.get("breeding",{}).get("parents",[]): result.append(entry.mon)
	return result

func register(mon,caught=true):
	if mon.get("is_egg",false): return
	if not a.data.has("pokedex"): a.data["pokedex"]={}
	var key=str(int(mon.id)); var entry=a.data.pokedex.get(key,{"seen":false,"caught":false,"shiny":false})
	entry.seen=true
	entry.caught=entry.caught or caught
	entry.shiny=entry.shiny or bool(mon.get("shiny",false))
	if not entry.has("forms"): entry["forms"]=[]
	var form=int(mon.get("form",a.c.forms.default_form(int(mon.id))))
	if caught and form not in entry.forms: entry.forms.append(form)
	a.data.pokedex[key]=entry

func sync():
	migrate_storage()
	if not a.data.has("pokedex"): a.data["pokedex"]={}
	for mon in owned(): assign(mon); register(mon)
	for key in a.data.get("world_events",{}).get("done",{}):
		if str(key).begins_with("seen:"): register({"id":int(str(key).trim_prefix("seen:"))},false)

func valid(data) -> bool:
	if data.has("storage_layout") and data.storage_layout!=2: return false
	var counts={}
	for mon in data.get("party",[])+data.get("storage",[]):
		if mon.has("form") and (not (mon.form is int or mon.form is float) or mon.form!=int(mon.form) or mon.form<0 or mon.form>=a.c.forms.count(int(mon.id))): return false
		if mon.has("nature") and mon.nature not in NAMES: return false
		if mon.has("nickname") and (not mon.nickname is String or mon.nickname.length()>16 or "\n" in mon.nickname): return false
		if mon.has("box") and (not (mon.box is int or mon.box is float) or mon.box!=int(mon.box) or mon.box<0 or mon.box>=BOX_COUNT): return false
	for mon in data.get("storage",[]):
		var box=int(mon.get("box",0)); counts[box]=int(counts.get(box,0))+1
		if data.has("storage_layout") and counts[box]>BOX_SIZE: return false
	if data.has("pokedex"):
		if not data.pokedex is Dictionary: return false
		for id in data.pokedex:
			if not a.c.roster.any(func(m):return str(int(m.id))==id): return false
			var e=data.pokedex[id]
			if not e is Dictionary: return false
			for field in ["seen","caught","shiny"]:
				if not e.get(field) is bool: return false
	return true

func migrate_storage():
	if a.data.get("storage_layout",0)==2: return
	var counts={}; var overflow=[]
	for mon in a.data.get("storage",[]):
		var box=clampi(int(mon.get("box",0)),0,BOX_COUNT-1)
		if int(counts.get(box,0))<BOX_SIZE:
			mon["box"]=box; counts[box]=int(counts.get(box,0))+1
		else: overflow.append(mon)
	for mon in overflow:
		for box in BOX_COUNT:
			if int(counts.get(box,0))<BOX_SIZE:
				mon.box=box; counts[box]=int(counts.get(box,0))+1; break
	a.data.storage_layout=2

func box_count(box: int) -> int:
	return a.data.storage.filter(func(mon):return int(mon.get("box",0))==box).size()

func store(mon, preferred=-1) -> bool:
	if a.data.storage.size()>=STORAGE_CAPACITY: return false
	var first=pc_box if preferred<0 else preferred
	for offset in BOX_COUNT:
		var box=posmod(first+offset,BOX_COUNT)
		if box_count(box)<BOX_SIZE:
			mon["box"]=box; a.data.storage.append(mon); return true
	return false

func title(mon) -> String:
	if mon.get("is_egg",false): return "Egg"
	return (str(mon.nickname)+" / " if mon.has("nickname") else "")+a.mon_name(mon.id)+(" *" if mon.get("shiny",false) else "")

func members():
	var list=a.inventory.page("POKEMON SUMMARY / choose your partner",a.party_menu)
	for i in range(a.data.party.size()):
		var mon=a.data.party[i]
		partner_row(list,mon,summary.bind("party",i))

func partner_row(list,mon,action,extra=""):
	var b=a.inventory.row(list,"",action)
	b.custom_minimum_size.y=74
	a.skin.picture(b,a.c.portrait(mon),Rect2(16,6,62,62))
	a.skin.text(b,title(mon),Rect2(97,5,414,64),21,a.skin.INK,true)
	if mon.get("is_egg",false): return
	a.skin.text(b,"Lv. %d"%mon.level,Rect2(510,6,116,62),19,a.skin.MUTED,true)
	a.skin.text(b,extra if extra!="" else "HP  %d%%"%roundi(mon.hp*100),Rect2(637,6,251,62),18,a.skin.TEAL,true,HORIZONTAL_ALIGNMENT_RIGHT)

func profile(mon,caption,back,section):
	var s=a.skin
	a.panel(caption,back,title(mon),"ball",section+"    /    Lv. %d"%mon.level)
	var species=a.c.roster[a.c.Dex.find_id(a.c.roster,mon.id)]
	s.panel(a.ui,Rect2(170,228,320,505),"e7f8fb",20)
	s.panel(a.ui,Rect2(202,249,256,256),"c2e9ee",128)
	s.picture(a.ui,a.c.portrait(mon),Rect2(229,274,202,202))
	s.text(a.ui,"   /   ".join(species.types).to_upper(),Rect2(181,503,298,44),19,s.TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
	s.text(a.ui,"HP   %d%%"%roundi(mon.hp*100),Rect2(196,555,154,32),17,s.INK,true)
	s.text(a.ui,str(mon.get("ailment","")).to_upper(),Rect2(350,555,114,32),15,"ac3345",true,HORIZONTAL_ALIGNMENT_RIGHT)
	s.gauge(a.ui,Rect2(196,596,268,11),mon.hp,"12aa83" if mon.hp>.5 else ("ee9c36" if mon.hp>.2 else "f46061"))
	s.text(a.ui,"EXP   %d / %d"%[mon.xp,a.xp_needed(mon)] if mon.level<100 else "MAX LEVEL",Rect2(196,633,277,32),17,s.INK,true)
	s.gauge(a.ui,Rect2(196,674,268,11),a.xp_ratio(mon),"518be1")
	return s.scroll(a.ui,Rect2(515,228,595,505))

func summary(group,slot):
	if slot>=0 and slot<a.data[group].size() and a.data[group][slot].get("is_egg",false): a.breeding.egg_summary(group,slot); return
	if slot<0 or slot>=a.data[group].size(): return
	var mon=a.data[group][slot]; assign(mon)
	var battle=a.battle_mon(mon.id,mon.level,mon)
	var list=profile(mon,title(mon)+" / Lv."+str(mon.level),members if group=="party" else pc,"Summary")
	a.inventory.row(list,"Nature   /   "+nature_text(mon),func():pass,true)
	if a.c.forms.count(int(mon.id))>1: a.inventory.row(list,"FORM / "+a.c.forms.label(int(mon.id),int(mon.get("form",a.c.forms.default_form(int(mon.id))))),func():pass,true)
	var table=GridContainer.new()
	table.columns=7
	list.add_child(table)
	for line in ["Stat","IV","EV"]:
		var values=battle.base_stats if line=="Stat" else mon.get("ivs",{}) if line=="IV" else mon.get("training",{})
		for stat in ["","hp","atk","def","spa","spd","spe"]:
			var value=line if stat=="" else str(int(values.get(stat,0)))
			if line=="Stat" and stat!="":
				value=stat.to_upper()+"\n"+("%d/%d"%[roundi(mon.hp*battle.hp),int(battle.hp)] if stat=="hp" else value)
			var tile=Panel.new()
			tile.custom_minimum_size=Vector2(103 if stat=="hp" else 74,65 if line=="Stat" else 39)
			tile.add_theme_stylebox_override("panel",a.skin.style("147974" if stat=="" else "215374",9))
			table.add_child(tile)
			a.skin.text(tile,value,Rect2(Vector2.ZERO,tile.custom_minimum_size),16,"ffffff",true,HORIZONTAL_ALIGNMENT_CENTER)
	var iv_total=0
	for value in mon.get("ivs",{}).values(): iv_total+=int(value)
	a.inventory.row(list,"IVs %d/186    •    EVs %d/510    •    252 EVs per stat"%[iv_total,a.c.ivs.ev_total(mon)],func():pass,true)
	a.inventory.row(list,"ABILITY "+a.c.abilities.legal(mon.id)[int(mon.get("ability_slot",0))%a.c.abilities.legal(mon.id).size()]+" | HELD "+str(mon.get("held_item","none")),func():pass,true)
	if a.c.gear.DESCRIPTIONS.has(mon.get("held_item","")): a.inventory.row(list,a.c.gear.DESCRIPTIONS[mon.held_item],func():pass,true)
	a.inventory.row(list,"GIVE / TAKE HELD ITEM",held_menu.bind(group,slot),a.in_battle)
	for id in mon.moves:
		var move=a.inventory.book.moves[id]
		a.inventory.row(list,move.name+" / "+move.type+" / "+move.get("category","Status"),func():pass,true)
	if not mon.get("pending",[]).is_empty(): a.inventory.row(list,"NEW MOVES: "+", ".join(mon.pending),func():pass,true)
	a.inventory.row(list,"NICKNAME",rename.bind(group,slot),a.in_battle)
	if group=="party":
		a.inventory.row(list,"EDIT MOVESET",a.inventory.moves_menu.bind(slot,summary.bind(group,slot)))
		a.inventory.row(list,"DEPOSIT IN BOX "+str(pc_box+1),deposit.bind(slot),a.in_battle or not can_deposit(slot))
	else:
		a.inventory.row(list,"WITHDRAW / swap with lead if team full",a.withdraw.bind(slot),a.in_battle)
		a.inventory.row(list,"MOVE TO ANOTHER BOX",choose_box.bind(slot),a.in_battle)
		a.inventory.row(list,"RELEASE...",confirm_release.bind(slot),a.in_battle)
	a.inventory.row(list,"BACK",members if group=="party" else pc)

func rename(group,slot):
	if a.in_battle: return
	a.panel("NICKNAME / up to 16 characters",summary.bind(group,slot))
	var input=LineEdit.new(); input.max_length=16; input.text=str(a.data[group][slot].get("nickname","")); input.position=Vector2(240,290); input.size=Vector2(700,55); a.ui.add_child(input); input.grab_focus()
	a.skin.input(input)
	a.ui_button("SAVE NAME",Vector2(240,390),Vector2(300,55),func():
		var value=input.text.strip_edges()
		if value=="": a.data[group][slot].erase("nickname")
		else: a.data[group][slot]["nickname"]=value
		a.save(); summary(group,slot))

func can_deposit(slot) -> bool:
	if slot<0 or slot>=a.data.party.size() or a.data.party.size()<2 or a.data.storage.size()>=STORAGE_CAPACITY or box_count(pc_box)>=BOX_SIZE: return false
	var remaining=a.data.party.duplicate(); remaining.remove_at(slot)
	return remaining.any(func(m):return m.hp>0)

func deposit(slot):
	if a.in_battle or slot<0 or slot>=a.data.party.size() or not can_deposit(slot): return
	if a.field.losing_surf(slot,{"hp":0,"moves":[]}): return
	var mon=a.data.party[slot]; mon["box"]=pc_box
	if not store(mon,pc_box): return
	a.data.party.remove_at(slot); a.save(); pc()

func pc():
	sync()
	var s=a.skin
	var caption="PC / BOX %d: %d/30 / %d of 420 stored" % [pc_box+1,box_count(pc_box),a.data.storage.size()]
	a.panel(caption,a.party_menu,"Pokémon storage","save","%d of 420 stored"%a.data.storage.size())
	var list=s.scroll(a.ui,Rect2(170,228,940,504))
	var options=HBoxContainer.new(); list.add_child(options)
	options.add_theme_constant_override("separation",12)
	var box=OptionButton.new()
	for i in BOX_COUNT: box.add_item("Box %d (%d/30)" % [i+1,box_count(i)])
	box.selected=pc_box; box.item_selected.connect(func(i):pc_box=i; pc()); options.add_child(box)
	var input=LineEdit.new(); input.placeholder_text="Name or type..."; input.text=search; input.custom_minimum_size=Vector2(380,44); options.add_child(input)
	var filter=CheckButton.new(); filter.text="Shiny only"; filter.button_pressed=shiny_only; options.add_child(filter)
	var apply=Button.new(); apply.text="SEARCH"; options.add_child(apply)
	s.input(input)
	s.paint_button(box,"navy")
	box.custom_minimum_size.x=190
	s.paint_button(apply,"gold")
	apply.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	apply.pressed.connect(func():search=input.text; shiny_only=filter.button_pressed; pc())
	a.inventory.row(list,"YOUR PARTY / deposit or view summary",members)
	a.inventory.row(list,"ITEM STORAGE / deposit and withdraw",a.inventory.pc_items)
	var grid=GridContainer.new(); grid.columns=3; grid.add_theme_constant_override("h_separation",10); grid.add_theme_constant_override("v_separation",10); list.add_child(grid)
	var count=0
	for i in range(a.data.storage.size()):
		var mon=a.data.storage[i]; var species=a.c.roster[a.c.Dex.find_id(a.c.roster,mon.id)]
		if int(mon.get("box",0))!=pc_box or shiny_only and not mon.get("shiny",false): continue
		if search!="" and not (title(mon)+" "+" ".join(species.types)).to_lower().contains(search.to_lower()): continue
		count+=1
		var card=Button.new()
		s.paint_button(card)
		card.text=title(mon)+"\nLv."+str(mon.level)+" / "+"-".join(species.types)
		card.custom_minimum_size=Vector2(295,105)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.icon=a.c.portrait(mon)
		card.expand_icon=true
		card.add_theme_constant_override("icon_max_width",58)
		card.pressed.connect(summary.bind("storage",i))
		grid.add_child(card)
	if count==0: a.inventory.row(list,"No Pokemon match this box and filter.",func():pass,true)

func choose_box(slot):
	var list=a.inventory.page("MOVE TO BOX",summary.bind("storage",slot))
	for i in BOX_COUNT: a.inventory.row(list,"BOX %d / %d/30" % [i+1,box_count(i)],move_box.bind(slot,i),box_count(i)>=BOX_SIZE)

func move_box(slot,box):
	if a.in_battle or slot<0 or slot>=a.data.storage.size() or box<0 or box>=BOX_COUNT or box_count(box)>=BOX_SIZE: return
	a.data.storage[slot]["box"]=box; pc_box=box; a.save(); pc()

func confirm_release(slot):
	if a.in_battle or slot<0 or slot>=a.data.storage.size(): return
	var mon=a.data.storage[slot]; var list=a.inventory.page("RELEASE "+title(mon)+"?",summary.bind("storage",slot))
	a.inventory.row(list,"This permanently removes this Pokemon. Held items return to your Bag.",func():pass,true)
	a.inventory.row(list,"CANCEL",summary.bind("storage",slot))
	a.inventory.row(list,"YES, RELEASE",release_mon.bind(slot))

func release_mon(slot):
	if a.in_battle or slot<0 or slot>=a.data.storage.size(): return
	var mon=a.data.storage[slot]; var held=str(mon.get("held_item",""))
	if held!="" and int(a.data.bag.get(held,0))>=999: return
	register(mon)
	if held!="": a.data.bag[held]=int(a.data.bag.get(held,0))+1
	a.data.storage.remove_at(slot); a.save(); pc()

func dex(filter="All",offset=0):
	sync()
	var national=a.progression.national()
	var all=[]
	var caught=0
	var seen=0
	for mon in a.c.roster:
		if not national and int(mon.id)>151: continue
		var entry=a.data.pokedex.get(str(int(mon.id)),{})
		var known=entry.get("seen",false)
		var owned_mon=entry.get("caught",false)
		if known: seen+=1
		if owned_mon: caught+=1
		if filter=="Seen" and not known: continue
		if filter=="Caught" and not owned_mon: continue
		all.append(mon)
	var total=a.c.roster.size() if national else 151
	var s=a.skin
	var title="National" if national else "Kanto"
	a.panel(title.to_upper()+" POKEDEX / Seen %d / Caught %d / %d"%[seen,caught,total],a.menu,title+" Pokédex","book","%d seen    •    %d caught"%[seen,caught])
	s.text(a.ui,"COLLECTION",Rect2(174,240,240,33),16,s.MINT,true)
	s.text(a.ui,"%d / %d"%[caught,total],Rect2(172,276,242,65),36,"ffffff",true)
	s.gauge(a.ui,Rect2(174,354,217,12),float(caught)/total,"36cfa8")
	var modes=["All","Seen","Caught"]
	for i in modes.size():
		var tab=modes[i]
		s.button(a.ui,tab+"   ·   "+str([total,seen,caught][i]),Rect2(170,400+i*70,228,58),dex.bind(tab),"mint" if filter==tab else "navy",18)
	s.text(a.ui,"Select a Pokémon to read its field notes.",Rect2(175,623,211,85),17,"c2e9f4",false,HORIZONTAL_ALIGNMENT_LEFT,true)
	var list=s.scroll(a.ui,Rect2(425,228,686,505))
	if all.is_empty():
		s.row(list,"No entries yet.",func():pass,true)
		return
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	list.add_child(grid)
	for mon in all:
		var id=int(mon.id)
		var entry=a.data.pokedex.get(str(id),{})
		var known=entry.get("seen",false)
		var b=Button.new()
		s.paint_button(b)
		b.custom_minimum_size=Vector2(214,118)
		b.disabled=not known
		grid.add_child(b)
		s.text(b,"#%03d"%id,Rect2(13,6,78,26),15,s.MUTED,true)
		if known: s.picture(b,a.c.portrait(mon),Rect2(70,4,74,78))
		else: s.text(b,"?",Rect2(0,18,214,65),38,"8faebf",true,HORIZONTAL_ALIGNMENT_CENTER)
		if entry.get("caught",false): s.graphic(b,"ball",Rect2(174,8,29,29))
		s.text(b,mon.name if known else "—",Rect2(8,80,198,32),18,s.INK if known else "7e9cae",true,HORIZONTAL_ALIGNMENT_CENTER)
		b.pressed.connect(open_record.bind(id,filter,list.get_parent()))
	var scroll=list.get_parent()
	scroll.set_deferred("scroll_vertical",offset)

func open_record(id,filter,scroll):
	dex_entry(id,false,false,-1,dex.bind(filter,scroll.scroll_vertical))

func dex_entry(id,shiny=false,first_capture=false,form=-1,return_page=Callable()):
	var back=a.finish_capture_entry if first_capture else (return_page if return_page.is_valid() else dex)
	var mon=a.c.roster[a.c.Dex.find_id(a.c.roster,id)].duplicate(true); mon["shiny"]=shiny
	mon["form"]=a.c.forms.default_form(id) if form<0 else form
	var s=a.skin
	var title=("NEW POKEDEX ENTRY / " if first_capture else "")+"#%03d / %s / %s" % [id,mon.name," / ".join(mon.types)]
	a.panel(title,back,"#%03d   %s"%[id,mon.name],"book","New entry!" if first_capture else ("Shiny" if shiny else "Pokédex"))
	s.panel(a.ui,Rect2(170,228,354,505),"e7f8fb",20)
	s.panel(a.ui,Rect2(199,267,296,296),"c3eceb",148)
	s.panel(a.ui,Rect2(216,284,262,262),"f4fffc",131)
	s.picture(a.ui,full_picture(mon),Rect2(215,281,264,264))
	s.text(a.ui,"   /   ".join(mon.types).to_upper(),Rect2(180,584,334,46),20,s.TEAL,true,HORIZONTAL_ALIGNMENT_CENTER)
	s.button(a.ui,"Play cry",Rect2(205,646,284,58),a.c.audio.cry.bind(id),"navy",18)
	var list=s.scroll(a.ui,Rect2(550,228,560,505))
	var entry=entries.get(str(int(id)),{})
	if not entry.is_empty():
		a.inventory.row(list,"%s Pokémon   •   %.1f m   •   %.1f kg" % [entry.category,entry.height,entry.weight],func():pass,true)
		var description=Label.new()
		description.text=entry.text
		description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		description.custom_minimum_size=Vector2(0,125)
		description.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		description.add_theme_font_size_override("font_size",21)
		list.add_child(description)
	if first_capture:
		a.inventory.row(list,"CONTINUE",back)
		a.c.audio.cry(id)
		var message=Label.new(); message.text=a.dialog; message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; message.add_theme_font_size_override("font_size",18); list.add_child(message)
		a.dialog=""
		return
	var record=a.data.pokedex.get(str(id),{})
	if record.get("shiny",false): a.inventory.row(list,"Show normal" if shiny else "Show shiny",dex_entry.bind(id,not shiny,false,mon.form,back))
	if a.c.forms.count(id)>1:
		for known in record.get("forms",[]): a.inventory.row(list,"Form / "+a.c.forms.label(id,int(known)),dex_entry.bind(id,shiny,false,int(known),back),int(known)==int(mon.form))
	if a.EVOLUTIONS.has(id): a.inventory.row(list,"EVOLUTION: Lv.%d -> %s" % [a.EVOLUTIONS[id][0],a.mon_name(a.EVOLUTIONS[id][1])],func():pass,true)
	var trades={64:65,67:68,75:76,93:94}
	if trades.has(id): a.inventory.row(list,"EVOLUTION: Link Cable -> "+a.mon_name(trades[id]),func():pass,true)
	for stone in a.extras.STONES:
		if a.extras.STONES[stone].has(id): a.inventory.row(list,"EVOLUTION: "+stone+" -> "+a.mon_name(a.extras.STONES[stone][id]),func():pass,true)
	for source in locations(id): a.inventory.row(list,source,func():pass,true)
	a.inventory.row(list,"Back to Pokédex",back)

func locations(id) -> Array:
	var result=[]
	for map in a.world.scenes.encounters:
		var habitats=[]
		for habitat in a.world.scenes.encounters[map]:
			var slots=a.world.scenes.encounters[map][habitat]
			if slots is Array and slots.any(func(s):return int(s.get("id",s.get("species",0)))==id): habitats.append(str(habitat).replace("_mons",""))
		if not habitats.is_empty(): result.append(a.world.maps[map].name.replace("_"," ")+" / "+", ".join(habitats))
	if result.is_empty(): result.append("No habitat recorded. May require evolution, a gift or a special event.")
	return result

func tests():
	var before=a.data.duplicate(true); var old_path=a.save_path; var old_save=a.save_allowed; var old_battle=a.in_battle; var old_world=a.world.enabled; var old_pos=a.position_world
	a.save_path="user://collection-regression.json"; a.save_allowed=true; a.in_battle=false; a.world.enabled=false
	a.data=a.INITIAL_DATA.duplicate(true); a.data.starter=4; a.data.party=[a.new_mon(4,15),a.new_mon(7,10)]; a.inventory.migrate()
	var mon=a.data.party[0]; mon.nature="Adamant"; mon["training"]={"atk":252,"spe":252,"hp":6}; mon["nickname"]="Ember"
	var neutral=mon.duplicate(true); neutral.nature="Hardy"
	var high=a.battle_mon(4,50,mon); var base=a.battle_mon(4,50,neutral)
	a.c.check(high.base_stats.atk>base.base_stats.atk and high.base_stats.spa<base.base_stats.spa and high.hp==base.hp,"Nature modifies opposite stats without changing HP")
	for n in NAMES:
		var up=0; var down=0
		for stat in ORDER:
			if factor(n,stat)>1: up+=1
			if factor(n,stat)<1: down+=1
		a.c.check(up==down and up<=1,"Valid nature stat pair: "+n)
	var legacy={"id":25}; assign(legacy); assign(legacy); a.c.check(legacy.nature=="Hardy","Old partners receive stable neutral natures")
	a.data.bag["kelpsyberry"]=2
	a.c.check(a.extras.use("kelpsyberry",0) and mon.training.atk==242 and a.data.bag.kelpsyberry==1,"EV berry removes ten EVs and consumes exactly one item")
	mon.training.atk=0
	a.c.check(not a.extras.use("kelpsyberry",0) and a.data.bag.kelpsyberry==1,"EV berry at zero is not consumed")
	register({"id":25,"shiny":true},false)
	a.c.check(a.data.pokedex["25"].seen and not a.data.pokedex["25"].caught and a.data.pokedex["25"].shiny,"Seen shiny is tracked without falsely marking caught")
	var original=mon.duplicate(true); pc_box=2; deposit(0)
	a.c.check(a.data.storage.size()==1 and a.data.storage[0].nickname=="Ember" and a.data.storage[0].nature=="Adamant" and int(a.data.storage[0].box)==2,"PC deposit preserves individual data and chosen box")
	move_box(0,4); a.withdraw(0)
	a.c.check(a.data.party.size()==2 and a.data.party[1].ivs==original.ivs and a.data.party[1].training==original.training,"PC withdrawal preserves IVs and EVs")
	a.c.check(not can_deposit(9) and can_deposit(1),"PC rejects invalid slots and permits valid deposit")
	pc_box=0; deposit(1); a.data.storage[0]["held_item"]="quickclaw"
	release_mon(0)
	a.c.check(a.data.storage.is_empty() and int(a.data.bag.quickclaw)==1 and a.data.pokedex["4"].caught,"Release returns held item and preserves historical caught entry")
	a.c.check(not can_deposit(0),"Cannot deposit last Pokemon")
	a.save(); a.load_save()
	a.c.check(a.data.pokedex["4"].caught and a.data.pokedex["25"].shiny and a.valid(a.data),"Collection history survives actual save/load")
	var broken=a.data.duplicate(true); broken.party[0].nature="invalid"
	a.c.check(not a.valid(broken),"Unknown saved nature is rejected")
	a.c.check(locations(25).any(func(v):return "ViridianForest" in v),"Pokedex uses actual habitat data for Pikachu")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(a.save_path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(a.save_path+suffix))
	a.data=before; a.save_path=old_path; a.save_allowed=old_save; a.in_battle=old_battle; a.world.enabled=old_world; a.position_world=old_pos; a.clear_ui(); pc_box=0

func held_menu(group,slot):
	if a.in_battle or slot<0 or slot>=a.data[group].size(): return
	if a.data[group][slot].get("is_egg",false): a.breeding.egg_summary(group,slot); return
	var mon=a.data[group][slot]; var list=a.inventory.page("HELD ITEM / "+title(mon),summary.bind(group,slot))
	if mon.get("held_item","")!="": a.inventory.row(list,"TAKE "+str(mon.held_item),equip.bind(group,slot,""))
	for id in a.extras.HELD:
		if int(a.data.bag.get(id,0))>0: a.inventory.row(list,"GIVE "+a.extras.catalog[id].name+" / x"+str(a.data.bag[id]),equip.bind(group,slot,id))
func equip(group,slot,id):
	if a.in_battle or group not in ["party","storage"] or slot<0 or slot>=a.data[group].size(): return
	if id!="" and (id not in a.extras.HELD or int(a.data.bag.get(id,0))<1): return
	var mon=a.data[group][slot]; var previous=str(mon.get("held_item",""))
	if mon.get("is_egg",false): return
	if previous==id or previous!="" and int(a.data.bag.get(previous,0))>=999: return
	if previous!="": a.data.bag[previous]=int(a.data.bag.get(previous,0))+1
	if id!="": a.data.bag[id]=int(a.data.bag[id])-1
	mon["held_item"]=id; a.save(); held_menu(group,slot)
