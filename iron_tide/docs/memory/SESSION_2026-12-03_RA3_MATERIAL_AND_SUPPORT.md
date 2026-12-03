# v0.38 RA3 苏联与盟军材质及苏联支援表现 · 2026-12-03

## 覆盖与依据

现有 RA3 苏联 41 个 R3S_ 模型加天启、收割者、磁暴坦克，盟军幻影坦克、未来坦克 X-1、先锋武装炮艇，共 47 个对象。覆盖单位和建筑主表面。盟军范围限已移植的三款 RA3 单位。CNC4 保留自己的材质。沿用已提取的原始纹理分辨率，无放大重绘。

对照 refs/ea-modding-support/Uprising/Shaders 中 Objects.fxh 的 PS_H、BasicW3D.fxh 和 BuildingsSoviet.fx。RA3 主材质按实际贴图启用法线、SPM 红通道反射、蓝通道队色，步兵使用漫反射 alpha，读取 EVDefault 和 EnvMult。建筑保留第二套 UV 和破损贴图，地图透视使用场景太阳光。旧的“RA3 复用 CNC4 表面”和固定蓝色发光方案已被替代。自发光来自独立 FX 材质，未将 SPM 绿色全局当作灯光。线圈蓄能和机场灯的旧合并资源将 Texture_0 改名为 DiffuseTexture，须在送入 FX 材质前还原，否则线圈会出现白壳。摩托骑手的小写 infantry.fx 需要按实体处理。

## 苏联支援表现

tools/ra3_mirage/import_soviet_support.py --extract --models 从起义资源流取支援机、投放物、V4 主体和独立子体、真空内爆目标图及光线、火尘、光迹贴图。3D 战场支援机跟随娜塔莎现有 3.5 + 1.5 秒计时，取消、投放和离场均回收，受视野限制。V4 分裂后按现有十个子体各自的位置渲染。两种视角的内爆共用贴图与事件时间。没有引入新伤害、价格或存档字段。进出场曲线、投放时长和内爆粒子运动为近似，原版支援机的独立骨骼动画没有逐帧还原。二维视角沿用原有标记，支援机与 V4 新网格仅接入三维战场。

## 后台验收

Godot 4.7.2，证据位于 refs/ra3-t1-soviet/。隔离桌面下 ra3_material_gpu.tscn 的 matCheck38/sheet.png 覆盖 47 个主模型与 4 个支援模型，检查非空图、主材质绑定与支援模型裁切。ra3_soviet_tech_gpu.tscn 的 coilCheck38/coil.png 从左到右为待机、充能、释放、断电，核验 FXLightning.png 实际绑定及显隐。未逐帧对照原版游戏或覆盖所有地图。

最终 GPU 51/51，科技对象 18/18，线圈四态通过。Godot --headless 测试 techCheck38.log 347/347（含三维投放、离场回收与分裂网格），modesCheck38.log 388/388（yr_isleland、yr_dryheat、coast），protocolCheck38.log 121/121。CheckRoster38_0、_1、_2 下的 run.log 分别为 ra3_expansion_regression 45/45、ra3_mirage_regression 47/47、ra3_soviet_regression 72/72。gdiCheck.log 中 CNC4_GDI_DONE errors=0。node tools/check-cross-economy.mjs 映射 225、排除 6、错误 0。仅工程验证，未打包。
