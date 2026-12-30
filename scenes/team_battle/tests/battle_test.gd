extends SceneTree
const Combat = preload("res://scenes/team_battle/battle.gd")
const Army = preload("res://scenes/team_battle/company.gd")
const Data = preload("res://scenes/team_battle/roster.gd")
const Report = preload("res://scenes/team_battle/report.gd")
const REFERENCE := "res://scenes/team_battle/tests/hunt_baseline.json"
var checks := 0
var errors := 0
var books := {}
var baseline := REFERENCE
var samples := []
var proof := ""

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL  ",what)
		errors += 1

func _near(a: float,b: float,what: String) -> void:
	_check(absf(a-b)<0.000001,"%s  %.8f vs %.8f" % [what,a,b])

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hunt="): baseline=a.trim_prefix("--hunt=")
		if a.begins_with("--proof="): proof=a.trim_prefix("--proof=")
	for level in Data.LEVELS: books[level] = Data.catalogue(level)
	_numbers()
	_armies()
	_resolution()
	_forecast()
	_replays()
	_examples()
	if not proof.is_empty():
		var f := FileAccess.open(proof,FileAccess.WRITE)
		_check(f != null,"create report")
		if f: f.store_string(JSON.stringify(samples,"  ",true,true))
	print("Teams logic: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)

func _numbers() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(baseline))
	_near(Combat.GROUP_US,expected.gap*1000000,"Hunt group cast gap")
	for level in Data.LEVELS:
		var book: Dictionary = books[level]
		for kind in book:
			var u: Dictionary = book[kind]
			var key: String = kind if u.hero else kind+str(level)
			for attr in expected[key]:
				var value: Variant = expected[key][attr]
				if attr == "guard_hit":
					_near(Combat.mitigate(82,u),value,key+" 82 raw")
				elif value is String:
					_check(value==u[attr],key+" "+attr)
				else: _near(u[attr],value,key+" "+attr)
			if u.hero: _check(u.gear==[-1,-1,36,18,-1,-1],"Hunt opening kit")
			else: _near(u.cooldown,11.0,"soldier personal CD")
			_check(u.level == (1 if u.hero else level),"independent level")
	var book: Dictionary = books[1]
	_near(Combat.mitigate(111,books[2].guard),111.0/1.132,"pierce vs guard 2")
	_near(Combat.mitigate(110,book.guard,true),110.0,"magic ignores armor")
	_near(Combat.mitigate(110,book.ranger,true),82.5,"hero magic resist")
	_near(Combat.mitigate(111,book.guard),99.10714285714,"pierce vs guard 1")
	print("Hunt comparison: %d fields and numeric checks" % checks)

func _army(big := false):
	var a:=Army.new()
	a.configure("mage" if big else "ranger",10 if big else 3,1,"vanguard" if big else "mage")
	a.fill()
	return a

func _fresh(team):
	var b:=Combat.new()
	b.setup(team.formation(),true,team.level,team.slots,books[team.level])
	return b

func _armies() -> void:
	for n in [3,10]:
		for troop in Data.TROOPS:
			var a:=Army.new()
			a.configure("vanguard",n,1,"ranger")
			var target: Array=a.slots.slice(2).duplicate(true)
			_check(not a.hire("ranger") and not a.remove(0),"hero mandatory and unique")
			for id in range(1,n): _check(a.hire(troop),"repeat hire")
			_check(not a.hire(troop) and a.full() and a.recruited()==n-1,"headcount cap")
			var before: Dictionary = a.snapshot()
			_check(a.remove(1) and a.hire(troop),"rehire")
			_check(a.snapshot()==before,"reuse vacant deployment slot")
			_check(a.replace(1,"sniper") and a.slots==before.slots,"replace without shift")
			_check(not a.move(Vector2i(1,0),Vector2i(2,0)) and not a.move(Vector2i(3,0),Vector2i(0,0)),"enemy immutable")
			_check(not a.move(Vector2i(1,0),Vector2i(0,5)),"cap")
			a.arrange()
			_check(a.slots[0].size()<=5 and a.slots[1].size()<=5,"columns")
			_check(a.slots.slice(2)==target,"locked slots")
			a.configure("mage",n,2,"ranger")
			_check(not a.restore(before),"new enemy configuration invalidates prior result")
	var t = _army()
	_check(t.formation()==[["ranger","healer"],["guard"],["guard"],["mage","sniper"]],"recommended small")
	var state: Dictionary=t.snapshot()
	_check(t.move(Vector2i(0,0),Vector2i(1,0)),"change row or column")
	_check(t.at(Vector2i(1,0))==0,"permanent hero ID")
	_check(t.restore(state) and state==t.snapshot(),"roster restore")
	_check(t.move(Vector2i(0,1),Vector2i(1,1)),"move to free row")
	_check(not t.move(Vector2i(1,1),Vector2i(0,2)),"no internal gaps")

func _resolution() -> void:
	var b:=Combat.new()
	b.setup([[],["guard"],["guard"],[]],false,2)
	var ev:=b.step()
	_near(ev[0].amounts[0],82.0/1.132,"physical HP")
	_check(ev.size()==2 and b.now_us==1800000,"first full interval and same-tick batch")
	b.step()
	_check(b.winner==2 and b.deaths.size()==2 and b.now_us==3600000,"simultaneous KO")
	b.setup([["ranger"],[],["guard"],["mage"]])
	ev=b.step()
	_check(ev.size()==1 and ev[0].cast and ev[0].targets.size()==2 and ev[0].type=="物理","one action pierces two")
	_near(b.units[0].mp,197,"hero cost replaces attack")
	_check(b.units[0].ready_us==b.now_us+6000000,"hero cooldown")
	b.advance(0.5)
	_near(b.units[0].mp,197+0.43,"continuous mana regen")
	_near(b.units[0].hp,511-82.5+(b.elapsed()-1.440678)*1.17,"continuous health regen")
	b.setup([["vanguard"],["guard"],["guard"],[]])
	ev=b.step()
	_check(ev[0].skill=="等待" and b.units[1].mp==286 and b.units[1].ready_us==0,"blocked hero spends nothing")
	b.setup([["healer"],["guard"],["guard"],[]])
	var heal: Dictionary=b.units[1]
	b.units[0].hp=108.0*0.85
	heal.hp=1
	_check(b._patient(heal).is_empty(),"no self and strict 85 percent")
	b.units[0].hp-=0.2
	_check(b._patient(heal).id==0,"lower threshold")
	b.setup([["sniper","healer"],["guard","guard"],["guard","guard"],["sniper","healer"]])
	ev=b.step()
	_check(ev.size()==4 and ev[0].cast and not ev[1].cast and ev[2].cast and not ev[3].cast,"one troop cast per team")
	_check(b.units[0].ready_us==12800000 and b.group_ready==[5000000,5000000],"personal vs group CD")
	_check(b.units[1].ready_us==0,"cast loser uses basic attack")
	ev=b.step()
	_check(ev.all(func(e):return not e.cast),"group timer crosses attack times")
	b.setup([["healer"],["guard"],["sniper"],[]])
	b.units[0].hp=20.0
	b.units[0].next_us=3000000
	ev=b.step()
	_check(ev.size()==2 and ev[0].type=="治疗" and ev[1].type=="物理","same-time heal")
	_near(b.units[0].hp,20.0+44-44/1.12,"heal prevents lethal snipe")
	b.setup([["healer"],["guard"],["sniper"],[]])
	b.units[0].hp=20.0
	b.units[0].next_us=3000000
	b.units[1].ready_us=4000000
	b.step()
	_check(b.units[0].hp==0,"no negative HP")
	b.setup([["ranger","sniper"],["guard"],["guard"],[]])
	b.units[0].hp=1
	b.step()
	b.step()
	_check(b.at_cell(1,0).is_empty() and b.row_count()==2,"casualty affects its column only")
	b.setup([[],["guard"],["guard"],[]])
	for u in b.units: u.next_us=Combat.LIMIT_US+1
	b.advance(181)
	_check(b.winner==2 and b.now_us==Combat.LIMIT_US and b.actions==0,"timeout")
	b.setup([[],["guard"],["guard"],[]])
	for u in b.units: u.next_us=Combat.LIMIT_US
	b.units[1].hp=12
	b.step()
	_check(b.winner==0 and b.actions==2,"last action before timeout")
	b.setup([["mage"],["guard"],["guard"],["mage"]])
	var hero_id: int=b.at_cell(0,0).id
	b.units[hero_id].hp=1
	b.units[hero_id].base_hp=1
	b.units[hero_id].next_us=2200000
	b.units[0].hp=150
	b.units[0].max_hp=150
	b.step()
	_check(b.units[hero_id].hp==0 and b.winner==-1 and b.alive(0)==1,"leader death does not end fight")

func _forecast() -> void:
	var t = _army(true)
	var b: Combat = _fresh(t)
	var preview := b.outlook()
	_check(preview==b.outlook() and b.actions==0 and b.deaths.is_empty(),"forecast copy")
	var checks_at := 0
	while b.winner==-1:
		var earlier: Dictionary = b.outlook()
		var events := b.step()
		for ev in events:
			_check(earlier.acts.get(ev.actor,{})==ev,"predicted next volley")
			for id in ev.kills:
				_check(earlier.fatal.has(id) and earlier.fatal[id].time_us==b.now_us,"predicted casualty")
		for id in earlier.incoming:
			var h: Dictionary = earlier.incoming[id]
			if h.time_us!=b.now_us: continue
			_near(b.units[id].hp,h.hp,"predicted HP")
			checks_at+=1
	_check(checks_at>20,"forecast sample count")
	b=_fresh(t)
	b.advance(4.1)
	var first: int=b.at_cell(1,1).id
	var second: int=b.at_cell(0,4).id
	_check(first==3 and second==8,"anchors for fixed bottom rescue")
	var state := b.units.duplicate(true)
	var when := b.group_ready.duplicate()
	var p:=b.preview_swap(first,second)
	_check(not p.is_empty() and not p.before.is_empty() and not p.after.is_empty(),"nonempty swap projections")
	_check(b.units==state and b.group_ready==when and b.swaps==0,"independent forecast clocks")
	var normal: Combat=b._snapshot()
	var changed: Combat=b._snapshot()
	changed.swap_allies(first,second)
	for pair in [[normal,p.before],[changed,p.after]]:
		var sim: Combat = pair[0]
		var events:=sim.advance((p.time_us-b.now_us)/1000000.0)
		var hits:=sim._impacts(events.filter(func(e):return e.time_us==p.time_us),first,second)
		_check(hits==pair[1],"forecast and actual swap impact")
	_check(not b.can_swap(first,first) and not b.can_swap(first,-1) and not b.can_swap(first,10),"valid friendly target only")
	_check(b.swap_allies(first,first).is_empty() and b.swaps==0,"no cost for cancellation")
	var order:=b.swap_allies(first,second)
	_check(order.time_us==4100000 and b.swap_ready_us==10100000,"six second tactical CD")
	for id in [first,second]:
		for key in ["hp","mp","ready_us","next_us","serial"]:
			_check(state[id][key]==b.units[id][key],"unchanged "+key)
	_check(not b.can_swap(first,second),"no repeat order")
	b.advance(5.999999)
	_check(b.swap_ready_us-b.now_us==1 and b.swap_remaining()>0,"last microsecond")
	b.advance(0.000001)
	_check(b.swap_remaining()==0 and b.now_us==10100000,"CD expiry")
	b=_fresh(_army())
	_check("盾卫" in b.preview_swap(0,1).blocked,"warn about blocked melee")
	_check(b.danger(b.units[1]).time_us==1440678,"first guard death preview")

func _replays() -> void:
	var matches := 0
	for n in [3,10]:
		for lv in Data.LEVELS:
			for hero in Data.HEROES:
				for rival in Data.HEROES:
					var team:=Army.new()
					team.configure(hero,n,lv,rival)
					team.fill()
					var a:Combat=_fresh(team)
					var b:=Combat.new()
					var f:=team.formation()
					var slots:=team.slots.duplicate(true)
					f.reverse()
					slots.reverse()
					b.setup(f,true,lv,slots,books[lv])
					a.advance(180)
					b.advance(180)
					var flip := 2 if a.winner==2 else 1-a.winner
					_check(b.winner==flip and b.now_us==a.now_us and b.actions==a.actions,"opposite side same outcome")
					for u in a.units:
						var v: Dictionary = b.units[(u.id+n)%(n*2)]
						_check(u.kind==v.kind and u.serial==v.serial and u.team!=v.team and u.col+v.col==3 and u.row==v.row and absf(u.hp-v.hp)<0.000001,"side independence")
					matches += 1
	print("Side-reversed matches: ",matches)
	for big in [false,true]:
		var team = _army(big)
		var source: Combat = _fresh(team)
		var all:=source.advance(180)
		for speed in [0.5,1.0,2.0,4.0]:
			var replay: Combat = _fresh(team)
			var trace := []
			var frame:=0
			while replay.winner==-1 and frame<30000:
				trace.append_array(replay.advance(speed/[30.0,60.0,144.0][frame%3]))
				frame+=1
			_check(trace==all and replay.now_us==source.now_us and replay.deaths==source.deaths,"frame rate independent")
			for id in source.units.size(): _near(replay.units[id].hp,source.units[id].hp,"final HP")

func _sample(team, label: String, order:=[]) -> Dictionary:
	var b:Combat = _fresh(team)
	var log: Array = []
	var forecast := {}
	if not order.is_empty():
		log.append_array(b.advance(order[0]))
		forecast=b.preview_swap(order[1],order[2])
		var ev:=b.swap_allies(order[1],order[2])
		_check(not ev.is_empty(),"valid sample order")
		log.append(ev)
	log.append_array(b.advance(180))
	var result := Report.collect(b,team,log)
	result.title=label
	result.forecast=forecast
	result.timeline=log
	samples.append(result)
	print("%s  %s   %.2fs   %d/%d   HP %.2f/%.2f    %s" % [label,Report.TITLE[b.winner],b.elapsed(),b.alive(0),b.alive(1),result.hp[0],result.hp[1],result.first])
	return result

func _examples() -> void:
	var team = _army()
	var start: Dictionary = team.snapshot()
	var control := _sample(team,"小队原阵")
	team.replace(2,"sniper")
	var alt := _sample(team,"只换治疗者为狙击手")
	_check(alt.setup.slots==start.slots and alt.hp[0]>control.hp[0],"recruit only")
	team.restore(start)
	team.move(Vector2i(0,0),Vector2i(0,1))
	alt=_sample(team,"只交换游侠与治疗者的站位")
	_check(alt.setup.roster==start.roster and alt.first_time<control.first_time,"deployment only")
	team.restore(start)
	alt=_sample(team,"游侠攻击后换盾卫与治疗者",[1.126984,1,2])
	_check(alt.alive[0]==2 and alt.setup==start,"one successful order")
	alt=_sample(team,"游侠攻击后换游侠与治疗者",[1.126984,0,2])
	_check(alt.winner==1 and alt.setup==start,"one losing order")
	team=_army(true)
	control=_sample(team,"军团原阵")
	_near(control.time,24.6,"normal legion baseline")
	_check(control.alive[0]==2,"two survive baseline")
	alt=_sample(team,"第 2 行盾卫与固定行治疗者互换",[4.1,3,8])
	_check(alt.setup==control.setup and alt.alive[0]==5 and alt.swaps==1,"legion rescue")
	_near(alt.hp[0],320.25134651,"rescue ending")
	alt=_sample(team,"第 3 行盾卫与第 2 行狙击手互换",[1.440678,5,2])
	_check(alt.winner==1 and alt.swaps==1,"legion order can lose")
