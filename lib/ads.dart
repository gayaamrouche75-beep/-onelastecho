import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Consentement RGPD (Google UMP) + initialisation d'AdMob.
/// Le formulaire s'affiche seulement si tu l'as créé dans AdMob →
/// Confidentialité et messagerie.
class ConsentManager {
  static Future<void> gatherAndInit() async {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        ConsentForm.loadAndShowConsentFormIfRequired((FormError? error) {
          if (!done.isCompleted) done.complete();
        });
      },
      (FormError error) {
        debugPrint('Consent error: ${error.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future.timeout(const Duration(seconds: 30), onTimeout: () {});
    if (await ConsentInformation.instance.canRequestAds()) {
      await MobileAds.instance.initialize();
    }
  }

  static Future<bool> privacyOptionsRequired() async {
    return await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
  }

  static void showPrivacyOptions() {
    ConsentForm.showPrivacyOptionsForm((FormError? error) {});
  }
}

/// Pub vidéo avec récompense (AdMob).
/// En développement (debug/profile) on utilise l'ID de TEST de Google :
/// cliquer sur de vraies pubs de son propre compte peut faire suspendre AdMob.
class RewardedAdManager {
  static const _prodUnitId = 'ca-app-pub-3837895029315427/4434390714';
  static const _testUnitId = 'ca-app-pub-3940256099942544/5224354917';

  static String get _unitId => kReleaseMode ? _prodUnitId : _testUnitId;

  RewardedAd? _ad;
  bool _loading = false;

  bool get isReady => _ad != null;

  Future<void> load() async {
    if (_loading || _ad != null) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds()) return;
    } catch (_) {
      return;
    }
    _loading = true;
    RewardedAd.load(
      adUnitId: _unitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _loading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed to load: $error');
          _loading = false;
        },
      ),
    );
  }

  /// Affiche la pub. Retourne false si elle n'est pas encore prête.
  bool show({required VoidCallback onReward}) {
    final ad = _ad;
    if (ad == null) {
      load();
      return false;
    }
    _ad = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        load();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded ad failed to show: $error');
        ad.dispose();
        load();
      },
    );
    ad.show(onUserEarnedReward: (_, __) => onReward());
    return true;
  }

  void dispose() {
    _ad?.dispose();
    _ad = null;
  }
}
