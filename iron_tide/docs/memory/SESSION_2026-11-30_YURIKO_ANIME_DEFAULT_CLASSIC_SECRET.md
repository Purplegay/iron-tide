# 百合子默认动漫脸与原版头型无提示隐藏暗线

## 改动摘要

1. **默认动漫脸（3D 模型 + 全界面 2D 头像）**
   - `scripts/units/yuriko_school.gd`：`journal_head_unlocked()` 恒为 `true`，`journal_head_equipped()` 改为 `not classic_head_equipped()`，新档及未显式切换原版的既有存档默认均使用独立动漫脸模型（`assets/ra3/yuriko/JapanYurikoTech1.glb` / `JUCommandoTech1.glb` 的 `YurikoUnitHead`）。婚纱衣装与婚纱 CG 购买不再依赖旧的「好感 20 级 + 读完第五章」头型前置。
   - `scripts/units/yuriko.gd`：新增 `anime_portrait()`、`classic_portrait()`、`portrait_texture()`，默认返回 `story_portraits.png` 三格动漫立绘与婚纱立绘，仅在解锁并装备原版头型后（非婚纱衣装）切回 `Portrait_Japan_Yuriko_01/03/02.png`。
   - 同步接入：`scripts/ui/yuriko_bar.gd`、`scripts/ui/yuriko_command.gd`、`scripts/ui/unit_icon.gd`、`scripts/ui/hud.gd`（驻军图标）、`scripts/screens/yuriko_school.gd`（试衣间卡片）、`scripts/expedition/field_guide.gd`（支线百科英雄头像）、`scripts/screens/cg_collection.gd`（CG 收藏入口头像）。

2. **原版头型默认完全隐身 + 无提示隐藏暗线《城崎残响》**
   - 未解锁 `classic_head_unlocked` 前：`scripts/screens/yuriko_school.gd` 试衣间不生成「头部外观」切页按钮，不显示「原版头型」卡片、不显示任何原版头像 icon，顶部仅显示「出战搭配　<衣装>」，无任何解锁条件文案；`wear_journal_head(false)` 拒绝装备；GM 一键解锁剧情、高好感或旧档残留 `classic_head` 字段均无法绕过。
   - 无提示暗线条件（存于 `MetaProgress.yuriko_school.classic_head_echo`，游戏内零文本提示，支持单场或分场累计，仅限非 `gm_forced` 真实战斗胜利结算）：
     1. 穿着「实验服 · I」（`outfit == 0`）单场亲手击杀敌方单位/建筑 ≥ 20；
     2. 穿着「实验服 · I」用 Q 灵能爆发亲手击杀至少 1 名敌方目标，且同场施放过任意主动灵能（W 心灵控制 / E 灵能护盾 / R 念力投掷）；
     3. 穿着「实验服 · I」亲手摧毁至少 1 座敌方非民用/非围墙建筑，且当场百合子未阵亡；
     4. 已读完第一章《门从这边开》（`read.has("gate")`），与上述 3 项战场条件不限先后顺序，全部达成时置 `classic_head_unlocked = true` 与 `classic_head_unread = true`（不自动顶掉默认动漫脸）。
   - 接入点：`scripts/world/battle_music_director.gd`（`death()` 监听百合子击杀与阵亡）、`scripts/units/yuriko.gd`（`burst` 击杀与 `shield` / `Lure` / `Slam` 施放监听）、`scripts/world/battle.gd`（`end_battle()` 非 GM 胜利结算）、`scripts/units/yuriko_school.gd`（`advance()` 读完第一章补检）。

3. **解锁红点全链路提示**
   - `scripts/units/yuriko_unread.gd`：新增 `classic_head()` 并将 `tab == 3`（试衣间）纳入未读判定；`mark_entry()` 在 `classic_head_unread` 为真时点亮红点并附带提示「已解锁原版头型」。
   - 红点路径：主菜单「百合子手记」 / 驻防基地「百合子」 / CG 收藏「百合子手记」 → 手记内「试衣间」导航按钮 → 试衣间内新出现的「头部外观」切页 → 「原版头型」卡片（首次出现原版头像 icon + 「新解锁 · 原版头型」红点）。点开「头部外观」首次渲染卡片红点后自动调用 `acknowledge_classic_head()` 清除未读状态，随后可自由切换「动漫脸（默认）」与「原版头型」（婚纱衣装固定搭配动漫脸且不覆盖普通衣装头型偏好）。

## 验证结果与范围

- `Godot 4.7.2` 无头隔离存档运行回归：
  - `tests/yuriko_school_regression.tscn`：**1,441 / 1,441 通过，0 失败**（退出码 0）。
  - `tests/yuriko_bonds_regression.tscn`：**522 / 522 通过，0 失败**（退出码 0）。
  - `tests/main_menu_ui_regression.tscn`：**58 / 58 通过，0 失败**（退出码 0）。
  - `tests/cg_collection.tscn`（seed + `--cold`）：**27 / 27 + 73 / 73 通过，0 失败**（退出码 0）。
- 未验证范围：有头实机窗口下的动漫脸头像在各尺寸控件中的裁切观感、试衣间「头部外观」卡片排布与红点视觉效果待实机目视确认；`tests/expedition_field_guide_regression.tscn` 存在既有 `CLNT`（Stars 英雄筛选）导致的预存脚本索引越界，故百科百合子动漫头像已并入 `yuriko_school_regression.gd` 专项核验。
