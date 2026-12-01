extends RefCounted

const Book = preload("res://scripts/units/yuriko_school.gd")
const Bonds = preload("res://scripts/units/yuriko_bonds.gd")
const Dot = preload("res://scripts/ui/attention_dot.gd")

static func episode(ep:Dictionary) -> bool:
	return Book.available(ep) and not MetaProgress.yuriko_school.get("read",{}).has(ep.id)

static func unlockable_diary(ep:Dictionary) -> bool:
	return Book.can_unlock_diary(ep)

static func has_unlockable_diary() -> bool:
	return Book.episodes.any(func(ep):return ep.kind!="chapter" and unlockable_diary(ep))

static func replies() -> bool:
	var state:=MetaProgress.yuriko_school
	for id:String in Bonds.GIFTS:
		for index in mini(2,int(state.get("given",{}).get(id,0))):
			var key:="first" if index==0 else "again"
			if not state.get("reply_read",{}).has(id+"/"+key):return true
	return false

static func classic_head() -> bool:
	return Book.classic_head_unread()

static func section(tab:int) -> bool:
	match tab:
		0:return Book.episodes.any(func(ep):return ep.kind=="chapter" and episode(ep)) or Bonds.stories.any(episode) or section(6)
		1:return Book.episodes.any(func(ep):return ep.kind!="chapter" and (episode(ep) or unlockable_diary(ep)))
		3:return classic_head()
		4:return section(6) or replies()
		6:return Book.affinity_stories.any(episode)
	return false

static func section_reason(tab:int) -> String:
	if tab == 3:
		return "已解锁原版头型"
	if tab == 1:
		var has_unread := Book.episodes.any(func(ep):return ep.kind!="chapter" and episode(ep))
		var has_diary := has_unlockable_diary()
		if has_diary and not has_unread:
			return "有可用日常日记解锁的活动"
		if has_diary and has_unread:
			return "有未读或可解锁的日常活动"
	return "有未读内容"

static func mark_entry(entry:Button) -> void:
	var has_head := classic_head()
	var has_unread := section(0) or Book.episodes.any(func(ep):return ep.kind!="chapter" and episode(ep)) or replies()
	var has_diary := has_unlockable_diary()
	var has_story := has_unread or has_diary
	var story_reason := "有未读手记或赠礼回应" if has_unread else "有可用日常日记解锁的日常活动"
	var reason := "已解锁原版头型" if has_head and not has_story else ("已解锁原版头型 · " + story_reason if has_head else story_reason)
	Dot.mark(entry, Book.met() and (has_head or has_story), reason)
