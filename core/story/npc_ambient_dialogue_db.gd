class_name NpcAmbientDialogueDb
extends RefCounted
## Multi-line randomized non-story dialogue & ambient world-bark database for Port Noctis NPCs.
## - Every non-story NPC rotates through 3-4 lived-in first-person lines (zero third-person bio dumps!)
## - Includes subtle, indirect self-introductions woven into daily craft/routine (never blunt "I am X")
## - Embeds worldbuilding keywords automatically color-highlighted by DialogueTextFormatter
## - Uses deterministic local seeded RNG with per-NPC anti-repeat memory.

static var _rng: RandomNumberGenerator = null
static var _last_dialogue_idx: Dictionary = {}
static var _last_bark_idx: Dictionary = {}

## Non-story interactive dialogue pools (4-5 natural lines each: indirect self-intro + lively banter)
const DIALOGUE_POOLS: Dictionary = {
	"sf_bartender_mu": [
		"灶膛刚又添了两铲干柴，账本上昨夜赊的酒钱还没勾清呢。你刚回落星酒馆，先去吧台后找老锚瞧瞧星核吧。",
		"东北角那张琉璃蒸馏桌一直温着，带回暗磷粉和紫藤脂可别急着低价出手，先拿给琉璃瞧瞧。",
		"刚才几个出北防城门的老猎手喝高了直嘟囔，说今年紫霜浅滩的高纯星核比往年薄了一截……听听就算，别往心里去。",
		"推开正南大门就能直通无日港大道。炭火旺着呢，热汤我替你留在灶边，赶在退潮钟敲响前回来喝口热的。",
		"老锚炉膛里的星油又快见底了——对了，昨夜那笔酒账我刚对平，你出港前有啥急用的尽管说。",
	],
	"sf_veteran_shen": [
		"左腿的旧伤一到阴潮天就发紧。早些年我也是拎着断刃往外港木栈桥跑的，如今只能坐在这儿替新人看两眼海图。",
		"别小看暖炉前那块旧星盘——今晚它亮得比昨儿稳，过了零点还能把人从暗潮里拽回来的玩意，整座无日港也就这一块。",
		"要是往后摸到沉舟雾湾深处，听见水底隐约有镇海古钟响，可千万别发愣，那是雾钟一直在找的东西。",
		"今晚海风倒还算清透，适合出北门走一趟；只是别贪深，潮兽一涨潮就爱往暗礁缝里钻。",
	],
	"wuzhong": [
		"我背上这口残钟听惯了东海潮声，每逢 23:45 退潮窗将开，钟壁就会自己轻颤。若要我带队出海，直接唤我便是。",
		"故乡的镇海古钟沉在更深的海底，但在紫霜浅滩退潮时，顺着海风偶尔还能听见半拍回响——不知何时才能彻底听清。",
		"暗潮里的潮兽最怕低沉的星辉音波。出北门前记得把随身器物在老锚那儿再校一遍。",
	],
	"shuoxing": [
		"观星学院那些老古董固步自封，只肯抬头看干涸的天幕，却没人肯低头瞧瞧海面下的星辉折射……真是可笑。",
		"海面下的折射角刚才又偏移了半度。我拿星图仪重算了一遍，今晚紫霜浅滩的暗潮流速比昨日快了三分，留足撤退步子。",
		"老锚的定态回路居然能把固态星核压得如此温顺，若不是被逐出学院，我还真见不着这种手艺。",
	],
	"aland": [
		"十五年前那场浓雾里，只有我带着这柄碎潮圣戟游回了岸边。沉舟雾湾的寒雾还没散尽，袍泽的债我绝不会忘。",
		"长剑已拭净，随时可出港。外港木栈桥今夜风不算急，需要我打头阵的话，圆桌旁随时叫我。",
		"执政议会嘴上把星核说得冠冕堂皇，真肯替死在海里的袍泽立块碑的，反倒只有北门这家老酒馆。",
	],
	"klo": [
		"我的双盘怀表刚才又在 23:45 处轻微停顿了半拍——在皇家观星钟楼校了十年时，这股时间脉动绝非巧合。",
		"退潮窗只有一刻钟，过了零点海雾便会反扑。穿过北防城门直抵外港木栈桥，别把时间耗在半路上。",
		"你有没有留意过，暖炉前那块旧星盘的刻痕，与圣台主核的脉动竟然是同频的？真耐人寻味。",
	],
	"beryl": [
		"别找什么冷饮机啦，早让我拆去腾地方了！东北角这张琉璃蒸馏桌才配得上王都炼金术派的手艺。",
		"蒸馏锅正温着，这一炉蚀锈星油成色绝佳！在紫霜浅滩攒够暗磷粉和紫藤脂就拿来，我替你调一罐滚烫的蚀锈星油罐！",
		"老锚能用炼金躯壳硬扛固态星核的光压，我靠血肉之躯可不敢乱碰裸核——不过调配秘油药剂，全港没人比我快。",
	],
	"queen_moya": [
		"下城潮汐暗渠不认执政议会的印章，情报已更新，只认明码标价的交易。想查今夜海况，顺手看一眼我的情报桌便是。",
		"首次踏访过潮汐暗渠后，北码头栈桥那座出征契约铜碑也会替你同步点亮，想加夜行契约就点烛碑。",
		"北门外越是暗潮涌动，议会藏着掖着的旧账就越值钱……怎么，今晚想拿哪条消息换筹码？",
	],
	"bm_scribe_ye": [
		"刚誊清一页旧账，墨还没干——满桌都是从旧港抢救出来的无核残谱，我只抄纸面禁谱，裸核我可不敢碰。",
		"凡人手指沾不得裸露星核，真要把高纯星核切磨成随身器物，全港还是得回落星酒馆找老锚。",
		"别看潮汐暗渠阴湿，执政议会不敢摆在明面上的损耗账，十有八九最后都会流到我案头来。",
	],
	"captain_xicheng": [
		"我值守北防城门这么些年，见过太多急着出港却忘了看时辰的新人。今夜城门畅通无阻，穿门直抵外港木栈桥六秒即可登船。",
		"今晚海雾比昨夜清透些，但 23:45 的退潮窗转瞬即逝，过了零点千万别在浅礁恋战。",
		"圣台那边的盘查最近紧了不少，不过只要你带着老锚稳固过的随身器物，北门这边我照例放行。",
	],
	"rival_chixiao": [
		"哟，动作挺慢啊？外港木栈桥的小艇缆绳我都系好了，今晚紫霜浅滩的高纯星核，海面上见真章！",
		"悬赏榜前几名天天躲在高崖圣台喝茶，真正肯蹚暗潮的，还得看咱们北门出来的这帮家伙。",
		"听说你在落星酒馆把旧星盘踩热了？谁先摸到浅滩灯闸还不一定呢，今晚海面上比比看！",
	],
	"guild_fishmaster": [
		"海伯我守着南石堤三十年，今晚南堤渔灯亮得真稳！哪片浪底下藏着暗礁，闻一口海盐味就门儿清。",
		"小艇缆绳已经系牢啦，顺路摸摸我脚边这团黑猫讨个好彩头，再往北穿过北防城门直抵木栈桥登船吧！",
		"三百年前白昼星坠海那会儿我还没出生，可老辈渔民传下来的歌谣里，总唱着东海深处还压着什么大家伙。",
	],
	"elder_cangji": [
		"圣台重地，谨言慎行。高崖圣台只受理执政议会核准的征核委任与查档，闲杂琐事莫在此喧哗。",
		"中央主核纯度不容有失，三百年来护佑数万港民，每一颗带回的高纯星核都关乎全城存续，切莫听信北门灰区的流言。",
		"高阶内务悬赏尚封着火漆——待你悬赏阶位再升，或击破外海海市之后，再来圣台揭封吧。",
	],
	"ek_widow_mei": [
		"每到起雾的夜里，我就来堤边听一会儿海声……潮声里好像又有十五年前远征舰队的钟响。",
		"阿兰德骑士偶尔会从这里经过，他手里那柄碎潮圣戟一亮起来，倒真像极了当年的旗舰灯火。",
		"海风凉，出海多穿件披风。若在沉舟雾湾瞧见锈蚀的旧徽章，帮我捎一句平安回来也好。",
	],
	"os_scholar_lin": [
		"这份主核损耗曲线绝不对劲……我在观星台旧档里翻了整整三年，执政议会公布的账目怎么核都对不上数。",
		"烁星当年就是因为当众指出折射率异常才被逐出学院的——嘘，这话在圣台脚下可别大声说。",
		"折射数据还得再验一遍。若你在外海见着违背常理的星辉残迹，回来一定要记在落星酒馆的地下密窖档案桌上。",
	],
	# Tavern Tier-3 regulars (vivid, indirect self-introductions — ZERO bio dumps!)
	"crowd_h1_01": [
		"暖炉边还是最舒坦，我这条空袖管一变天就发酸。听我一句劝，过了零点要是听见退潮钟响，别回头，直接往光柱里扑！",
		"当年紫霜浅滩还没这么多厚甲潮兽，现在一个个凶得很，出北门前先找老锚把护具星纹刻满。",
		"我虽举不动重锤了，可瞧你握着旧罗盘那股倔劲，倒真有几分当年 #0 的影子。",
	],
	"crowd_h1_02": [
		"放大镜擦了三遍，这笔账怎么算都吃紧——今年从紫霜浅滩收回来的高纯星核，成色硬是比前年薄了两成。",
		"别嫌我估价抠门，如今执政议会收得紧，只有经老锚稳固过的定态回路才卖得上实价。",
		"听说潮汐暗渠那边有人私下收旧账，不过那里水深，没摸清门道前别乱跑。",
	],
	"crowd_h1_03": [
		"（他仔细抹平围裙上的灰浆，冲你比划了半天北门石拱门被暗潮震裂的缝隙，又悄悄避开了暖炉前那块青石旧星盘。）",
		"（老石匠掏出半截粉笔在桌面画了道波浪和一扇拱门，用力点了点 23:45 的方向，示意你早去早回。）",
		"（他指了指炉火后正在打磨器具的老锚，竖起大拇指，随即把工具袋背回肩上继续补墙去了。）",
	],
	"crowd_h1_04": [
		"（轻拨一记旧大陆残调）这把旧木琴少了一根弦，听说东北悬崖上的风铃方才响了，和的正是我师父那辈的曲谱。",
		"落星酒馆的灯火最适合听曲——等暗潮退了，你从外港木栈桥平安回来，我再弹一首明昼年间的老谣。",
		"雾钟偶尔会坐在一旁合着节拍轻敲铜钟，那声音苍凉得很，像是从沉舟雾湾底下传来的。",
	],
	"crowd_h1_05": [
		"嘘——后院柴垛我刚劈齐，溜来暖暖手，可别告诉老木我又跑前堂偷听啦！我每晚都趴在北门缝里数，退潮钟一准在 23:45 响呢。",
		"老锚爷爷的手真厉害，滚烫的固态星核抓起来眼睛都不眨；我连灶膛边那把隔光钳都不敢碰一下！",
		"刚才有个浑身湿透的大叔冲进门，说紫霜浅滩的紫藤今晚亮得发蓝……大哥哥出海可要躲着点暗潮呀！",
	],
	"crowd_h1_06": [
		"嗝——再添半杯黑麦汁！少拿那种眼神瞧我，七年前我也跟着零阶猎手出过三趟北门，执政议会那帮人净说瞎话！",
		"要不是当年叛徒之夜那阵乱火把航道图全烧了，谁至于天天在紫霜浅滩外围打转？",
		"小子，你手里那枚旧罗盘指针在抖吧？嘿嘿，别问我怎么知道的，趁热乎去找老锚整备去！",
	],
	"crowd_h1_07": [
		"风箱拉得胳膊都发酸了！老锚只让我打下手，连隔光钳都不准我碰，说星核的光压真吓人，能把凡人眼珠烤穿。",
		"别看吧台后面炉火不起眼，整座无日港也就老锚能把固态星核切得像糖块一样乖顺。",
		"听说你想进地下密窖看档案？东边地板那扇活板门可沉着呢，推的时候小心别夹着手。",
	],
	"crowd_h1_08": [
		"喘口气……急件总算赶在退潮前送到落星酒馆！高崖圣台的卫兵最近在北门盘查得越来越严，跑腿都快跑断腿了。",
		"我常替潮汐暗渠那边带口信，墨鸦的手眼通天得很，你要是打听今夜海况，去暗渠准没错。",
		"信袋里还夹着一封给老木的油纸单子呢，得赶紧交差，赶在 23:45 封门前还得再跑一趟码头！",
	],
}

## Short ambient world-bark pools (shown spontaneously when player is NOT in [E] range!)
const BARK_POOLS: Dictionary = {
	"sf_bartender_mu": [
		"炭火旺着呢，热汤别凉了。",
		"昨夜这笔酒账还没对平……",
		"老锚，炉膛里星油还够吗？",
	],
	"sf_veteran_shen": [
		"阴潮天，旧伤又隐隐作痛……",
		"今晚海风倒还算清透。",
		"旧星盘今夜亮得比昨儿稳。",
	],
	"wuzhong": [
		"潮声渐近，钟壁又在轻鸣。",
		"沉海的回响，何时才能听清？",
		"需要我带队出海，唤我便是。",
	],
	"shuoxing": [
		"海面下的折射角又偏移了半度……",
		"星轨已校准完毕。",
		"学院那群人真是固步自封。",
	],
	"aland": [
		"长剑已拭净，随时可出港。",
		"沉舟雾湾的寒雾还未散尽……",
		"袍泽的债，绝不会忘。",
	],
	"klo": [
		"23:45……怀表又停了半拍。",
		"退潮窗口只有一刻钟。",
		"这股时间脉动绝非巧合。",
	],
	"beryl": [
		"蒸馏锅正温着，就差暗磷粉啦！",
		"这一炉蚀锈星油成色绝佳！",
		"嗯……再加半滴紫藤脂试试。",
	],
	"crowd_h1_01": ["暖炉边还是最舒坦。", "过了零点可千万别恋战。"],
	"crowd_h1_02": ["今年纯核成色薄了两成……", "这笔账怎么算都吃紧。"],
	"crowd_h1_03": ["（仔细抹平北墙的灰缝）", "（悄悄避开青石旧星盘）"],
	"crowd_h1_04": ["（轻拨一记旧大陆残调）", "悬崖上的风铃好像响了。"],
	"crowd_h1_05": ["柴垛码好啦，溜来暖暖手！", "快到 23:45 的退潮钟啦！"],
	"crowd_h1_06": ["嗝……再添半杯黑麦汁！", "议会那帮人净说瞎话……"],
	"crowd_h1_07": ["风箱拉得胳膊发酸……", "光压可真吓人，碰不得。"],
	"crowd_h1_08": ["北门盘查越来越严了……", "急件总算赶在退潮前送到！"],
	"guild_fishmaster": ["南堤渔灯今晚亮得真稳！", "小艇缆绳已经系牢啦。"],
	"elder_cangji": ["圣台重地，谨言慎行。", "主核纯度不容有失。"],
	"captain_xicheng": ["北防城门今夜畅通无阻。", "穿门直抵木栈桥，别误了退潮窗。"],
	"rival_chixiao": ["今晚浅滩的星核，海面上见！", "谁先摸到灯闸还不一定呢！"],
	"ek_widow_mei": ["潮声里好像又有舰队的钟响……", "海风凉，出海多穿件披风。"],
	"queen_moya": ["暗渠情报已更新，明码标价。", "想加夜行契约就点烛碑。"],
	"bm_scribe_ye": ["刚誊清一页旧账，墨还没干。", "纸谱都在桌上，裸核我可不碰。"],
	"os_scholar_lin": ["这份主核损耗曲线绝不对劲……", "折射数据还得再验一遍。"],
}

const GENERIC_HUB_DIALOGUES: Dictionary = {
	"h1_starfall_tavern": [
		"外头暗潮拍得石墙直闷响，也就落星酒馆的暖炉能让人喘口气。出北门前先找老锚看看随身器物吧。",
		"刚才听老木念叨，今晚紫霜浅滩退潮退得早，想抢高纯星核得掐准 23:45 的退潮窗。",
		"暖炉前那块旧星盘真神了，听说只要踩着它出港，哪怕折在潮兽手里也能化光回来。",
	],
	"port_noctis_harbor": [
		"无日港的星油灯三百年没熄过，沿大道笔直向北穿过北防城门，就能直抵外港木栈桥登船。",
		"听说南石堤那边海伯最懂潮汐脾气，出港前顺路听他唠两句准不吃亏。",
		"最近高崖圣台那边风声紧，好些老猎手都改去落星酒馆打听门路了。",
	],
	"h5_underchannel_market": [
		"潮汐暗渠里只认货色不问来路，想摸清今夜海况，去墨鸦的情报桌瞄一眼准没错。",
		"暗渠里流转的都是无核纸谱，真要切磨固态星核，全港还是得回落星酒馆找老锚。",
		"嘘，说话小声点，执政议会的探子最近总在东堤铁栅外头晃悠。",
	],
	"h9_tavern_cellar": [
		"地下密窖的灯光虽然暗，可贴在北墙上的线索星图比外头热闹多了。",
		"老锚把这间密窖留给咱们整理旧档，每多带回一条线索，墙上的星轨就亮一分。",
		"同伴们的誓约圣坛就在这儿，常一起出海并肩作战，默契自然就出来了。",
	],
}

const GENERIC_BARKS: Array[String] = [
	"无日港的星油灯今夜格外的暖。",
	"听说了吗？今晚退潮窗来得挺准。",
	"北防城门那边灯火亮着呢。",
	"海风有点凉，早点回酒馆烤火吧。",
]


static func _ensure_rng() -> void:
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.seed = 40723 + int(Time.get_ticks_msec() % 9973)


static func _pick_non_repeating(pool: Array, key: String, memory: Dictionary) -> String:
	if pool.is_empty():
		return ""
	if pool.size() == 1:
		return str(pool[0])
	_ensure_rng()
	var prev_idx: int = int(memory.get(key, -1))
	var idx: int = _rng.randi_range(0, pool.size() - 1)
	if idx == prev_idx:
		idx = (idx + 1 + _rng.randi_range(0, pool.size() - 2)) % pool.size()
	memory[key] = idx
	return str(pool[idx])


static func pick_dialogue_line(npc_id: String, hub_id: String, data: Dictionary = {}) -> String:
	if bool(data.get("is_salvaged_stall", false)):
		var stall_pool: Array[String] = [
			"多亏你先前从紫霜浅滩的暗潮里拉了我一把！集市这摊货全给你打八折，出港前尽管挑。",
			"要不是你那晚顺手把我拽回来，我早喂潮兽了！别客气，这摊补给一律八折。",
		]
		return _pick_non_repeating(stall_pool, "stall_" + npc_id, _last_dialogue_idx)
	if npc_id == "queen_moya":
		var fc_id: String = str(GameState.meta.get("tonight_forecast_id", "calm_ebbtide"))
		var spec: Dictionary = ForecastDirector.get_forecast_by_id(fc_id)
		var fc_name: String = str(spec.get("name", fc_id))
		var moya_pool: Array[String] = [
			"今夜潮汐暗渠测得的夜况是「%s」。首次造访暗渠后，北码头栈桥的出征契约铜碑也会替你同步点亮。" % fc_name,
			"下城潮汐暗渠不认执政议会的印章，只认明码标价的交易。今夜夜况「%s」，记得早做打算。" % fc_name,
			"北门外越是暗潮涌动，执政议会藏着掖着的旧账就越值钱……今夜「%s」，你打算换哪条情报？" % fc_name,
		]
		return _pick_non_repeating(moya_pool, npc_id, _last_dialogue_idx)
	if DIALOGUE_POOLS.has(npc_id):
		return _pick_non_repeating(DIALOGUE_POOLS[npc_id] as Array, npc_id, _last_dialogue_idx)
	var norm_hub: String = HubQuestDirector.normalize_hub_scene_id(hub_id)
	var fallback_pool: Array = GENERIC_HUB_DIALOGUES.get(
		norm_hub,
		GENERIC_HUB_DIALOGUES["port_noctis_harbor"]
	) as Array
	return _pick_non_repeating(fallback_pool, "gen_" + npc_id, _last_dialogue_idx)


static func pick_bark_line(npc_id: String) -> String:
	if BARK_POOLS.has(npc_id):
		return _pick_non_repeating(BARK_POOLS[npc_id] as Array, npc_id, _last_bark_idx)
	return _pick_non_repeating(GENERIC_BARKS, "bark_" + npc_id, _last_bark_idx)


static func get_dialogue_pool_size(npc_id: String) -> int:
	if DIALOGUE_POOLS.has(npc_id):
		return (DIALOGUE_POOLS[npc_id] as Array).size()
	return 3
