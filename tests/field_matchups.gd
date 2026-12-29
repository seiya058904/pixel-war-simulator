extends SceneTree
## Use the exact deployment and preset seed for each side's four alternatives.
const B := preload("res://sim/battle.gd")
const S := preload("res://game/scenarios.gd")
var b := B.new()
var report := FileAccess.open("res://qa/v4/field/matchups.md", FileAccess.WRITE)
var data := FileAccess.open("res://qa/v4/field/matchups.csv", FileAccess.WRITE)
var failures := 0

func run(id: int, side: int, plan: int) -> int:
	var pair := [0,0]
	pair[side] = plan
	b.setup(S.make(id), S.MAP_IDS[id], 7412+317*id, 0, pair)
	var commits := []
	var turns := []
	for i in 4300:
		b.step()
		for e in b.events:
			if e.type == "order":
				commits.append(b.tick)
				turns.append(e.pos)
		if b.winner >= 0: break
	if b.winner < 0: failures += 1
	data.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%s,%s" % [id,side,plan,b.seed_value,b.winner,b.alive[0],b.alive[1],b.tick, str(commits).replace(",","/"),str(turns).replace(",","/")])
	return b.alive[side] - b.alive[1-side]

func _initialize() -> void:
	data.store_line("preset,commanding_team,plan,seed,winner,red,blue,tick,order_ticks,order_points")
	report.store_line("# 战例中的指挥得失\n")
	report.store_line("11 个常规自由战例各做两轮，先只改朱军令，再只改青军令。对手一律自由交锋。保留阵容、布阵、地图、常规规则和原始种子 7412 + 317 × 战例编号。单元格为下令方胜负与胜方余兵。千人场另见 [实测](v4.log)。\n")
	report.store_line("|战例|下令方|自由交锋|双翼合围|诱敌反击|留兵应变|\n|---|---|---:|---:|---:|---:|")
	var wins := [0,0,0,0]
	var gains := [0,0,0,0]
	var costs := [0,0,0,0]
	for id in S.FREE:
		if id == 3: continue
		for side in 2:
			var line := "|%s|%s|" % [S.NAMES[id], "朱" if side == 0 else "青"]
			var base := 0
			for plan in 4:
				var outcome := run(id,side,plan)
				if plan == 0: base = outcome
				if outcome > 0: wins[plan] += 1
				if outcome > 0 and base < 0: gains[plan] += 1
				if outcome < 0 and base > 0: costs[plan] += 1
				line += ("胜 %d" % outcome if outcome > 0 else ("负 %d" % -outcome if outcome < 0 else "平")) + "|"
			report.store_line(line)
			print(line)
	for i in 4:
		var result := "\n%s赢 %d / 22 组，其中比自由交锋转败为胜 %d 组、由胜转败 %d 组。" % [B.ORDER_NAMES[i],wins[i],gains[i],costs[i]]
		report.store_line(result)
		print(result)
	report.store_line("\n共 88 局，未结算 %d 局。每个战例只用一个种子，两军预算和兵种不同，不能用这些数据推断总体平衡。逐局阶段与位置见 [matchups.csv](matchups.csv)。" % failures)
	report.close()
	data.close()
	quit(failures)
