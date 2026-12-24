class_name PPQuestManagerActiveTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

const __source: String = 'res://addons/pandora_plus/managers/quest_manager.gd'


func before_test() -> void:
	PPQuestManager.clear_all()
	# complete_quest() grants rewards to the player's inventory
	PPPlayerManager.clear()
	PPPlayerManager.initialize_new_player("GDUnit Tester")


func after_test() -> void:
	PPQuestManager.clear_all()
	PPPlayerManager.clear()


func _start(quest_id: String) -> void:
	var data := PPQuest.new()
	data.set_quest_id(quest_id)
	data.set_quest_name(quest_id)
	data.set_auto_complete(false)
	data.add_objective(PPQuestObjective.new("obj_" + quest_id, PPObjectiveEntity.ObjectiveType.COLLECT, "Collect", null, 1))
	assert_object(PPQuestManager.start_quest_from_data(data)).is_not_null()


func test_closed_quests_are_not_active() -> void:
	_start("gdunit_q_done")
	_start("gdunit_q_failed")
	assert_bool(PPQuestManager.is_quest_active("gdunit_q_done")).is_true()
	assert_bool(PPQuestManager.is_quest_active("gdunit_q_failed")).is_true()

	assert_bool(PPQuestManager.complete_quest("gdunit_q_done")).is_true()
	assert_bool(PPQuestManager.fail_quest("gdunit_q_failed")).is_true()

	assert_bool(PPQuestManager.is_quest_active("gdunit_q_done")).is_false()
	assert_bool(PPQuestManager.is_quest_completed("gdunit_q_done")).is_true()
	assert_bool(PPQuestManager.is_quest_active("gdunit_q_failed")).is_false()
	assert_bool(PPQuestManager.is_quest_failed("gdunit_q_failed")).is_true()
	# Closed quests are still found by find_quest()
	assert_object(PPQuestManager.find_quest("gdunit_q_done")).is_not_null()
	assert_bool(PPQuestManager.is_quest_active("gdunit_q_never_started")).is_false()
