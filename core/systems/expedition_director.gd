class_name ExpeditionDirector
extends RefCounted
## Pure-logic SSOT orchestrator for 09 story-driven expedition loops (Acts 1-5):
## - All 12 alchemy materials across Regions 1-3 + full 54-enemy drop table
## - All 12 Sea-of-Stars adventure items (craftable + auto-recognized at mechanisms)
## - All 8 disposable tactical potions (craft + pre-run equip + in-run consumption)
## - All 9 cross-run dynamic mechanisms (G1-1..G3-3) with RESEALED & Post-A CORRUPTED shifts
## - Full 10-rank (+ hidden Rank 0) promotion commission chain with retroactive check
## - Living-Hub reactive story banter (<=3 lines, strict pre-A spoiler guard)

const ACT1_MATERIALS: Dictionary = {
	&"m_r1_01_phosphor": {
		"name": "浅滩暗磷粉",
		"region": &"wisteria_shallows",
		"lore_pre_a": "遇星辉剧烈自燃的海岸暗磷。",
		"lore_post_a": "旧部残躯瓦解后析出的高敏海岸暗磷。",
	},
	&"m_r1_02_wisteria_resin": {
		"name": "荧光紫藤脂",
		"region": &"wisteria_shallows",
		"lore_pre_a": "吸收星屑三百年的黏稠暖光树脂。",
		"lore_post_a": "浸染过囚星碎屑的紫藤林暖光树脂。",
	},
	&"m_r1_03_bronze_shard": {
		"name": "旧港青铜片",
		"region": &"wisteria_shallows",
		"lore_pre_a": "灾前观测港航标遗留的耐蚀星铜。",
		"lore_post_a": "远古东海观测港与星狱同源的耐蚀青铜。",
	},
	&"m_r1_04_bell_ash": {
		"name": "摇铃蚀铁灰",
		"region": &"wisteria_shallows",
		"lore_pre_a": "高阶潮兽溃散后遗留的共振铁灰。",
		"lore_post_a": "星狱旧部残躯消散后凝结的共振铁灰。",
	},
	&"m_r2_01_wreck_tar": {
		"name": "沉船焦油块",
		"region": &"wreckmist_bay",
		"lore_pre_a": "浸透秘油的远征舰队残木焦油。",
		"lore_post_a": "十五年前封舱焚雾遗留的高能秘油焦块。",
	},
	&"m_r2_02_mithril_rivet": {
		"name": "远征秘银铆",
		"region": &"wreckmist_bay",
		"lore_pre_a": "旧王庭护航舰队特制防蚀星银构件。",
		"lore_post_a": "远征旗舰防爆舱封死的护航星银铆钉。",
	},
	&"m_r2_03_bell_sand": {
		"name": "镇海钟鸣砂",
		"region": &"wreckmist_bay",
		"lore_pre_a": "沉没司钟塔回音腔凝结的黄金细砂。",
		"lore_post_a": "昔日压制海渊低频鸣响的镇海钟砂。",
	},
	&"m_r2_04_whale_oil_core": {
		"name": "幽蓝鲸脂核",
		"region": &"wreckmist_bay",
		"lore_pre_a": "深海高密度星辉油核，燃点极稳。",
		"lore_post_a": "吞噬碎核后在沉船深舱凝结的幽蓝油核。",
	},
	&"m_r3_01_chrono_sand": {
		"name": "逆时铜砂",
		"region": &"sol_crater",
		"lore_pre_a": "星核坠坑外环析出的奇异铜色时砂。",
		"lore_post_a": "沾染主核深层 23:59 时缝余波的微光时砂。",
	},
	&"m_r3_02_obsidian_prism": {
		"name": "折光黑曜片",
		"region": &"sol_crater",
		"lore_pre_a": "坠坑寒晶谷形成的天然分光黑曜晶。",
		"lore_post_a": "囚星撞击海床崩裂出的天然分光星曜片。",
	},
	&"m_r3_03_siphon_coil": {
		"name": "过载导雷芯",
		"region": &"sol_crater",
		"lore_pre_a": "废弃大阵崩断的超高频导流铜柱芯。",
		"lore_post_a": "七年前被 #0 捣毁的议会掘核大阵导流芯。",
	},
	&"m_r3_04_dying_sun_ash": {
		"name": "残阳炽金灰",
		"region": &"sol_crater",
		"lore_pre_a": "坠坑渊口最接近巨核的炽热金灰。",
		"lore_post_a": "主锁芯外层余辉与副官残铠析出的炽金灰。",
	},
}

const ENEMY_MATERIAL_DROPS: Dictionary = {
	# Region 1 (18 enemies)
	&"hydra_polyp": &"m_r1_03_bronze_shard",
	&"phosphor_moth": &"m_r1_01_phosphor",
	&"hermit_crab": &"m_r1_03_bronze_shard",
	&"wisteria_vineworm": &"m_r1_02_wisteria_resin",
	&"shadow_mudskipper": &"m_r1_01_phosphor",
	&"shard_jelly": &"m_r1_03_bronze_shard",
	&"oil_roach": &"m_r1_01_phosphor",
	&"twin_conch": &"m_r1_03_bronze_shard",
	&"frost_bat": &"m_r1_02_wisteria_resin",
	&"stone_turtle": &"m_r1_03_bronze_shard",
	&"maelstrom_wisp": &"m_r1_04_bell_ash",
	&"bell_ringer": &"m_r1_04_bell_ash",
	&"rust_guard": &"m_r1_04_bell_ash",
	&"wisteria_weaver": &"m_r1_02_wisteria_resin",
	&"pyro_moth_matron": &"m_r1_01_phosphor",
	&"tide_eye_scout": &"m_r1_04_bell_ash",
	&"pearl_clam": &"m_r1_04_bell_ash",
	&"haishi_boss": &"m_r1_04_bell_ash",
	# Region 2 (17 enemies)
	&"drown_jelly": &"m_r2_01_wreck_tar",
	&"ink_raven": &"m_r2_01_wreck_tar",
	&"anchor_drowned": &"m_r2_02_mithril_rivet",
	&"shipworm_swarm": &"m_r2_01_wreck_tar",
	&"oil_dolphin": &"m_r2_01_wreck_tar",
	&"mast_puppet": &"m_r2_02_mithril_rivet",
	&"foghorn_conch": &"m_r2_03_bell_sand",
	&"current_eel": &"m_r2_03_bell_sand",
	&"greed_barnacle": &"m_r2_02_mithril_rivet",
	&"oar_wraith": &"m_r2_01_wreck_tar",
	&"ferryman_ghost": &"m_r2_03_bell_sand",
	&"cannon_crab": &"m_r2_02_mithril_rivet",
	&"winch_guard": &"m_r2_02_mithril_rivet",
	&"lantern_wisp_spirit": &"m_r2_03_bell_sand",
	&"oil_devourer": &"m_r2_04_whale_oil_core",
	&"siren_bone": &"m_r2_03_bell_sand",
	&"greed_galleon": &"m_r2_04_whale_oil_core",
	# Region 3 + Special (19 enemies)
	&"chrono_beetle": &"m_r3_01_chrono_sand",
	&"etch_ant": &"m_r3_01_chrono_sand",
	&"rewind_raven": &"m_r3_01_chrono_sand",
	&"mirror_sprite": &"m_r3_02_obsidian_prism",
	&"ember_hound": &"m_r3_03_siphon_coil",
	&"chain_wyrm": &"m_r3_03_siphon_coil",
	&"faceless_thrall": &"m_r3_01_chrono_sand",
	&"star_parasite": &"m_r3_02_obsidian_prism",
	&"obsidian_roller": &"m_r3_03_siphon_coil",
	&"hollow_sentinel": &"m_r3_01_chrono_sand",
	&"shadow_tailor": &"m_r3_03_siphon_coil",
	&"prism_warden": &"m_r3_02_obsidian_prism",
	&"chained_cerberus": &"m_r3_03_siphon_coil",
	&"hourglass_mage": &"m_r3_04_dying_sun_ash",
	&"chain_colossus": &"m_r3_03_siphon_coil",
	&"thirteenth_ringer": &"m_r3_04_dying_sun_ash",
	&"dying_sun_jailer": &"m_r3_04_dying_sun_ash",
	&"star_rat": &"m_r1_01_phosphor",
	&"noctos_leviathan": &"m_r3_04_dying_sun_ash",
	&"salt_rot_matron": &"m_r1_02_wisteria_resin",
	&"broken_beacon_warden": &"m_r1_03_bronze_shard",
	&"whalebone_abyssal": &"m_r2_04_whale_oil_core",
	&"silent_archbell": &"m_r2_03_bell_sand",
	&"myriad_prism_doll": &"m_r3_02_obsidian_prism",
	&"senate_siphon_colossus": &"m_r3_03_siphon_coil",
}

const ADVENTURE_ITEM_RECIPES: Dictionary = {
	&"item_rust_oil_can": {
		"name": "蚀锈星油罐",
		"crafter": "琉璃",
		"materials": {"m_r1_01_phosphor": 3, "m_r1_02_wisteria_resin": 1},
		"star_cores": 0,
		"desc": "靠近锈死灯闸按 E 自动浇油除锈，亦可熔开紫藤林暗道。",
	},
	&"item_eternal_wick": {
		"name": "古港长明芯",
		"crafter": "老锚",
		"materials": {"m_r1_02_wisteria_resin": 4},
		"star_cores": 30,
		"desc": "替换熄灭灯桩核心，令总灯闸进入抗熄灭稳态并扩大安全岛 25%。",
	},
	&"item_tide_whistle": {
		"name": "测潮铜哨",
		"crafter": "雾钟",
		"materials": {"m_r1_03_bronze_shard": 5, "m_r1_04_bell_ash": 2},
		"star_cores": 0,
		"desc": "引动潮汐低频声波疏通淤塞水闸，并显形浅水暗道与旧物线索。",
	},
	&"item_light_pliers": {
		"name": "老锚隔光钳",
		"crafter": "老锚",
		"materials": {"m_r1_03_bronze_shard": 6, "m_r2_02_mithril_rivet": 2},
		"star_cores": 40,
		"desc": "安全钳断议会高压暗锁、浮桥双锁与坠坑导电金链。",
	},
	&"item_seal_solder": {
		"name": "秘焰封舱焊剂",
		"crafter": "琉璃",
		"materials": {"m_r2_01_wreck_tar": 5, "m_r1_01_phosphor": 4},
		"star_cores": 0,
		"desc": "熔焊易被二次回收的浮桥卡榫，并可封堵 V3 密室漏水裂口。",
	},
	&"item_bell_fork": {
		"name": "司钟共鸣音叉",
		"crafter": "雾钟",
		"materials": {"m_r2_03_bell_sand": 5, "m_r1_04_bell_ash": 3},
		"star_cores": 0,
		"desc": "校准 G2-2 三联航标钟塔清散厚雾，辅助 V2 镇海钟井听音解谜。",
	},
	&"item_expedition_flare": {
		"name": "远征军信号弹",
		"crafter": "阿兰德",
		"materials": {"m_r2_02_mithril_rivet": 4, "m_r2_04_whale_oil_core": 2},
		"star_cores": 0,
		"desc": "照亮雾湾旗舰隐藏轮廓并唤醒远征军骑士残铭，开启 G2-3 密柜。",
	},
	&"item_refract_lens": {
		"name": "折射校光镜",
		"crafter": "烁星",
		"materials": {"m_r3_02_obsidian_prism": 5, "m_r2_03_bell_sand": 2},
		"star_cores": 0,
		"desc": "嵌入破损观星镜柱逆转黑红污染射线，净化 G3-2 与 V4 暗匣。",
	},
	&"item_chrono_spring": {
		"name": "逆时稳压游丝",
		"crafter": "克洛",
		"materials": {"m_r3_01_chrono_sand": 5, "m_r2_02_mithril_rivet": 3},
		"star_cores": 0,
		"desc": "稳固 G3-1 断链悬桥、锁停 G3-3 抽核总阀，减缓 V1 校准室渗水。",
	},
	&"item_council_stamp": {
		"name": "议会暗印拓模",
		"crafter": "老锚",
		"materials": {"m_r3_03_siphon_coil": 3, "m_r2_01_wreck_tar": 3},
		"star_cores": 60,
		"desc": "绕过议会警戒光网，重启 G1-3 井口深层账簿室并夺取 G3-3 密令。",
	},
}

const TACTICAL_POTIONS: Dictionary = {
	&"pot_01_resin_balm": {
		"name": "稳光松脂膏",
		"materials": {"m_r1_02_wisteria_resin": 3},
		"star_cores": 20,
		"desc": "瞬间回复 40% 生命与满盾，并扩大提灯暖光 +35%（25s）。",
	},
	&"pot_02_fog_flare": {
		"name": "破雾照明弹",
		"materials": {"m_r2_01_wreck_tar": 3, "m_r1_01_phosphor": 2},
		"star_cores": 0,
		"desc": "脚下撑起 18s 临时暖金光岛，强制驱散浓雾并照出隐形潮兽。",
	},
	&"pot_03_star_bomb": {
		"name": "爆燃星粉瓶",
		"materials": {"m_r1_01_phosphor": 4, "m_r2_01_wreck_tar": 2},
		"star_cores": 0,
		"desc": "引发大范围白炽星焰爆破（220px 高伤并点燃残敌）。",
	},
	&"pot_04_calm_dew": {
		"name": "静心定力露",
		"materials": {"m_r2_03_bell_sand": 3, "m_r1_02_wisteria_resin": 2},
		"star_cores": 0,
		"desc": "潜入沉海秘窟时定力上限 +1 且倒灌流速减缓 20%。",
	},
	&"pot_05_greed_incense": {
		"name": "贪婪诱潮香",
		"materials": {"m_r2_04_whale_oil_core": 2, "m_r1_04_bell_ash": 3},
		"star_cores": 0,
		"desc": "90s 内精英刷率提升且全图炼金残材掉落翻倍。",
	},
	&"pot_06_ring_elixir": {
		"name": "瞬充星环液",
		"materials": {"m_r3_03_siphon_coil": 2, "m_r3_01_chrono_sand": 2},
		"star_cores": 0,
		"desc": "瞬间填满三格聚星环，助你连续星跃或即刻开启 Q 超载。",
	},
	&"pot_07_hourglass_tonic": {
		"name": "缓时砂漏剂",
		"materials": {"m_r3_01_chrono_sand": 3, "m_r3_02_obsidian_prism": 2},
		"star_cores": 0,
		"desc": "全场敌弹与陷阱节奏减缓 50% 持续 12s。",
	},
	&"pot_08_imitation_seal": {
		"name": "仿刻星印",
		"materials": {},
		"star_cores": 80,
		"desc": "跨 00:00 午夜狂暴战死保底：保留 50% 星核 + 全残材 + 1 件密钥。",
	},
}

const MECHANISM_SPECS: Dictionary = {
	&"g1_1_north_lamp_gate": {
		"region": &"wisteria_shallows",
		"name": "G1-1 紫藤古道北门总灯闸",
		"open_msg": "G1-1 紫藤古道总灯闸已点亮！获《折断的巡岸哨》",
		"open_token": &"token_broken_whistle",
		"reopen_items": [&"item_rust_oil_can"],
		"reopen_missing_msg": "闸齿遭暗潮锈死！携《蚀锈星油罐》可永久净化（或空手长按 1.5s 强砸临时通光）",
		"purify_msg": "浇油除锈成功！G1-1 六盏星火灯永久稳固，H6 修缮与 V5 密室入口敞开！",
		"purify_token": &"token_bell_shard",
	},
	&"g1_2_tide_sluice": {
		"region": &"wisteria_shallows",
		"name": "G1-2 星砂潮汐泄水闸",
		"open_msg": "G1-2 星砂泄水闸排干暗渠，露出通往海市潮穴的干涸石道！",
		"reopen_items": [&"item_tide_whistle"],
		"reopen_missing_msg": "水闸被暗潮淤沙堵死！需锻造《测潮铜哨》震碎淤泥",
		"purify_msg": "铜哨声波震碎淤泥！显露《浅滩旧港水文图》与 V5 掘核暗井坐标！",
		"purify_item": &"item_hydrology_map",
	},
	&"g1_3_abyss_wellhead": {
		"region": &"wisteria_shallows",
		"name": "G1-3 断崖废弃掘核井口",
		"open_msg": "掀开掘核井口铁盖，通往 V5《废弃掘核暗井》的暗阶显露！",
		"reopen_items": [&"item_council_stamp"],
		"reopen_missing_msg": "议会暗哨架设了警戒光网！需携带《议会暗印拓模》潜入重启",
		"purify_msg": "暗印骗过光网！深层账簿实锤 312% 损耗，浅滩午夜原初祭坛坐标已标记！",
	},
	&"g2_1_pontoon_bridge": {
		"region": &"wreckmist_bay",
		"name": "G2-1 沉舟雾湾木栈浮桥",
		"open_msg": "斩断暗影船索！跨海木栈浮桥放下，直通远征舰队坟场！",
		"reopen_items": [&"item_light_pliers", &"item_seal_solder"],
		"reopen_missing_msg": "浮桥遭议会暗哨挂上双锁收起！需携《老锚隔光钳》与《秘焰封舱焊剂》",
		"purify_msg": "剪锁焊死防回收卡榫！G2-1 浮桥永久稳固，阿兰德线索浮现！",
	},
	&"g2_2_bell_towers": {
		"region": &"wreckmist_bay",
		"name": "G2-2 沉港三联航标钟塔",
		"open_msg": "敲响三座外围副钟！哑钟浅湖中心厚雾暂时退散！",
		"reopen_items": [&"item_bell_fork"],
		"reopen_missing_msg": "主钟舌被白骨海妖震裂！需携《司钟共鸣音叉》校准三塔频率",
		"purify_msg": "三塔黄金声波共振清散浓雾！寻回雾钟故乡钟铭碎片！",
		"purify_token": &"token_bay_chart",
	},
	&"g2_3_flagship_bulkhead": {
		"region": &"wreckmist_bay",
		"name": "G2-3 远征旗舰防爆舱门",
		"open_msg": "星油链爆炸开锈蚀舱门，露出 V3《沉没秘油密坊》通路！",
		"reopen_items": [&"item_expedition_flare"],
		"reopen_missing_msg": "舱底暗油泄露引发黑潮异变！需携《远征军信号弹》唤醒骑士残铭",
		"purify_msg": "信号弹照亮旗舰密柜！取出《远征军封舱遗录》与《未寄出的 0 号船票》！",
		"purify_relic": &"relic_ticket_zero",
	},
	&"g3_1_chain_bridge": {
		"region": &"sol_crater",
		"name": "G3-1 黑曜外环断链悬桥",
		"open_msg": "星辉绞盘拉起黑曜悬桥，打通裂镜寒晶谷通路！",
		"reopen_items": [&"item_light_pliers", &"item_chrono_spring"],
		"reopen_missing_msg": "锁链狱犬撕断了桥索！需携《老锚隔光钳》与《逆时稳压游丝》钳接",
		"purify_msg": "稳压游丝锁住雷弧！G3-1 悬桥永久稳固，获《囚星断链碎环》！",
		"purify_token": &"token_chain_link",
	},
	&"g3_2_star_mirrors": {
		"region": &"sol_crater",
		"name": "G3-2 观星残镜折光阵",
		"open_msg": "对齐三面黑曜镜柱！星光切开水晶障壁显露 V4《坍塌浑天镜穹》！",
		"reopen_items": [&"item_refract_lens"],
		"reopen_missing_msg": "主核黑红光压偏转了镜阵！需携烁星的《折射校光镜》逆转红光",
		"purify_msg": "校光镜逆转危红射线！坠坑午夜原初祭坛切入道已打通！",
	},
	&"g3_3_siphon_array": {
		"region": &"sol_crater",
		"name": "G3-3 议会抽核导流总桩",
		"open_msg": "顺着 #0 断阵痕迹切断外围铜桩，坠坑雷暴暂息！",
		"reopen_items": [&"item_council_stamp", &"item_chrono_spring"],
		"reopen_missing_msg": "议会远程强启了备用抽核桩！需携《议会暗印拓模》与《逆时稳压游丝》锁死总阀",
		"purify_msg": "夺取密令并物理锁死抽核总阀！获《掘核总阀封印章》，渊口大门洞开！",
		"purify_token": &"token_array_seal",
	},
}

const RANK_QUEST_CHAIN: Dictionary = {
	10: {
		"quest_id": "rank_10_to_9",
		"target_rank": 9,
		"title": "北门试灯",
		"issuer": "老锚",
		"kill_req": {"any_r1": 40},
		"mech_req": {"g1_1_north_lamp_gate": ["open", "resealed", "purified"]},
		"token_id": "token_broken_whistle",
		"token_name": "折断的巡岸哨",
		"egg_unlocks": ["egg_dummy_unlocked"],
		"brief": "清开浅滩 40 只潮兽，推亮北门总灯闸，带回《折断的巡岸哨》。",
	},
	9: {
		"quest_id": "rank_9_to_8",
		"target_rank": 8,
		"title": "除锈",
		"issuer": "琉璃 & 老锚",
		"kill_req": {"any_r1": 80, "bell_ringer": 1},
		"mech_req": {"g1_1_north_lamp_gate": ["open", "resealed", "purified"]},
		"token_id": "token_bell_shard",
		"token_name": "暗磷熄铃残片",
		"egg_unlocks": ["egg_cover_cliff_unlocked"],
		"brief": "解决浅滩摇铃客并收回残片；若带齐蚀锈油与长明芯，可顺手固死总灯闸。",
	},
	8: {
		"quest_id": "rank_8_to_7",
		"target_rank": 7,
		"title": "紫霜斩潮令",
		"issuer": "老锚 & 悬赏碑",
		"kill_req": {"pearl_clam": 1, "haishi_boss": 1},
		"mech_req": {"g1_2_tide_sluice": ["open", "resealed", "purified"]},
		"token_id": "token_haishi_crystal",
		"token_name": "海市晶核标本",
		"egg_unlocks": ["egg_haishi_stare_unlocked"],
		"brief": "拉通浅滩旧暗渠泄水闸，放倒母蛤与海市并带回晶核标本。",
	},
	7: {
		"quest_id": "rank_7_to_6",
		"target_rank": 6,
		"title": "雾湾测纯",
		"issuer": "烁星",
		"kill_req": {"any_r2": 120},
		"mech_req": {},
		"token_id": "token_bay_chart",
		"token_name": "雾湾纯度测绘板",
		"egg_unlocks": ["egg_wuzhong_wall_unlocked"],
		"brief": "深入沉舟雾湾点亮灯桩、测出星核异变读数，带回《雾湾纯度测绘板》。",
	},
	6: {
		"quest_id": "rank_6_to_5",
		"target_rank": 5,
		"title": "远征断帆令",
		"issuer": "阿兰德",
		"kill_req": {"siren_bone": 1, "greed_galleon": 1},
		"mech_req": {"g2_1_pontoon_bridge": ["purified"]},
		"token_id": "token_knight_crest",
		"token_name": "沉船旗舰骑士徽章",
		"egg_unlocks": ["egg_bottle_ticket_unlocked"],
		"brief": "稳固被议会暗锁的雾湾浮桥，击沉贪婪号并带回骑士徽章。",
	},
	5: {
		"quest_id": "rank_5_to_4",
		"target_rank": 4,
		"title": "零点归港",
		"issuer": "克洛",
		"kill_req": {},
		"mech_req": {},
		"token_id": "token_halted_second",
		"token_name": "停摆秒针残片",
		"egg_unlocks": ["egg_klo_watch_unlocked"],
		"brief": "熬过 00:00 后借零号信标活着回港，带回《停摆秒针残片》。",
	},
	4: {
		"quest_id": "rank_4_to_3",
		"target_rank": 3,
		"title": "黑曜拓荒令",
		"issuer": "雾钟 & 老锚",
		"kill_req": {"any_r3": 150},
		"mech_req": {"g3_1_chain_bridge": ["purified"]},
		"token_id": "token_chain_link",
		"token_name": "黑曜断链碎环",
		"egg_unlocks": ["egg_312_ledger_unlocked"],
		"brief": "在星核坠坑清开潮兽、稳固坑缘断链悬桥并带回黑曜碎环。",
	},
	3: {
		"quest_id": "rank_3_to_2",
		"target_rank": 2,
		"title": "准首席试炼",
		"issuer": "议会悬赏执事",
		"kill_req": {"chain_colossus": 1, "thirteenth_ringer": 1},
		"mech_req": {"g3_3_siphon_array": ["purified"]},
		"token_id": "token_array_seal",
		"token_name": "掘核总阀封印章",
		"egg_unlocks": ["egg_zero_scratch_unlocked"],
		"brief": "锁死议会重启的抽核总阀，放倒残链巨像与第十三声敲钟人。",
	},
	2: {
		"quest_id": "rank_2_to_1",
		"target_rank": 1,
		"title": "渊口急令",
		"issuer": "老锚（光穹告急）",
		"kill_req": {"dying_sun_jailer": 1},
		"mech_req": {},
		"token_id": "token_crown_shell",
		"token_name": "终末冠核（外层锁壳）",
		"egg_unlocks": ["egg_post_a_cracks_unlocked"],
		"brief": "主核骤暗、老锚胸口死誓发作逼迫续核：直抵渊口击溃《残日狱卒》带回外层冠核。",
	},
	1: {
		"quest_id": "rank_1_to_0",
		"target_rank": 0,
		"title": "第零号契约",
		"issuer": "#0 刮痕残牌",
		"kill_req": {},
		"mech_req": {},
		"token_id": "item_zero_pass",
		"token_name": "第零号通行证",
		"egg_unlocks": ["egg_ending_c_unlocked"],
		"brief": "在三域天平碑归还星核，带着通行证去渊口——这一次，不拔武器，合盖熄光。",
	},
}


static func get_material_display_name(item_id: StringName) -> String:
	var cfg: Dictionary = ACT1_MATERIALS.get(item_id, {}) as Dictionary
	return str(cfg.get("name", String(item_id)))


static func get_material_lore(item_id: StringName) -> String:
	var cfg: Dictionary = ACT1_MATERIALS.get(item_id, {}) as Dictionary
	var post_a: bool = bool(GameState.meta.get("post_ending_a", false))
	if post_a and not str(cfg.get("lore_post_a", "")).is_empty():
		return str(cfg.get("lore_post_a", ""))
	return str(cfg.get("lore_pre_a", ""))


static func roll_material_drop_for_enemy(
	data: EnemyData, rng: RandomNumberGenerator, double_drop: bool = false
) -> Dictionary:
	if data == null:
		return {}
	var mat_id: StringName = ENEMY_MATERIAL_DROPS.get(data.enemy_id, &"") as StringName
	if mat_id == &"":
		return {}
	var drop_chance: float = 0.24
	var drop_amount: int = 1
	if data.tier == EnemyData.Tier.ELITE:
		drop_chance = 1.0
		drop_amount = 2
	elif data.tier == EnemyData.Tier.MINI_BOSS or data.tier == EnemyData.Tier.BOSS:
		drop_chance = 1.0
		drop_amount = 3
	if rng != null and drop_chance < 1.0 and rng.randf() > drop_chance:
		return {}
	if double_drop:
		drop_amount *= 2
	return {
		"item_id": mat_id,
		"amount": drop_amount,
		"display_name": get_material_display_name(mat_id),
	}


static func get_act1_craftable_catalog() -> Array[Dictionary]:
	return get_all_craftable_adventure_items()


static func get_all_craftable_adventure_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item_id: StringName in ADVENTURE_ITEM_RECIPES.keys():
		var rec: Dictionary = ADVENTURE_ITEM_RECIPES[item_id] as Dictionary
		var owned: bool = GameState.has_adventure_item(item_id)
		var can_afford: bool = (not owned) and _can_afford_recipe(rec)
		out.append({
			"item_id": item_id,
			"name": str(rec.get("name", "")),
			"crafter": str(rec.get("crafter", "老锚")),
			"desc": str(rec.get("desc", "")),
			"materials": (rec.get("materials", {}) as Dictionary).duplicate(true),
			"star_cores": int(rec.get("star_cores", 0)),
			"owned": owned,
			"can_craft": can_afford,
		})
	return out


static func craft_adventure_item(item_id: StringName) -> Dictionary:
	if not ADVENTURE_ITEM_RECIPES.has(item_id):
		return {"ok": false, "reason": "unknown_recipe"}
	if GameState.has_adventure_item(item_id):
		return {"ok": false, "reason": "already_owned"}
	var rec: Dictionary = ADVENTURE_ITEM_RECIPES[item_id] as Dictionary
	if not _can_afford_recipe(rec):
		return {"ok": false, "reason": "insufficient_materials"}
	var core_cost: int = int(rec.get("star_cores", 0))
	if core_cost > 0 and not GameState.spend_star_cores(core_cost):
		return {"ok": false, "reason": "insufficient_cores"}
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	if not mats.is_empty() and not GameState.spend_materials(mats):
		if core_cost > 0:
			GameState.add_star_cores(core_cost)
		return {"ok": false, "reason": "insufficient_materials"}
	GameState.grant_adventure_item(item_id)
	GameState.save_meta_profile()
	return {
		"ok": true,
		"item_id": item_id,
		"name": str(rec.get("name", String(item_id))),
	}


static func craft_tactical_potion(potion_id: StringName) -> Dictionary:
	if not TACTICAL_POTIONS.has(potion_id):
		return {"ok": false, "reason": "unknown_potion"}
	var rec: Dictionary = TACTICAL_POTIONS[potion_id] as Dictionary
	if not _can_afford_recipe(rec):
		return {"ok": false, "reason": "insufficient_materials"}
	var core_cost: int = int(rec.get("star_cores", 0))
	if core_cost > 0 and not GameState.spend_star_cores(core_cost):
		return {"ok": false, "reason": "insufficient_cores"}
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	if not mats.is_empty() and not GameState.spend_materials(mats):
		if core_cost > 0:
			GameState.add_star_cores(core_cost)
		return {"ok": false, "reason": "insufficient_materials"}
	if potion_id == &"pot_08_imitation_seal":
		GameState.meta["imitation_seal_armed"] = true
	else:
		var inv: Dictionary = (GameState.meta.get("potion_inventory", {}) as Dictionary).duplicate()
		var key: String = String(potion_id)
		inv[key] = int(inv.get(key, 0)) + 1
		GameState.meta["potion_inventory"] = inv
		equip_tactical_potion(potion_id)
	GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {"ok": true, "potion_id": potion_id, "name": str(rec.get("name", ""))}


static func equip_tactical_potion(potion_id: StringName) -> bool:
	var inv: Dictionary = GameState.meta.get("potion_inventory", {}) as Dictionary
	if int(inv.get(String(potion_id), 0)) <= 0:
		return false
	var equipped: Array = (GameState.meta.get("equipped_potions", []) as Array).duplicate()
	var key: String = String(potion_id)
	if equipped.has(key):
		return true
	if equipped.size() >= 2:
		equipped.pop_front()
	equipped.append(key)
	GameState.meta["equipped_potions"] = equipped
	EventBus.meta_profile_changed.emit()
	return true


static func consume_tactical_potion(potion_id: StringName) -> Dictionary:
	var inv: Dictionary = (GameState.meta.get("potion_inventory", {}) as Dictionary).duplicate()
	var key: String = String(potion_id)
	var cnt: int = int(inv.get(key, 0))
	if cnt <= 0:
		return {"ok": false, "reason": "empty"}
	inv[key] = cnt - 1
	GameState.meta["potion_inventory"] = inv
	if cnt - 1 <= 0:
		var equipped: Array = (GameState.meta.get("equipped_potions", []) as Array).duplicate()
		equipped.erase(key)
		GameState.meta["equipped_potions"] = equipped
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"potion_id": potion_id,
		"name": str((TACTICAL_POTIONS.get(potion_id, {}) as Dictionary).get("name", "")),
	}


static func _can_afford_recipe(rec: Dictionary) -> bool:
	var core_cost: int = int(rec.get("star_cores", 0))
	if core_cost > 0 and GameState.get_star_cores() < core_cost:
		return false
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	for raw_k: Variant in mats.keys():
		var req: int = int(mats.get(raw_k, 0))
		if GameState.get_material_count(StringName(str(raw_k))) < req:
			return false
	return true


static func interact_mechanism(mechanism_id: StringName) -> Dictionary:
	var cur: StringName = GameState.get_mechanism_state(mechanism_id)
	if not MECHANISM_SPECS.has(mechanism_id):
		return {"ok": false, "new_state": cur, "message": ""}
	var spec: Dictionary = MECHANISM_SPECS[mechanism_id] as Dictionary
	if cur == WorldMechanismData.STATE_LOCKED:
		GameState.set_mechanism_state(mechanism_id, WorldMechanismData.STATE_OPEN)
		StoryDirector.emit_event(
			&"mechanism_changed", {"mechanism_id": String(mechanism_id), "state": "open"}
		)
		var tok: StringName = spec.get("open_token", &"") as StringName
		if tok != &"":
			grant_quest_token(tok)
		return {
			"ok": true,
			"new_state": WorldMechanismData.STATE_OPEN,
			"message": str(spec.get("open_msg", "")),
			"token_granted": tok,
		}
	if cur == WorldMechanismData.STATE_OPEN:
		var req_open: Array = spec.get("reopen_items", []) as Array
		var has_all_open: bool = not req_open.is_empty()
		for r_raw: Variant in req_open:
			if not GameState.has_adventure_item(r_raw as StringName):
				has_all_open = false
				break
		if has_all_open:
			return _apply_mechanism_purify(mechanism_id, spec)
		return {"ok": true, "new_state": cur, "message": "%s 运转稳固。" % str(spec.get("name", ""))}
	if cur == WorldMechanismData.STATE_RESEALED or cur == WorldMechanismData.STATE_CORRUPTED:
		var req_items: Array = spec.get("reopen_items", []) as Array
		var missing: Array[StringName] = []
		for r_raw: Variant in req_items:
			var iid: StringName = r_raw as StringName
			if not GameState.has_adventure_item(iid):
				missing.append(iid)
		if not missing.is_empty():
			return {
				"ok": false,
				"new_state": cur,
				"message": str(spec.get("reopen_missing_msg", "")),
				"missing_items": missing,
				"can_force_smash": cur == WorldMechanismData.STATE_RESEALED,
			}
		return _apply_mechanism_purify(mechanism_id, spec)
	return {"ok": true, "new_state": cur, "message": "%s 运转稳固。" % str(spec.get("name", ""))}


static func _apply_mechanism_purify(mechanism_id: StringName, spec: Dictionary) -> Dictionary:
	GameState.set_mechanism_state(mechanism_id, WorldMechanismData.STATE_PURIFIED)
	StoryDirector.emit_event(
		&"mechanism_changed", {"mechanism_id": String(mechanism_id), "state": "purified"}
	)
	var p_tok: StringName = spec.get("purify_token", &"") as StringName
	if p_tok != &"":
		grant_quest_token(p_tok)
	var p_item: StringName = spec.get("purify_item", &"") as StringName
	if p_item != &"":
		GameState.grant_adventure_item(p_item)
	var p_relic: StringName = spec.get("purify_relic", &"") as StringName
	if p_relic != &"":
		EndgameDirector.grant_hidden_relic(p_relic)
	return {
		"ok": true,
		"new_state": WorldMechanismData.STATE_PURIFIED,
		"message": str(spec.get("purify_msg", "")),
		"token_granted": p_tok,
		"item_granted": p_item,
		"relic_granted": p_relic,
	}


static func force_smash_mechanism(mechanism_id: StringName) -> Dictionary:
	## Overhaul V2.1 anti-softlock: bare-handed 1.5s hold force-smashes a RESEALED/LOCKED mechanism
	## for degraded single-run passage (e.g., 4/6 lamps lit on g1_1) without dead-ending the run.
	if not MECHANISM_SPECS.has(mechanism_id):
		return {"ok": false, "reason": "unknown_mechanism"}
	var cur: StringName = GameState.get_mechanism_state(mechanism_id)
	var spec: Dictionary = MECHANISM_SPECS[mechanism_id] as Dictionary
	if cur == WorldMechanismData.STATE_PURIFIED:
		return {"ok": true, "forced": false, "new_state": cur, "lamps_lit": 6, "message": "%s 已永久净化。" % str(spec.get("name", ""))}
	if cur == WorldMechanismData.STATE_LOCKED:
		return interact_mechanism(mechanism_id)
	var lamps_lit: int = 4 if mechanism_id == &"g1_1_north_lamp_gate" else 3
	return {
		"ok": true,
		"forced": true,
		"temporary_open": true,
		"new_state": cur,
		"lamps_lit": lamps_lit,
		"message": "强砸破开蚀锈结界！本局临时通光（%d/6 盏），携琉璃炼金工具可永久净化。" % lamps_lit,
	}


static func advance_world_mechanisms_on_night_end() -> Array[StringName]:
	## V2.1 player-friendly rule: G1-1 reseals on Night 2 as the signature alchemy hook
	## (and can always be force-smashed or purified with 1 Rust Oil Can). Major bridges
	## (G2-1, G3-1) stay permanently OPEN once unlocked and upgrade directly OPEN -> PURIFIED.
	var mutated: Array[StringName] = []
	var reseal_rules: Array[Dictionary] = [
		{"id": &"g1_1_north_lamp_gate", "cond": true},
		{"id": &"g1_2_tide_sluice", "cond": bool(GameState.meta.get("haishi_defeated", false))},
		{"id": &"g2_2_bell_towers", "cond": true},
		{"id": &"g3_3_siphon_array", "cond": true},
	]
	for rule: Dictionary in reseal_rules:
		var mid: StringName = rule["id"] as StringName
		if bool(rule["cond"]) and GameState.get_mechanism_state(mid) == WorldMechanismData.STATE_OPEN:
			GameState.set_mechanism_state(mid, WorldMechanismData.STATE_RESEALED)
			mutated.append(mid)
	if bool(GameState.meta.get("post_ending_a", false)):
		for cid: StringName in [
			&"g1_3_abyss_wellhead", &"g2_3_flagship_bulkhead", &"g3_2_star_mirrors"
		]:
			var st: StringName = GameState.get_mechanism_state(cid)
			if st == WorldMechanismData.STATE_OPEN or st == WorldMechanismData.STATE_LOCKED:
				GameState.set_mechanism_state(cid, WorldMechanismData.STATE_CORRUPTED)
				mutated.append(cid)
	return mutated


static func get_active_rank_quest_def(rank_override: int = -1) -> Dictionary:
	var r: int = rank_override if rank_override >= 0 else GameState.get_bounty_rank()
	return (RANK_QUEST_CHAIN.get(r, {}) as Dictionary).duplicate(true)


static func accept_current_rank_quest() -> Dictionary:
	var qdef: Dictionary = get_active_rank_quest_def()
	if qdef.is_empty():
		return {}
	var cur_q: Dictionary = _get_meta_quest_state()
	var qid: String = str(qdef.get("quest_id", ""))
	if str(cur_q.get("quest_id", "")) != qid:
		cur_q = {
			"quest_id": qid,
			"accepted": true,
			"kill_progress": {},
			"token_acquired": false,
		}
	else:
		cur_q["accepted"] = true
	_apply_retroactive_progress(qdef, cur_q)
	GameState.meta["active_rank_quest"] = cur_q
	EventBus.meta_profile_changed.emit()
	return cur_q


static func record_run_kill_for_quest(enemy_id: StringName, region_id: StringName) -> void:
	var qdef: Dictionary = get_active_rank_quest_def()
	if qdef.is_empty():
		return
	var cur_q: Dictionary = _get_meta_quest_state()
	var qid: String = str(qdef.get("quest_id", ""))
	if str(cur_q.get("quest_id", "")) != qid:
		cur_q = {
			"quest_id": qid,
			"accepted": true,
			"kill_progress": {},
			"token_acquired": false,
		}
	var kp: Dictionary = (cur_q.get("kill_progress", {}) as Dictionary).duplicate(true)
	var eid: String = String(enemy_id)
	kp[eid] = int(kp.get(eid, 0)) + 1
	if region_id == &"wisteria_shallows":
		kp["any_r1"] = int(kp.get("any_r1", 0)) + 1
	elif region_id == &"wreckmist_bay":
		kp["any_r2"] = int(kp.get("any_r2", 0)) + 1
	elif region_id == &"sol_crater":
		kp["any_r3"] = int(kp.get("any_r3", 0)) + 1
	cur_q["kill_progress"] = kp
	GameState.meta["active_rank_quest"] = cur_q


static func grant_quest_token(token_id: StringName) -> void:
	if token_id == &"":
		return
	var flags_var: Variant = GameState.meta.get("story_flags", [])
	var flags: Array = (
		(flags_var as Array).duplicate() if typeof(flags_var) == TYPE_ARRAY else []
	)
	var f_key: String = "token:" + String(token_id)
	if not flags.has(f_key):
		flags.append(f_key)
		GameState.meta["story_flags"] = flags
	var qdef: Dictionary = get_active_rank_quest_def()
	if not qdef.is_empty() and str(qdef.get("token_id", "")) == String(token_id):
		var cur_q: Dictionary = _get_meta_quest_state()
		cur_q["quest_id"] = str(qdef.get("quest_id", ""))
		cur_q["token_acquired"] = true
		GameState.meta["active_rank_quest"] = cur_q
	EventBus.meta_profile_changed.emit()


static func has_quest_token(token_id: StringName) -> bool:
	var flags_var: Variant = GameState.meta.get("story_flags", [])
	if typeof(flags_var) == TYPE_ARRAY:
		return (flags_var as Array).has("token:" + String(token_id))
	return false


static func can_complete_active_rank_quest() -> bool:
	var qdef: Dictionary = get_active_rank_quest_def()
	if qdef.is_empty():
		return false
	var cur_q: Dictionary = _get_meta_quest_state()
	_apply_retroactive_progress(qdef, cur_q)
	var kp: Dictionary = cur_q.get("kill_progress", {}) as Dictionary
	var k_req: Dictionary = qdef.get("kill_req", {}) as Dictionary
	for k_raw: Variant in k_req.keys():
		if int(kp.get(str(k_raw), 0)) < int(k_req.get(k_raw, 0)):
			return false
	var m_req: Dictionary = qdef.get("mech_req", {}) as Dictionary
	for m_raw: Variant in m_req.keys():
		var allowed: Array = m_req.get(m_raw, []) as Array
		var st: String = String(GameState.get_mechanism_state(StringName(str(m_raw))))
		if not allowed.has(st):
			return false
	var req_token: String = str(qdef.get("token_id", ""))
	if not req_token.is_empty() and not bool(cur_q.get("token_acquired", false)):
		return false
	return true


static func turn_in_active_rank_quest() -> Dictionary:
	var qdef: Dictionary = get_active_rank_quest_def()
	if qdef.is_empty() or not can_complete_active_rank_quest():
		return {"ok": false, "reason": "requirements_not_met"}
	var new_rank: int = clampi(int(qdef.get("target_rank", GameState.get_bounty_rank())), 0, 10)
	GameState.meta["bounty_rank"] = mini(GameState.get_bounty_rank(), new_rank)
	for egg_raw: Variant in (qdef.get("egg_unlocks", []) as Array):
		GameState.unlock_easter_egg(StringName(str(egg_raw)))
	var triggered_ending_a: bool = false
	if new_rank == 1 and not bool(GameState.meta.get("post_ending_a", false)):
		EndgameDirector.trigger_ending_a()
		triggered_ending_a = true
	GameState.evaluate_character_unlocks()
	StoryDirector.emit_event(&"rank_promoted", {"new_rank": new_rank})
	var next_def: Dictionary = get_active_rank_quest_def(new_rank)
	GameState.meta["active_rank_quest"] = {
		"quest_id": str(next_def.get("quest_id", "")),
		"accepted": false,
		"kill_progress": {},
		"token_acquired": false,
	}
	GameState.save_meta_profile()
	EventBus.meta_profile_changed.emit()
	return {
		"ok": true,
		"new_rank": new_rank,
		"new_title": GameState.get_bounty_rank_title(new_rank),
		"quest_title": str(qdef.get("title", "")),
		"triggered_ending_a": triggered_ending_a,
	}


static func _get_meta_quest_state() -> Dictionary:
	var raw: Variant = GameState.meta.get("active_rank_quest", {})
	if typeof(raw) == TYPE_DICTIONARY:
		return (raw as Dictionary).duplicate(true)
	return {"quest_id": "", "accepted": false, "kill_progress": {}, "token_acquired": false}


static func _apply_retroactive_progress(qdef: Dictionary, cur_q: Dictionary) -> void:
	var req_token: String = str(qdef.get("token_id", ""))
	if not req_token.is_empty() and has_quest_token(StringName(req_token)):
		cur_q["token_acquired"] = true
	var kp: Dictionary = (cur_q.get("kill_progress", {}) as Dictionary).duplicate(true)
	if bool(GameState.meta.get("haishi_defeated", false)):
		kp["haishi_boss"] = maxi(1, int(kp.get("haishi_boss", 0)))
		kp["pearl_clam"] = maxi(1, int(kp.get("pearl_clam", 0)))
	if GameState.is_region_cleared(&"wreckmist_bay"):
		kp["greed_galleon"] = maxi(1, int(kp.get("greed_galleon", 0)))
		kp["siren_bone"] = maxi(1, int(kp.get("siren_bone", 0)))
	if GameState.is_region_cleared(&"sol_crater"):
		kp["dying_sun_jailer"] = maxi(1, int(kp.get("dying_sun_jailer", 0)))
	cur_q["kill_progress"] = kp


static func resolve_tavern_banter(
	portraits: Dictionary, last_outcome: StringName = &""
) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var rank: int = GameState.get_bounty_rank()
	var era: int = StoryDirector.get_current_era()
	var post_a: bool = bool(GameState.meta.get("post_ending_a", false))
	var g1_1: StringName = GameState.get_mechanism_state(&"g1_1_north_lamp_gate")
	var haishi_down: bool = bool(GameState.meta.get("haishi_defeated", false))
	var active_cid: String = str(GameState.meta.get("active_character_id", "yao"))
	var compass_ref: String = "你那只旧罗盘" if active_cid == "yao" else "阿曜那只旧罗盘"

	if era == MacroWorldFSM.Era.ERA_5_DAWN_ECHO:
		var choice: String = str(GameState.meta.get("ending_c_choice", ""))
		var eve_note: String = "天亮那回的事，港口记着呢。可钟摆拨回前夜了——想再去渊口走几遭，门还开着。"
		if choice == "hold_light":
			eve_note = "崖边那串脚印留着呢。趁旧星盘还热乎，想试手就出门吧。"
		entries.append({
			"speaker": "老锚",
			"npc": "old_anchor",
			"portrait": portraits.get("anchor"),
			"text": eve_note,
		})

	if post_a:
		if active_cid != "wuzhong":
			entries.append({
				"speaker": "雾钟",
				"npc": "wuzhong",
				"portrait": portraits.get("wuzhong"),
				"text": "主核裂得听见嗡响了，圣台倒还在封门加价。赶在黑潮涨透前，得把三枚原初火种摸回来。",
			})
		if active_cid != "shuoxing":
			entries.append({
				"speaker": "烁星",
				"npc": "shuoxing",
				"portrait": portraits.get("shuoxing"),
				"text": "我刚趴地上测了——旧星盘每三秒跳一次，跟主核同频！学院藏了三百年的假账，全在%s里了。" % compass_ref,
			})
		if GameState.is_character_unlocked(&"beryl") and active_cid != "beryl":
			entries.append({
				"speaker": "琉璃",
				"npc": "beryl",
				"portrait": portraits.get("beryl"),
				"text": "三炉灰全对上了！去地窖台前翻翻手记——过零点后三域海面会浮出原初祭坛，别空手往回跑。",
			})
		if GameState.is_character_unlocked(&"aland") and active_cid != "aland":
			entries.append({
				"speaker": "阿兰德",
				"npc": "aland",
				"portrait": portraits.get("aland"),
				"text": "十五年前我们打错人了。这回下渊口，我站你左手边。",
			})
		if EndgameDirector.can_trigger_ending_b():
			entries.append({
				"speaker": "老锚",
				"npc": "old_anchor",
				"portrait": portraits.get("anchor"),
				"text": "火种都在包里了？行，把门推开，老头子也活动活动筋骨。",
			})
		if EndgameDirector.can_trigger_ending_c():
			if active_cid == "klo":
				entries.append({
					"speaker": "老锚",
					"npc": "old_anchor",
					"portrait": portraits.get("anchor"),
					"text": "克洛那块表跟三座天平碑对上拍了。见了渊口那位，收手比出刀更准。",
				})
			else:
				entries.append({
					"speaker": "克洛",
					"npc": "klo",
					"portrait": portraits.get("klo", portraits.get("shuoxing")),
					"text": "三处天平都平了。见了渊口那位，收手比出刀更准。",
				})
		return entries

	if last_outcome == &"recalled":
		entries.append({
			"speaker": "老锚",
			"npc": "old_anchor",
			"portrait": portraits.get("anchor"),
			"text": "又从那块旧星盘上摔下来了？七年前那小子摁进地砖里的破玩意儿，偏偏救了你一回又一回。",
		})

	if g1_1 == WorldMechanismData.STATE_RESEALED:
		entries.append({
			"speaker": "老锚",
			"npc": "old_anchor",
			"portrait": portraits.get("anchor"),
			"text": "北门那盏总灯闸又黑了。摇铃客是盯着闸门来的——带点好油再去，别跟锈铁死磕。",
		})
	elif haishi_down and active_cid != "wuzhong":
		entries.append({
			"speaker": "雾钟",
			"npc": "wuzhong",
			"portrait": portraits.get("wuzhong"),
			"text": "雾湾的水退干净了。墙上那些旧物，潮起时还会轻轻响。",
		})
	elif rank <= 9 and active_cid != "shuoxing":
		entries.append({
			"speaker": "烁星",
			"npc": "shuoxing",
			"portrait": portraits.get("shuoxing"),
			"text": "你捞回来的暗磷粉读数邪门得很，琉璃在炉子边叮当半宿了，快去瞧瞧她又鼓捣出什么怪东西。",
		})
	elif active_cid != "wuzhong":
		entries.append({
			"speaker": "雾钟",
			"npc": "wuzhong",
			"portrait": portraits.get("wuzhong"),
			"text": "黑雾里听不见钟声的港口，迟早会沉。先去浅滩点亮古灯桩——灯在，归路就在。",
		})

	if active_cid != "shuoxing":
		entries.append({
			"speaker": "烁星",
			"npc": "shuoxing",
			"portrait": portraits.get("shuoxing"),
			"text": "学院那帮老古董对着黑天背了三百年书，却没人肯低头看一眼——活的星辉全在脚底泥里。",
		})

	if rank <= 3:
		entries.append({
			"speaker": "老锚",
			"npc": "old_anchor",
			"portrait": portraits.get("anchor"),
			"text": "那本账别摆明面上。312% 的损耗，圣台那帮人不是算错了，是不打算留后路。",
		})
	return entries


static func get_missing_alchemy_material_ids() -> Array[StringName]:
	var missing: Array[StringName] = []
	var seen: Dictionary = {}
	for entry: Dictionary in get_all_craftable_adventure_items():
		if bool(entry.get("owned", false)) or bool(entry.get("can_craft", false)):
			continue
		var recipe: Dictionary = entry.get("materials", {}) as Dictionary
		for mat_v: Variant in recipe.keys():
			var mat_id: StringName = mat_v as StringName
			var req_qty: int = int(recipe[mat_v])
			if GameState.get_material_count(mat_id) < req_qty and not seen.has(mat_id):
				seen[mat_id] = true
				missing.append(mat_id)
	return missing
