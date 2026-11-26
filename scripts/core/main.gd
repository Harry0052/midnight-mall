extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "You run a shopping mall that only opens at night, and every customer is a monster.\n\nBefore each night, set the mall up. Drag a shop from the tray onto an empty unit. Tap a shutter to buy the unit. Tap a shop to set its lights, its staff, its level and its door.\n\nEach monster has its own rule, shown in the Monster Book: vampires never go into a bright shop (a sun on the window means bright, a moon means dim); ghosts drift through the wall instead of queueing; ogres duck under a normal door and take longer unless it has a tall door; werewolves hate to wait; mummies take their time. Nobody reaches the upper floor until you build the escalator.\n\nTap OPEN THE DOORS to start the 60-second rush. Customers who wait too long give up; a triangle with ! over a head is the warning. When a HELP bubble appears over a shop, tap it to send a helper: that shop serves twice as fast for a while. You have three helpers a night.\n\nBeat the night's satisfaction target for full rent from every open shop, plus the sales. Miss it and the rent is halved, but you keep everything you built."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var font: FontFile = load("res://assets/fonts/Fredoka-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(font, 500), UI.weight(font, 600), UI.weight(font, 700), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"mall": load("res://scenes/mall.tscn"),
		},
		"first": "home",
		"bg": Pal.MIDNIGHT,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Midnight Mall %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Midnight Mall\nGame design, code, art and sound are original to this project.\n\nFont: Fredoka, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	var mid_rush := App.current != null and App.current.get("rush") != null and not bool(App.current.get("ended"))
	if mid_rush:
		var l := UI.label("The rush is frozen. Leaving now abandons tonight: nothing is paid and nothing is lost.", 15, Pal.INK_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(l)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Leave the rush" if mid_rush else "Save & go home", "ghost", func() -> void:
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("home", {}), "home", "PauseHome")
	return m
