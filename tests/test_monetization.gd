extends RefCounted

const POLICY_PATH := "user://ad_policy_test.cfg"
const AdPolicyScript = preload("res://scripts/services/ad_policy.gd")
const PurchaseScript = preload("res://scripts/services/purchase_service.gd")
const MockAdScript = preload("res://scripts/services/mock_ad_service.gd")


func run() -> int:
	var failed := 0
	failed += _expect("WHEN level is still training EXPECT no interstitial", _training_levels())
	failed += _expect("WHEN three levels are completed EXPECT interstitial", _third_completion())
	failed += _expect("WHEN rewarded was just shown EXPECT interstitial skipped", _reward_skips_interstitial())
	failed += _expect("WHEN level is retried EXPECT no interstitial", _retry_blocks_interstitial())
	failed += _expect("WHEN gameplay is active EXPECT no interstitial", _gameplay_blocks_interstitial())
	failed += _expect("WHEN ads are removed EXPECT no interstitial", _removed_ads_block_interstitial())
	failed += _expect("WHEN provider is missing EXPECT purchase refused", _purchase_without_provider())
	failed += _expect("WHEN remove-ads is purchased EXPECT ads disabled", _purchase_removes_ads())
	failed += _expect("WHEN rewarded ad is unavailable EXPECT no reward", _unavailable_reward())
	failed += _expect("WHEN policy file is broken EXPECT defaults", _broken_policy())
	_delete_policy()
	return failed


func _training_levels() -> bool:
	var policy = AdPolicyScript.new()
	for _index in 8:
		if policy.evaluate_completion(5) != "none":
			return false
	return true


func _third_completion() -> bool:
	var policy = AdPolicyScript.new()
	var first: String = policy.evaluate_completion(6)
	var second: String = policy.evaluate_completion(6)
	var third: String = policy.evaluate_completion(6)
	return first == "none" and second == "none" and third == "show"


func _reward_skips_interstitial() -> bool:
	var policy = AdPolicyScript.new()
	policy.note_rewarded_shown()
	policy.evaluate_completion(6)
	policy.evaluate_completion(6)
	var skipped: String = policy.evaluate_completion(6)
	var later_first: String = policy.evaluate_completion(6)
	policy.evaluate_completion(6)
	var later_third: String = policy.evaluate_completion(6)
	return skipped == "skip" and later_first == "none" and later_third == "show"


func _retry_blocks_interstitial() -> bool:
	var policy = AdPolicyScript.new()
	policy.completed_since_interstitial = 3
	return not policy.wants_interstitial(6, false, true)


func _gameplay_blocks_interstitial() -> bool:
	var policy = AdPolicyScript.new()
	policy.completed_since_interstitial = 3
	return not policy.wants_interstitial(6, true, false)


func _removed_ads_block_interstitial() -> bool:
	var policy = AdPolicyScript.new()
	policy.ads_removed = true
	return policy.evaluate_completion(9) == "none"


func _purchase_without_provider() -> bool:
	var purchase = PurchaseScript.new()
	var policy = AdPolicyScript.new()
	var bought: bool = purchase.purchase_remove_ads(policy)
	return not purchase.can_purchase(policy) and not bought and not policy.ads_removed


func _purchase_removes_ads() -> bool:
	var purchase = PurchaseScript.new()
	purchase.provider_supports_remove_ads = true
	var policy = AdPolicyScript.new()
	var bought: bool = purchase.purchase_remove_ads(policy)
	var again: bool = purchase.purchase_remove_ads(policy)
	return bought and policy.ads_removed and not again


func _unavailable_reward() -> bool:
	var ads = MockAdScript.new()
	ads.ads_removed = true
	var flag := {"called": false, "success": true}
	ads.show_rewarded("hint", func(success: bool) -> void:
		flag["called"] = true
		flag["success"] = success
	)
	var called: bool = flag["called"]
	var success: bool = flag["success"]
	var interstitial_closed: bool = not ads.is_interstitial_available()
	ads.free()
	return called and not success and interstitial_closed


func _broken_policy() -> bool:
	var file := FileAccess.open(POLICY_PATH, FileAccess.WRITE)
	file.store_string("this is not a config")
	file.close()
	var policy = AdPolicyScript.new()
	policy.ads_removed = true
	policy.completed_since_interstitial = 4
	policy.load_from(POLICY_PATH)
	return (
		not policy.ads_removed
		and policy.completed_since_interstitial == 0
		and not policy.skip_next_interstitial
	)


func _delete_policy() -> void:
	if FileAccess.file_exists(POLICY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(POLICY_PATH))


func _expect(test_name: String, passed: bool) -> int:
	if passed:
		print("PASS %s" % test_name)
		return 0
	push_error("FAIL %s" % test_name)
	return 1
