class_name MatchDirector
extends Node

##Decides who wins and when the match is over. The lobby decides: its players' health is the real one, and only it knows every team.
##Defenders win when the clock runs out, when every attacker is eliminated, or when every intruder is down for good: a secretly attacking guard can't
##carry the artifact out alone, so the match ends with the intruders unless one of those guards is a medic who can still bring one back.
##Attackers win when the correct artifact has left the facility.
##Killing every defender wins nothing: the attackers still have to get the artifact out.
##The first result reached is final. Every peer is then told the result and shows it, and after results_seconds the lobby returns everyone to it.

signal match_ended(reason : int, roster : Array) #on every peer. roster: [{id, name, role, team}], see Game._build_roster
signal return_to_lobby #lobby only: the results have been up for results_seconds

enum Reason { TIME_UP, ATTACKERS_ELIMINATED, ARTIFACT_STOLEN }

@export var results_seconds : float = 10.0 #how long the end screen stays up before everyone goes back to the lobby
@export var attacking_guards_win_by_escaping : bool = true #a secretly attacking guard who carries the target artifact into an exit zone wins too. Off: only intruders do

var is_decided : bool = false

var _running : bool = false #lobby only, from begin() on
var _teams : Dictionary = {} #member id -> Team, every member
var _roster : Array = []
var _is_in_play : Callable #(member id) -> bool
var is_intruder : Callable = Callable() #(member id) -> bool. Set by the game. Unset: nobody is, and only the attackers' elimination ends the match
var could_be_revived : Callable = Callable() #(member id) -> bool: this fallen player can still be brought back by an attacking medic. Unset: nobody can


static func winner_of(reason : int) -> int:
	return Team.ATTACKERS if reason == Reason.ARTIFACT_STOLEN else Team.DEFENDERS


static func describe(reason : int) -> String:
	match reason:
		Reason.TIME_UP: return "The shift ended and the attackers never got away."
		Reason.ATTACKERS_ELIMINATED: return "The intruders were eliminated."
		Reason.ARTIFACT_STOLEN: return "The artifact was carried out of the facility."
	return ""


static func are_all_attackers_out(teams : Dictionary, is_in_play : Callable) -> bool:
	var attackers : Array = teams.keys().filter(func(id : int) -> bool: return teams[id] == Team.ATTACKERS)
	return not attackers.is_empty() and not attackers.any(is_in_play)


##Every intruder is out and none of them can be revived any more (see could_be_revived). False when there are no intruders.
static func are_intruders_down(teams : Dictionary, is_intruder : Callable, is_in_play : Callable, could_be_revived : Callable) -> bool:
	if not is_intruder.is_valid():
		return false
	var intruders : Array = teams.keys().filter(is_intruder)
	if intruders.is_empty() or intruders.any(is_in_play):
		return false
	return not could_be_revived.is_valid() or not intruders.any(could_be_revived)


##Whether a player on this team wins by carrying the target artifact out (see ArtifactEscape). Intruders always do.
func can_win_by_escaping(team : int, is_intruder : bool) -> bool:
	return team == Team.ATTACKERS and (is_intruder or attacking_guards_win_by_escaping)


##Lobby only, when the match starts. Nothing can end the match before this.
func begin(teams : Dictionary, roster : Array, is_in_play : Callable) -> void:
	_teams = teams
	_roster = roster
	_is_in_play = is_in_play
	_running = true


##Lobby only, debug: a member's role or team changed, so the end screen lists the new one.
func update_roster(member_id : int, role_name : String, team : int) -> void:
	for entry : Dictionary in _roster:
		if entry["id"] == member_id:
			entry["role"] = role_name
			entry["team"] = team


func on_time_up() -> void:
	_decide(Reason.TIME_UP)


##Lobby only. Call this when the player carrying the correct artifact has exited the facility.
func report_artifact_escaped() -> void:
	_decide(Reason.ARTIFACT_STOLEN)


##Lobby only. Call after a player dies or leaves. Waits for the end of the frame so players who go down together are all counted.
func check_elimination() -> void:
	_check_elimination.call_deferred()


func _check_elimination() -> void:
	if _running and (are_all_attackers_out(_teams, _is_in_play) or are_intruders_down(_teams, is_intruder, _is_in_play, could_be_revived)):
		_decide(Reason.ATTACKERS_ELIMINATED)


func _decide(reason : int) -> void:
	if not _running or is_decided:
		return
	is_decided = true
	Main.output("Match over: %s win (%s)" % [Team.name_of(winner_of(reason)), Reason.find_key(reason)])
	_show_result.rpc(reason, _roster)
	await get_tree().create_timer(results_seconds).timeout
	return_to_lobby.emit()


@rpc("authority", "call_local", "reliable")
func _show_result(reason : int, roster : Array) -> void:
	match_ended.emit(reason, roster)
