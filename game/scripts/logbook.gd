extends RefCounted

const Duel := preload("res://scripts/duel.gd")
const Explorer := preload("res://scripts/explorer.gd")
const FlightSettings := preload("res://scripts/flight_settings.gd")
const PATH := "user://canopy.cfg"
const SWITCHES := ["muted","music","tracking","fullscreen","assist"]
const CHOICES := ["challenge","quality","swing_view"]
const TOTALS := ["knockouts","matches","wins","best"]
var records: Dictionary[String,float] = {}
var active := false
var save_path := PATH
var muted := false
var music := true
var tracking := true
var swing_view := 0
var sensitivity := 1.
var fullscreen := false
var quality := 0
var species := "raccoon"
var assist := true
var goal := Duel.ROUND_TARGETS.find(Duel.DEFAULT_TARGET)
var tuning := FlightSettings.new()
var bindings := Duel.ArenaKeys.new()
var challenge := 1
var matches := 0
var wins := 0
var best := 0
var knockouts := 0


func _init(practice_settings: ConfigFile = null):
	if practice_settings:
		restore(practice_settings)
		return
	active = (DisplayServer.get_name()!="headless" and Engine.get_write_movie_path().is_empty()
		and not OS.get_cmdline_args().has("--script") and not OS.get_cmdline_user_args().has("--no-save")
		and not OS.get_cmdline_user_args().has("--profile-arena")
		and not OS.get_cmdline_user_args().has("--canyon")
		and not OS.get_cmdline_user_args().has("--sunreach"))
	if not active:
		return
	var config := ConfigFile.new()
	if config.load(save_path)==OK:
		restore(config)


func restore(config: ConfigFile):
	var saved_species: Variant = config.get_value("options","species",species)
	if saved_species is String and saved_species in Explorer.MODELS:
		species = saved_species
	for key in SWITCHES:
		var value: Variant = config.get_value("options",key,get(key))
		if value is bool:
			set(key,value)
	var speed: Variant = config.get_value("options","sensitivity",sensitivity)
	if (speed is int or speed is float) and is_finite(float(speed)):
		sensitivity = clampf(float(speed),.5,2.)
	for key in CHOICES:
		var value: Variant = config.get_value("options",key,get(key))
		if value is int:
			set(key,clampi(value,0,2))
	if config.has_section_key("options","round_target"):
		var target: Variant = config.get_value("options","round_target")
		if target is int and target in Duel.ROUND_TARGETS:
			goal = Duel.ROUND_TARGETS.find(target)
	else:
		var old: Variant = config.get_value("options","goal",-1)
		if old is int and old in [0,1,2]:
			goal = Duel.ROUND_TARGETS.find([100,10,0][old])
	tuning.restore(config)
	bindings.restore(config)
	for key in TOTALS:
		var value: Variant = config.get_value("arena",key,get(key))
		if value is int:
			set(key,clampi(value,0,2147483647))
	wins = mini(wins,matches)
	records.clear()
	if config.has_section("time_trial"):
		for arena in config.get_section_keys("time_trial"):
			var seconds: Variant = config.get_value("time_trial",arena)
			if (seconds is float or seconds is int) and is_finite(seconds) and seconds>.0:
				records[arena] = seconds
	best = mini(best,knockouts)


func snapshot() -> ConfigFile:
	var config := ConfigFile.new()
	for key in SWITCHES+CHOICES+["sensitivity","species"]:
		config.set_value("options",key,get(key))
	config.set_value("options","round_target",Duel.ROUND_TARGETS[goal])
	config.set_value("bindings","version",2)
	for action in bindings.keys:
		config.set_value("bindings",action,bindings.keys[action])
	for action in bindings.pad:
		config.set_value("gamepad",action,bindings.pad[action])
	for key in FlightSettings.KNOBS:
		config.set_value("movement",key,tuning.get(key))
	for key in TOTALS:
		config.set_value("arena",key,get(key))
	for arena in records:
		config.set_value("time_trial",arena,records[arena])
	return config


func finish_trial(arena: String, seconds: float):
	if seconds<records.get(arena,INF):
		records[arena] = seconds
		save()


func finish(won: bool):
	matches += 1
	wins += int(won)
	save()


func save():
	if not active:
		return
	var temp := save_path+".tmp"
	if snapshot().save(temp)!=OK or DirAccess.rename_absolute(temp,save_path)!=OK:
		push_warning("Arena preferences could not be saved.")
