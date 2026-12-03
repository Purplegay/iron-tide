# v0.38 步兵渡水动画

按运行时 GameData.unit_index 的 infantry 筛查 51 条，7 名原生两栖，另有「两栖训练」允许的 3 人。海豹部队、谭雅有 Swim/Tread，尤里改原版帧表只有通用移动与待机等动作，百合子使用专属悬浮表现，四者未改。其他 41 条未逐一实机下水。

依据 Uprising 的 SovietScoutInfantry、SovietCommandoTech1、SovietEngineer XML，修正 scripts/units/ra3_soviet_t1.gd 与 ra3_expansion_model.gd。战熊和娜塔莎废止 SWMA 循环，改为 SWMA 入水、SWMB 游动、WAIDA 停留、SWMC 正放上岸，攻击和战熊咆哮可打断。苏军工程师旧 SMVA/SIDA 是受压制动作，改用 SUEngineerBoat 独立骨骼和艇身、乘员，移动 MOVA、待机 BIDA、选中 AIDA。tools/ra3_mirage/import_soviet_t1.py 的 engineer_boat 负责合并及重新导出。

红警 2 间谍、盟军工程师、苏军工程师没有独立游泳帧。按用户决定保留本人或伪装外观，unit.gd、allied_abilities.gd、ra2_art.gd、shp_detail.gd 仅在训练生效且入水时裁切下半身，叠加起伏及波纹，点击同步。属于替代表现。

Godot 4.7.2 独立 APPDATA，--headless --path iron_tide --import 成功。--headless --path iron_tide --quit-after 1200 res://tests/ra3_soviet_t1.tscn 修前 396 项失败 2 项，战熊、娜塔莎实选 SWMA。最终 431 项失败 0 项。测试在 coast 直接切换水陆坐标并采样 3D 模型，检查两栖训练开关和水陆判断。未做自然寻路渡河、伪装点击实操或 GPU 画面验收。日志在 .validation/shore_bear_1203。