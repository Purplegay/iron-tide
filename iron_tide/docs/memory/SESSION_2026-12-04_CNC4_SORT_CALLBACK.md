# v1.00.28.01 指挥官排序回调

修正 C&C4 指挥官卡片与授权总览的排序回调，保留原有排序规则。发行版无头回归通过 35/35，GDI 遭遇战零错误。原启动报错在修复前的隔离环境中未复现，常规启动仍待实机确认。

用户提供的 20261204-152035-17ef71b7-runtime.log 记录了 1000 次 Error calling compare method，栈顶为 _rebuild_cards 第 476 行。当前源码对应第 477 行，原运行版本未确认。修订同日 CNC4_SORTING 记录中的直接传递静态函数方式。cnc4_commander_screen.gd 和 cnc4_commander_menu.gd 通过显式匿名函数调用 Catalog.compare_entitlements，未改比较规则、研发分组和存档。

独立项目使用 CodexIronTideValidation 存档，复制 IronTideRuntime.exe 4.7.2 并以 --headless --quit-after 3000 运行测试主场景。cnc4_commander_screen_regression 修复前 34/34，修复后增加 106 项卡片与总览逐项同序和等级升序断言。cnc4_gdi_skirmish_regression 输出 CNC4_GDI_DONE errors=0。两次修复后退出码均为 0，标准错误为空。日志在 C:/Users/admin/IronTide/.validation/cnc4-sort-152035（post_fix、skirmish）。早期编辑器基线另见 native_fx 缺方法，后续该方法已在工作区出现，未由本次修改。