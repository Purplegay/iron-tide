# 2026-11-30 · 苏联防空履带车点车卸载

- 玩家操作：单独选中载有步兵的防空履带车，部署指针出现后左键点车身，乘员依次下车；空车不触发。沿用现有 350 ms 快速双击选同类优先规则。
- 原版数据：`../.validation/yr-roster-9d7462e5/source/rulesmd.ini`，与 `data/yr_baseline.json` 的 `expandmd01.mix > 0x8218f9f4` 摘要一致（SHA256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`）。`[HTK]` 是运输载具、`Passengers=5`，含 `DeployTime=.022` 与进出载具音效字段。字段不单独证明鼠标规则或卸载时长；本轮未改这些数值。
- 生产改动仅在 `scripts/world/battle.gd::pointer_deploy_candidate` 的载人运输车许可增加 `HTK`；悬停和选中后点击共用该门槛，复用 `Unit.deploy()` / `UnitLogistics.request_unload()`，不改快捷键、落点判定、卸载节奏或其他运兵单位。同步根 `docs/CHANGELOG.md` 与 `README.md` 的 v0.34 文案。
- 验证：`tests/flak_track_click_unload_regression.tscn` 以隔离用户目录、Godot 4.7.2 无头运行正式战场及 autoload；经典与扩展均以 `Viewport.push_input` 输入鼠标，真实上车申请和物流步进。对照仅在副本移除 HTK 鼠标准入：34/40、退出 1，两种模式均缺部署指针、点击不卸载、乘员仍在车内；修复后 40/40、退出 0，双方 stderr 为空。证据 `../.validation/flak-track-click-unload-20261130/{before,fixed}/result.json` 与标准输出日志。
- 未验：可见光标外观、自然对局、堵塞落点和冷进程存读档；未修改玩家档，未打包、未提交。
