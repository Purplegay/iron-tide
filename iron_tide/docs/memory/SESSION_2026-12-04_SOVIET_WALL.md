# v1.00.24.03 苏军围墙

起义时刻 1.1 的本地静态索引包含 SovietWallPiece 和 SovietWallSegmentPiece。项目 R3S_WALL 的 skin.json.bin 中直墙沿 X，SBWALLHUB 有两层成品和独立施工层。此前固定朝向并隐藏墙柱的规则由本次替代。连接方式、柱宽适配和 AI 选址属于项目实现，未验证原版逐格算法。

building.gd 和 wall_art.gd 在邻格变化时推导四向连接，不保存派生值。ra3_soviet_layers.gd 让同侧同类已建邻格决定直墙方向，独立格、拐角和交叉口显示成品墙柱。brutal_three.gd 仅调整 RA3 苏军最高难度开局，比较原矩形及横纵收紧一格的候选，过滤孤立候选，逐格复查通路与占地。不能合法放置时保留缺口，不持续补墙。玩家造价、队列和碰撞规则不变。

Godot 4.7.2 隔离 APPDATA 下运行 --headless --path iron_tide res://tests/ai_wall_builder_regression.tscn 通过 75/75，含苏军开局、邻格增删、敌我隔离、模拟图层 16 种组合和三种出口各四向。res://tests/map_render_split_regression.tscn 通过 221/221。未验证 GPU 实际模型接缝、坡地、苏军墙专属读档及单位实走。