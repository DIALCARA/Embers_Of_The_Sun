package com.dialcara.services;

import android.app.Activity;

import androidx.annotation.NonNull;

import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import java.util.concurrent.atomic.AtomicBoolean;

/**
 * AdMob: vídeos con recompensa y publicidad entre niveles, con el consentimiento de Google (UMP)
 * que exige la UE: primero se pregunta (si hace falta) y solo después se cargan anuncios.
 * Señales: ads_ready, ad_rewarded, ad_closed(recompensado), ad_failed(motivo).
 * Los anuncios se precargan: tras mostrar uno se carga el siguiente.
 */
class Ads {
    private final Activity activity;
    private final Billing.Emitter out;
    private String rewardedId = "";
    private String interstitialId = "";
    private RewardedAd rewarded;
    private InterstitialAd interstitial;
    private final AtomicBoolean started = new AtomicBoolean(false);
    private boolean loadingRewarded;
    private boolean loadingInterstitial;
    private ConsentInformation consent;

    Ads(Activity activity, Billing.Emitter out) {
        this.activity = activity;
        this.out = out;
    }

    void init(String rewardedUnit, String interstitialUnit) {
        rewardedId = rewardedUnit;
        interstitialId = interstitialUnit;
        activity.runOnUiThread(() -> {
            consent = UserMessagingPlatform.getConsentInformation(activity);
            consent.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(),
                    () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity, formError -> {
                        if (consent.canRequestAds()) startAds();
                    }),
                    error -> {
                        if (consent.canRequestAds()) startAds();
                    });
            if (consent.canRequestAds()) startAds();
        });
    }

    private void startAds() {
        if (started.getAndSet(true)) return;
        MobileAds.initialize(activity, status -> {
            out.emit("ads_ready");
            loadRewarded();
            loadInterstitial();
        });
    }

    boolean privacyOptionsRequired() {
        return consent != null && consent.getPrivacyOptionsRequirementStatus()
                == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
    }

    void showPrivacyOptions() {
        activity.runOnUiThread(() -> UserMessagingPlatform.showPrivacyOptionsForm(activity, e -> {
        }));
    }

    boolean rewardedReady() {
        return rewarded != null;
    }

    private void loadRewarded() {
        if (loadingRewarded || rewarded != null || rewardedId.isEmpty()) return;
        loadingRewarded = true;
        activity.runOnUiThread(() -> RewardedAd.load(activity, rewardedId, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override
            public void onAdLoaded(@NonNull RewardedAd ad) {
                loadingRewarded = false;
                rewarded = ad;
            }

            @Override
            public void onAdFailedToLoad(@NonNull LoadAdError e) {
                loadingRewarded = false;
            }
        }));
    }

    private void loadInterstitial() {
        if (loadingInterstitial || interstitial != null || interstitialId.isEmpty()) return;
        loadingInterstitial = true;
        activity.runOnUiThread(() -> InterstitialAd.load(activity, interstitialId, new AdRequest.Builder().build(), new InterstitialAdLoadCallback() {
            @Override
            public void onAdLoaded(@NonNull InterstitialAd ad) {
                loadingInterstitial = false;
                interstitial = ad;
            }

            @Override
            public void onAdFailedToLoad(@NonNull LoadAdError e) {
                loadingInterstitial = false;
            }
        }));
    }

    /** Muestra el vídeo. Si se ve entero llega ad_rewarded y después ad_closed(true). */
    void showRewarded() {
        activity.runOnUiThread(() -> {
            RewardedAd ad = rewarded;
            if (ad == null) {
                out.emit("ad_failed", "not_loaded");
                loadRewarded();
                return;
            }
            rewarded = null;
            final boolean[] earned = {false};
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    out.emit("ad_closed", earned[0]);
                    loadRewarded();
                }

                @Override
                public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    out.emit("ad_failed", e.getMessage());
                    loadRewarded();
                }
            });
            ad.show(activity, item -> {
                earned[0] = true;
                out.emit("ad_rewarded");
            });
        });
    }

    /** Publicidad entre niveles: si no hay ninguna cargada, no sale nada. */
    void showInterstitial() {
        activity.runOnUiThread(() -> {
            InterstitialAd ad = interstitial;
            if (ad == null) {
                loadInterstitial();
                return;
            }
            interstitial = null;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    loadInterstitial();
                }

                @Override
                public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    loadInterstitial();
                }
            });
            ad.show(activity);
        });
    }
}
