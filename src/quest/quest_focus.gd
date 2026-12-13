## The quest window's focus hint (decomp/spec/quests.md 8): the server names the quest the window's In Progress tab
## opens on, in quest-ex record [constant RECORD] under key [constant KEY]. The client reads it
## (CUIQuestList's sub_142364E70, 0x142364E70 in the 2026-12-09 build, the exe's only read of record 1099) and asks
## the server to clear it once the player picks a different row, so a hint points somewhere only until it is used.
## Which quest the server names is its own business: nothing in the client ever writes the record (the string "qid"
## has one xref, that read), so there is no rule to copy. The clone names the quest it just started and clears the
## hint when that quest leaves the started state; known-differences.md says so, since CW's server may differ.
class_name QuestFocus
extends RefCounted

const RECORD: int = 1099
const KEY: String = "qid"


## The quest [param records] point the window at, 0 for none.
static func get_quest(records: QuestRecords) -> int:
	var text: String = str(records.ex.get(RECORD, ""))
	if text.is_empty():
		return 0
	return maxi(int(QuestRecords.parse_ex(text).get(KEY, 0)), 0)


## The record text naming [param quest_id] (0: the empty record, which points nowhere).
static func to_record(quest_id: int) -> String:
	return "" if quest_id <= 0 else QuestRecords.format_ex({ KEY: str(quest_id) })
