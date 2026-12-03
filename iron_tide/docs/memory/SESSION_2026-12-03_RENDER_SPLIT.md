# v0.38 RA3 与 CNC4 单位渲染分派（2026-12-03）

## 当前入口

单位创建走 `scripts/render/native_unit_model.gd` 的 `create` 和 `new_for_data`。原先让两个游戏都构造 `ra3_expansion_model.gd` 的做法已替换。已有 `cnc4_model` 字段同时服务两种来源，不能单独作为阵营判断。优先识别 `ra3_source`、`soviet_ra3`、`ra3_angle`。旧的 `_ra3_model`、`_cnc4_model` 引用、存档和资源目录保留。

- RA3 的 Q、上下岸、装甲与货物、重型单位姿态和模式灯在 `scripts/units/ra3_expansion_model.gd`。CNC4 的选片、升级、护盾、蓄力、轮组和替换死亡模型在 `scripts/units/cnc4_unit_model.gd`。
- 公共骨骼采样、混合、缓存和特效节点位于 `scripts/render/`。RA3 步兵死亡优先级独立。动态生成的 mip 纹理用 `native_source_path` 保留来源，以免天启和磁暴坦克的受损贴图找不到原材质。
- 第二轮已替换第一轮“建筑仅共用一个实现、个别机型参数与爆炸尺度留在公共层”的做法。建筑的旧类型名 `Cnc4BuildingModel` 继续提供公共宿主与工厂，`new_for_data` 根据 `ra3_angle` 分派到 `ra3_building_renderer.gd` 或 `cnc4_building_renderer.gd`。建造层、生产门和水面裁切由 RA3 实现，爬行者展开与收起、科技、护盾和专用动作由 GDI 实现。直接构造旧基类不能得到完整的游戏专属表现。
- 单位子类负责机型尺寸、特殊骨骼、转向与混合参数、倾斜和拖尾选择。混编舞台把采矿车卸矿台、单位环境效果与死亡粒子交给 `render/ra3_stage_models.gd`，特殊挂点由模型提供。
- `render/native_death.gd` 按来源创建 `ra3_death.gd` 或 `cnc4_death.gd`。死亡动画优先级、机型爆炸分档、坠毁与建筑倒塌来自对应配置。物理碎片由 `native_debris.gd` 共用，保留既有碎片资源及无专属资源时的默认档。双方仍共用场景、几何采样、缓存、基础特效与兼容类型，未验证物理删除资源包后启动。

## 第二轮验收

Godot 4.7.2。证据目录 `refs/ra3-t1-soviet/renderSplit/`，以 `finalSplit` 快照和文件名含 `finalSplit` 的日志为准。当前部分覆盖下方第一轮的历史数据。

- 两次独立进程分别用 `--ra` 和 `--gdi` 运行 `native_renderer_isolation.tscn`，校验本方单位、建筑和死亡配置的实际脚本及对方三个脚本均未缓存。
- `ra3_mode_roundtrip` 200 项通过。混编新增苏联战车工厂与 GDI 守护者，读档前后分别检查模型、骨骼、生产门或展开时长以及死亡配置。步兵死亡和 GDI 遭遇战均为 0 错误，苏联回归 72 项，GDI 材质 50 个对象。全阵容测试两处过期调用改用现有三参数接口，867 项通过。单位与部署建筑血条 19 项通过。
- 独立桌面 GPU 检查通过。RA3 建筑 72 个状态，CNC4 混编 3D 舞台 38 项，五单位模式 138 项，坦克 64 项，战场特效 24 项。
- 公共单位、建筑、死亡、碎片和混编舞台源码扫描未命中具体 RA3 或 GDI 对象 ID。未做零售版逐帧比对或完整人工对局，未打包。

## 第一轮验证

Godot 4.7.2，证据位于 `refs/ra3-t1-soviet/renderSplit/`。以 `releaseCheck` 快照、`*-releaseCheck.log` 和 `checked-*.log` 为准。中间排错日志保留，不能当交付结果。

- 两个新进程分别运行 `godot --headless --path iron_tide res://tests/native_renderer_isolation.tscn -- --ra` 和末参为 `--gdi` 的命令，两次均为 `other_cached=false ok=true`。
- 后台 `ra3_mode_roundtrip` 15 个 RA3 单位及混编泰坦，178 项通过，覆盖 Q、上下岸和二进制存读档前后。两作步兵死亡动画、GDI 遭遇战均 0 错误，GDI 材质 50 个对象通过，苏联回归 72 项通过。
- 独立桌面 GPU 验收通过。五单位模式 138 项、苏军战场特效 24 项、混编 3D 舞台 38 项、坦克表现 64 项。纯 headless 不创建 3D 舞台，坦克粒子也会跳过，相关场景使用 GPU 结果。独立目录分别保存场景报告和运行器计时，避免两者同名 result.json 混用。
- 未做零售版逐帧对照或完整人工对局，未打包。
