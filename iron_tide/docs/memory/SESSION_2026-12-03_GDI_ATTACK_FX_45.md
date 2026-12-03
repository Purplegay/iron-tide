# v0.38 · 2026-12-03 GDI 攻击特效与镜头缩放

本次以工作区 81f9897e 上的本地改动为准。替代旧炮口审计中“全员已经校准”的推断。旧版统一系数仍供未匹配、非武器和兼容表现使用。

## 玩家可见变化

34 个攻击单位、9 个攻击建筑形态，含突击队员副炮与乳齿象副导弹共 45 套。牧羊人改从 BARREL 处发光，区域突袭者用激光，犀牛、主宰者、天击使用专用炮弹，火鹰用航空炸弹，防御爬行者两形态用导弹，科迪亚克使用原版指定的声波模型。圣骑士读指挥官配置中的主激光。没有改伤害、射程、价格、攻击频率或存档定义。

## 来源和实现

- 在 IronTide 根运行 `node tools/cnc4/extract_gdi_3d_fx.mjs --attack-only` 从本机零售 BIG 补提重炮弹、炸弹与贴图。Godot 导入后检查新增贴图 mipmaps。
- `python -B tools/cnc4/compile_attack_fx.py` 读 EA XML、cnc4_gdi.json 和 cnc4_commander.json，输出 scripts/units/cnc4_attack_profiles.gd。45 套含 29 套模型、9 套光束、7 套枪械，144 份粒子定义，40 张粒子贴图。运行时使用武器名和单位 ID，保留旧名称别名。
- scripts/units/cnc4_gdi_fx.gd 解析发射骨骼、光束、粒子与受击目标分组。projectile.gd、cnc4_projectile_3d.gd 和 scripts/world/ra3_stage_projectiles.gd 共享视觉类型和缩放。unit.gd 和 scripts/buildings/building.gd 避免叠加通用瞬发命中动画。cnc4_gdi_abilities.gd 接入乳齿象副导弹开火。

## 验收与限制

Godot 4.7.2，独立 APPDATA，GPU 通过 tools/windows_isolated_desktop.py 的 run 运行未激活桌面。设置 IRON_OUT，执行 res://tests/cnc4_attack_audit.tscn，默认不截图。仅明确需要重新取图时设置 IRON_ATTACK_CAPTURE=1。最终无截图检查为 45 套 × 3 个距离 × 开火和命中两个时点，失败 0。牧羊人最大炮口层按相机投影换算约 68.49、46.70、26.34 像素，非图像分割测量。cnc4_3d_stage_fx_regression 22/22。无头 cnc4_gdi_full_roster_regression 810/810，cnc4_gdi_skirmish_regression 817 条 true，errors=0。中途工作区有并发变化，曾遇共享脚本编译、音频导入和收起退款断言失败，以上为最终复跑。最终日志在 refs/cnc4-gdi/attack-audit-45/checks 与 checks-server。已有图片来自此前采样，最终对空中目标高度的调整未重新取图。

这是 Godot 实现。粒子区间取中值，限制喷发数和尺寸，部分扭曲和光照层简化，原版缺少对应伤害分组时按同类 FXList 适配。强化效果沿用项目现有判定，不保证所有升级组合逐帧一致。验收使用固定车辆目标、独立武器和冻结场景，副武器直接调用发射表现与弹体入口，不等于全员自然混战、所有空中目标或多角度逐帧目检。
