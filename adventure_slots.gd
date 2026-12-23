extends RefCounted
var c
var selected=0
var pending_delete=-1
# Slot 1 deliberately keeps the original path: no migration or replacement of existing progress.
var paths=["user://adventure-v1.json","user://adventure-slot-2.json","user://adventure-slot-3.json"]

func info(slot) -> Dictionary:
	var exists=false
	for suffix in ["",".bak"]:
		if not FileAccess.file_exists(paths[slot]+suffix): continue
		exists=true
		var parser=JSON.new()
		if parser.parse(FileAccess.get_file_as_string(paths[slot]+suffix))!=OK: continue
		var value=parser.data
		if value is Dictionary and value.get("version",1)!=1: return {"status":"INCOMPATIBLE SAVE", "playable":false,"existing":true}
		if c.adventure.valid(value):
			var place=c.adventure.MAPS[int(value.map)]
			if value.has("world_map"): place=c.adventure.world.maps[value.world_map].name.replace("_"," ")
			var team=value.party
			var lead="Choose your starter" if team.is_empty() else c.adventure.mon_name(int(team[0].id))+" Lv."+str(int(team[0].level))
			return {"status":place+" / "+lead+(" / BACKUP RECOVERY" if suffix!="" else ""),"playable":true,"existing":true,
				"trainer":value.get("player_name","Trainer"),"team":team,"avatar":value.get("avatar",c.adventure.avatar.DEFAULT),
				"place":place.capitalize(),"recovery":suffix!=""}
	return {"status":"SAVE DAMAGED / preserved" if exists else "NEW ADVENTURE", "playable":not exists,"existing":exists}

func slot_files(slot: int) -> Array:
	if slot<0 or slot>=paths.size(): return []
	var files=[]; var path=str(paths[slot]); var directory=DirAccess.open(path.get_base_dir())
	if directory:
		for file in directory.get_files():
			if file.begins_with(path.get_file()+".before-reset-"): files.append(path.get_base_dir().path_join(file))
	# Remove recovery files first so a deleted primary cannot be auto-restored.
	for suffix in [".tmp",".bak",""]:
		if FileAccess.file_exists(path+suffix): files.append(path+suffix)
	return files

func backdrop(page):
	c.frontend.page=page
	c.frontend.background()
	c.adventure.skin.graphic(c.frontend.layer,"valley",Rect2(0,0,1280,960))

func show(notice: String=""):
	pending_delete=-1
	backdrop("slots")
	var s=c.adventure.skin
	var ui=c.frontend.layer
	s.panel(ui,Rect2(163,92,954,771),"103550f7",34,"92ebdd",16)
	s.text(ui,"KANTO REGION",Rect2(216,122,810,32),17,s.MINT,true)
	s.text(ui,"Choose your adventure",Rect2(214,156,830,67),43,"ffffff",true)
	s.graphic(ui,"bag",Rect2(965,123,88,88))
	for i in paths.size():
		var summary=info(i)
		var present=summary.has("team")
		var y=250+i*161
		var b=s.button(ui,"",Rect2(207,y,735,142),select_slot.bind(i,true),"mint" if present and i==selected else "light")
		b.disabled=not summary.playable
		var color=["3789ba","2ba286","e88644"][i%3]
		s.panel(b,Rect2(13,12,108,118),color,14)
		s.text(b,"SLOT %02d"%(i+1),Rect2(13,17,108,24),14,"ffffff",true,HORIZONTAL_ALIGNMENT_CENTER)
		if present:
			s.trainer(b,c.adventure,summary.avatar,Rect2(25,41,84,86))
			s.text(b,summary.trainer,Rect2(144,17,326,44),27,s.INK,true)
			s.text(b,summary.place,Rect2(145,60,363,30),18,s.MUTED)
			s.text(b,"Recover backup" if summary.recovery else "Continue",Rect2(145,95,327,29),17,s.TEAL,true)
			for j in summary.team.size():
				s.picture(b,c.portrait(summary.team[j]),Rect2(518+(j%3)*63,12+int(j/3)*59,58,58))
		else:
			s.graphic(b,"plus",Rect2(35,51,64,64),color)
			s.text(b,"New adventure" if summary.playable else summary.status,Rect2(146,25,552,48),26,s.INK,true)
			s.text(b,"Create a trainer and start in Pallet Town." if summary.playable else "This save is protected from being overwritten.",Rect2(147,73,559,41),18,s.MUTED)
		var erase=s.button(ui,"DELETE",Rect2(958,y+45,122,52),confirm_delete.bind(i),"danger",16)
		erase.disabled=slot_files(i).is_empty()
		if erase.disabled: erase.visible=false
	s.text(ui,notice if notice!="" else "Each slot has its own trainer, team and backup.",Rect2(211,741,650,80),18,"dbf8fc",false,HORIZONTAL_ALIGNMENT_LEFT,true)
	s.button(ui,"Back",Rect2(891,753,184,55),c.frontend.show_modes,"gold",20)

func confirm_delete(slot: int):
	if slot<0 or slot>=paths.size(): return
	if slot_files(slot).is_empty(): show("That slot is already empty."); return
	pending_delete=slot
	backdrop("delete_save")
	var s=c.adventure.skin
	var ui=c.frontend.layer
	s.panel(ui,Rect2(186,187,908,586),"103550",30,"ffa798",12)
	s.text(ui,"Delete adventure in slot %d?"%(slot+1),Rect2(244,223,800,69),38,"ffbdad",true)
	s.text(ui,info(slot).status,Rect2(244,309,792,81),22,"ffffff",true,HORIZONTAL_ALIGNMENT_LEFT,true)
	s.text(ui,"This permanently removes the trainer, Pokémon, items and progress in this slot, including its backups and pre-reset copies. Other slots and modes are unaffected. This cannot be undone.",Rect2(244,400,792,130),21,"e2f5ff",false,HORIZONTAL_ALIGNMENT_LEFT,true)
	s.button(ui,"CANCEL / KEEP SAVE",Rect2(244,557,792,68),show,"mint",19)
	s.button(ui,"DELETE SLOT "+str(slot+1)+" PERMANENTLY",Rect2(244,647,792,62),delete_confirmed,"danger",18)

func delete_confirmed() -> bool:
	var a=c.adventure; var slot=pending_delete
	if slot<0 or slot>=paths.size() or c.frontend.page!="delete_save" or not c.frontend.layer.visible or a.exploring or a.in_battle: return false
	for path in slot_files(slot):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(path))!=OK:
			show("Could not finish deleting Slot "+str(slot+1)+". Close other game windows and try again."); return false
	if a.save_path==paths[slot]:
		# Discard the cached adventure too: a later save call must not resurrect it.
		a.save_allowed=false; a.loaded=false; a.save_error=""; a.data=a.INITIAL_DATA.duplicate(true)
		a.position_world=Vector2(a.data.x,a.data.y); a.autosave=0; a.progress_time=0
		a.clear_ui(); a.dialog=""; a.encounter.clear(); a.evolutions.clear(); a.progress_lines.clear()
		a.world.scenes.reset(); a.world.enabled=false
	show("Slot "+str(slot+1)+" deleted. Select it to start a new adventure.")
	return true

func select_slot(slot,enter_world=true) -> bool:
	var a=c.adventure
	if slot<0 or slot>=paths.size() or a.in_battle or a.exploring or not info(slot).playable: return false
	selected=slot; a.save_path=paths[slot]; a.save_allowed=true; a.save_error=""
	a.data=a.INITIAL_DATA.duplicate(true); a.position_world=Vector2(a.data.x,a.data.y)
	a.clear_ui(); a.dialog=""; a.encounter.clear(); a.evolutions.clear(); a.progress_lines.clear()
	a.progress_time=0; a.capture_time=0; a.wild_cycle=0; a.autosave=0
	a.world.scenes.reset(); a.world.enabled=false; a.collection.pc_box=0; a.collection.search=""; a.collection.shiny_only=false
	a.load_save()
	if enter_world:
		c.frontend.layer.visible=false; a.enter()
	return true

func tests():
	var a=c.adventure
	var old_paths=paths.duplicate(); var old_selected=selected; var state={}
	for key in ["data","save_path","save_allowed","save_error","loaded","position_world","in_battle","exploring"]:
		var value=a.get(key); state[key]=value.duplicate(true) if value is Dictionary else value
	var old_world=a.world.enabled; a.in_battle=false; a.exploring=false
	paths=["user://qa-slot-1.json","user://qa-slot-2.json","user://qa-slot-3.json"]
	for i in range(3):
		for suffix in ["",".bak"]:
			if FileAccess.file_exists(paths[i]+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(paths[i]+suffix))
	for i in range(2):
		var value=a.INITIAL_DATA.duplicate(true); value.money=111*(i+1)
		var file=FileAccess.open(paths[i],FileAccess.WRITE); file.store_string(JSON.stringify(value)); file.close()
	c.check(select_slot(0,false) and a.data.money==111,"Slot 1 loads its own adventure")
	c.check(select_slot(1,false) and a.data.money==222,"Slot 2 loads independently")
	a.data.money=333; c.check(a.save(),"Selected slot saves successfully")
	c.check(select_slot(0,false) and a.data.money==111,"Saving slot 2 cannot overwrite slot 1")
	c.check(select_slot(2,false) and a.data.starter==0 and a.data.party.is_empty(),"Empty slot starts a fresh adventure")
	var broken=FileAccess.open(paths[1],FileAccess.WRITE); broken.store_string("{broken"); broken.close()
	c.check(info(1).playable and select_slot(1,false) and a.data.money==222,"A slot recovers only from its own valid backup")
	broken=FileAccess.open(paths[2],FileAccess.WRITE); broken.store_string("{broken"); broken.close()
	c.check(not info(2).playable and not select_slot(2,false),"Damaged slot without backup is protected from overwrite")
	a.in_battle=true; c.check(not select_slot(0,false),"Cannot switch saves during a fight"); a.in_battle=false
	for path in paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	paths=old_paths; selected=old_selected
	for key in state: a.set(key,state[key])
	a.world.enabled=old_world
