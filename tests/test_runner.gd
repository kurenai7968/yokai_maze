extends Node

func _ready() -> void:
	print("=== Yokai Maze TD Headless Unit Tests ===")
	App.initialize_if_needed()

	var suites: Array[TestSuiteBase] = [
		TestDataAndConfigSuite.new(self),
		TestBuildAndPickSuite.new(self),
		TestEconomyAndSynthesisSuite.new(self),
		TestCombatAndSnapshotSuite.new(self),
		TestUiAndModalsSuite.new(self),
		TestL10nAndFontsSuite.new(self),
	]

	var total_passed: int = 0
	var total_failed: int = 0
	for suite in suites:
		suite.run()
		total_passed += suite.passed
		total_failed += suite.failed

	print("=== Summary: %d passed, %d failed ===" % [total_passed, total_failed])
	get_tree().quit(0 if total_failed == 0 else 1)
