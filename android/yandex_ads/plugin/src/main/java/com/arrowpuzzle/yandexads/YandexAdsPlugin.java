package com.arrowpuzzle.yandexads;

import android.app.Activity;

import com.yandex.mobile.ads.common.AdError;
import com.yandex.mobile.ads.common.AdRequest;
import com.yandex.mobile.ads.common.AdRequestError;
import com.yandex.mobile.ads.common.ImpressionData;
import com.yandex.mobile.ads.common.YandexAds;
import com.yandex.mobile.ads.interstitial.InterstitialAd;
import com.yandex.mobile.ads.interstitial.InterstitialAdEventListener;
import com.yandex.mobile.ads.interstitial.InterstitialAdLoadListener;
import com.yandex.mobile.ads.interstitial.InterstitialAdLoader;
import com.yandex.mobile.ads.rewarded.Reward;
import com.yandex.mobile.ads.rewarded.RewardedAd;
import com.yandex.mobile.ads.rewarded.RewardedAdEventListener;
import com.yandex.mobile.ads.rewarded.RewardedAdLoadListener;
import com.yandex.mobile.ads.rewarded.RewardedAdLoader;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

public class YandexAdsPlugin extends GodotPlugin {

	private String interstitialUnit = "demo-interstitial-yandex";
	private String rewardedUnit = "demo-rewarded-yandex";
	private boolean startRequested = false;
	private boolean started = false;
	private InterstitialAdLoader interstitialLoader;
	private RewardedAdLoader rewardedLoader;
	private InterstitialAd interstitialAd;
	private RewardedAd rewardedAd;
	private boolean interstitialLoading = false;
	private boolean rewardedLoading = false;
	private boolean rewardEarned = false;
	private boolean rewardFinished = false;

	public YandexAdsPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "YandexAds";
	}

	@Override
	public Set<SignalInfo> getPluginSignals() {
		return new HashSet<>(Arrays.asList(
			new SignalInfo("interstitial_loaded"),
			new SignalInfo("interstitial_load_failed", String.class),
			new SignalInfo("interstitial_closed"),
			new SignalInfo("rewarded_loaded"),
			new SignalInfo("rewarded_load_failed", String.class),
			new SignalInfo("rewarded_closed", Boolean.class)
		));
	}

	@Override
	public void onGodotSetupCompleted() {
		runOnHostThread(this::startIfNeeded);
	}

	@UsedByGodot
	public void initialize(String interstitialUnitId, String rewardedUnitId) {
		interstitialUnit = interstitialUnitId;
		rewardedUnit = rewardedUnitId;
		startRequested = true;
		runOnHostThread(this::startIfNeeded);
	}

	@UsedByGodot
	public void loadInterstitial() {
		runOnHostThread(this::loadInterstitialAd);
	}

	@UsedByGodot
	public void loadRewarded() {
		runOnHostThread(this::loadRewardedAd);
	}

	@UsedByGodot
	public void showInterstitial() {
		runOnHostThread(this::showInterstitialAd);
	}

	@UsedByGodot
	public void showRewarded() {
		runOnHostThread(this::showRewardedAd);
	}

	private void startIfNeeded() {
		if (!startRequested || started) {
			return;
		}
		Activity activity = getActivity();
		if (activity == null) {
			return;
		}
		started = true;
		YandexAds.initialize(activity, () -> {
			Activity host = getActivity();
			if (host == null) {
				started = false;
				return;
			}
			interstitialLoader = new InterstitialAdLoader(host);
			rewardedLoader = new RewardedAdLoader(host);
			loadInterstitialAd();
			loadRewardedAd();
		});
	}

	private void loadInterstitialAd() {
		if (interstitialLoading || interstitialAd != null || interstitialLoader == null) {
			return;
		}
		interstitialLoading = true;
		interstitialLoader.loadAd(
			new AdRequest.Builder(interstitialUnit).build(),
			new InterstitialAdLoadListener() {
				@Override
				public void onAdLoaded(InterstitialAd ad) {
					interstitialLoading = false;
					releaseInterstitial();
					interstitialAd = ad;
					emitSignal("interstitial_loaded");
				}

				@Override
				public void onAdFailedToLoad(AdRequestError error) {
					interstitialLoading = false;
					emitSignal("interstitial_load_failed", error.getDescription());
				}
			}
		);
	}

	private void loadRewardedAd() {
		if (rewardedLoading || rewardedAd != null || rewardedLoader == null) {
			return;
		}
		rewardedLoading = true;
		rewardedLoader.loadAd(
			new AdRequest.Builder(rewardedUnit).build(),
			new RewardedAdLoadListener() {
				@Override
				public void onAdLoaded(RewardedAd ad) {
					rewardedLoading = false;
					releaseRewarded();
					rewardedAd = ad;
					emitSignal("rewarded_loaded");
				}

				@Override
				public void onAdFailedToLoad(AdRequestError error) {
					rewardedLoading = false;
					emitSignal("rewarded_load_failed", error.getDescription());
				}
			}
		);
	}

	private void showInterstitialAd() {
		Activity activity = getActivity();
		if (activity == null || interstitialAd == null) {
			emitSignal("interstitial_closed");
			return;
		}
		interstitialAd.setAdEventListener(new InterstitialAdEventListener() {
			@Override
			public void onAdShown() {
			}

			@Override
			public void onAdFailedToShow(AdError adError) {
				releaseInterstitial();
				emitSignal("interstitial_closed");
				loadInterstitialAd();
			}

			@Override
			public void onAdDismissed() {
				releaseInterstitial();
				emitSignal("interstitial_closed");
				loadInterstitialAd();
			}

			@Override
			public void onAdClicked() {
			}

			@Override
			public void onAdImpression(ImpressionData impressionData) {
			}
		});
		interstitialAd.show(activity);
	}

	private void showRewardedAd() {
		Activity activity = getActivity();
		if (activity == null || rewardedAd == null) {
			finishRewarded(false);
			return;
		}
		rewardEarned = false;
		rewardFinished = false;
		rewardedAd.setAdEventListener(new RewardedAdEventListener() {
			@Override
			public void onAdShown() {
			}

			@Override
			public void onAdFailedToShow(AdError adError) {
				finishRewarded(false);
			}

			@Override
			public void onAdDismissed() {
				finishRewarded(rewardEarned);
			}

			@Override
			public void onAdClicked() {
			}

			@Override
			public void onAdImpression(ImpressionData impressionData) {
			}

			@Override
			public void onRewarded(Reward reward) {
				rewardEarned = true;
			}
		});
		rewardedAd.show(activity);
	}

	private void finishRewarded(boolean success) {
		if (rewardFinished) {
			return;
		}
		rewardFinished = true;
		releaseRewarded();
		emitSignal("rewarded_closed", success);
		loadRewardedAd();
	}

	private void releaseInterstitial() {
		if (interstitialAd == null) {
			return;
		}
		interstitialAd.setAdEventListener(null);
		interstitialAd = null;
	}

	private void releaseRewarded() {
		if (rewardedAd == null) {
			return;
		}
		rewardedAd.setAdEventListener(null);
		rewardedAd = null;
	}
}
