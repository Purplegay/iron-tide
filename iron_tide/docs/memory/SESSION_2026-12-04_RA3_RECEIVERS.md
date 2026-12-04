# v1.00.10.00 · 起义遭遇战地图剩余 48 个调用点

本记录更新 SESSION_2026-12-04_RA3_INDIRECT.md 的 48 个空目标、环境闪电概率和纹理投影结论。保留前一轮 1,359 行原始结果。这里的 48 行是 48 个不同指令地址。按地址、调用链、接收者、有效槽位、证据等级、目标及前置条件查看 .validation/uprising-receivers-1204/receivers.csv 或 receivers.json。

## 运行时证据与限制

2026-12-04 只读检查时原版进程已存在，启动时间为 12 月 3 日 11:28。没有启动、操作窗口、进入对局或修改原版。地图环境与场景指针为空。此次实际看到的是全局对象表及开关状态，未记录调用命中。离线复核脚本只读文件，表地址沿用本次观察，再按校验过的 1.1 映像解槽。空值仅代表采样时刻。

| 数量 | 接收者与结论 |
|---:|---|
| 5 | TheAudio 全局 cfa290 表 c00878，506b18 停旧句柄，506b53 需要新声音。cf1528 注册表中纹理类型 21e727da 指向 bfc57c，4ac255、4aba69、4abbcc 分别取槽 16、4、8。不可推给其他资源类型。 |
| 7 | 5edcd0 读环境，8ba490、8ba550、8ba5e0、8ba680 更新宏纹理、云、环境与深度贴图。4e8280 先保留再释放旧引用，4eeb67 正常为平衡临时引用。4ac1bf 可返回缓存对象，另一支 4f1f90 → 4f1e10 → 4ee690 → b80ee0 在 b80f26 写 cb54c0，末引用槽 0 为 b865f0。仅此构造路径确定，未看到缓存实例。 |
| 14 | cf1530 采样为零，4d0463 可跳过流入口。4aac22 建立 bf8ea0，4aadfa 创建该实现。涵盖流头、状态、读取、依赖打开、异步读取及关闭。4cf836 先移 16，4cf896 依赖类型 2 取 44，其余取 40。表内目标仅对这一提供者成立。 |
| 1 | 484d73 传入 6ded40，5a6ef4 调用，继续转发监听者 +8。cf15f8 当时为空，不能凭同一跳板认定为水面处理。 |
| 21 | 天气声音为空，12 个新音频引用释放点无对应新事件。4d19c3 起三个零参数排除地图读取中的 4 个可选写入。b8475c、b81933、b84806 三处临时引用先清零再检查。9fb09d 的分配器 +4ac 和 9fa69d 的回调链 d19f70 在采样时为空。 |

## 资源与表现

- 逐图从 MapsMultiplayer.big 重读 WorldInfo，41 普通、1 多云、7 雨、1 阴雨。Weather:Weather 四条声音引用均为零，Rain+56 字节为零。天气 2、3 允许闪电，5fc32e 还检查 CloudEffect+0x30。Environment 内偏移 4 开始的 CloudEffect 给出概率 0、频率 0.1，与起义 GlobalData/Environment.xml 一致。没有凭天气名添加音效或闪电。EVDefault.dds 与静态包逐字节一致。
- 按 MacroTexture.fxh、Terrain.fx 为地面、崖壁和预览恢复可玩区中心偏移、南北翻转和 RGB 乘色。保留项目原有光照与云影调色。
- 按 CommonUnderwater.fxh、UnderwaterDeferred.fx、Gamma.fxh 恢复绝对海拔、深度表对角线采样、焦散双向旋转、坡面法线与光线夹角、增益及颜色转换。Godot 反向深度忽略远平面。水面裁剪保留各图真实高度。Battlebase Hexis、Battlebase Octopon、Hostile Hostel 的水位为 195，水线对应查表坐标 0.03，普通 200 水位为 0.005。Grinder Gulch 无全局水面。
- 没有对局内动态分派轨迹或同帧像素对照，缓存纹理子类、可替换流对象及可选回调仍有条件。旧记录中独立的特殊场景物件、扭曲和挑战脚本问题不在这 48 处的已证实影响内。

## 复核

在 IronTide 根目录执行 `python -B tools/ra3_mirage/audit_map_receivers.py --input .validation/uprising-indirect-1204/indirect.json --out .validation/uprising-receivers-1204/receivers.json`。原始输入按上一轮记录重建。

Godot 4.7.2，日志在 .validation/uprising-receivers-1204。用 --headless --path iron_tide res://tests/<名称>.tscn 运行逻辑回归，GPU 通过 tools/windows_isolated_desktop.py 在独立桌面运行同场景，不激活桌面。

- ra3_skirmish_ports 的 gpu4 共 50 图 24,056 项，logic4 共 15,544 项。map_render_split_regression 的 split4 为 55 项。dual_map_light_gpu 的 dual4 为 7 个模型。均零失败。早期变量重名、uniform 默认表达式和环境资源基址错误已修复，早期日志不作为通过依据。
- ra3_infinity_isle_regression --west-only --no-save-frame 的 west4 至 west6 使用过期的 RA2 光标断言，按并行接入的 CNC4 MoveTo 图集、状态、可见性与帧号核对后 west7、west8 各 135 项通过。cnc4_cursor_regression 修正测试地图参数、视口输入与基地车选择，复用开局真实建筑，cursor6 的海岸及无限岛共 1,232 项通过。没有改动光标业务逻辑。
- 地图版本为 v1.00.10.00。并行变更已将工程推进到 v1.00.10.01。未打包、未提交，未对原版进行窗口操作。
