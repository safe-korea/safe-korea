import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../widgets/calm_banner_ad.dart';

/// AdMob identifiers (public, not secrets). The app ID lives in
/// AndroidManifest.xml.
class AdUnits {
  AdUnits._();
  static const releaseBanner = 'ca-app-pub-6307966376021704/7881358312';

  /// Google's official test banner, used in debug and profile builds.
  static const testBanner = 'ca-app-pub-3940256099942544/6300978111';

  static String get banner => kReleaseMode ? releaseBanner : testBanner;
}

/// Starts consent (UMP) and the ads SDK on Android only. Call after the first
/// frame; it never throws and never blocks the caller.
///
/// [alertActive] is checked before showing the consent form, so the form is
/// not put over an alert response.
void startAds({required bool Function() alertActive}) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  CalmBannerAd.source = _AdmobBannerSource();
  unawaited(_AdmobSetup.run(alertActive).catchError((Object _) {}));
}

class _AdmobSetup {
  static final ready = Completer<bool>();
  static bool _started = false;

  static Future<void> run(bool Function() alertActive) async {
    if (_started) return;
    _started = true;
    try {
      final updated = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => updated.complete(),
        (FormError _) => updated.complete(),
      );
      await updated.future;
      if (!alertActive()) {
        final dismissed = Completer<void>();
        await ConsentForm.loadAndShowConsentFormIfRequired(
          (FormError? _) => dismissed.complete(),
        );
        await dismissed.future;
      }
      await _refreshPrivacyOptions();
      // A previous session's consent still counts if this update failed.
      if (!await ConsentInformation.instance.canRequestAds()) {
        _finish(false);
        return;
      }
      await MobileAds.instance.initialize();
      _finish(true);
    } catch (_) {
      _finish(false);
    }
  }

  static Future<void> _refreshPrivacyOptions() async {
    final status = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    AdPrivacyOptions.required.value =
        status == PrivacyOptionsRequirementStatus.required;
    AdPrivacyOptions.open = () async {
      final done = Completer<void>();
      await ConsentForm.showPrivacyOptionsForm((FormError? _) {
        if (!done.isCompleted) done.complete();
      });
      await done.future;
    };
  }

  static void _finish(bool value) {
    if (!ready.isCompleted) ready.complete(value);
  }
}

class _AdmobBannerSource implements BannerAdSource {
  static const _loadLimit = Duration(seconds: 30);

  @override
  Future<LoadedBanner?> load(double width) async {
    if (!await _AdmobSetup.ready.future) return null;
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
      width.truncate(),
    );
    if (size == null) return null;
    final result = Completer<LoadedBanner?>();
    late final BannerAd ad;
    ad = BannerAd(
      adUnitId: AdUnits.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (!result.isCompleted) {
            result.complete(_AdmobBanner(ad, size));
          }
        },
        onAdFailedToLoad: (failed, _) {
          failed.dispose();
          if (!result.isCompleted) result.complete(null);
        },
      ),
    );
    await ad.load();
    return result.future.timeout(
      _loadLimit,
      onTimeout: () {
        ad.dispose();
        return null;
      },
    );
  }
}

class _AdmobBanner implements LoadedBanner {
  _AdmobBanner(this._ad, this._size);
  final BannerAd _ad;
  final AdSize _size;

  @override
  Size get size => Size(_size.width.toDouble(), _size.height.toDouble());

  @override
  Widget build(BuildContext context) => AdWidget(ad: _ad);

  @override
  void dispose() => _ad.dispose();
}
