# v1.00.10.01 · 遭遇战引用、技能和着色器复核

本记录更新 v1.00.09.01 中的候选统计、喷流和娜塔莎说明。100 个名册对象扩展追踪 TargetObjectFX、InitiateFX 和 GroundHitFX 后累计 18,705 条边。5,009 条贴图引用、2,007 条效果引用通过。原始 XML 未修改，采矿站仍属项目扩展。战役覆盖应按对应地图单独加载。

## 零售证据

分别读取本机起义时刻与泰伯利亚黄昏 StaticStream.big、GlobalStream.big 清单，以类型和实例号追到编译后的直接依赖。四条升级引用缺少同类型定义。两种电厂的涡轮升级不能借用泰伯利亚战争定义，铁锤的冷冻挂件声明不授予升级，扳手的升级反馈也不控制主动净化。三组碎片的编译依赖仅有 Texture:FX_Debris01。FXDIRT 另有贴图和 W3D 网格，均不属于附属粒子模板。保留源声明，不凭同名补造对象。

| 来源 | XML 字段 | 未定义的类型与名称 | 零售同名资源 |
|---|---|---|---|
| GameObject:SovietAntiVehicleVehicleTech1 | Upgrade | UpgradeTemplate:Leech_Cryo_Weapon | 无 |
| GameObject:SovietPowerPlant | TriggeredBy | UpgradeTemplate:Upgrade_PowerPlantTurbine | 无 |
| GameObject:SovietPowerPlantAdvanced | TriggeredBy | UpgradeTemplate:Upgrade_PowerPlantTurbine | 无 |
| GameObject:GDIAircraftO | TriggeredBy | UpgradeTemplate:Upgrade_GDIAircraftOPurge | 无 |
| FXParticleSystemTemplate:GDIVehicleL_DamageChunks | PerParticleAttachedSystem | FXParticleSystemTemplate:FXDIRT | Texture:FXDirt, W3DMesh:FXDIRT |
| FXParticleSystemTemplate:GDIVehicleMed_DeathChunks | PerParticleAttachedSystem | FXParticleSystemTemplate:FXDIRT | Texture:FXDirt, W3DMesh:FXDIRT |
| FXParticleSystemTemplate:GDIVehicleN_DeathChunks | PerParticleAttachedSystem | FXParticleSystemTemplate:FXDIRT | Texture:FXDirt, W3DMesh:FXDIRT |

## 本次修复与边界

- Uprising/Shaders/Stream.fx 的技术 0 使用反源色乘法、双 UV 和 Gamma.fxh 的 2.2 指数。化学部队按 NumTubeSides 投影前半管面，沿弧线调用滴液、云雾、扭曲三组粒子。2D 和 3D 共用画布投影，未还原 SAGE 软深度交界及完整迷雾缓冲。
- 对照两作 GPUParticleDistortion.fx 和 PostFX_Distortion.fx，接通 RA3 法线扭曲及 GDI 八个原先被跳过的扭曲模板。Godot 屏幕采样仍近似原版独立扭曲缓冲。地形与悬崖共享 include 的默认值改用等值常量，消除 Godot 编译错误。
- SovietBombingRunBombProjectile.xml 中的 onDeath 随等级切换。支援机与投弹模型已由 ra3_support_view 和三维舞台显示。标记及进场仍由计时推进，未复刻独立支援机 AI、全部压制和冲击波行为。
- GDIAircraftO.xml 的净化改为指定地点，施放距离及半径均为 200，基础冷却 30 秒。包括自身，每个目标最多移除一项友方攻防减益或敌方攻防增益。取消原来额外的回血、清空眩晕和敌方减速。以项目已有状态名按存储次序匹配首个合格状态，未验证原版多状态优先级。FX_GDISpecialPowerCast 与 FX_SystemRestore 共五个粒子组，原版图集补充 FXSpark 与 FXNOD_UA_CleansePurge。仍沿用现有粒子数量和尺寸限制。
- 该版本没有逐项验证两作所有技能组合、材质分支及逐像素结果。跨游戏铁锤同类映射、GDI 损伤权重近似和原始 XML 异常文件仍保留。没有改存档格式。

## 验证

使用 python -B tools/audit_native_dependencies.py --runtime .validation/recursive1204/native_era_audit/roster.json --report .validation/recursive1204/resolved.json。通过 node tools/cnc4/extract_gdi_3d_fx.mjs --restore-only 提取缺少的两张贴图，再用 tools/cnc4/compile_attack_fx.py 生成粒子配置，检查既有配置行保留。

Godot 4.7.2 隔离存档。正常下令 214、苏联科技 948、GDI 研发 80、全阵容 926。隔离桌面检查 53 个着色器、3,055 个纹理资源、RA3 材质 52、GDI 材质对象 50、苏联特效 82、三维特效 20、CNC4 攻击 45 种共 270 个样本。以下命令验证十份日志。旧 resolve_gpu2 的地形错误即使场景退出为零也会被拒绝。

```powershell
python -B tools/check_native_scene_logs.py .validation/resolve_final_gpu/ra3_soviet_weapon_fx_gpu .validation/resolve_final_gpu/ra3_3d_stage_fx_regression .validation/resolve_final_gpu/ra3_material_gpu .validation/resolve_final_gpu/cnc4_gdi_material_regression .validation/resolve_cast_gpu/cnc4_attack_audit .validation/resolve_shader/native_texture_load_regression .validation/resolve_cast_head/native_order_chain_regression .validation/resolve_final_head/ra3_soviet_tech .validation/resolve_final_head/cnc4_research_regression .validation/resolve_final_head/cnc4_gdi_full_roster_regression
```

## 43 组同名引用

按源对象、字段和目标分组。遭遇战排除战役及百合子关卡覆盖，类型不符的升级、音效、护甲和开局脚本分别记录。完整路径保存在 resolved.json 的 resolution.candidates。

| 来源 | 字段 | 目标 | 采用 | 排除 |
|---|---|---|---|---|
| AlliedAntiVehicleVehicleTech1Cannon | ProjectileTemplate | AlliedAntiVehicleVehicleTech1Projectile | GameObject · AlliedAntiVehicleVehicleTech1Projectile.xml | GameObject · YurikoOverrides_AlliedUnits.xml |
| AlliedAntiVehicleVehicleTech3 | Template | AlliedAntiVehicleVehicleTech3PrismCannon | WeaponTemplate · Weapon.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| AlliedAntiVehicleVehicleTech3 | Weapon | AlliedAntiVehicleVehicleTech3PrismCannon | WeaponTemplate · Weapon.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| AlliedGunshipAircraft | Template | AlliedGunshipAircraftAutoCannon | WeaponTemplate · Weapon_EP1.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| AlliedGunshipAircraft | Template | AlliedGunshipAircraftWeapon | WeaponTemplate · Weapon_EP1.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| AlliedGunshipAircraft | Weapon | AlliedGunshipAircraftAutoCannon | WeaponTemplate · Weapon_EP1.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| AlliedGunshipAircraft | Weapon | AlliedGunshipAircraftWeapon | WeaponTemplate · Weapon_EP1.xml | WeaponTemplate · YurikoOverrides_AlliedUnits.xml |
| BaseHusk | DisplayUpgrade | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| BaseHusk | TriggeredBy | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| BaseYuriko | Sound | JAP_Yuriko_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| BaseYuriko | Sound | JAP_Yuriko_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| Command_ConstructSovietAirfield | Object | SovietAirfield | GameObject · SovietAirfield.xml | SkirmishOpeningMove · SovietOpeningMoves.xml |
| Command_ConstructSovietAntiAirShip | Object | SovietAntiAirShip | GameObject · SovietAntiAirShip.xml | GameObject · CampaignOverrides.xml |
| Command_ConstructSovietAntiGroundAircraft | Object | SovietAntiGroundAircraft | GameObject · SovietAntiGroundAircraft.xml | GameObject · CampaignOverrides.xml |
| Command_ConstructSovietAntiVehicleVehicleTech1 | Object | SovietAntiVehicleVehicleTech1 | GameObject · SovietAntiVehicleVehicleTech1.xml | GameObject · CampaignOverrides.xml |
| Command_ConstructSovietBaseDefenseAdvanced | Object | SovietBaseDefenseAdvanced | GameObject · SovietBaseDefenseAdvanced.xml | ArmorTemplate · Armor.xml |
| Command_ConstructSovietFighterAircraft | Object | SovietFighterAircraft | GameObject · SovietFighterAircraft.xml | GameObject · CampaignOverrides.xml |
| Command_ConstructSovietScoutInfantry | Object | SovietScoutInfantry | GameObject · SovietScoutInfantry.xml | GameObject · YurikoOverrides_AlliedUnits.xml |
| GDIVehicleAG | DisplayUpgrade | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| GDIVehicleAG | TriggeredBy | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| GDIVehicleD | DisplayUpgrade | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| GDIVehicleD | TriggeredBy | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| GDIVehicleL | DisplayUpgrade | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| GDIVehicleL | TriggeredBy | Upgrade_BackupSystems | UpgradeTemplate · upgrade.xml | AudioEvent · SoundEffects.xml |
| JapanAntiVehicleVehicleTech1Cannon | ProjectileTemplate | JapanAntiVehicleVehicleTech1Projectile | GameObject · JapanAntiVehicleVehicleTech1Projectile.xml | GameObject · YurikoOverrides_JapanUnits.xml |
| JapanYurikoTech1 | Sound | JAP_Yuriko_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| JapanYurikoTech1 | Sound | JAP_Yuriko_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietAntiInfantryInfantry | Sound | SOV_Conscript_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietAntiInfantryInfantry | Sound | SOV_Conscript_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietAntiInfantryInfantry | Template | SovietAntiInfantryInfantryAK47 | WeaponTemplate · Weapon.xml | WeaponTemplate · CampaignOverrides.xml |
| SovietAntiInfantryInfantry | Weapon | SovietAntiInfantryInfantryAK47 | WeaponTemplate · Weapon.xml | WeaponTemplate · CampaignOverrides.xml |
| SovietAntiVehicleInfantry | Sound | SOV_FlakTrooper_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietAntiVehicleInfantry | Sound | SOV_FlakTrooper_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietCommandoTech1 | Sound | SOV_Natasha_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietCommandoTech1 | Sound | SOV_Natasha_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietDesolatorInfantry | Sound | SOV_Desolator_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietDesolatorInfantry | Sound | SOV_Desolator_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietEngineer | Sound | SOV_CombatEngineer_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietEngineer | Sound | SOV_CombatEngineer_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietFighterAircraft | AttributeModifier | AttributeModifier_ReturnToBase | AttributeModifier · AttributeModifier.xml | AttributeModifier · CampaignOverrides.xml |
| SovietHeavyAntiVehicleInfantry | Sound | SOV_TeslaTrooper_VoiceDieYurikoFall | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietHeavyAntiVehicleInfantry | Sound | SOV_TeslaTrooper_VoiceDieYurikoUp | AudioEventOverridable · Voice.xml | AudioEventOverridable · YurikoOverrides_Audio.xml |
| SovietHeavyAntiVehicleInfantry | Template | SovietHeavyAntiVehicleInfantryTeslaGun | WeaponTemplate · Weapon.xml | WeaponTemplate · CampaignOverrides.xml |
