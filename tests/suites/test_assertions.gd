class_name TestSuiteBase
extends RefCounted

var passed: int = 0
var failed: int = 0
var host_node: Node

func _init(p_host_node: Node = null) -> void:
	host_node = p_host_node

func run() -> void:
	pass

func new_scope() -> BattleScope:
	App.initialize_if_needed()
	return App.create_battle_scope()

func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s" % msg)

func assert_eq(actual, expected, msg: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])
