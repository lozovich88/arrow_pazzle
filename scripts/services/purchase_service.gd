class_name PurchaseService
extends RefCounted

var provider_supports_remove_ads: bool = false


func can_purchase(policy: AdPolicy) -> bool:
	return provider_supports_remove_ads and not policy.ads_removed


func purchase_remove_ads(policy: AdPolicy) -> bool:
	if not can_purchase(policy):
		return false
	policy.ads_removed = true
	return true
