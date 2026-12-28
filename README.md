# 无日港 / Port Noctis (Roguelike Prototype)

基于 **Godot 4.7** 与纯静态类型 **GDScript** 开发的 2D 低俯视像素动作 Roguelike（类幸存者 / 弹幕割草构筑）开源原型项目。

![紫霜浅滩实机战斗与 F8 数值遥测面板](screenshots/05_battle_combat.png)

---

## 🎨 像素素材生成管线（PixelLab）与专属循环优惠码

本项目中绝大部分 **2D 像素角色四向动画、NPC、62 种潮兽与首领精灵图、角色 128×128 立绘、武装技能特效与道具图标**，均采用 **[PixelLab](https://www.pixellab.ai/)** 作为核心像素美术生成工具完成：

### 本项目素材生产流程（PixelLab → Godot 4）
1. **角色与 NPC 四向动画**：锁定统一的 **低俯视视角（low top-down）**，通过 PixelLab 生成角色 4 向基准形象与待机 / 行走 / 攻击 / 技能序列帧，以及对应的 128×128 像素立绘，直接接入 Godot `SpriteFrames`。
2. **潮兽、精英与首领批量产出**：按战区风格批量生成同视角敌人、攻击前摇与受击/技能特效帧，将单人独立开发者的 2D 像素美术制作周期大幅压缩。
3. **道具、图标、特效与工作流衔接**：支持 PixelLab 网页端、Aseprite 插件及 MCP 自动化工作流快速出图与微调，在引擎内采用 `NEAREST` 像素采样与 Shader 合批渲染。

### 🎁 PixelLab 官方合作专属循环优惠码（每月持续立减）
如果你也在做像素游戏或像素动画开发，欢迎使用作者专属合作循环折扣码订阅 PixelLab（**支持支付宝直接扫码，无需海外信用卡**）：

| 结账页面显示币种 | 专属循环优惠码 / 邀请码 | 适用套餐与优惠说明 |
| :--- | :--- | :--- |
| **人民币（CNY）结账** | **`huzzaji`** | Tier 1 / Tier 2 月付，**每月循环立减约 ¥14（$2 等值）**，持续续费每月生效 |
| **美元（USD）结账**（挂代理等情况） | **`huzzajiusd`** | Tier 1 / Tier 2 月付，**每月循环立减 $2 美元**，持续续费每月生效 |

- **PixelLab 官网**：https://www.pixellab.ai/
- **保姆级中文订阅、支付宝付款与使用指南（飞书文档）**：https://bcnz5nlryj7f.feishu.cn/wiki/OS8Mwxkgei8RvhkkB5ic6EK0ncg

> 💡 **填写优惠码避坑提示**：优惠码入口**不在**支付宝扫码页，而是在 Paddle 结账弹窗**第一步左侧「订单概览 → 添加折扣（Add discount）」**中；请务必先填入 `huzzaji`（人民币）或 `huzzajiusd`（美元）并点击「应用」确认减价后，再点击右侧「继续」去支付宝付款！完整图文步骤请直接查阅上方飞书文档。

---

## ⚠️ 项目状态说明（请先阅读）

本仓库是一个**未完成的半成品原型**（整体完成度不到成品的一半），现以开源形式公开源码与运行时资产，供 Godot 4 / 2D 动作 Roguelike 开发者参考与学习：
- **相对成型的部分**：主要集中在**战斗体系与构筑系统**——包括 6 名角色动作与技能、18 套主动武装、被动加持 / 王牌秘印 / 淬火星髓 / 武器觉醒、局内升级三选一卡牌（含重随 / 禁用）、62 种潮兽与首领 AI、对象池与空间网格碰撞、以及集中式数值平衡表和 `F8` 实时遥测面板。
- **明显未完成 / 存在问题的部分**：**场景搭建存在较多问题**（城镇据点与外港的地图拼接、地形碰撞边界、部分交互引导、2.5D 光影开销与冷启动着色器卡顿等均未打磨到位），剧情演出、长线数值平衡与完整关卡体验也仍处于早期实验阶段。

---

## 🚀 快速体验战斗（两种方式）

### 方式一：5 秒直入战斗（推荐想直接看战斗手感）
1. 使用 **Godot 4.7** 导入根目录的 `project.godot`，等待首次资源导入完成。
2. 在编辑器文件系统面板中直接双击打开 **`game/run.tscn`**。
3. 按 **`F6`（运行当前场景）** 即可跳过主菜单与城镇，直接进入 Roguelike 战斗。
4. 战斗中按 **`F8`** 可随时开关右上角的实时战斗数值调试 / 遥测面板。

### 方式二：完整流程体验（换人、附魔、自由选择战区与难度）
1. 按 **`F5`** 启动游戏，在主菜单点击 **「入潮出发」** 进入落星酒馆。
2. 在酒馆内可找老锚进行**星核附魔**，或与同伴对话切换角色；准备完毕后，往**正南大门**走出酒馆进入无日港外港。
3. 进入外港后**一路向北穿过北防城门**，走到北栈桥尽头的**发光箭头**（或左侧远征小艇旁），按 **`E`** 打开出港航海图。
4. 在航海图卷轴中左右切换战区、选择难度与出战角色，点击 **「入潮」** 即可开战。

| 1. 主菜单点击「入潮出发」 | 2. 落星酒馆（南门走出进入外港） |
| :---: | :---: |
| ![主菜单](screenshots/01_main_menu.png) | ![落星酒馆](screenshots/02_starfall_tavern.png) |
| **3. 穿过北防城门至北栈桥按 `E`** | **4. 航海图选择战区 / 难度 / 角色并「入潮」** |
| ![外港北栈桥战斗入口](screenshots/03_harbor_north_pier.png) | ![航海图选区界面](screenshots/04_gate_region_select.png) |

> **macOS 运行提示**：Godot 4.7 编辑器默认开启「内嵌运行（Embed Game on Next Play）」，可能导致鼠标点击与移动存在明显延迟感；建议在编辑器顶部 **游戏（Game）** 标签右上角菜单中取消勾选「内嵌运行」，改为独立原生窗口运行。首次冷启动进入新场景时可能会有短暂着色器编译卡顿，缓存后即恢复流畅。

---

## 📸 游戏实机截图一览

### 战斗构筑与升级抽卡
| 战区一 · 紫霜浅滩实机战斗（含 `F8` 数值调试面板） | 局内升级三选一卡牌构筑 |
| :---: | :---: |
| ![紫霜浅滩实机战斗](screenshots/05_battle_combat.png) | ![局内升级三选一卡牌](screenshots/06_level_up_cards.png) |

### 不同战区环境预览
| 战区二 · 沉舟雾湾 | 战区三 · 星核坠坑 |
| :---: | :---: |
| ![沉舟雾湾](screenshots/07_region_wreckmist_bay.png) | ![星核坠坑](screenshots/08_region_sol_crater.png) |

---

## 📦 项目包含的内容

### 1. 战斗与构筑体系（核心部分）
- **6 名可操作角色**（`entities/player/*_data.tres`）：
  - 阿曜 (`yao`)、无终 (`wuzhong`)、朔星 (`shuoxing`)、阿兰德 (`aland`)、克洛 (`klo`)、贝丽尔 (`beryl`)，各有独立 4 向帧动画、专属初始武装、冲刺 / 大招与助战机制。
- **18 套主动武装（W01–W18）**（`weapons/`）：
  - 覆盖弹道、散射、流星火雨、追踪星蝶、落雷星针、环绕火球、封域星楔、炼金火瓶、暖炉脉冲、熔金星雷、折射光棱、回旋金轮、时砂锯轮、星轨剑阵、回声钟波、碎潮圣戟、潮汐回力叉、航标浮游灯，含 12 个独立技能场 / 法阵场景。
- **卡牌技能升级与构筑词条**（`upgrades/` + `ui/level_up/level_up_overlay.tscn`）：
  - **11 种被动加持（P）**
  - **8 种王牌秘印（A）**
  - **5 种淬火星髓（M）**
  - 支持局内升级三选一抽卡、武器满级觉醒、重随（Reroll）、禁用池（Ban）与局外星核附魔树（`forge_overlay.tscn`）。
- **62 种潮兽与首领配置**（`entities/enemies/data/`）：
  - 覆盖 3 个主战区及分支战区的常规怪、精英、小首领与区域 Boss，搭配状态机与技能行为图执行器（`core/ai/`、`core/graph/`）。
- **数据驱动与纯数据 Mod 扩展**（`core/balance/`、`core/registry/`、`core/mods/`）：
  - 战斗数值统一收口在 `core/balance/*.gd`，通过 `BalanceSync` 在启动时同步到 `.tres` 资源；支持在 `user://mods/` 加载纯数据外部 Mod，并在设置界面切换隔离存档。

### 2. 包含的场景清单

| 类别 | 场景路径 | 说明 |
|---|---|---|
| **启动与菜单** | `ui/menus/boot_splash/boot_splash.tscn` | 默认主场景，启动画面与基础 Shader 预热 |
| | `ui/menus/main_menu/main_menu.tscn` | 主菜单（入潮出发、星核附魔、重温序章、设置、退出） |
| **2D 旧港据点** | `stages/hub/starfall_tavern.tscn` | 落星酒馆（老锚星核附魔、炼金桌、悬赏碑、试招木桩、同伴换人） |
| *(场景搭建尚不完善)* | `stages/hub/port_noctis_harbor.tscn` | 无日港 2D 外港（向北穿过北防城门至北栈桥发光箭头或小艇旁按 `E` 选战区出港） |
| | `stages/hub/tavern_cellar.tscn` | 酒馆地下密窖（线索墙、誓约台） |
| | `stages/hub/underchannel_market.tscn` | 港底潮汐暗渠旧货场 |
| **Roguelike 战斗** | `game/run.tscn` | 单局战斗主控场景（15 分钟倒计时、午夜后撤离 / 延续、波次与 Boss 调度；支持直接 `F6` 启动） |
| | `stages/wisteria_shallows/wisteria_shallows.tscn` | 主战区一：紫霜浅滩（含动态场地事件 `world_event.tscn`） |
| | `stages/wreckmist_bay/wreckmist_bay.tscn` | 主战区二：沉舟雾湾 |
| | `stages/sol_crater/sol_crater.tscn` | 主战区三：星核坠坑 |
| | `stages/branch_regions/r1b..r3c_*.tscn` | 6 个分支战区场景 |
| | `stages/trials/pocket_trial_host.tscn` | 局内星髓密室试炼场景 |
| **核心 UI 界面** | `ui/level_up/level_up_overlay.tscn` | 局内升级三选一卡牌界面 |
| | `ui/hud/battle_hud.tscn` | 局内 HUD（血盾、聚星环、时间、武器 / 被动槽、Boss 血条） |
| | `ui/hud/balance_telemetry_panel.tscn` | 实时战斗数值调试 / 遥测面板（`F8` 开关） |
| | `ui/pause/run_modal.tscn` | 暂停、构筑总览、分武装 DPS 统计与结算界面 |
| | `ui/hub/gate_overlay.tscn` | 出港航海图（选择战区、难度、出战角色） |
| | `ui/hub/forge_overlay.tscn` | 老锚星核附魔树（局外永久成长） |
| | `ui/hub/alchemy_workbench_overlay.tscn` | 琉璃蒸馏桌炼金界面 |
| | `ui/world_map/world_map_overlay.tscn` | 多层瓦片世界地图与战争迷雾 |

---

## 🎮 操作键位与调试控制台 / 遥测面板

### 常规操作
| 按键 | 功能 |
|---|---|
| `W / A / S / D` / 方向键 / 鼠标左键 | 角色移动（键盘与点击移动自动切换） |
| `E` | 交互 / 开关据点设施 / 北栈桥展开航海图选战区出港 |
| `Space` | 星跃冲刺（战斗消耗 1 格聚星能，据点可免费试用） |
| `Q` | 燃夜超载（满 3 格聚星能释放） |
| `F` | 副手助战（共鸣槽满时释放） |
| `M` / `Tab` | 打开 / 关闭世界地图 |
| `B` / `1`–`8` | 打开腰包 / 快捷使用腰包槽位物品 |
| `J` / `N` | 据点内打开线索网 / 阵营悬赏板 |
| `Esc` / `P` | 战斗中暂停并查看构筑与伤害统计；据点中关闭弹窗 |

### 调试与数值遥测功能
- **`F8`（战斗中开关实时数值调试面板）**：
  - 在战斗场景（`game/run.tscn`）中按 **`F8`**（Input Action：`toggle_balance_hud`）即可呼出 / 隐藏右上角 **BalanceTelemetryPanel**（见顶部战斗截图）。
  - 实时展示：当前战斗阶段、常规怪平均 TTK vs 目标 TTK、秒杀占比、10 秒刷怪率与击杀率、当前场上敌人数、实时 10 秒 DPS，以及 16 格刷怪压力动态柱状图。
  - 也可通过启动环境变量 `DEVLOG_BALANCE_HUD=1` 在进战斗时默认展开。
- **局后遥测日志（Debug 构建自动记录）**：
  - 在 Debug 构建下运行战斗（`OS.is_debug_build()`），单局结束后会在 `user://telemetry/` 目录自动写入 `run_<seed>_<timestamp>.json`，记录本局战斗与经济采样数据（由 `core/utils/run_telemetry.gd` 驱动）。
- **跳过城镇直接测战斗**：
  - 在 Godot 编辑器中直接打开 `game/run.tscn` 并按 **`F6`**。

---

## 📁 目录结构

```text
├── project.godot          # Godot 4.7 工程配置 (gl_compatibility, 1280x720)
├── default_bus_layout.tres# 音频总线配置
├── autoloads/             # 全局单例 (GameState, EventBus, AudioManager, SaveService, Settings, PlatformServices)
├── core/                  # 核心逻辑 (balance, combat, ai, graph, data, pool, registry, systems, story, weapons, mods, utils, weather, world)
├── components/            # 通用节点组件 (health, hurtbox, interactable, occlusion, transport, world_actor/prop/terrain/lighting/water)
├── entities/              # 角色、62 种潮兽与首领、NPC、投射物、拾取物
├── weapons/               # 18 套主动武装数据与技能场场景
├── upgrades/              # 被动加持 (P)、王牌秘印 (A)、淬火星髓 (M)
├── game/                  # 单局战斗主控 (run.tscn / run.gd 及子模块)
├── stages/                # 4 个 2D 据点、3 个主战区、6 个分支战区、1 个密室试炼与通用机关
├── ui/                    # 启动页、主菜单、升级抽卡、HUD、据点弹窗与世界地图
├── assets/                # 音频、字体、图标、立绘、Shader、VFX
├── data/                  # 多语言本地化表、剧情规则、背包与世界地图配置
└── screenshots/           # README 展示截图（含 .gdignore，不参与 Godot 资源导入）
```

---

## 开源协议

本项目基于 [MIT License](LICENSE) 开源。
