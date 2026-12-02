# C&C4 单位拆解与移植：踩坑与着色器速查手册

## 1. 坐标系与朝向换算公式

| 模块 | 正确公式 | 常见误区 |
| :--- | :--- | :--- |
| 3D 单位车身朝向 (`ra3_expansion_model.gd`) | `hull.rotation.y = Iso.eff_angle() - actor.hull_angle` | 漏减 `Iso.eff_angle()` 导致偏转 45° |
| 3D 建筑实时朝向 (`cnc4_building_model.gd`) | `hull.rotation.y = Iso.eff_angle() - _world_angle` (`_world_angle = -PI*0.25`) | — |
| 3D 建筑展开预览 (`preview_texture()`) | `h.rotation.y = Iso.eff_angle() + PI * 0.25` | 曾误写 `-PI*0.25 - Iso.eff_angle()` 导致预览旋转 90° |
| 3D 弹体 (`cnc4_projectile_3d.gd`) | `_camera` 挂在静止 `light_root: Node3D` 下；`_space.rotation.y = Iso.eff_angle()`；`_model.rotation.y = -heading` | 曾把 `_camera` 挂在 `_space` 下导致相机随模型同转、导弹横着螃蟹飞 |
| W3D 骨骼局部平移 | `pos = rests[bi].origin + rests[bi].basis * off` | 漏乘 `rests[bi].basis` 导致旋转骨骼偏移 30~125 单位及掉入地下 |
| 轮式载具滚动轴 | 绕局部 `+Z`（`Vector3.BACK`）顺向前滚 | 误绕 `+X` 导致车轮像硬币一样左右侧翻 |

## 2. 黑底贴图透明与防黑框速查

### 3D `SubViewport` 内发光网格（`FXGDICANNON` / `GDIROCKETMEDIUM_FLAME` / `FXSTROBE`）
```glsl
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float luma = max(c.r, max(c.g, c.b));
	float mask = smoothstep(0.05, 0.24, luma) * c.a;
	if (mask < 0.01) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb * mask;
	ALPHA = clamp(mask * tint.a * 1.45, 0.0, 1.0);
}
```
> **原因**：Godot 4.7 OpenGL Compatibility 下，黑底 `A=255` 贴图即便用 `blend_add` 也会在 `SubViewport(transparent_bg=true)` 写入非零 Alpha 形成黑色多边形剪影。用 `smoothstep + discard` 物理丢弃黑底像素是最彻底的根治方式。

### 2D 加色特效着色器（`shaders/cnc4_fx_additive.gdshader`）
```glsl
float luma = max(max(tex.r, tex.g), tex.b);
float lum_mask = smoothstep(0.035, 0.16, luma);
float key = min(tex.a, lum_mask);
vec3 rgb = tex.rgb * COLOR.rgb * tint.rgb * boost * alpha_fade * key;
COLOR = vec4(rgb, clamp(key * alpha_fade, 0.0, 1.0));
```

### EA `Laser.fx` 1:1 激光乘法（`shaders/cnc4_laser.gdshader`）
- 主束：`FXGDILaser (VTile=0.8)` × `FXEnergyBeam (VTile=0.24, VScroll=-1.6)`
- 副束：`FXGDILaser_Secondary (VTile=3.0, VScroll=0.75)` × `FXRailDistort02 (VTile=1.0)`
- 导弹塔标定：`FXObeliskLaser (VTile=0.5)` × `FXLaserOverlay (VTile=0.18)`
- 切记不可加程序化白线盖掉 `FXGDILaser` 的深电钴蓝外晕。

## 3. C&C4 子弹与弹匣填装体系字段速查

| EA XML 字段 / 标志 | 语义与典型单位 | Iron Tide 接入要点 |
| :--- | :--- | :--- |
| `AutoReloadsClip="AUTO"` | 整匣装填（斗牛犬 `10`、锤头鲨 `100`、隐形坦克 `4`、爬行者） | 打空或停火触发 `ClipReloadTime` 后一次性补满 `ClipSize` |
| `AutoReloadsClip="ONE_AT_A_TIME"` | 逐发独立装填（奥卡 `5` 发 / `10s`，每 `2s` 装 `1` 发） | 停火时按 `ClipReloadTime / ClipSize` 递增弹药并可中途开火 |
| `AutoReloadsClip="RETURN_TO_BASE"` | 返航补弹（火鹰战机、眩晕轰炸机） | 弹空触发自动回爬行者/机场停靠装弹 |
| `RELOAD_WHEN_ATTACK_STOPS` + `AutoReloadWhenIdleSeconds` | 停火闲置 `2.0s` 自动换弹（`BaseGunWeapon` 全系） | 记录距上次开火时间，未满弹且闲置超时自动装填 |
| `DRAW_AMMO_BAR` / `ShowsAmmoPips` / `SEPERATE_AMMO_BAR` | 单位头顶可视化分段弹药条 | 在 `Iso.begin(self)` 空间绘制紧凑分段格（见 `Cnc4GdiAbilities.draw_ammo_bar`） |
| `SpecialPower_GDIManualReload` | 手动换弹技能（奥卡、飓风、锤头鲨、斗牛犬、执法者） | 接入 Q/E 原生槽，提前换弹/补满弹匣并播放 `ClipReloadedSound` |
| `SingleAmmoReloadedNotFullSound` / `ClipReloadedSound` | 单发装填音与满匣提示音 | 拆包时单独加入提取列表，勿遗漏 |
| `UseKitingBehavior` + `Activate/DeactivateKitingAmmoPercentage` | 残弹 `≤10%` 停火风筝拉开，装回 `≥50%` 再接战 | 在 AI `_tick_auto()` 中按弹药百分比控制拉扯与返场 |
| `BaseSpinUpGunWeapon` + `FiringLoopSoundContinuesDuringReload="false"` | 机炮预热三段（`WEAPON_SPINUP_STAGE1..3`）与换弹停音 | 换弹期间暂停连射循环音并按 `SpinDownDuration` 降速 |

## 4. 历史高频故障对照表

| 现象 | 实锤根因 | 修复位置 |
| :--- | :--- | :--- |
| 开战争迷雾后激光与特效全部隐身 | `Cnc4NativeFxLayer` 在 `(0,0)` 未加 `per_piece_fog_visibility` 组被整层隐藏 | `cnc4_gdi_fx.gd` |
| 开火瞬间左下角闪现一条斜穿车身假激光 | `Projectile._heading` 默认 `Vector2.RIGHT`，前 1~4 渲染帧未初始化 | `projectile.gd:setup()` |
| 选中单位只响机械哔哔声没人声 | 提取器 `queue.pop()` 先弹完 Multisound `ref[1]` 机械层丢掉 `ref[0]` 真声 | `tools/cnc4/extract_gdi_prototype.mjs` |
| MCV 按 E/J 展开没有模型预览、建筑互相叠穿 | 缺 `"foundation": "4x3"/"2x2"`；`_draw_build_ghost()` 仅查 `RA2Art` 跳过 `cnc4_model` | `cnc4_gdi.json`、`cnc4_building_model.gd`、`battle.gd` |
| 死亡动画刚播就报错卡死 | 离体模型 `_sample_channels()` 访问已释放 `actor.unit_id` | `ra3_expansion_model.gd` |
| `ra3_lighting.install()` 报类型错 | 传了 `SubViewport` 而非 `Node3D` | `cnc4_projectile_3d.gd` |
| `Projectile._heading` 转角度崩溃 | `_heading` 是 `Vector2` 不是 `float`，需 `(_heading as Vector2).angle()` | `cnc4_projectile_3d.gd` |
| 基地/防御塔建造动画“看不见”或跳帧 | 拍地施工 `under_construction=true` 时严禁叠加 `_buildup_left`（否则前 1.5s 播完跳回重播）；爬行者 `UT1` 对齐 EA `2.0s/1.5s`、`ground_clip_y` 展开 `-0.5`/常态 `-13.0`；开局空降勿用 150px 爆炸糊脸；防御塔 `BLDA` 升起期拦截开火；造兵预开门按剩余 `≤ 1.6s` 而非固定百分比 | `cnc4_building_model.gd`、`building.gd`、`battle.gd` |
| 进攻爬行者 `deploy` 错绑爆炸音 & 弹匣未统一 | `extract_gdi_prototype.mjs` 对 `deploy` 槽过滤 `dieExplo\|NBLarge`；全员弹匣统一走 `weapon.cnc4_clip`（`one_at_a_time` / `auto`）由 `Cnc4GdiAbilities.tick_clip()` 与 `prepare_fire()` 驱动 | `extract_gdi_prototype.mjs`、`cnc4_gdi_abilities.gd` |
