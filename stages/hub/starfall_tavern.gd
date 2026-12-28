extends Control
## Starfall Tavern (Living Hub) for Port Noctis.
## Enclosed cozy harbor tavern interior with stone/timber walls, arched wisteria windows,
## hearth & Old Star-Disk, animated companions (Wuzhong & Shuoxing), bar counter,
## Old Anchor's alchemy forge (RPG Rune Grid UI), diegetic Bounty Board (#0 torn slip),
## scenic North Gate Voyage Chart, Training Dummy (100-hit Straw Hat), and Haishi Crystal Eye
## Trophy.

const RUN_SCENE: String = "res://game/run.tscn"
const HARBOR_SCENE: String = "res://stages/hub/port_noctis_harbor.tscn"
const CELLAR_SCENE: String = "res://stages/hub/tavern_cellar.tscn"
const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"

const PORTRAIT_YAO: Texture2D = preload("res://assets/portraits/portrait_yao_128x128.png")
const PORTRAIT_ANCHOR: Texture2D = preload("res://assets/portraits/portrait_old_anchor_128x128.png")
const PORTRAIT_WUZHONG: Texture2D = preload("res://assets/portraits/portrait_wuzhong_128x128.png")
const PORTRAIT_SHUOXING: Texture2D = preload("res://assets/portraits/portrait_shuoxing_128x128.png")

const ICON_FORGE_HP: Texture2D = preload("res://assets/icons/stats/icon_stat_max_hp_24x24.png")
const ICON_FORGE_SHIELD: Texture2D = preload("res://assets/icons/stats/icon_stat_shield_24x24.png")
const ICON_FORGE_SPEED: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_move_speed_24x24.png"
)
const ICON_FORGE_REGEN: Texture2D = preload("res://assets/icons/stats/icon_stat_hp_regen_24x24.png")
const ICON_FORGE_ATTACK: Texture2D = preload("res://assets/icons/stats/icon_stat_attack_24x24.png")
const ICON_FORGE_ATK_SPD: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_attack_speed_24x24.png"
)
const ICON_FORGE_CRIT: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_crit_chance_24x24.png"
)
const ICON_FORGE_AREA: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_skill_area_24x24.png"
)
const ICON_FORGE_CHARGE: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_charge_rate_24x24.png"
)
const ICON_FORGE_PICKUP: Texture2D = preload("res://assets/icons/stats/icon_stat_magnet_24x24.png")
const ICON_FORGE_DEF: Texture2D = preload("res://assets/icons/stats/icon_stat_armor_24x24.png")
const ICON_FORGE_CRIT_DMG: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_crit_damage_24x24.png"
)
const ICON_FORGE_REROLL: Texture2D = preload(
	"res://assets/icons/stats/icon_stat_cooldown_24x24.png"
)
const ICON_FORGE_BAN: Texture2D = preload("res://assets/icons/icon_star_prism_24x24.png")
const ICON_FORGE_XP: Texture2D = preload("res://assets/icons/stats/icon_stat_xp_gain_24x24.png")
const ICON_FORGE_REVIVE: Texture2D = preload("res://assets/icons/icon_lantern_post_24x24.png")

const FORGE_CATALOG: Array[Dictionary] = [
	# Row 1: 10 阶开放（基础护身与步伐）
	{
		"id": &"star_hp",
		"category": "10阶·基础护身",
		"short": "星护",
		"title": "星护铭刻",
		"desc": "在随身护具内衬刻录定态星纹，永久提升初始最大生命。",
		"stat_name": "最大生命",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_hp"]["per_lvl"],
		"unit": "",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_hp"]["max_lvl"],
		"icon": ICON_FORGE_HP,
	},
	{
		"id": &"star_shield",
		"category": "10阶·基础护身",
		"short": "凝光",
		"title": "凝光护膜",
		"desc": "在随身器物外围编织可再生星盾，脱战后自动缓慢回复。",
		"stat_name": "护盾上限",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_shield"]["per_lvl"],
		"unit": "",
		"decimals": 2,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_shield"]["max_lvl"],
		"icon": ICON_FORGE_SHIELD,
	},
	{
		"id": &"star_speed",
		"category": "10阶·基础护身",
		"short": "轻风",
		"title": "轻风行靴",
		"desc": "刻录港湾顺风纹路，永久提升夜行移动步伐与拉扯机动性。",
		"stat_name": "移动速度",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_speed"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_speed"]["max_lvl"],
		"icon": ICON_FORGE_SPEED,
	},
	{
		"id": &"star_regen",
		"category": "10阶·基础护身",
		"short": "暖炉",
		"title": "暖炉余温",
		"desc": "将落星酒馆壁炉余温封入随身护符，持续缓慢回复生命。",
		"stat_name": "生命回复",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_regen"]["per_lvl"],
		"unit": "/s",
		"decimals": 3,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_regen"]["max_lvl"],
		"icon": ICON_FORGE_REGEN,
	},
	# Row 2: 9 阶开放（火力魔纹）
	{
		"id": &"star_attack",
		"category": "9阶·火力魔纹",
		"short": "炽燃",
		"title": "炽燃魔纹",
		"desc": "提纯随身器物内的星辉导流回路，永久增加开局基础攻击力。",
		"stat_name": "基础攻击",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_attack"]["per_lvl"],
		"unit": "",
		"decimals": 2,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_attack"]["max_lvl"],
		"icon": ICON_FORGE_ATTACK,
	},
	{
		"id": &"star_atk_spd",
		"category": "9阶·火力魔纹",
		"short": "金弦",
		"title": "引星金弦",
		"desc": "以星辉金弦精校器物共鸣机括，微幅加快武装攻击速度。",
		"stat_name": "攻击速度",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_atk_spd"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_atk_spd"]["max_lvl"],
		"icon": ICON_FORGE_ATK_SPD,
	},
	{
		"id": &"star_crit",
		"category": "9阶·火力魔纹",
		"short": "聚光",
		"title": "聚光透镜",
		"desc": "在镜面磨出弱点聚焦纹，微幅提升基础暴击率（满暴后溢转暴伤）。",
		"stat_name": "暴击率",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_crit"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_crit"]["max_lvl"],
		"icon": ICON_FORGE_CRIT,
	},
	{
		"id": &"star_area",
		"category": "9阶·火力魔纹",
		"short": "广域",
		"title": "广域星环",
		"desc": "外扩星环折射角，微幅增大弹体体积、法阵与钟波覆盖范围。",
		"stat_name": "技能范围",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_area"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 2,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_area"]["max_lvl"],
		"icon": ICON_FORGE_AREA,
	},
	# Row 3: 6 阶开放（回路精修）
	{
		"id": &"star_charge",
		"category": "6阶·回路精修",
		"short": "聚星",
		"title": "聚星槽扩容",
		"desc": "拓宽三格聚星环导流槽，微幅加快星跃冲刺与燃夜超载充能效率。",
		"stat_name": "蓄能效率",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_charge"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 2,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_charge"]["max_lvl"],
		"icon": ICON_FORGE_CHARGE,
	},
	{
		"id": &"star_pickup",
		"category": "6阶·回路精修",
		"short": "牵星",
		"title": "牵星罗盘",
		"desc": "校准随身器物牵星磁针，适度扩大星屑与星核拾取磁吸半径。",
		"stat_name": "拾取磁吸",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_pickup"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 3,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_pickup"]["max_lvl"],
		"icon": ICON_FORGE_PICKUP,
	},
	{
		"id": &"star_def",
		"category": "6阶·回路精修",
		"short": "铁衬",
		"title": "星铁护衬",
		"desc": "在衣襟内衬织入细密星铁丝，永久增加基础护甲减伤。",
		"stat_name": "基础护甲",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_def"]["per_lvl"],
		"unit": "",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_def"]["max_lvl"],
		"icon": ICON_FORGE_DEF,
	},
	{
		"id": &"star_crit_dmg",
		"category": "6阶·回路精修",
		"short": "棱晶",
		"title": "星芒棱晶",
		"desc": "精磨随身器物聚光棱角，永久微幅提升暴击伤害倍率。",
		"stat_name": "暴击伤害",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_crit_dmg"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 2,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_crit_dmg"]["max_lvl"],
		"icon": ICON_FORGE_CRIT_DMG,
	},
	# Row 4: 4 阶开放（秘仪与断楔保底）
	{
		"id": &"star_reroll",
		"category": "4阶·秘仪博弈",
		"short": "占星",
		"title": "占星骰盘",
		"desc": "向老锚习得推演星盘之术，永久增加每局升级三选一的重随次数。",
		"stat_name": "重随次数",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_reroll"]["per_lvl"],
		"unit": " 次/局",
		"decimals": 0,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_reroll"]["max_lvl"],
		"icon": ICON_FORGE_REROLL,
	},
	{
		"id": &"star_ban",
		"category": "4阶·秘仪博弈",
		"short": "剔除",
		"title": "精准剔除",
		"desc": "在星盘上封存不欲选取的星象槽位（禁选系统尚未开放，暂不可铭刻）。",
		"stat_name": "禁选槽位",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_ban"]["per_lvl"],
		"unit": " 格",
		"decimals": 0,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_ban"]["max_lvl"],
		"icon": ICON_FORGE_BAN,
	},
	{
		"id": &"star_xp",
		"category": "4阶·秘仪博弈",
		"short": "星囊",
		"title": "析晶星囊",
		"desc": "在采核隔光囊内壁篆刻析晶阵，永久提升星屑经验获取与星核掉率。",
		"stat_name": "星核经验",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_xp"]["per_lvl"] * 100.0,
		"unit": "%",
		"decimals": 1,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_xp"]["max_lvl"],
		"icon": ICON_FORGE_XP,
	},
	{
		"id": &"star_revive",
		"category": "4阶·秘仪博弈",
		"short": "断楔",
		"title": "断楔余辉",
		"desc": "每局可抵御 1 次致命重创：瞬间回复 25% 最大生命、短暂无敌并震碎周身敌弹。",
		"stat_name": "免死爆发",
		"per_lvl": DraftEconomyBalance.META_ENCHANTS["star_revive"]["per_lvl"],
		"unit": " 次/局",
		"decimals": 0,
		"max_lvl": DraftEconomyBalance.META_ENCHANTS["star_revive"]["max_lvl"],
		"icon": ICON_FORGE_REVIVE,
	},
]

const VENDING_DRINKS: Array[Dictionary] = [
	{"name": "暖炉姜蜜星露", "color": Color(1.0, 0.84, 0.44, 1.0)},
	{"name": "微光海盐汽饮", "color": Color(0.54, 0.92, 0.98, 1.0)},
	{"name": "秘焰松脂冷萃", "color": Color(0.98, 0.58, 0.34, 1.0)},
	{"name": "零号黑麦麦芽汁", "color": Color(0.86, 0.72, 0.96, 1.0)},
]

var _dialogue_index: int = 0
@warning_ignore("unused_private_class_variable")
var _vending_drink_index: int = 0
var _dialogue_entries: Array[Dictionary] = []
var _active_dialogue_npc: Node = null
var _active_overlay: Control = null
var _selected_forge_idx: int = 0
var _forge_page: int = 0
var _dummy_shake_timer: float = 0.0
var _trophy_stare_timer: float = 0.0
var _trophy_blink_timer: float = 0.0
var _npc_anim_time: float = 0.0
var _is_departing: bool = false
var _pending_curtain_arrival: bool = false
var _pending_cold_open_debrief: bool = false
var _auto_depart_tween: Tween = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _world_viewport: SubViewport = $WorldViewportContainer/WorldSubViewport
@onready var _tavern_world: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld
@onready var _npc_roster: HubNpcSpawner = $WorldViewportContainer/WorldSubViewport/TavernWorld/HubNpcRoster
@onready var _player: PlayerController = $WorldViewportContainer/WorldSubViewport/TavernWorld/Player
@warning_ignore("unused_private_class_variable")
@onready var _spawn_anchors: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/PlayerSpawnAnchors
@warning_ignore("unused_private_class_variable")
@onready var _bar: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/TavernBar
@onready var _old_anchor_keeper: StaticNpcVisualController = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/OldAnchorKeeper as StaticNpcVisualController
@onready var _forge: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/TavernBar
@warning_ignore("unused_private_class_variable")
@onready var _alchemy_node: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/AlchemyWorkbench
@warning_ignore("unused_private_class_variable")
@onready var _table: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/CompanionTable
@onready var _dummy_node: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/TrainingDummy
@onready var _dummy_sprite: Sprite2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/TrainingDummy/Sprite
@onready var _dummy_hat: Sprite2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/TrainingDummy/StrawHatSprite
@onready var _trophy_node: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/HaishiTrophy
@onready var _trophy_pupil: Sprite2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/HaishiTrophy/PupilSprite
@onready var _cellar_node: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/CellarDoorVisual
@onready var _star_disk_node: Node2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/Props/OldStarDisk
@onready var _hearth_light: PointLight2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/IndoorLights/HearthLight
@onready var _alchemy_light: PointLight2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/IndoorLights/AlchemyStillLight
@onready var _star_disk_light: PointLight2D = $WorldViewportContainer/WorldSubViewport/TavernWorld/IndoorLights/StarDiskLight
@onready var _vfx_pool: PixelVfxPool = $WorldViewportContainer/WorldSubViewport/TavernWorld/PixelVfxPool
var _ftext_pool: ObjectPool = null

# Forged-Brass Hub Profile HUD, Guide Pill, Top-Right Menu Button & Bilingual Arrival Banner
@onready var _profile_hud: HubProfileHud = $CrispUILayer/HubProfileHud
@onready var _guide_hud: HubGuideHud = $CrispUILayer/HubGuideHud
@onready var _back_menu_btn: Button = $CrispUILayer/BackMenuBtn
@onready var _rank_tooltip: PixelTooltip = $CrispUILayer/PixelTooltip
@onready var _arrival_banner: AreaArrivalBanner = $CrispUILayer/AreaArrivalBanner
@warning_ignore("unused_private_class_variable")
@onready var _satchel_overlay: BeltSatchelOverlay = $CrispUILayer/BeltSatchelOverlay

# Standalone Scene-First UI overlays
@onready var _dialogue_overlay: TavernDialogueOverlay = $CrispUILayer/DialogueOverlay
@onready var _forge_overlay: TavernForgeOverlay = $CrispUILayer/ForgeOverlay
@onready var _alchemy_overlay: AlchemyWorkbenchOverlay = $CrispUILayer/AlchemyWorkbenchOverlay
@onready var _bounty_overlay: TavernBountyOverlay = $CrispUILayer/BountyOverlay
@onready var _gate_overlay: TavernGateOverlay = $CrispUILayer/GateOverlay
@onready var _world_map_overlay: WorldMapOverlay = $CrispUILayer/WorldMapOverlay
@onready var _story_overlay: StoryChronicleOverlay = $CrispUILayer/StoryChronicleOverlay
@onready var _clue_web_overlay: ClueWebOverlay = $CrispUILayer/ClueWebOverlay
@onready var _faction_bounty_overlay: FactionBountyOverlay = $CrispUILayer/FactionBountyOverlay
@onready var _pact_ban_drawer: PactBanDrawer = $CrispUILayer/PactBanDrawer
@onready var _transition_fade: ColorRect = $CrispUILayer/TransitionFade


func _ready() -> void:
	_rng.seed = 9001
	GameState.meta["last_hub_id"] = "h1_starfall_tavern"
	_wire_compact_tavern_signals()
	_refresh_living_hub_banter()
	_player.apply_hub_mode(true)
	_sync_active_character_to_hub_player()
	var spawn_tag: StringName = GameState.consume_pending_tavern_spawn_tag()
	var arrival_facing: StringName = GameState.consume_pending_spawn_facing()
	var arrived_by_disk: bool = (spawn_tag == &"from_star_disk")
	var tavern_world: Node = $WorldViewportContainer/WorldSubViewport/TavernWorld
	if spawn_tag == &"from_cellar":
		var eff_f: StringName = arrival_facing if arrival_facing != &"" else &"west"
		_player.position = SeamlessPortal.resolve_dynamic_arrival_for_scene(
			tavern_world, &"tavern_to_cellar", eff_f, Vector2(1048.0, 456.0)
		)
		_player.set_facing_cardinal_name(eff_f)
	elif arrived_by_disk:
		var disk_m: Marker2D = _spawn_anchors.get_node_or_null("from_star_disk") as Marker2D if _spawn_anchors != null else null
		_player.position = disk_m.position if disk_m != null else Vector2(640.0, 444.0)
		if arrival_facing != &"":
			_player.set_facing_cardinal_name(arrival_facing)
	elif spawn_tag == &"from_town" or spawn_tag == &"from_harbor":
		var eff_f: StringName = arrival_facing if arrival_facing != &"" else &"north"
		_player.position = SeamlessPortal.resolve_dynamic_arrival_for_scene(
			tavern_world, &"tavern_to_harbor", eff_f, Vector2(640.0, 562.0)
		)
		_player.set_facing_cardinal_name(eff_f)
	else:
		var def_m: Marker2D = _spawn_anchors.get_node_or_null("default") as Marker2D if _spawn_anchors != null else null
		_player.position = def_m.position if def_m != null else Vector2(640.0, 476.0)
		if arrival_facing != &"":
			_player.set_facing_cardinal_name(arrival_facing)
	_player.set_camera_limits(0, 0, 1280, 720)
	if arrived_by_disk and _vfx_pool != null:
		_vfx_pool.emit_warm_burst(Vector2(640.0, 384.0))
	_check_night1_zero_scratch_hook()
	if _profile_hud != null and _rank_tooltip != null:
		_profile_hud.bind_tooltip(_rank_tooltip)
	if _guide_hud != null:
		if _rank_tooltip != null:
			_guide_hud.bind_tooltip(_rank_tooltip)
		if not _guide_hud.map_open_requested.is_connected(_on_guide_map_open_requested):
			_guide_hud.map_open_requested.connect(_on_guide_map_open_requested)
	if _forge_overlay != null and not _forge_overlay.page_changed.is_connected(_on_forge_page_changed):
		_forge_overlay.page_changed.connect(_on_forge_page_changed)
	_close_all_overlays()
	_refresh_hud_status()
	_refresh_hub_trophies()
	_check_migration_notice()
	_update_tavern_lights()
	EventBus.meta_profile_changed.connect(_on_meta_profile_changed)
	if not EventBus.active_character_changed.is_connected(_on_active_character_changed):
		EventBus.active_character_changed.connect(_on_active_character_changed)
	var auto_depart: bool = GameState.consume_pending_auto_depart_from_tavern()
	var open_forge: bool = GameState.consume_pending_open_forge_in_tavern()
	_pending_cold_open_debrief = GameState.consume_pending_cold_open_debrief()
	var bgm_fade_in: float = 0.45 if auto_depart else 1.1
	AudioManager.play_bgm_named("tavern", -4.0, bgm_fade_in)
	var should_play_arrival: bool = not auto_depart and not open_forge
	var wait_for_reveal: bool = false
	if GameState.consume_curtain_controls_reveal():
		GameState.consume_pending_screen_reveal()
		wait_for_reveal = true
		if _transition_fade != null:
			_transition_fade.visible = false
	elif GameState.consume_pending_screen_reveal():
		wait_for_reveal = true
		_play_tavern_reveal_fade()
	else:
		if _transition_fade != null:
			_transition_fade.visible = false
	if auto_depart:
		_schedule_auto_depart_from_gate()
	elif open_forge:
		_refresh_forge_panel()
		_open_overlay(_forge_overlay)
	elif _pending_cold_open_debrief:
		if not wait_for_reveal:
			call_deferred("_show_cold_open_debrief_dialogue")
	elif should_play_arrival and _arrival_banner != null:
		if wait_for_reveal:
			_pending_curtain_arrival = true
		else:
			call_deferred("_play_tavern_arrival_banner")


func on_room_curtain_revealed() -> void:
	if _pending_cold_open_debrief:
		_pending_cold_open_debrief = false
		_show_cold_open_debrief_dialogue()
		return
	if not _pending_curtain_arrival:
		return
	_pending_curtain_arrival = false
	_play_tavern_arrival_banner()


func _show_cold_open_debrief_dialogue() -> void:
	_pending_cold_open_debrief = false
	if not is_inside_tree() or _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.02, -3.0)
	_dialogue_overlay.show_entry(
		"老锚",
		"「臭小子！刚到 23:45 就敢独闯紫霜浅滩，还招惹了深海巨影？要不是你师父七年前嵌在酒馆地板里的旧星盘把你强行拽回来，今晚黑潮就把你吞了！……咦，你怀里居然还抢回了星核？先来吧台找我，用这些星核把旧罗盘校准稳了，再谈出港！」",
		HubNpc.resolve_portrait("old_anchor", "老锚"),
		false,
		"落星酒馆老板 · 守门人"
	)
	_open_overlay(_dialogue_overlay)


func _play_tavern_arrival_banner() -> void:
	if not is_inside_tree() or _is_departing or _active_overlay != null or _arrival_banner == null:
		return
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		if not is_inside_tree() or _is_departing or _active_overlay != null:
			return
	_arrival_banner.play_arrival("落 星 酒 馆", "S T A R F A L L   T A V E R N")


func _exit_tree() -> void:
	if _auto_depart_tween != null and _auto_depart_tween.is_valid():
		_auto_depart_tween.kill()
	if EventBus.meta_profile_changed.is_connected(_on_meta_profile_changed):
		EventBus.meta_profile_changed.disconnect(_on_meta_profile_changed)
	if EventBus.active_character_changed.is_connected(_on_active_character_changed):
		EventBus.active_character_changed.disconnect(_on_active_character_changed)


func _input(event: InputEvent) -> void:
	if _is_departing:
		return
	if event.is_action_pressed("toggle_clue_web"):
		get_viewport().set_input_as_handled()
		if _active_overlay == _clue_web_overlay:
			_close_all_overlays()
		elif _clue_web_overlay != null:
			_open_overlay(_clue_web_overlay)
			_clue_web_overlay.open_overlay()
		return
	if event.is_action_pressed("toggle_bounty_board"):
		get_viewport().set_input_as_handled()
		if _active_overlay == _faction_bounty_overlay:
			_close_all_overlays()
		elif _faction_bounty_overlay != null:
			_open_overlay(_faction_bounty_overlay)
			_faction_bounty_overlay.open_overlay(0)
		return
	if event.is_action_pressed("toggle_world_map"):
		get_viewport().set_input_as_handled()
		if _active_overlay == _world_map_overlay:
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			_close_all_overlays()
		else:
			_open_tavern_world_map(&"harbor", &"")
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _active_overlay != null:
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			_close_all_overlays()
		elif _satchel_overlay != null and _satchel_overlay.is_satchel_open():
			AudioManager.play_sfx_named("pause_close", "SFX_UI", 0.02, -2.0)
			_satchel_overlay.close_satchel()
		# ESC in Hub strictly closes active overlays/satchel; NEVER exits to main menu!


func _process(delta: float) -> void:
	_update_tavern_lights()
	_update_companion_anims(delta)
	_update_dummy_anim(delta)
	_update_haishi_trophy_eye(delta)


func _update_companion_anims(delta: float) -> void:
	_npc_anim_time += delta


func _update_dummy_anim(delta: float) -> void:
	if _dummy_shake_timer > 0.0:
		_dummy_shake_timer = maxf(0.0, _dummy_shake_timer - delta)
		var wobble: float = sin(_dummy_shake_timer * 48.0) * 0.18 * (_dummy_shake_timer / 0.25)
		_dummy_sprite.rotation = wobble
		_dummy_sprite.modulate = Color(
			1.45, 1.35, 1.25, 1.0
		) if _dummy_shake_timer > 0.16 else Color(1.0, 1.0, 1.0, 1.0)
	else:
		_dummy_sprite.rotation = 0.0
		_dummy_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _update_haishi_trophy_eye(delta: float) -> void:
	if _trophy_node == null or not _trophy_node.visible or _player == null:
		return
	var to_player: Vector2 = _player.get_body_center_global() - (
		_trophy_node.global_position
		+ Vector2(0.0, -20.0)
	)
	var dist: float = to_player.length()
	var offset: Vector2 = to_player.normalized() * minf(3.0, dist * 0.03)
	_trophy_pupil.position = Vector2(0.0, -20.0) + offset.round()

	if dist <= 110.0 and _player.velocity.length() < 5.0:
		_trophy_stare_timer += delta
		if _trophy_stare_timer >= 10.0:
			_trophy_stare_timer = 0.0
			_trophy_blink_timer = 0.24
			GameState.unlock_easter_egg(&"egg_haishi_stare")
			AudioManager.play_sfx_named("fire_bell", "SFX_UI", 0.0, -8.0)
			_spawn_floating_text(
				_trophy_node.global_position + Vector2(0.0, -44.0), "……它在眨眼", Color(0.76, 0.62, 0.96, 1.0)
			)
	else:
		_trophy_stare_timer = 0.0

	if _trophy_blink_timer > 0.0:
		_trophy_blink_timer = maxf(0.0, _trophy_blink_timer - delta)
		_trophy_pupil.scale.y = 0.15
	else:
		_trophy_pupil.scale.y = 1.0


func _wire_compact_tavern_signals() -> void:
	if _back_menu_btn != null and not _back_menu_btn.pressed.is_connected(_on_back_menu_pressed):
		_back_menu_btn.pressed.connect(_on_back_menu_pressed)
	if _npc_roster != null and not _npc_roster.npc_interacted.is_connected(_on_roster_npc_interacted):
		_npc_roster.npc_interacted.connect(_on_roster_npc_interacted)
	var props_root: Node = _tavern_world.get_node_or_null("Props")
	if props_root != null:
		_connect_tavern_zone(props_root, "TavernBar/ForgeInteract", _on_forge_interacted)
		_connect_tavern_zone(props_root, "BountyBoard/BountyInteract", _on_bounty_interacted)
		_connect_tavern_zone(props_root, "AlchemyWorkbench/AlchemyInteract", _on_alchemy_interacted)
		_connect_tavern_zone(props_root, "OldStarDisk/StarDiskInteract", _on_star_disk_warp_interacted)
		_connect_tavern_zone(props_root, "TrainingDummy/DummyInteract", _on_dummy_interacted)
		_connect_tavern_zone(props_root, "SecondFloorRopeBarrier/SecondFloorNoticeInteract", _on_second_floor_notice_interacted)
	var portals_root: Node = _tavern_world.get_node_or_null("Portals")
	if portals_root != null:
		for ch: Node in portals_root.get_children():
			if ch is SeamlessPortal:
				var sp: SeamlessPortal = ch as SeamlessPortal
				if not sp.portal_triggered.is_connected(_on_tavern_portal_triggered):
					sp.portal_triggered.connect(_on_tavern_portal_triggered)
	if _dialogue_overlay != null:
		if not _dialogue_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_dialogue_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _dialogue_overlay.next_pressed.is_connected(_on_dialogue_next_pressed):
			_dialogue_overlay.next_pressed.connect(_on_dialogue_next_pressed)
		if not _dialogue_overlay.forge_choice_pressed.is_connected(_on_anchor_forge_chosen):
			_dialogue_overlay.forge_choice_pressed.connect(_on_anchor_forge_chosen)
		if not _dialogue_overlay.seal_choice_pressed.is_connected(_on_anchor_seal_chosen):
			_dialogue_overlay.seal_choice_pressed.connect(_on_anchor_seal_chosen)
	if _forge_overlay != null:
		if not _forge_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_forge_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _forge_overlay.slot_selected.is_connected(_on_forge_slot_selected):
			_forge_overlay.slot_selected.connect(_on_forge_slot_selected)
		if not _forge_overlay.craft_pressed.is_connected(_on_forge_craft_pressed):
			_forge_overlay.craft_pressed.connect(_on_forge_craft_pressed)
	if _alchemy_overlay != null:
		if not _alchemy_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_alchemy_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _alchemy_overlay.item_crafted.is_connected(_on_alchemy_item_crafted):
			_alchemy_overlay.item_crafted.connect(_on_alchemy_item_crafted)
	if _bounty_overlay != null:
		if not _bounty_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_bounty_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _bounty_overlay.zero_slip_pressed.is_connected(_on_zero_rank_inspect_pressed):
			_bounty_overlay.zero_slip_pressed.connect(_on_zero_rank_inspect_pressed)
	if _gate_overlay != null:
		if not _gate_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_gate_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _gate_overlay.region_selected.is_connected(_on_region_selected):
			_gate_overlay.region_selected.connect(_on_region_selected)
		if not _gate_overlay.difficulty_selected.is_connected(_on_difficulty_selected):
			_gate_overlay.difficulty_selected.connect(_on_difficulty_selected)
		if not _gate_overlay.depart_pressed.is_connected(_on_depart_night_pressed):
			_gate_overlay.depart_pressed.connect(_on_depart_night_pressed)
	if _world_map_overlay != null:
		if not _world_map_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
			_world_map_overlay.close_pressed.connect(_on_close_overlay_pressed)
		if not _world_map_overlay.travel_requested.is_connected(_on_world_map_travel_requested):
			_world_map_overlay.travel_requested.connect(_on_world_map_travel_requested)
	if _clue_web_overlay != null and not _clue_web_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
		_clue_web_overlay.close_pressed.connect(_on_close_overlay_pressed)
	if _faction_bounty_overlay != null and not _faction_bounty_overlay.close_pressed.is_connected(_on_close_overlay_pressed):
		_faction_bounty_overlay.close_pressed.connect(_on_close_overlay_pressed)
	if _pact_ban_drawer != null and not _pact_ban_drawer.close_pressed.is_connected(_on_close_overlay_pressed):
		_pact_ban_drawer.close_pressed.connect(_on_close_overlay_pressed)


func _connect_tavern_zone(parent: Node, rel_path: String, cb: Callable) -> void:
	var iz: InteractableZone = parent.get_node_or_null(rel_path) as InteractableZone
	if iz != null and not iz.interacted.is_connected(cb):
		iz.interacted.connect(cb)


func _check_night1_zero_scratch_hook() -> void:
	## Viral Hook #2: Returning after Night 1 triggers the #0 scratch dust-fall & sailor whisper!
	if int(GameState.meta.get("total_runs", 0)) < 1:
		return
	var hooks_raw: Variant = GameState.meta.get("harbor_hooks_seen", [])
	var hooks: Array = (hooks_raw as Array).duplicate() if typeof(hooks_raw) == TYPE_ARRAY else []
	if hooks.has("tavern_zero_scratch"):
		return
	hooks.append("tavern_zero_scratch")
	GameState.meta["harbor_hooks_seen"] = hooks
	if _guide_hud != null:
		_guide_hud.set_hint_text("悬赏碑顶被抹去的 #0 号刮痕簌簌落灰——旁桌醉水手低语：「别踩那块救命地板，那是当年叛徒留下的……」")


func _update_tavern_lights() -> void:
	## Indoor lighting: CanvasModulate + <=4 static PointLight2D (NO DynamicLightLayer, zero white-clip!).
	var flicker_a: float = sin(_npc_anim_time * 6.4) * 0.04 + sin(_npc_anim_time * 13.7) * 0.02
	if _hearth_light != null:
		_hearth_light.energy = 0.48 + flicker_a
		var cur_era: int = StoryDirector.get_current_era()
		if (
			cur_era == MacroWorldFSM.Era.ERA_4_CRIMSON_FRACTURE
			or cur_era == MacroWorldFSM.Era.ERA_5_DAWN_ECHO
		):
			var beat: float = 0.5 + 0.5 * sin(_npc_anim_time * 3.1)
			_hearth_light.color = Color(1.0, 0.62 + 0.16 * beat, 0.54 + 0.12 * beat, 1.0)
		else:
			_hearth_light.color = Color(1.0, 0.80, 0.44, 1.0)
	if _alchemy_light != null:
		_alchemy_light.energy = 0.42 + sin(_npc_anim_time * 2.6) * 0.04
	var disk_unlocked: bool = int(GameState.meta.get("total_runs", 0)) >= 1
	if _star_disk_light != null:
		_star_disk_light.energy = (0.38 + sin(_npc_anim_time * 3.2) * 0.06) if disk_unlocked else 0.14
	if _star_disk_node != null:
		_star_disk_node.modulate = Color(1.0, 0.96, 0.84, 0.35) if disk_unlocked else Color(0.68, 0.70, 0.78, 0.20)


func _open_overlay(overlay: Control) -> void:
	_close_all_overlays()
	_active_overlay = overlay
	_active_overlay.visible = true
	_set_corner_hud_visible(false)
	if _arrival_banner != null:
		_arrival_banner.cancel_immediate()
	_player.movement_locked = true


func _close_all_overlays() -> void:
	_dialogue_overlay.visible = false
	_forge_overlay.visible = false
	if _alchemy_overlay != null:
		_alchemy_overlay.visible = false
	_bounty_overlay.visible = false
	_gate_overlay.visible = false
	if _world_map_overlay != null:
		_world_map_overlay.visible = false
	if _clue_web_overlay != null:
		_clue_web_overlay.visible = false
	if _faction_bounty_overlay != null:
		_faction_bounty_overlay.visible = false
	if _pact_ban_drawer != null:
		_pact_ban_drawer.visible = false
	if _active_dialogue_npc != null and is_instance_valid(_active_dialogue_npc) and _active_dialogue_npc.has_method("end_dialogue"):
		_active_dialogue_npc.call("end_dialogue")
	_active_dialogue_npc = null
	_active_overlay = null
	_set_corner_hud_visible(not _is_departing)
	if _player != null:
		_player.movement_locked = false
	_refresh_quest_flow()


func _on_world_map_travel_requested(region_id: StringName, _anchor_id: StringName) -> void:
	if _is_departing:
		return
	if region_id == &"port_noctis" or region_id == &"":
		_close_all_overlays()
		return
	var rdata: RegionData = ContentRegistry.get_region(region_id)
	if rdata != null and not GameState.is_region_unlocked(rdata):
		if _player != null:
			_spawn_floating_text(
				_player.global_position + Vector2(0.0, -56.0),
				"该海域航路尚未打通，需提升悬赏阶位后再启程。",
				Color(1.0, 0.72, 0.56, 1.0),
				1.05
			)
		return
	GameState.set_selected_region_id(region_id)
	_on_depart_night_pressed()


func _set_corner_hud_visible(show_hud: bool) -> void:
	if _profile_hud != null:
		_profile_hud.visible = show_hud
		if not show_hud:
			_profile_hud.hide_rank_tooltip()
	if _guide_hud != null:
		_guide_hud.visible = show_hud
	if _back_menu_btn != null:
		_back_menu_btn.visible = show_hud
	if not show_hud and _rank_tooltip != null:
		_rank_tooltip.hide_tooltip()
	if not show_hud and _arrival_banner != null:
		_arrival_banner.cancel_immediate()


func _on_meta_profile_changed() -> void:
	if _player != null:
		_player.reload_meta_stats()
	_refresh_hud_status()
	_refresh_hub_trophies()


func _refresh_hub_trophies() -> void:
	if _dummy_hat != null:
		_dummy_hat.visible = bool(GameState.meta.get("dummy_hat_unlocked", false))
	if _trophy_node != null:
		_trophy_node.visible = bool(GameState.meta.get("haishi_defeated", false))


func _check_migration_notice() -> void:
	var notice: String = str(GameState.meta.get("migration_notice", ""))
	if notice == "forge_v2_refund":
		GameState.meta["migration_notice"] = ""
		GameState.save_meta_profile()
		if _forge != null:
			_spawn_floating_text(
				_forge.global_position + Vector2(0.0, -64.0),
				"附魔台已升级，星核已全额返还",
				Color(0.55, 0.92, 0.96, 1.0),
				1.05
			)


func _refresh_hud_status() -> void:
	if _profile_hud != null:
		_profile_hud.refresh_from_game_state()
	_refresh_quest_flow()
	_refresh_forge_panel()
	_refresh_bounty_panel()
	_refresh_gate_panel()


func _on_guide_map_open_requested(preferred_layer: StringName, anchor_id: StringName) -> void:
	_open_tavern_world_map(preferred_layer, anchor_id)


func _open_tavern_world_map(_preferred_layer: StringName, anchor_id: StringName) -> void:
	if _world_map_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	_open_overlay(_world_map_overlay)
	var saved_fog: String = GameState.get_map_fog_b64("east_sea")
	if not saved_fog.is_empty():
		_world_map_overlay.import_fog_base64(saved_fog)
	_world_map_overlay.sync_mechanism_states(GameState.get_all_mechanism_states())
	_world_map_overlay.open_map(&"port_noctis", Vector2(0.525, 0.455), false, [], anchor_id)
	GameState.set_map_fog_b64(_world_map_overlay.export_fog_base64(), "east_sea")


func _refresh_quest_flow() -> void:
	var obj: Dictionary = HubQuestDirector.get_hub_objective("h1_starfall_tavern")
	var primary: Dictionary = QuestLedger.get_primary_entry("h1_starfall_tavern")
	if _guide_hud != null:
		_guide_hud.refresh_guide("h1_starfall_tavern")
	if _npc_roster != null:
		var pending_ids: Array[String] = obj.get("pending_npc_ids", []) as Array[String]
		var turn_in_npc: String = str(primary.get("turn_in_npc_id", ""))
		_npc_roster.refresh_quest_markers(pending_ids, str(obj.get("target_npc_id", "")), turn_in_npc)
	var target_zone: StringName = obj.get("target_zone_id", &"") as StringName
	var badge: String = "!" if str(obj.get("step_id", "")).begins_with("pending_dialogue:") else "★"
	HubQuestDirector.apply_hub_quest_beacons(_tavern_world, target_zone, badge)


func _format_forge_value(val: float, decimals: int, unit: String) -> String:
	if absf(val) < 0.00001:
		return "+0%s" % unit
	if decimals <= 0:
		return "+%d%s" % [int(round(val)), unit]
	var fmt: String = "%." + str(decimals) + "f"
	var num_str: String = fmt % val
	while num_str.contains(".") and num_str.ends_with("0"):
		num_str = num_str.left(num_str.length() - 1)
	if num_str.ends_with("."):
		num_str = num_str.left(num_str.length() - 1)
	return "+%s%s" % [num_str, unit]


func _sync_active_character_to_hub_player() -> void:
	if _player == null:
		return
	var cid: StringName = GameState.get_active_character_id()
	var reg_c: CharacterData = ContentRegistry.get_character(cid)
	if reg_c != null and _player.character_data != reg_c:
		_player.character_data = reg_c
		if _player.has_method("reload_meta_stats"):
			_player.reload_meta_stats()


func _on_active_character_changed(_char_id: StringName) -> void:
	_sync_active_character_to_hub_player()
	_refresh_hud_status()


func _build_mod_forge_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mod_upgrades: Array[Dictionary] = ContentRegistry.get_mod_meta_upgrades()
	mod_upgrades.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("sort", 100)) < int(b.get("sort", 100))
	)
	for spec: Dictionary in mod_upgrades:
		var uid: StringName = spec.get("id", &"") as StringName
		if uid == &"":
			continue
		var stat_id: String = str(spec.get("stat_id", "attack"))
		var sdef: Dictionary = StatRegistry.get_stat_def(StringName(stat_id))
		var stat_label: String = str(spec.get("stat_name", sdef.get("label", stat_id)))
		var raw_per_lvl: float = float(spec.get("per_lvl", 0.01))
		var is_pct: bool = absf(raw_per_lvl) < 1.0 and not bool(
			sdef.get("is_int", false)
		) and stat_id not in [
			"max_hp", "max_shield", "attack_flat", "armor", "hp_regen"
		]
		var disp_per_lvl: float = raw_per_lvl * 100.0 if is_pct else raw_per_lvl
		var unit_str: String = str(spec.get("unit", "%" if is_pct else ""))
		var icon_tex: Texture2D = spec.get("icon_tex", spec.get("icon")) as Texture2D
		if icon_tex == null:
			var mod_id: StringName = ContentRegistry.get_source_mod_id(&"meta_upgrade", uid)
			icon_tex = ContentRegistry.get_mod_icon_48_texture(mod_id)
		if icon_tex == null:
			icon_tex = ICON_FORGE_ATTACK
		var desc_str: String = str(spec.get("desc", "")).strip_edges()
		if desc_str.is_empty():
			desc_str = ContentRegistry.format_auto_meta_desc(spec)
		out.append({
			"id": uid,
			"category": str(spec.get("category", "模组·扩展回路")),
			"title": str(spec.get("title", String(uid))),
			"desc": desc_str,
			"stat_name": stat_label,
			"per_lvl": disp_per_lvl,
			"unit": unit_str,
			"decimals": int(spec.get("decimals", 1 if is_pct else 2)),
			"max_lvl": clampi(int(spec.get("max_lvl", 5)), 1, 20),
			"unlock_rank": int(spec.get("unlock_rank", 10)),
			"system_ready": bool(spec.get("system_ready", true)),
			"icon": icon_tex,
		})
	return out


func _get_forge_total_pages(mod_items: Array[Dictionary]) -> int:
	if mod_items.is_empty():
		return 1
	return 1 + int(ceil(float(mod_items.size()) / 16.0))


func _get_forge_page_catalog(page_idx: int, mod_items: Array[Dictionary]) -> Array[Dictionary]:
	# Page 0 is permanently locked to the exact 16 official 4x4 Star-Core Forge slots!
	if page_idx <= 0 or mod_items.is_empty():
		return FORGE_CATALOG
	var start_i: int = (page_idx - 1) * 16
	var slice_out: Array[Dictionary] = []
	for i: int in range(start_i, mini(start_i + 16, mod_items.size())):
		slice_out.append(mod_items[i])
	return slice_out if not slice_out.is_empty() else FORGE_CATALOG


func _refresh_forge_panel() -> void:
	var mod_items: Array[Dictionary] = _build_mod_forge_catalog()
	var total_pages: int = _get_forge_total_pages(mod_items)
	_forge_page = clampi(_forge_page, 0, total_pages - 1)
	var active_catalog: Array[Dictionary] = _get_forge_page_catalog(_forge_page, mod_items)
	var slot_entries: Array[Dictionary] = []
	for i: int in range(active_catalog.size()):
		var item: Dictionary = active_catalog[i]
		var item_id: StringName = item["id"] as StringName
		var item_str: String = String(item_id)
		var cfg: Dictionary = DraftEconomyBalance.META_ENCHANTS.get(item_str, {}) as Dictionary
		var unlock_rank: int = int(cfg.get("unlock_rank", item.get("unlock_rank", 10)))
		var sys_ready: bool = bool(cfg.get("system_ready", item.get("system_ready", true)))
		var is_locked: bool = not GameState.is_meta_enchant_unlocked(item_id)
		var lock_text: String = ""
		var cur_l: int = GameState.get_enchant_level(item_id)
		var max_l: int = clampi(int(item["max_lvl"]), 1, 20)
		var is_maxed: bool = cur_l >= max_l
		if not sys_ready:
			lock_text = "禁选系统未开放"
		elif is_locked:
			lock_text = "需 %d 阶解锁" % unlock_rank
		slot_entries.append({
			"id": item_id,
			"icon": item["icon"],
			"cur_lvl": cur_l,
			"max_lvl": max_l,
			"is_locked": is_locked,
			"lock_text": lock_text,
			"is_maxed": is_maxed,
		})

	var clamped_idx: int = clampi(_selected_forge_idx, 0, maxi(0, active_catalog.size() - 1))
	_selected_forge_idx = clamped_idx
	var sel: Dictionary = active_catalog[clamped_idx]
	var sel_entry: Dictionary = slot_entries[clamped_idx]
	var sel_id: StringName = sel["id"] as StringName
	var max_lvl: int = clampi(int(sel["max_lvl"]), 1, 20)
	var category: String = str(sel.get("category", ""))
	var cur_lvl: int = GameState.get_enchant_level(sel_id)
	var next_cost: int = GameState.get_enchant_next_cost(sel_id)
	var per_lvl: float = float(sel["per_lvl"])
	var unit: String = str(sel["unit"])
	var decimals: int = int(sel.get("decimals", 0))
	var cur_val: float = float(cur_lvl) * per_lvl
	var next_val: float = float(mini(cur_lvl + 1, max_lvl)) * per_lvl
	var max_val: float = float(max_lvl) * per_lvl
	var cur_s: String = _format_forge_value(cur_val, decimals, unit)
	var next_s: String = _format_forge_value(next_val, decimals, unit)
	var max_s: String = _format_forge_value(max_val, decimals, unit)
	var sel_locked: bool = bool(sel_entry.get("is_locked", false))
	var sel_lock_text: String = str(sel_entry.get("lock_text", ""))
	var level_text: String = "%s · Lv.%d / %d" % [category, cur_lvl, max_lvl]
	var delta_text: String = ""
	var cap_key: String = "满级总上限"
	var cap_value: String = "%s（共 %d 级）" % [max_s, max_lvl]
	var craft_text: String = ""
	var craft_disabled: bool = false

	if sel_locked:
		level_text = "%s · %s" % [category, sel_lock_text]
		delta_text = "%s → %s" % [cur_s, next_s]
		cap_key = "开放条件"
		cap_value = "%s（满级 %s）" % [sel_lock_text, max_s]
		craft_text = sel_lock_text
		craft_disabled = true
	elif cur_lvl >= max_lvl:
		delta_text = "%s（已满级）" % cur_s
		craft_text = "已达上限"
		craft_disabled = true
	else:
		delta_text = "%s → %s" % [cur_s, next_s]
		craft_text = "铭刻锻造 · ◆ %d" % next_cost
		craft_disabled = GameState.get_star_cores() < next_cost

	_forge_overlay.refresh_view(
		GameState.get_star_cores(),
		slot_entries,
		clamped_idx,
		{
			"icon": sel["icon"],
			"title": str(sel["title"]),
			"level_text": level_text,
			"cur_lvl": cur_lvl,
			"max_lvl": max_lvl,
			"is_locked": sel_locked,
			"desc": str(sel["desc"]),
			"stat_name": str(sel["stat_name"]),
			"delta_text": delta_text,
			"cap_key": cap_key,
			"cap_value": cap_value,
			"craft_text": craft_text,
			"craft_disabled": craft_disabled,
		},
		_forge_page,
		total_pages
	)


func _format_bounty_next_goal(rank: int) -> String:
	var cores_brought: int = int(GameState.meta.get("total_cores_brought", 0))
	var best_sec: int = int(floorf(float(GameState.meta.get("best_survival_sec", 0.0))))
	var best_mm: int = int(floorf(float(best_sec) / 60.0))
	var best_mm_ss: String = "%d:%02d" % [best_mm, best_sec % 60]
	var lamps3_ok: bool = bool(GameState.meta.get("ever_lamps3_and_elite", false))
	var haishi_ok: bool = bool(GameState.meta.get("haishi_defeated", false))
	var awk_cnt: int = int(GameState.meta.get("total_awakenings", 0))
	if rank >= 10:
		return "晋升 9 阶：带回 %d/500 ◆ 或存活 %s/6:00" % [mini(cores_brought, 500), best_mm_ss]
	if rank == 9:
		return "晋升 8 阶：单局重燃 3 座旧港星火台并击败 1 只精英（%s）" % ("已达成" if lamps3_ok else "未达成")
	if rank == 8:
		return "晋升 7 阶：击败紫霜浅滩镇域首领·海市（%s）" % ("已达成" if haishi_ok else "未达成")
	if rank == 7:
		return "晋升 6 阶：累计完成星核觉醒 %d / 2 次" % mini(awk_cnt, 2)
	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def(rank)
	if not qdef.is_empty():
		return str(qdef.get("brief", "向老锚呈递当前阶位委任"))
	return "零阶铭文已刻（终战前夜自由试炼）"


func _refresh_bounty_panel() -> void:
	var rank: int = GameState.get_bounty_rank()
	var embers: Array = GameState.meta.get("primal_embers", []) as Array
	var show_embers: bool = bool(GameState.meta.get("post_ending_a", false)) or not embers.is_empty()
	var kills: int = int(GameState.meta.get("total_kills", 0))
	var total_brought: int = int(GameState.meta.get("total_cores_brought", 0))
	var next_goal: String = _format_bounty_next_goal(rank)
	var second_stat: String = (
		"原初火种：%d" % embers.size() if show_embers else "带回星核：%d" % total_brought
	)
	var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def(rank)
	var crisis_lbl: String = EndgameDirector.get_main_core_stage_label()
	var medals: Array = GameState.meta.get("unlocked_medals", []) as Array
	var archives: Array = GameState.meta.get("vault_archives", []) as Array
	var oaths: Array[StringName] = EndgameDirector.get_completed_companion_oaths()
	var comp_oaths_n: int = 0
	for oc: StringName in oaths:
		if oc != &"old_anchor":
			comp_oaths_n += 1
	var heat_val: int = EndgameDirector.get_total_pact_heat()
	var rank_text: String = "悬赏阶位：%d 阶「%s」 · %s\n累计驱散：%d   %s   勋章：%d/36\n同伴誓约：%d/2（总 %d/6）   密室档案：%d/5   夜行热度：%d\n%s" % [
		rank,
		GameState.get_bounty_rank_title(),
		crisis_lbl,
		kills,
		second_stat,
		medals.size(),
		comp_oaths_n,
		oaths.size(),
		archives.size(),
		heat_val,
		str(qdef.get("brief", next_goal)) if not qdef.is_empty() else next_goal,
	]
	var haishi_down: bool = bool(GameState.meta.get("haishi_defeated", false))
	var dummy_hat: bool = bool(GameState.meta.get("dummy_hat_unlocked", false))
	var best_cycle: int = int(GameState.meta.get("best_midnight_cycle", 0))
	var best_surv_sec: int = int(floorf(float(GameState.meta.get("best_survival_sec", 0.0))))
	var best_surv_str: String = "%d:%02d" % [
		int(floorf(float(best_surv_sec) / 60.0)), best_surv_sec % 60
	]
	var midnight_record: String = (
		"★ 午夜记录：第 %d 重暗潮（最久 %s）" % [best_cycle, best_surv_str]
		if best_cycle > 0
		else "· 午夜突破：尚未撑过首轮暗潮（最久 %s）" % best_surv_str
	)
	var trophy_state: String = "★ 《海市晶瞳》已陈列酒馆" if haishi_down else "◇ 尚未击败紫霜浅滩镇域首领"
	var dummy_state: String = "★ 《木桩何辜》草帽已解锁" if dummy_hat else "· 试招潮兽偶：%d / 100 击" % int(
		GameState.meta.get("dummy_hits", 0)
	)
	var trophy_text: String = "%s\n%s\n%s\n%s" % [
		midnight_record,
		trophy_state,
		dummy_state,
		(
			"★ 划痕徽记已收录"
			if EndgameDirector.has_hidden_relic(&"relic_scratched_emblem")
			else "· 东北悬崖传闻：未查探"
		),
	]

	var inspect_count: int = GameState.get_zero_rank_inspect_count()
	var endings_done: Array = GameState.meta.get("unlocked_endings", []) as Array
	var zero_slip_text: String = ""
	var zero_secret_text: String = ""
	var zero_secret_color: Color = Color(0.737, 0.78, 0.859, 0.85)
	if rank == 0 or endings_done.has("ending_c"):
		zero_slip_text = "「#0  ·  林栖 & 落星小队  ·  第零号契约」"
		zero_secret_text = "悬赏碑最高栏位已永久铭刻归还者之名（当前锚定于终战前夜）。"
		zero_secret_color = Color(1.0, 0.90, 0.56, 1.0)
	elif inspect_count >= 5:
		if GameState.get_bounty_rank() <= 2:
			zero_slip_text = "「#0  ·  00:00  ·  莫取其锁，方见真昼」"
			zero_secret_text = "二阶星印共鸣震落残锈，七年前刻痕已完全显露。"
			zero_secret_color = Color(0.549, 0.878, 0.922, 1.0)
		else:
			zero_slip_text = "#0   |   00:00   |   『莫……其……，方见……』"
			zero_secret_text = "厚锈封住了刻痕，似需晋升至二阶引动星印共鸣方能看清。"
			zero_secret_color = Color(1.0, 0.843, 0.388, 1.0)
	elif inspect_count > 0:
		zero_slip_text = "#0   |   00:00   |   0   |   0   （点击拂去铁锈 %d/5）" % inspect_count
		zero_secret_text = "刮痕之下似乎藏着被刻意磨去的旧字……"
		zero_secret_color = Color(1.0, 0.843, 0.388, 1.0)
	else:
		zero_slip_text = "#0   |   00:00   |   0   |   0   （被利器狠狠刮花的残牌）"
		zero_secret_text = "点击这块悬赏碑顶端的零阶残牌仔细查探。"
		zero_secret_color = Color(0.737, 0.78, 0.859, 0.85)

	_bounty_overlay.refresh_view(
		rank_text, trophy_text, zero_slip_text, zero_secret_text, zero_secret_color
	)


func _refresh_gate_panel(sync_browse: bool = false) -> void:
	_gate_overlay.refresh_view(
		GameState.get_selected_region_id(),
		GameState.get_selected_difficulty_id(),
		GameState.get_upcoming_night_number(),
		sync_browse
	)


func _show_dialogue_entry() -> void:
	if _dialogue_entries.is_empty():
		return
	var entry: Dictionary = _dialogue_entries[_dialogue_index % _dialogue_entries.size()]
	var rid: String = str(entry.get("rule_id", ""))
	if not rid.is_empty():
		StoryDirector.consume_dialogue(rid)
	var npc_id: String = str(entry.get("npc", ""))
	if not npc_id.is_empty():
		StoryDirector.emit_event(&"npc_talked", {"npc_id": npc_id})
	_dialogue_overlay.show_entry(
		str(entry.get("speaker", "")),
		str(entry.get("text", "")),
		entry.get("portrait", null) as Texture2D
	)


func _spawn_floating_text(
	world_pos: Vector2, text_value: String, color: Color, scale_mult: float = 1.0
) -> void:
	if _ftext_pool == null:
		return
	var inst: Node = _ftext_pool.acquire()
	if inst == null or not (inst is FloatingText):
		return
	var ft: FloatingText = inst as FloatingText
	if not ft.finished.is_connected(_on_floating_text_finished):
		ft.finished.connect(_on_floating_text_finished)
	ft.setup(world_pos, text_value, color, scale_mult)


func _on_floating_text_finished(ft: FloatingText) -> void:
	if _ftext_pool != null:
		_ftext_pool.release(ft)


func _on_dummy_interacted(_zone_id: StringName, _actor: Node) -> void:
	_dummy_shake_timer = 0.25
	var roll: Dictionary = _player.stats.compute_hit_damage(1.0, _rng)
	var dmg: int = int(round(float(roll["damage"])))
	var is_crit: bool = bool(roll["is_crit"])
	var res: Dictionary = GameState.record_dummy_hit()
	var hits: int = int(res.get("hits", 1))
	AudioManager.play_sfx_named("hit_flesh", "SFX_Impact", 0.08, -2.0)
	_vfx_pool.emit_warm_burst(_dummy_node.global_position + Vector2(0.0, -28.0))
	var col: Color = Color(1.0, 0.88, 0.34, 1.0) if is_crit else Color(1.0, 0.96, 0.88, 1.0)
	_spawn_floating_text(
		_dummy_node.global_position + Vector2(0.0, -56.0),
		"%d%s (#%d)" % [dmg, "!" if is_crit else "", hits], col, 1.15 if is_crit else 1.0
	)
	if bool(res.get("just_unlocked_hat", false)):
		GameState.unlock_easter_egg(&"egg_dummy_straw_hat")
		AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.0)
		_spawn_floating_text(
			_dummy_node.global_position + Vector2(0.0, -82.0), "★ 达成《木桩何辜》· 试招偶戴上了草帽！",
			Color(1.0, 0.92, 0.48, 1.0), 1.15
		)


func _refresh_living_hub_banter() -> void:
	var portraits: Dictionary = {
		"yao": PORTRAIT_YAO,
		"anchor": PORTRAIT_ANCHOR,
		"old_anchor": PORTRAIT_ANCHOR,
		"wuzhong": PORTRAIT_WUZHONG,
		"shuoxing": PORTRAIT_SHUOXING,
	}
	for cid: StringName in [&"aland", &"klo", &"beryl", &"yao", &"wuzhong", &"shuoxing"]:
		var cdata: CharacterData = ContentRegistry.get_character(cid)
		if cdata != null and cdata.portrait_texture != null:
			portraits[String(cid)] = cdata.portrait_texture
	StoryDirector.emit_event(&"hub_entered", {"hub_id": "h1_starfall_tavern"})
	var entries: Array[Dictionary] = []
	var active_cid: String = String(GameState.get_active_character_id())
	var pending: Array[Dictionary] = StoryDirector.get_pending_dialogues()
	for qd: Dictionary in pending:
		var npc_k: String = str(qd.get("npc", "old_anchor"))
		var spk: String = str(qd.get("speaker", "老锚"))
		if npc_k == active_cid:
			spk = "%s（低语）" % spk
		var ptex: Texture2D = HubNpc.resolve_portrait(npc_k, spk)
		if ptex == null:
			ptex = portraits.get(npc_k, PORTRAIT_ANCHOR) as Texture2D
		entries.append({
			"rule_id": str(qd.get("rule_id", "")),
			"npc": npc_k,
			"speaker": spk,
			"portrait": ptex,
			"text": str(qd.get("text", "")),
		})
	var ambient: Array[Dictionary] = ExpeditionDirector.resolve_tavern_banter(
		portraits, GameState.last_run_outcome
	)
	for amb: Dictionary in ambient:
		entries.append(amb)
	_dialogue_entries = entries
	_dialogue_index = 0


func craft_expedition_item(item_id: StringName) -> Dictionary:
	var res: Dictionary = ExpeditionDirector.craft_adventure_item(item_id)
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("lamp_lit", "SFX_Priority", 0.0, 0.2)
		if _vfx_pool != null and _player != null:
			_vfx_pool.emit_warm_burst(_player.global_position + Vector2(0.0, -28.0))
			_spawn_floating_text(
				_player.global_position + Vector2(0.0, -64.0),
				"★ 炼成探险道具：《%s》" % str(res.get("name", "")),
				Color(1.0, 0.90, 0.48, 1.0),
				1.10
			)
		_refresh_living_hub_banter()
		_refresh_hud_status()
	return res


func try_turn_in_rank_quest() -> Dictionary:
	var res: Dictionary = ExpeditionDirector.turn_in_active_rank_quest()
	if bool(res.get("ok", false)):
		AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.4)
		if _vfx_pool != null and _player != null:
			_vfx_pool.emit_warm_burst(_player.global_position + Vector2(0.0, -28.0))
			_spawn_floating_text(
				_player.global_position + Vector2(0.0, -72.0),
				"★ 敲钉授阶：%d阶「%s」！" % [int(res["new_rank"]), str(res["new_title"])],
				Color(1.0, 0.92, 0.45, 1.0),
				1.18
			)
		_refresh_living_hub_banter()
		_refresh_hud_status()
		_refresh_bounty_panel()
		if bool(res.get("triggered_ending_a", false)) and _story_overlay != null:
			play_story_chronicle(&"ending_a")
	return res


func play_story_chronicle(sequence_id: StringName) -> void:
	if _story_overlay == null:
		return
	if not _story_overlay.chronicle_finished.is_connected(_on_story_chronicle_finished):
		_story_overlay.chronicle_finished.connect(_on_story_chronicle_finished)
	_story_overlay.play_sequence(sequence_id)


func _on_story_chronicle_finished(_sequence_id: StringName, _choice_id: StringName) -> void:
	_refresh_living_hub_banter()
	_refresh_hud_status()
	_refresh_bounty_panel()


func _on_roster_npc_interacted(npc_data: Dictionary, npc_node: HubNpc) -> void:
	if _is_departing:
		return
	var nid: String = str(npc_data.get("id", ""))
	if nid == "old_anchor":
		_on_forge_interacted(&"enchant_forge", _player)
		return
	if nid == "beryl" and _alchemy_overlay != null and StoryDirector.get_pending_dialogues().is_empty():
		_on_alchemy_interacted(&"alchemy_workbench", _player)
		return
	# Diegetic live face-to-face companion switch in Tavern (ZERO confirmation modal · Spec 08 §3.7!)
	if HubNpcSpawner.PLAYABLE_IDS.has(nid) and GameState.is_character_unlocked(StringName(nid)) and nid != String(GameState.get_active_character_id()):
		var has_story: bool = false
		for qd: Dictionary in StoryDirector.get_pending_dialogues():
			if str(qd.get("npc", "")) == nid:
				has_story = true
				break
		if not has_story:
			switch_active_companion_in_place(StringName(nid), npc_node)
			return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var payload: Dictionary = HubNpc.build_dialogue_payload(npc_data, "h1_starfall_tavern")
	_dialogue_overlay.show_entry(
		str(payload.get("speaker", "")),
		str(payload.get("text", "")),
		payload.get("portrait", null) as Texture2D,
		false,
		str(payload.get("title", ""))
	)
	_open_overlay(_dialogue_overlay)
	if npc_node != null and _player != null:
		npc_node.begin_dialogue(_player.global_position)
		_active_dialogue_npc = npc_node


func switch_active_companion_in_place(new_char_id: StringName, companion_node: HubNpc = null) -> bool:
	## Smooth diegetic in-world character switch at the Tavern Round Table (zero modal confirmation!)
	if (
		not GameState.is_character_playable(new_char_id)
		or not GameState.is_character_unlocked(new_char_id)
		or new_char_id == GameState.get_active_character_id()
	):
		return false
	var target_pos: Vector2 = companion_node.global_position if companion_node != null else _player.global_position
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.04, -3.0)
	if _vfx_pool != null:
		_vfx_pool.emit_warm_burst(target_pos + Vector2(0.0, -16.0))
	GameState.set_active_character_id(new_char_id)
	_sync_active_character_to_hub_player()
	if _npc_roster != null:
		_npc_roster.refresh_roster()
	if _guide_hud != null:
		var prof: Dictionary = StoryDirector.get_npc_profile(String(new_char_id))
		_guide_hud.set_hint_text("★ 已切换由【%s】带队出海，可直接在左侧木桩试招！" % str(prof.get("name", String(new_char_id))))
	return true


func _on_companion_interacted(_zone_id: StringName, _actor: Node) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_show_dialogue_entry()
	_open_overlay(_dialogue_overlay)


func _on_forge_interacted(_zone_id: StringName, _actor: Node) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_open_anchor_dialogue()


func _open_anchor_dialogue(override_body: String = "") -> void:
	var promo_res: Dictionary = try_turn_in_rank_quest()
	if bool(promo_res.get("triggered_ending_a", false)):
		return
	var seal_armed: bool = GameState.is_imitation_seal_armed()
	var body_text: String = override_body
	if body_text.is_empty():
		# Deliver & consume any pending StoryDirector main-arc quest dialogue for Old Anchor first
		var pending: Array[Dictionary] = StoryDirector.get_pending_dialogues()
		for qd: Dictionary in pending:
			var qnpc: String = str(qd.get("npc", ""))
			if qnpc == "old_anchor" or qnpc == "anchor":
				var rid: String = str(qd.get("rule_id", ""))
				if not rid.is_empty():
					StoryDirector.consume_dialogue(rid)
				StoryDirector.emit_event(&"npc_talked", {"npc_id": "old_anchor", "hub_id": "h1_starfall_tavern"})
				body_text = str(qd.get("text", ""))
				break
	if body_text.is_empty():
		if bool(promo_res.get("ok", false)):
			body_text = (
				"干得漂亮！《%s》考核圆满，钉子敲稳了——你现在是 %d 阶「%s」。"
				+ "趁炉火正旺，还要给随身器物刻录新星纹吗？"
			) % [
				str(promo_res.get("quest_title", "")),
				int(promo_res.get("new_rank", 9)),
				str(promo_res.get("new_title", "")),
			]
		elif seal_armed:
			body_text = "随身的『仿刻星印』已经替你嵌稳了，哪怕跨过零点折在深潮里也能多护住些星核。出港前还要再精修器物上的星纹吗？"
		else:
			var qdef: Dictionary = ExpeditionDirector.get_active_rank_quest_def()
			var q_title: String = str(qdef.get("title", ""))
			if not q_title.is_empty():
				ExpeditionDirector.accept_current_rank_quest()
				body_text = "今夜委任《%s》：%s 炉火正温，先整备好随身器物再出北门吧。" % [
					q_title,
					str(qdef.get("brief", "")),
				]
			else:
				body_text = "炉火正温，带回来的星核我都替你分拣妥当了。趁夜潮还没漫过北门，今夜想让我替你的随身器物做哪项整备？"
	_dialogue_overlay.show_anchor_choices(
		"老锚",
		body_text,
		HubNpc.resolve_portrait("old_anchor", "老锚"),
		seal_armed,
		GameState.IMITATION_SEAL_COST,
		"落星酒馆老板 · 守门人"
	)
	_open_overlay(_dialogue_overlay)
	if _old_anchor_keeper != null and _player != null:
		_old_anchor_keeper.begin_dialogue(_player.global_position)
		_active_dialogue_npc = _old_anchor_keeper
	_refresh_quest_flow()


func _on_anchor_forge_chosen() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_refresh_forge_panel()
	_open_overlay(_forge_overlay)


func _on_anchor_seal_chosen() -> void:
	if GameState.is_imitation_seal_armed():
		return
	var seal_cost: int = GameState.IMITATION_SEAL_COST
	if GameState.get_star_cores() < seal_cost:
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
		_open_anchor_dialogue(
			"压模一枚『仿刻星印』得耗去 %d 枚星核（当前仅余 ◆%d），手头的星核还不够火候。不妨先去浅滩拾些回来，或先看看器物附魔。"
			% [seal_cost, GameState.get_star_cores()]
		)
		return
	if GameState.arm_imitation_seal():
		AudioManager.play_sfx_named("beacon_bell", "SFX_UI", 0.0, -2.0)
		if _forge != null:
			_vfx_pool.emit_warm_burst(_forge.global_position + Vector2(-42.0, -36.0))
			_spawn_floating_text(
				_forge.global_position + Vector2(-42.0, -72.0),
				"★ 已拓印『仿刻星印』",
				Color(1.0, 0.90, 0.48, 1.0),
				1.05
			)
		_open_anchor_dialogue(
			"拓好了——这枚仿自旧星盘纹路的星印贴身收稳。今夜若跨过零点遭遇不测，它能替你多护住一成星核与火种。还要顺手刻录附魔吗？"
		)


func _on_bounty_interacted(_zone_id: StringName, _actor: Node) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_refresh_bounty_panel()
	_open_overlay(_bounty_overlay)


func _on_tavern_portal_triggered(
	portal_id: StringName, target_scene: String, target_spawn_tag: StringName, _actor: Node
) -> void:
	if _is_departing or target_scene.is_empty():
		return
	if portal_id == &"tavern_to_cellar":
		_on_cellar_interacted(&"cellar_trapdoor", _actor)
		return
	_is_departing = true
	_close_all_overlays()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.pending_town_spawn_tag = target_spawn_tag
	GameState.transition_to_scene_adaptive(target_scene, &"", 0.22, 0.24)


func _on_alchemy_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _alchemy_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	_alchemy_overlay.open_overlay()
	_open_overlay(_alchemy_overlay)


func _on_alchemy_item_crafted(_item_id: StringName, _is_potion: bool) -> void:
	_refresh_living_hub_banter()
	_refresh_hud_status()


func _on_second_floor_notice_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _dialogue_overlay == null:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -4.0)
	_dialogue_overlay.show_entry(
		"二楼木梯告示牌",
		"红绳横拦梯口，木牌写着老锚的粗字：「二楼客房休整中，非请莫入。」",
		PORTRAIT_ANCHOR,
		false
	)
	_open_overlay(_dialogue_overlay)


func _on_gate_interacted(zone_id: StringName, _actor: Node) -> void:
	if _is_departing:
		return
	if zone_id == &"town_exit" or zone_id == &"tavern_to_harbor":
		_is_departing = true
		_close_all_overlays()
		if _player != null:
			_player.movement_locked = true
			_player.velocity = Vector2.ZERO
		AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
		GameState.pending_town_spawn_tag = &"from_tavern"
		GameState.transition_to_scene_adaptive(HARBOR_SCENE, &"", 0.22, 0.24)
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_refresh_gate_panel(true)
	_open_overlay(_gate_overlay)


func _on_map_table_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing or _world_map_overlay == null:
		return
	_open_tavern_world_map(&"harbor", &"L6_port_noctis_headland")


func _on_star_disk_warp_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing:
		return
	# Night 2+ instant Star-Disk warp to North Pier (Night 1 encourages walking the Harbor once!)
	if int(GameState.meta.get("total_runs", 0)) < 1:
		if _dialogue_overlay != null:
			_dialogue_overlay.show_entry(
				"地板旧星盘",
				"旧星盘尚在微弱蓄能——初夜请先推开正南大门步入无日港，第 2 夜起即可在此一键折跃北门栈桥！",
				PORTRAIT_ANCHOR,
				false
			)
			_open_overlay(_dialogue_overlay)
		return
	_is_departing = true
	_close_all_overlays()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.0, 0.0)
	if _vfx_pool != null:
		_vfx_pool.emit_warm_burst(Vector2(640.0, 384.0))
	GameState.pending_harbor_spawn_tag = &"star_disk_dock"
	GameState.transition_to_scene_adaptive(HARBOR_SCENE, &"", 0.22, 0.24)


func _on_cellar_interacted(_zone_id: StringName, _actor: Node) -> void:
	if _is_departing:
		return
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	if _cellar_node != null:
		if EndgameDirector.can_synthesize_zero_pass():
			var zp: Dictionary = EndgameDirector.synthesize_zero_pass()
			if bool(zp.get("ok", false)):
				AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.2)
				_vfx_pool.emit_warm_burst(_cellar_node.global_position + Vector2(0.0, -12.0))
				_spawn_floating_text(
					_cellar_node.global_position + Vector2(0.0, -56.0),
					"★ 三件旧物合鸣！合成《第零号通行证》！",
					Color(0.55, 0.94, 1.0, 1.0),
					1.15
				)
				_refresh_bounty_panel()
				return
		for cid: StringName in EndgameDirector.COMPANION_OATHS.keys():
			if EndgameDirector.can_complete_companion_oath(cid):
				var ores: Dictionary = EndgameDirector.complete_companion_oath(cid)
				if bool(ores.get("ok", false)):
					AudioManager.play_sfx_named("levelup", "SFX_Priority", 0.0, 0.4)
					_vfx_pool.emit_warm_burst(_cellar_node.global_position + Vector2(0.0, -12.0))
					_spawn_floating_text(
						_cellar_node.global_position + Vector2(0.0, -56.0),
						"★ 立下誓约：%s（获王牌秘印《%s》）" % [
							str(ores.get("oath_name", "")), str(ores.get("ace_name", ""))
						],
						Color(1.0, 0.90, 0.46, 1.0),
						1.12
					)
					_refresh_bounty_panel()
					_refresh_living_hub_banter()
					_show_dialogue_entry()
					_open_overlay(_dialogue_overlay)
					return
		_vfx_pool.emit_warm_burst(_cellar_node.global_position + Vector2(0.0, -12.0))
		travel_to_cellar()
		return


func travel_to_cellar() -> void:
	if _is_departing:
		return
	_is_departing = true
	_close_all_overlays()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, -2.0)
	GameState.transition_to_scene_adaptive(CELLAR_SCENE, &"", 0.24, 0.28)


func _on_vending_interacted(zone_id: StringName, actor: Node) -> void:
	## Overhaul V2.1: vending machine removed; redirect any legacy callers to Alchemy Desk.
	_on_alchemy_interacted(zone_id, actor)


func get_npc_roster() -> HubNpcSpawner:
	return _npc_roster


func _on_dialogue_next_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_dialogue_index = (_dialogue_index + 1) % _dialogue_entries.size()
	_show_dialogue_entry()


func _on_close_overlay_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	_close_all_overlays()


func _on_forge_page_changed(new_page: int) -> void:
	_forge_page = maxi(0, new_page)
	_selected_forge_idx = 0
	_refresh_forge_panel()


func _on_forge_slot_selected(idx: int) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	var mod_items: Array[Dictionary] = _build_mod_forge_catalog()
	var active_catalog: Array[Dictionary] = _get_forge_page_catalog(_forge_page, mod_items)
	_selected_forge_idx = clampi(idx, 0, maxi(0, active_catalog.size() - 1))
	_refresh_forge_panel()


func _on_forge_craft_pressed() -> void:
	var mod_items: Array[Dictionary] = _build_mod_forge_catalog()
	var active_catalog: Array[Dictionary] = _get_forge_page_catalog(_forge_page, mod_items)
	var sel: Dictionary = active_catalog[
		clampi(_selected_forge_idx, 0, maxi(0, active_catalog.size() - 1))
	]
	var sel_id: StringName = sel["id"] as StringName
	if GameState.upgrade_enchant(sel_id):
		AudioManager.play_sfx_named("lamp_lit", "SFX_UI", 0.03, -2.0)


func _on_zero_rank_inspect_pressed() -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.record_zero_rank_inspect()


func _on_region_selected(region_id: StringName) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.set_selected_region_id(region_id)


func _on_difficulty_selected(diff_id: StringName) -> void:
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	GameState.set_selected_difficulty_id(diff_id)


func _on_depart_night_pressed() -> void:
	if _is_departing:
		return
	_is_departing = true
	_close_all_overlays()
	if _player != null:
		_player.movement_locked = true
		_player.velocity = Vector2.ZERO
	AudioManager.play_sfx_named("north_gate_depart", "SFX", 0.0, -3.0)
	AudioManager.fade_out_bgm(0.62)
	var center_uv: Vector2 = _get_player_screen_uv()
	# Swap buffers immediately (<=16ms) so GateOverlay vanishes on screen with zero dialog freeze
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var target_scene: String = GameState.consume_pending_depart_target_scene(RUN_SCENE)
	GameState.transition_to_battle_with_gallery(
		target_scene,
		GameState.get_selected_region_id(),
		GameState.get_selected_difficulty_id(),
		center_uv
	)


func _set_transition_progress(val: float) -> void:
	if _transition_fade == null:
		return
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("progress", val)


func _get_player_screen_uv() -> Vector2:
	if _world_viewport == null or _player == null:
		return Vector2(0.5, 0.5)
	var vp_size: Vector2 = Vector2(_world_viewport.size)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var screen_pt: Vector2 = _world_viewport.get_canvas_transform() * _player.get_body_center_global()
	return Vector2(
		clampf(screen_pt.x / vp_size.x, 0.08, 0.92),
		clampf(screen_pt.y / vp_size.y, 0.08, 0.92)
	)


func _play_tavern_reveal_fade() -> void:
	if _transition_fade == null:
		return
	_transition_fade.visible = true
	_transition_fade.modulate.a = 1.0
	var tmat: ShaderMaterial = _transition_fade.material as ShaderMaterial
	if tmat != null:
		tmat.set_shader_parameter("mode", GameState.transition_screen_mode)
		tmat.set_shader_parameter("invert_dir", 1.0)
		tmat.set_shader_parameter("progress", 1.0)
		tmat.set_shader_parameter("center_uv", Vector2(0.5, 0.5))
	_run_tavern_reveal_after_settle()


func _run_tavern_reveal_after_settle() -> void:
	await GameState.await_frames_settled(2, 10, 0.035)
	if not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_method(
		_set_transition_progress, 1.0, 0.0, 0.42
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_hide_transition_fade)


func _hide_transition_fade() -> void:
	if _transition_fade != null:
		_transition_fade.visible = false
	on_room_curtain_revealed()


func _schedule_auto_depart_from_gate() -> void:
	if _player != null:
		_player.position = Vector2(1152.0, 168.0)
	if _auto_depart_tween != null and _auto_depart_tween.is_valid():
		_auto_depart_tween.kill()
	_auto_depart_tween = create_tween()
	_auto_depart_tween.tween_interval(1.55)
	_auto_depart_tween.tween_callback(_on_depart_night_pressed)


func _on_back_menu_pressed() -> void:
	if _is_departing:
		return
	if _auto_depart_tween != null and _auto_depart_tween.is_valid():
		_auto_depart_tween.kill()
	GameState.pending_depart_target_scene = ""
	_is_departing = true
	_close_all_overlays()
	AudioManager.play_sfx_named("ui_click", "SFX_UI", 0.04, 0.0)
	AudioManager.fade_out_bgm(0.42)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	GameState.transition_to_scene_adaptive(MAIN_MENU_SCENE, &"", 0.34, 0.36)
