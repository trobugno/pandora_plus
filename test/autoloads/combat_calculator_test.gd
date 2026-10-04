# GdUnit generated TestSuite
class_name PPCombatCalculatorTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://addons/pandora_plus/autoloads/PPCombatCalculator.gd'

var calculator: Node


func before_test() -> void:
	# Fresh instance NOT added to the tree: _ready() never runs, so the
	# ProjectSettings are not read and the built-in defaults are exercised
	# (same situation as an exported game where the setting was left at default).
	calculator = auto_free(load(__source).new())


func test_crit_damage_base_default_is_percentage() -> void:
	assert_float(calculator.CRIT_DAMAGE_BASE).is_equal(PandoraPlusSettings.COMBAT_SETTING_CRIT_DAMAGE_BASE_VALUE)


func test_critical_damage_with_zero_crit_damage_uses_150_percent() -> void:
	var stats := PPRuntimeStats.new({"crit_damage": 0.0})
	assert_float(calculator.calculate_critical_damage(100.0, stats)).is_equal_approx(150.0, 0.001)


func test_critical_damage_uses_crit_damage_stat() -> void:
	var stats := PPRuntimeStats.new({"crit_damage": 200.0})
	assert_float(calculator.calculate_critical_damage(50.0, stats)).is_equal_approx(100.0, 0.001)


func test_defense_reduction_factor_default_matches_setting() -> void:
	assert_float(calculator.DEFENSE_REDUCTION_FACTOR).is_equal(PandoraPlusSettings.COMBAT_SETTING_DEFENSE_REDUCTION_FACTOR_VALUE)
