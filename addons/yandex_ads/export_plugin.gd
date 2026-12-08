@tool
extends EditorExportPlugin

const PLUGIN_NAME := "YandexAds"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray(["yandex_ads/bin/release/yandex_ads-release.aar"])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray(["com.yandex.android:mobileads:8.7.1"])


func _get_android_dependencies_maven_repos(
	_platform: EditorExportPlatform,
	_debug: bool
) -> PackedStringArray:
	return PackedStringArray(["https://ads.maven.yandex.net/"])


func _get_name() -> String:
	return PLUGIN_NAME
