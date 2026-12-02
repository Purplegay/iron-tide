class_name ChroniclesBossPilots
extends RefCounted
## 英雄列传 Boss 驾驶员人物志、实时对战无线电对白与「支线百科」永久归档数据源。

const DEFAULT_PILOT_ID := "elena_voss"

const PILOTS: Dictionary = {
	"elena_voss": {
		"id": "elena_voss",
		"name": "艾琳娜 · 沃斯",
		"callsign": "折光师 · 艾琳娜",
		"rank_title": "FutureTech「极昼计划」首席试飞员 · 上尉",
		"faction": "盟军 · 未来科技外派实验分队",
		"mech_name": "极昼审裁者 · 超重型光棱泰坦（04 号机）",
		"act_hint": "《英雄列传》第四幕 · 海参崴冰港（推进至 Boss 第二阶段 1v1 单挑触发）",
		"portrait": "res://assets/ui/chronicles_elena_voss.png",
		"bio": "原欧洲联合光学研究所最年轻的相干光束火控工程师，后被未来科技（FutureTech）阿姆斯特丹本部秘密抽调至远东冻港，担任超重型光棱实验平台「极昼审裁者」04 号机的唯一专职驾驶员。\n她极其克制、讲究对称与精准，厌恶无意义的消耗战——一旦对手突破外围充能阵列，她会主动关闭卫队协同频段、降下极昼隔离结界，以最纯粹的 1v1 决斗来检验对手是否配得上被写入 FutureTech 的最高级战术样本库。",
		"dossier_title": "绝密卷宗 · 《海参崴冰港：极昼 04 号实战评估》",
		"dossier_body": "【检索编号：FT-HELIOS-04-VLAD】\n实验结论：04 号机外置双充能塔护盾与外围清扫脉冲均按预期清除常规装甲编队，但目标个体「炉火（苏联炊事兵出身）」在二阶段 1v1 极昼隔离结界内展现出完全违背概率模型的规避节奏——其对起义中子弹幕与质子冲击波的起跳、翻滚窗口控制误差小于 0.08 秒。\n\n【艾琳娜手写附注（未上传阿姆斯特丹本部）】\n“董事会把这些人当成需要清洗的旧时代算力噪音，可今天那口黑铁锅实打实砸裂了我的主棱镜散热片。在弹射前我抹掉了他一半的神经反应特征码——比起把这名炊事兵做成冷冰冰的无人火控模板，我更想亲眼看看，下次在雪原尽头重逢时，他还能端出怎样滚烫的招数。”",
		"beat_order": ["p2_duel_start", "p2_duel_mid", "p3_overdrive", "defeat_epilogue"],
		"beat_titles": {
			"p2_duel_start": "无线电实录 I · 铁甲崩裂与极昼二阶段觉醒（血条重置 · 1v1 荣耀单挑）",
			"p2_duel_mid": "无线电实录 II · 读火候的人（二阶段单挑白热化）",
			"p3_overdrive": "无线电实录 III · 未来科技中子核心终极过载（二阶段半血狂暴）",
			"defeat_epilogue": "无线电实录 IV · 核心熔毁与雪原之约（终局弹射）",
		},
		"beats": {
			"p2_duel_start": [
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 3.2,
					"text": "外层装甲完全熔毁……竟能率领步坦编队正面打穿『极昼』第一道核心！真是失算，背着黑铁锅的苏联兵。",
				},
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 3.4,
					"text": "启动 FutureTech 备用中子反应堆——能源重置 100%！极昼单挑结界闭合，封锁战区增援频道，余部全部清出冰港！",
				},
				{
					"speaker": "炉火 · 炊事老兵",
					"role": "hero",
					"duration": 3.2,
					"text": "哟，还藏着第二管血和压箱底的狠活？结界封住右边呼救也罢——咱俩一对一，我这口铁锅接着奉陪！",
				},
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 3.4,
					"text": "FutureTech 首席试飞员，艾琳娜·沃斯！接好了——起义未来科技『中子裂变环刃』与『双联离子切割阵』，现在正式上线！",
				},
			],
			"p2_duel_mid": [
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 4.2,
					"text": "规避轨线偏离预测模型 37%……你不是靠运气躲开裂变环刃的。你是在用炊事兵盯火候的节奏，读我的中子炉充能周期！",
				},
				{
					"speaker": "炉火 · 炊事老兵",
					"role": "hero",
					"duration": 4.0,
					"text": "熬大锅红菜汤讲究看火苗、听气阀响——你这未来科技铁罐子每次切激光前嗡嗡直抖，比高压锅还好认！",
				},
			],
			"p3_overdrive": [
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 4.2,
					"text": "二阶段中子炉跌破半数……够了！解除全部安全阀，『十字四向离子光刃』与『高频 EMP 电弧连环』全功率过载！",
				},
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 4.2,
					"text": "让我看看这口黑铁锅，能不能在海参崴冰港的极昼终章里活到最后！",
				},
			],
			"defeat_epilogue": [
				{
					"speaker": "折光师 · 艾琳娜",
					"role": "pilot",
					"duration": 5.2,
					"text": "主棱镜核心熔毁……紧急弹射舱已解锁。记住今天吧，炉火——阿姆斯特丹本部还藏着比『极昼』更冷的机器。雪原尽头，我们还会再见。",
				},
			],
		},
	},
}

static var _portrait_cache: Dictionary = {}

static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for k in PILOTS.keys():
		out.append(str(k))
	return out

static func pilot(pilot_id: String) -> Dictionary:
	return PILOTS.get(pilot_id, {})

static func beat_lines(pilot_id: String, beat_id: String) -> Array:
	var p := pilot(pilot_id)
	var beats: Dictionary = p.get("beats", {})
	var rows = beats.get(beat_id, [])
	return rows if rows is Array else []

static func format_beat_transcript(pilot_id: String, beat_id: String) -> String:
	var lines := PackedStringArray()
	for row_raw in beat_lines(pilot_id, beat_id):
		if row_raw is Dictionary:
			var row: Dictionary = row_raw
			lines.append("%s：「%s」" % [str(row.get("speaker", "")), str(row.get("text", ""))])
	return "\n".join(lines)

static func portrait_texture(pilot_id: String) -> Texture2D:
	if _portrait_cache.has(pilot_id) and is_instance_valid(_portrait_cache[pilot_id]):
		return _portrait_cache[pilot_id] as Texture2D
	var path := str(pilot(pilot_id).get("portrait", ""))
	if path.is_empty():
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_portrait_cache[pilot_id] = tex
	return tex
