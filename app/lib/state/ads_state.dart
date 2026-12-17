import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/config.dart';

class AdsState extends ChangeNotifier {
  RewardedAd? _ad;
  bool loading = false;
  bool get ready => _ad != null;

  void load() {
    if (_ad != null || loading) return;
    loading = true;
    notifyListeners();
    RewardedAd.load(
      adUnitId: AppConfig.rewardedAdUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          loading = false;
          notifyListeners();
        },
        onAdFailedToLoad: (_) {
          loading = false;
          notifyListeners();
          Future.delayed(const Duration(seconds: 30), load);
        },
      ),
    );
  }

  /// يرجع true إذا أكمل المستخدم المشاهدة. المكافأة الفعلية تنضاف من السيرفر فقط.
  Future<bool> show(String userId) {
    final ad = _ad;
    final done = Completer<bool>();
    if (ad == null) {
      done.complete(false);
      return done.future;
    }
    _ad = null;
    notifyListeners();
    var earned = false;
    ad.setServerSideOptions(ServerSideVerificationOptions(userId: userId));
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!done.isCompleted) done.complete(earned);
        load();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        if (!done.isCompleted) done.complete(false);
        load();
      },
    );
    ad.show(onUserEarnedReward: (_, __) => earned = true);
    return done.future;
  }
}
