# Iron Tide 迁至 GitHub

2026-11-27，项目按用户选择公开托管于 https://github.com/Purplegay/iron-tide 。本地默认远端为 `origin`，当前分支 `codex/ra2-independent` 跟踪 GitHub 同名分支。原 Gitee 仓库保留为远端 `gitee`。

Gitee 源端只有一个分支，迁移时指向 `afcbb646`，没有标签。首次推送含完整提交历史和本机项目快照，GitHub 的 HEAD 与本地迁移提交 `666ec3b0` 一致。验收覆盖 Git 分支、提交和远端跟踪配置。


## 首个公开版本 v0.33

Windows x64 便携包由提交 `90d997e3cf8dc26e8cfe0001b68cf953cbdd2d84` 的独立源码快照构建，游戏内版本为 0.33。用匹配的 Godot 4.7.2 编辑器和导出模板，通过 `tools/package_windows.py` 冻结 16,057 个源文件。导入、导出、成品主菜单、独立测试档生成和成品战场冷读均以 0 退出，战场断言 314 项全部通过。测试采用无头模式。构建记录在本机 `%LOCALAPPDATA%/IronTide/package-builds/github-v033-90d997e3/validation/delivery.json`。

公开 ZIP 为 871,940,890 字节，SHA-256 为 `38a1c1a243d67ae900223ce96992032f0f19bf2c2b87f664ee177077843f85a5`。归档 CRC、逐文件摘要和 GitHub 返回的附件摘要均已校验。发布后匿名下载校验文件并读取 ZIP 文件头，HTTP 206，公开标签指向构建提交。[发布页](https://github.com/Purplegay/iron-tide/releases/tag/v0.33) · [Windows x64 下载](https://github.com/Purplegay/iron-tide/releases/download/v0.33/IronTide-0.33-Windows-x64.zip)


## 公开版本 v0.36（2026-12-01）

Windows x64 便携包由提交 `b59b336a` 的独立源码快照构建，游戏内版本为 `0.36`。用匹配的 Godot `4.7.2.stable.official.ed1daf0bf` 编辑器和发布运行库，通过 `iron_tide/package_game.ps1` / `tools/package_windows.py` 冻结 18,022 个源文件（1.3 GB，工作区零漂移），总耗时 06:37。导入（14,252 项）、导出（EXE 104.1 MB + PCK 995.4 MB）、主菜单冷启动 120 帧冒烟、独立测试档生成（5.7 MB）和成品战场与读档冷读冒烟均以 0 退出且 0 报错，战场断言 314 / 314 项全部通过（无头模式）。构建日志记录在本机 `%LOCALAPPDATA%/IronTide/package-builds/20261201-222728-37ab57`。

公开 ZIP 为 `987,721,578` 字节（942.0 MB），SHA-256 为 `675fb87a764c51157d36e7f45bb6e98ab0e76ab29855b56acc26b26e498b73a2`。归档 CRC32、本地 SHA-256 与 GitHub 服务端返回附件摘要 `sha256:675fb87a764c51157d36e7f45bb6e98ab0e76ab29855b56acc26b26e498b73a2` 完全一致；发布后匿名拉取前 4 字节校验返回 `HTTP 206` 与 ZIP 文件头 `PK\x03\x04`，公开标签 `v0.36` 指向构建提交 `b59b336a`。[发布页](https://github.com/Purplegay/iron-tide/releases/tag/v0.36) · [Windows x64 下载](https://github.com/Purplegay/iron-tide/releases/download/v0.36/IronTide-0.36-Windows-x64.zip)
