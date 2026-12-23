extends RefCounted
var a
const CAPTURE_BALLS=["masterball","greatball","ultraball","repeatball","timerball","netball","nestball"]
const LINK_EVOLUTIONS={64:65,67:68,75:76,93:94}
const STONES={"moonstone":{30:31,33:34,35:36,39:40},"firestone":{37:38,58:59,133:136},"waterstone":{61:62,90:91,120:121,133:134},"thunderstone":{25:26,133:135},"leafstone":{44:45,70:71,102:103}}
const VITAMINS={"hpup":"hp","protein":"atk","iron":"def","calcium":"spa","zinc":"spd","carbos":"spe"}
const EV_BERRIES={"pomegberry":"hp","kelpsyberry":"atk","qualotberry":"def","hondewberry":"spa","grepaberry":"spd","tamatoberry":"spe"}
const XITEMS={"xattack":"atk","xdefend":"def","xspecial":"spa","xspeed":"spe","xaccuracy":"accuracy"}
const TREASURES={"nugget":5000,"bigpearl":3750,"pearl":700,"stardust":1000,"starpiece":4900,"tinymushroom":250,"bigmushroom":2500,"heartscale":50,"razzberry":10,"blukberry":10,"nanabberry":10,"wepearberry":10,"pinapberry":10}
var HELD=["smokeball","blackglasses","quickclaw","cleansetag","silkscarf","laxincense","seaincense","metalcoat","nevermeltice","kingsrock","luckypunch","dragonscale","upgrade","deepseatooth","deepseascale"]+preload("res://held_gear.gd").ITEMS
var catalog={
	"yellowflute":{"name":"Yellow Flute / reusable confusion cure","price":500},
	"netball":{"name":"Net Ball / Water and Bug bonus","price":1000},
	"nestball":{"name":"Nest Ball / low-level bonus","price":1000},
	"sacredash":{"name":"Sacred Ash / revive all fainted partners outside battle","price":0},
	"ppmax":{"name":"PP Max / maximize recovery PP","price":0},
	"greatball":{"name":"Great Ball / improved capture","price":600},
	"ultraball":{"name":"Ultra Ball / improved capture","price":1200},
	"repeatball":{"name":"Repeat Ball / caught species bonus","price":1000},
	"timerball":{"name":"Timer Ball / improves with battle time","price":1000},
	"moomoomilk":{"name":"Moomoo Milk / full HP","price":500,"heal":1.0},
	"lavacookie":{"name":"Lava Cookie / cure status","price":200,"cure":["poison","toxic","paralysis","sleep","burn","freeze"]},
	"retromail":{"name":"Retro Mail / stationery","price":50},
	"dreammail":{"name":"Dream Mail / stationery","price":50},
	"superrepel":{"name":"Super Lure / 200 steps / 20% grass hordes","price":500},
	"freshwater":{"name":"Fresh Water / heal 50%","price":200,"heal":0.5},
	"sodapop":{"name":"Soda Pop / heal 60%","price":300,"heal":0.6},
	"lemonade":{"name":"Lemonade / heal 80%","price":350,"heal":0.8},
	"masterball":{"name":"Master Ball / guaranteed wild capture","price":0},
	"linkcable":{"name":"Link Cable / single-player trade evolution","price":3000},
	"hyperpotion":{"name":"Hyper Potion / heal 80%","price":1200,"heal":0.8},
	"maxpotion":{"name":"Max Potion / full HP","price":2500,"heal":1.0},
	"fullrestore":{"name":"Full Restore / HP and status","price":3000},
	"maxrevive":{"name":"Max Revive / revive to full HP","price":0},
	"rarecandy":{"name":"Rare Candy / gain one level","price":0},
	"escaperope":{"name":"Escape Rope / leave cave","price":550},
	"repel":{"name":"Lure / 100 steps / 20% grass hordes","price":350},
	"fieldrepel":{"name":"Repel / 100 steps / wild Pokemon step away once","price":350},
	"superfieldrepel":{"name":"Super Repel / 200 steps / wild Pokemon step away once","price":500},
	"maxfieldrepel":{"name":"Max Repel / 250 steps / wild Pokemon step away once","price":700},
	"ether":{"name":"Ether / energy + recovery PP","price":0},
	"maxether":{"name":"Max Ether / full energy + recovery PP","price":0},
	"elixir":{"name":"Elixir / energy + recovery PP","price":0},
	"maxelixir":{"name":"Max Elixir / full energy + recovery PP","price":0},
	"ppup":{"name":"PP Up / extra recovery PP","price":0},
	"pokedoll":{"name":"Poke Doll / gift for Copycat to learn Mimic","price":1000},
	"maxrepel":{"name":"Max Lure / 250 steps / 20% grass hordes","price":700},
	"direhit":{"name":"Dire Hit / critical boost for this battle","price":650},
	"upgrade":{"name":"Up-Grade / Porygon holds it when using a Link Cable","price":0},
	"sunstone":{"name":"Sun Stone / Bellossom or Sunflora evolution","price":0},
	"guardspec":{"name":"Guard Spec. / team Mist 60s","price":700}
}

func _init():
	for id in EV_BERRIES: catalog[id]={"name":id.trim_suffix("berry").capitalize()+" Berry / -10 "+str(EV_BERRIES[id]).to_upper()+" EVs","price":200}
	for id in STONES: catalog[id]={"name":id.trim_suffix("stone").capitalize()+" Stone / evolve compatible Pokemon","price":2100 if id!="moonstone" else 0}
	for id in VITAMINS: catalog[id]={"name":id.capitalize()+" / permanent "+str(VITAMINS[id]).to_upper()+" training","price":9800}
	for id in XITEMS: catalog[id]={"name":id.capitalize()+" / battle stat boost","price":500}
	for id in TREASURES: catalog[id]={"name":id.capitalize()+" / sell for $"+str(TREASURES[id]),"price":0}
	for id in HELD: catalog[id]={"name":preload("res://held_gear.gd").DESCRIPTIONS.get(id,id.capitalize()+" / equip held item"),"price":300 if id in ["sitrusberry","lumberry"] else 4000 if id=="leftovers" else 6000 if id.begins_with("choice") else 3000 if id in preload("res://held_gear.gd").ITEMS else 0}
	for id in ["miracleseed","charcoal","mysticwater"]:
		HELD.append(id); catalog[id]={"name":id.capitalize()+" / boosts "+preload("res://held_gear.gd").TYPE_BOOSTS[id]+" moves by 10%","price":9800 if id=="charcoal" else 100}
	catalog.soothebell.name="Soothe Bell / boosts friendship gains by 50%, rounded down"
	catalog.leppaberry.name="Leppa Berry / held: restore empty recovery PP or exhausted energy"
	catalog.oranberry.name="Oran Berry / held: heal 10 HP at half health"

func valid(data) -> bool:
	if not data.get("mail_notes",{}) is Dictionary: return false
	for id in data.get("mail_notes",{}):
		if id not in ["retromail","dreammail"] or not data.mail_notes[id] is String or data.mail_notes[id].length()>120: return false
	for counter in ["repel_steps","field_repel_steps"]:
		var steps=data.get(counter,0)
		if not (steps is float or steps is int) or steps!=int(steps) or steps<0 or steps>250: return false
	if data.get("repel_steps",0)>0 and data.get("field_repel_steps",0)>0: return false
	for mon in data.party+data.storage:
		if mon.has("held_item") and mon.held_item not in HELD+[""]: return false
		for field in ["training","ppups"]:
			if not mon.get(field,{}) is Dictionary: return false
			var total=0
			for key in mon.get(field,{}):
				var value=mon[field][key]
				if not (value is float or value is int) or value!=int(value) or value<0 or value>(252 if field=="training" else 3): return false
				if field=="training" and key not in VITAMINS.values(): return false
				if field=="ppups" and not a.inventory.book.moves.has(key): return false
				total+=int(value)
			if field=="training" and total>510: return false
	return true

func targets(id):
	if id in ["retromail","dreammail"]:
		if a.in_battle: return
		var list=a.inventory.page(catalog[id].name,a.inventory.bag)
		var edit=LineEdit.new(); edit.max_length=120; edit.placeholder_text="Write a message..."; edit.text=str(a.data.get("mail_notes",{}).get(id,"")); list.add_child(edit)
		a.inventory.row(list,"SAVE MESSAGE",func():
			if not a.data.has("mail_notes"): a.data.mail_notes={}
			a.data.mail_notes[id]=edit.text; a.save(); a.inventory.bag())
		return
	if id in CAPTURE_BALLS:
		if not a.in_battle: a.dialog="Use this Ball during a wild Pokemon battle."; a.clear_ui()
		else: a.clear_ui(); a.throw_ball(id=="masterball",id)
		return
	if id=="sacredash":
		if a.in_battle or int(a.data.bag.get(id,0))<=0: return
		var fainted=a.data.party.filter(func(mon):return not mon.get("is_egg",false) and mon.hp<=0)
		if fainted.is_empty(): unavailable(); return
		for mon in fainted: mon.hp=1.; mon.ailment=""
		consume(id); a.dialog="Sacred Ash restored all fainted partners."; return
	if a.in_battle and (id in STONES or id in VITAMINS or id in EV_BERRIES or id=="linkcable" or id in HELD or id in TREASURES or id in ["rarecandy","ppup","ppmax","escaperope","repel","superrepel","maxrepel","upgrade","sunstone"]):
		a.clear_ui(); a.c.notice="Use this item outside battle."; a.c.notice_time=2; return
	if id=="escaperope": a.field.escape(); return
	# Save compatibility: the original repel IDs have always represented Lures.
	if id in ["repel","superrepel","maxrepel","fieldrepel","superfieldrepel","maxfieldrepel"]:
		if a.in_battle or int(a.data.bag.get(id,0))<=0: return
		var repel="field" in id
		var steps=250 if id.begins_with("max") else 200 if id.begins_with("super") else 100
		a.data["repel_steps"]=0 if repel else steps
		a.data["field_repel_steps"]=steps if repel else 0
		for p in a.world.wander.population:
			p.retreated=false
			p.wait=0.
		consume(id)
		a.dialog=("Repel: wild Pokemon step away once. You can still approach them." if repel else "Lure: wild Pokemon drift closer. Grass encounters have a 20% horde chance.")+" Active for "+str(steps)+" steps."
		return
	if id in TREASURES:
		if int(a.data.bag.get(id,0))>0 and a.data.money<999999:
			a.data.money=mini(999999,int(a.data.money)+TREASURES[id]); consume(id); a.dialog="Sold for $"+str(TREASURES[id])+"."
		return
	var list=a.inventory.page(catalog[id].name+" / CHOOSE POKEMON",a.inventory.bag)
	for i in range(a.data.party.size()):
		var mon=a.data.party[i]
		a.inventory.row(list,a.mon_name(mon.id)+" Lv."+str(mon.level)+(" / holding "+str(mon.held_item) if mon.get("held_item","")!="" else ""),pp_menu.bind(i,id) if id in ["ppup","ppmax"] else use.bind(id,i))

func consume(id):
	a.data.bag[id]=int(a.data.bag[id])-1
	a.clear_ui(); a.save()

func friendship(mon,amount):
	if mon.get("is_egg",false): return
	if amount>0 and mon.get("held_item","")=="soothebell": amount=int(amount*1.5)
	mon.friendship=clampi(int(mon.get("friendship",70))+amount,0,255)

func friendship_tier(mon) -> int:
	return mini(2,int(mon.get("friendship",70))/100)

func unavailable() -> bool:
	a.clear_ui()
	if a.in_battle: a.c.notice="NO EFFECT / item kept"; a.c.notice_time=2
	else: a.dialog="It would have no effect. Item kept."
	return false

func use(id,slot) -> bool:
	if not catalog.has(id) or int(a.data.bag.get(id,0))<=0 or slot<0 or slot>=a.data.party.size(): return false
	if a.in_battle:
		if id in STONES or id in VITAMINS or id in EV_BERRIES or id=="linkcable" or id in HELD or id=="rarecandy": return unavailable()
		if a.c.result!="" or a.c.countdown>0 or a.capture_time>0 or a.c.switch_time>=0 or a.c.player.get("action_lock",0)>0 or a.c.player.get("charge_left",0)>0: return false
		a.sync_health()
	var mon=a.data.party[slot]
	var fighter=a.c.player_states[slot] if a.in_battle else {}
	if mon.get("is_egg",false): return false
	if id=="yellowflute":
		if not a.in_battle or mon.hp<=0 or not fighter.volatile.has("confusion"): return unavailable()
		fighter.volatile.erase("confusion"); a.clear_ui(); a.save(); return true
	var success=false
	if id=="fullrestore" and mon.hp>0 and (mon.hp<1 or mon.ailment!=""):
		mon.hp=1.0; mon.ailment=""; success=true
	elif catalog[id].has("cure") and mon.hp>0 and mon.get("ailment","") in catalog[id].cure:
		mon.ailment=""; success=true
	elif id=="maxrevive" and mon.hp<=0: mon.hp=1.0; success=true
	elif catalog[id].has("heal") and mon.hp>0 and mon.hp<1: mon.hp=minf(1,mon.hp+catalog[id].heal); success=true
	elif a.evolution_rules.item_target(mon,id)>0:
		var old=int(mon.id); var target=a.evolution_rules.item_target(mon,id)
		if id=="linkcable" and mon.get("held_item","") in ["metalcoat","kingsrock","dragonscale","upgrade","deepseatooth","deepseascale"]: mon.held_item=""
		a.evolution_rules.evolve(mon,target)
		a.inventory.level_up(mon,old,int(mon.level)); success=true
	elif id=="rarecandy" and mon.level<100 and mon.hp>0:
		var party=a.data.party
		a.data.party=[mon]
		a.dialog=a.grant_xp(a.xp_needed(mon)-int(mon.xp))
		a.data.party=party; success=true
	elif id in EV_BERRIES:
		var training=mon.get("training",{}); var stat=EV_BERRIES[id]
		if int(training.get(stat,0))>0: training[stat]=maxi(0,int(training[stat])-10); mon["training"]=training; success=true
	elif id in VITAMINS:
		var training=mon.get("training",{}); var stat=VITAMINS[id]; var total=0
		for amount in training.values(): total+=int(amount)
		var increase=mini(10,mini(100-int(training.get(stat,0)),510-total))
		if increase>0:
			training[stat]=int(training.get(stat,0))+increase; mon["training"]=training; success=true
			friendship(mon,[5,3,2][friendship_tier(mon)])
	elif id in HELD and mon.get("held_item","")!=id:
		var previous=str(mon.get("held_item",""))
		if previous!="" and int(a.data.bag.get(previous,0))>=999: return unavailable()
		if previous!="": a.data.bag[previous]=int(a.data.bag.get(previous,0))+1
		mon["held_item"]=id; success=true
	elif id in XITEMS and a.in_battle and slot==a.c.player_active and mon.hp>0:
		var stat=XITEMS[id]
		if int(fighter.stages.get(stat,0))<6: fighter.stages[stat]=mini(6,int(fighter.stages.get(stat,0))+1); success=true
	elif id=="direhit" and a.in_battle and slot==a.c.player_active and mon.hp>0:
		fighter["dire_hit"]=true; success=true
	elif id=="guardspec" and a.in_battle and mon.hp>0:
		a.c.support.side(a.c,a.c.player)["mist"]=60.0; success=true
	elif id in ["ether","maxether","elixir","maxelixir"] and a.in_battle and mon.hp>0:
		var full=id.begins_with("max")
		if fighter.energy<100: fighter.energy=minf(100,fighter.energy+(100 if full else 40)); success=true
		for move in fighter.data.moves:
			var limit=a.c.support.pp_limit(move)
			if limit>0 and a.c.support.pp(fighter,move)<limit:
				if not fighter.has("healing_pp"): fighter["healing_pp"]={}
				fighter.healing_pp[move.id]=limit if full else mini(limit,a.c.support.pp(fighter,move)+3); success=true
	if not success: return unavailable()
	if a.in_battle:
		fighter.hp=mon.hp*fighter.data.hp; fighter.ailment=mon.ailment
		if mon.ailment=="": fighter.ailment_time=0
		if mon.hp>0: fighter.fainted=false
		a.c.player.action_lock=1.0; a.c.notice="USED "+catalog[id].name; a.c.notice_time=2
	consume(id)
	if not a.in_battle and not a.evolutions.is_empty(): a.show_evolution()
	elif not a.in_battle and id!="rarecandy": a.dialog="Used "+catalog[id].name+" on "+a.mon_name(mon.id)+"."
	return true

func pp_menu(slot, item="ppup"):
	var list=a.inventory.page(item.to_upper()+" / RECOVERY MOVES",targets.bind(item))
	var mon=a.data.party[slot]
	for move in mon.moves:
		if a.inventory.book.moves[move].kind=="heal":
			a.inventory.row(list,a.inventory.book.moves[move].name+" / bonus "+str(mon.get("ppups",{}).get(move,0))+"/3",pp_up.bind(slot,move,item))
	a.inventory.row(list,"Arena attacks use energy. PP Up increases limited recovery PP.",func():pass,true)

func pp_up(slot,move,item="ppup"):
	if item not in ["ppup","ppmax"] or a.in_battle or int(a.data.bag.get(item,0))<=0 or slot<0 or slot>=a.data.party.size(): return
	var mon=a.data.party[slot]
	if move not in mon.moves or a.inventory.book.moves[move].kind!="heal": return
	var ups=mon.get("ppups",{})
	if int(ups.get(move,0))>=3: unavailable(); return
	ups[move]=3 if item=="ppmax" else int(ups.get(move,0))+1; mon["ppups"]=ups; consume(item); a.dialog="Recovery PP increased."

func tests():
	var arena_before={}
	for key in ["player_team","enemy_team","player_index","enemy_index","team_slot","team_mode","enemy_party","preview_party"]:
		var value=a.c.get(key)
		arena_before[key]=value.duplicate(true) if value is Array else value
	var previous=a.data.duplicate(true); var allowed=a.save_allowed; var battling=a.in_battle; var exploring=a.exploring; var dialog=a.dialog
	a.save_allowed=false; a.in_battle=false; a.exploring=true
	a.data=a.INITIAL_DATA.duplicate(true); a.data.starter=4; a.data.party=[a.new_mon(4,15),a.new_mon(25,10)]; a.inventory.migrate()
	for id in catalog: a.data.bag[id]=5
	for area in a.world.events.catalog.values():
		for item in area.items:
			var id=str(item.item)
			a.c.check(id in ["POKE_BALL","GREAT_BALL","ULTRA_BALL","CARD_KEY","SECRET_KEY","LIFT_KEY","GOLD_TEETH","HM07"] or a.inventory.book.tms.has(id) or a.inventory.ITEMS.has(id.to_lower().replace("_","")),"Every current map pickup has a usable handler: "+id)
	var candy=a.data.bag.rarecandy
	a.c.check(use("rarecandy",0) and a.data.party[0].id==5 and a.data.party[0].level==16,"Rare Candy levels and evolves the chosen Pokemon")
	a.c.check(a.data.bag.rarecandy==candy-1 and a.data.party[1].level==10,"Rare Candy consumes once and leaves teammates unchanged")
	a.clear_ui(); a.evolutions.clear()
	a.c.check(use("thunderstone",1) and a.data.party[1].id==26,"Thunder Stone evolves Pikachu")
	a.clear_ui(); a.evolutions.clear()
	var stones=a.data.bag.thunderstone
	a.c.check(not use("thunderstone",0) and a.data.bag.thunderstone==stones,"Incompatible stone is retained")
	var before_stat=a.battle_mon(5,16,a.data.party[0]).base_stats.atk
	a.c.check(use("protein",0) and a.battle_mon(5,16,a.data.party[0]).base_stats.atk>before_stat,"Vitamin training changes real battle stats")
	a.data.party[0].training={"atk":100}; var vitamins=a.data.bag.protein
	a.c.check(not use("protein",0) and a.data.bag.protein==vitamins,"Vitamin per-stat cap does not consume an item")
	a.c.check(use("blackglasses",0) and a.data.party[0].held_item=="blackglasses","Held item equips")
	var glasses=a.data.bag.blackglasses
	a.c.check(use("quickclaw",0) and a.data.bag.blackglasses==glasses+1,"Replacing held item returns the previous one")
	a.data.party[0].hp=0; a.c.check(use("maxrevive",0) and a.data.party[0].hp==1,"Max Revive restores full health")
	a.data.party[0].ailment="burn"; a.c.check(use("fullrestore",0) and a.data.party[0].ailment=="","Full Restore cures even at full HP")
	a.data.party[0].moves=["recover"]; pp_up(0,"recover")
	a.c.check(a.c.support.pp_limit(a.inventory.definitions(["recover"],a.data.party[0])[0])==6,"PP Up increases the real recovery move limit")
	var money=a.data.money; targets("nugget")
	a.c.check(a.data.money==money+5000,"Treasure can be sold")
	targets("repel"); a.c.check(a.data.repel_steps==100,"Lure starts its step counter")
	a.c.check(valid(JSON.parse_string(JSON.stringify(a.data))),"Training, held items, PP boosts and repel survive JSON round trip")
	a.begin_battle("wild",[19],[5]); a.c.countdown=0; a.c.player.action_lock=0
	a.c.player.energy=20; a.c.player["healing_pp"]={"recover":0}
	a.c.check(use("ether",0) and a.c.player.energy==60 and a.c.player.healing_pp.recover==3,"Ether restores live energy and recovery PP")
	a.c.check(not use("xattack",0),"Battle items respect shared action gate")
	a.c.player.action_lock=0
	a.c.check(use("xattack",0) and a.c.player.stages.get("atk",0)==1,"X Attack raises active Pokemon stage")
	a.c.player.action_lock=0
	a.c.check(use("guardspec",0) and a.c.support.side(a.c,a.c.player).get("mist",0)==60,"Guard Spec creates actual stat-drop protection")
	a.c.support.reset()
	for key in arena_before: a.c.set(key,arena_before[key])
	a.c.reset()

	a.clear_ui(); a.evolutions.clear(); a.data=previous; a.save_allowed=allowed; a.in_battle=battling; a.exploring=exploring; a.dialog=dialog
