class_name Progress
extends RefCounted
## SaveV1: what Midnight Mall keeps between sessions - the mall itself (units,
## escalator, shops and their settings, cash, nights won, the encyclopedia).
## A rush in progress is never saved: closing the app mid-rush abandons that
## night (nothing paid, nothing lost) and the mall is exactly as it was when
## the doors opened (blueprint T06).

const SAVE_VERSION := 1

const DEFAULTS := {
	"settings": {},
	"mall": {
		"started": false, "cash": 0, "night": 0, "last_banked": 0, "next_rush": 1, "escalator": false, "staff": 3,
		"units": [], "unlocked": [], "seen": [], "decorations": [], "best": {}, "shops": [],
	},
}


static func sanitize(d: Dictionary) -> void:
	if typeof(d.get("mall")) != TYPE_DICTIONARY:
		d["mall"] = (DEFAULTS["mall"] as Dictionary).duplicate(true)
	Mall.new(GameData.db(), d["mall"])
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for id in d["mall"]["unlocked"]:
			if not (d["unlocked_content_ids"] as Array).has(id):
				(d["unlocked_content_ids"] as Array).append(id)


static func mall(d: Dictionary) -> Mall:
	return Mall.new(GameData.db(), d["mall"])


## A rush is counted when the doors open; its id makes the end-of-night pay idempotent (T04).
static func begin_rush(d: Dictionary) -> int:
	var id := int(d["mall"]["next_rush"])
	d["mall"]["next_rush"] = id + 1
	return id


static func has_played(d: Dictionary) -> bool:
	return int(d["mall"]["last_banked"]) > 0 or bool(d.get("tutorial_complete", false))
