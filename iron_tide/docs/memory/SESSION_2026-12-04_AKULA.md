# 阿库拉潜艇的选敌与命中 v1.00.25.01

2026-12-04。取代此前仅凭命中舰船判定阿库拉攻击范围正确的结论。Steam《起义时刻》1.1 StaticStream.big 清单哈希与 refs/ra3-t1-voices/extraction.json 一致，已查到普通、桥梁及超级鱼雷模板。EA Uprising Xml/GlobalData/Weapon.xml 第 4854–4898 行给出普通鱼雷水面、水下、建筑与排除地面规则，桥梁另有过滤。未做零售实机逐帧对照。

本次修正 scripts/units 下 naval_contact.gd、unit.gd、projectile.gd 和 force_fire.gd。普通与精英共用选敌、强攻、发射和命中检查，弹体保留来源标记。舰船、水上建筑、已探测潜艇及当前在水里的两栖单位可选，能见度仍由原流程判断。未修改超级鱼雷、桥梁伤害、价格或存档结构。

隔离用户目录用 Godot 4.7.2 --headless --path <隔离工程> res://tests/native_order_chain_regression.tscn。修前 223 项中 6 项失败，含陆地强攻、反潜、两档陆军选敌和混合伤害。拆分血量断言并增加船厂、电厂、牛蛙在水中与发射后上岸用例，修后 231/231。相同入口 ra3_soviet_tech.tscn 965/965，含超级鱼雷发射、读档及普通实发。日志在 .validation/akula-check-1204/。未做有头试玩、桥梁专项或打包。