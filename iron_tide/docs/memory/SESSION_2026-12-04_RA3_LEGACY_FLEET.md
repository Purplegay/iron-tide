# v1.00.21.00 · RA3 地图上的 RA2 普通载具三维化

RA3 三维舞台复用 7 套现有模型，另接入 33 套 VXL/HVA 烘焙资源。遭遇战实际生成 37 种，另 3 种只验证网格读取。RA2 地图保持原绘制，未改单位属性、经济与存档。

仅替代 RA3 地图上这些普通单位原来使用朝向贴图的规则。既有英雄模型优先，普通单位不授予英雄身份，不创建英雄特效、霓虹或专用视口。舞台复用网格和阵营材质，按单位姿态同步转向、接地、飞行高度、矿车装载及多功能步兵车头部。缺资源、伪装、收拢、离线等状态保留原表现。原版《起义时刻》没有跨作对应物。新增几何来自本机《尤里的复仇》MIX 和项目 VXL 映射，高清资源为项目现有设计。

- 复用 MTNK、HTNK、HARV、FV、TNKD、TTNK、ORCA。
- 实际生成的烘焙单位为 AEGIS、AMCV、APOC、BEAG、BFRT、CAOS、CAR、CARRIER、CMIN、DEST、DTRUCK、HTK、HYD、LCRF、LIMO、LTNK、MIND、PCV、PICK、ROBO、SAPC、SMCV、SREF、SUVB、SUVW、TAXI、TELE、WINI、YHVR、ZEP。
- BUS、TRUCKA、TRUCKB 在本次遭遇战无定义，独立加载网格通过。其余未列入运行清单的多帧、特殊形态及弹体等沿用原路径。未补造单位。CMISL.vxl 按同名未找到。

## 验证

- 仓库根执行 `node ra2pipe/bake_stage_fleet.mjs "<本机尤复目录>" --audit`，86 份主记录中 85 份逐部件逐帧试烘焙通过。去掉 --audit 生成清单与 39 个压缩网格文件。
- Godot 4.7.2 隔离运行 `res://tests/map_render_split_regression.tscn` 206/206，`res://tests/ra3_infinity_isle_regression.tscn` 100/100。ORCA 现在有独立普通网格，深水断言按单位实际升空量换算，保留高于水面的检查并新增网格检查。
- `res://tests/legacy_fleet.tscn` 用 CodexIronTideValidation 隔离目录、IRON_OUT、IRON_DISABLE_AUTO_W=1，冻结对局处理，按帧手动更新 100 个载具。无头斜坡、独立 GPU 桌面检查网格、回退、朝向、升空和装载。RTX 5060 Ti、OpenGL、40 帧渲染采样中位 9.474 ms、P95 10.913 ms，无对照组，不代表完整实战性能。日志位于仓库 .validation/legacy-fleet-1204/gpu4.log、legacy-fleet-head/head8.log、legacy-fleet-split/split7.log 和 legacy-fleet-isle/isle2.log（后三者同在 .validation 下）。
- 密集编队合图核对了三维显示。海军自然航行、所有状态切换、各角度比例和长局性能尚未逐项实战验收。未打包。
