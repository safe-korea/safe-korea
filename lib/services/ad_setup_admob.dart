import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../widgets/calm_banner_ad.dart';
import 'ad_consent_flow.dart';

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
/// The consent form is never shown while a received alert is recent
/// ([alertActive]) or an emergency page is mounted ([AdQuietZone]); both are
/// checked again right before the form appears.
///
/// Note: the Android SDK's MobileAdsInitProvider still starts with the app
/// process. Without consent this code makes no `initialize()` call and no ad
/// request.
void startAds({required bool Function() alertActive}) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  CalmBannerAd.source = _AdmobBannerSource();
  unawaited(
    _AdmobSetup.run(() => alertActive() || AdQuietZone.active)
        .catchError((Object _) {}),
  );
}

/// Age and content settings for every ad request.
///
/// safeKor has no age gate and its Play target ages include 13–15, so every
/// request is treated as possibly from a teen: `ageRestrictedTreatment.teen`
/// replaces the deprecated `tagForUnderAgeOfConsent`. The app is not
/// child-directed (no under-13 target), so `child` is not used. Ads are
/// limited to rating G because they sit next to emergency preparedness
/// content.
RequestConfiguration adRequestConfiguration() => RequestConfiguration(
  ageRestrictedTreatment: AgeRestrictedTreatment.teen,
  maxAdContentRating: MaxAdContentRating.g,
);

class _AdmobSetup {
  static final ready = Completer<bool>();
  static bool _started = false;

  static Future<void> run(bool Function() emergencyVisible) async {
    if (_started) return;
    _started = true;
    try {
      final allowed = await collectAdConsent(
        _UmpGateway(),
        emergencyVisible: emergencyVisible,
      );
      await _refreshPrivacyOptions();
      if (!allowed) {
        _finish(false);
        return;
      }
      await MobileAds.instance.updateRequestConfiguration(
        adRequestConfiguration(),
      );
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

class _UmpGateway implements ConsentGateway {
  final _info = ConsentInformation.instance;

  @override
  Future<void> requestUpdate() {
    final done = Completer<void>();
    _info.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => done.complete(),
      (FormError _) => done.complete(),
    );
    return done.future;
  }

  @override
  Future<bool> formRequired() async =>
      await _info.isConsentFormAvailable() &&
      await _info.getConsentStatus() == ConsentStatus.required;

  @override
  Future<ConsentFormHandle?> loadForm() {
    final result = Completer<ConsentFormHandle?>();
    ConsentForm.loadConsentForm(
      (form) => result.complete(_UmpForm(form)),
      (FormError _) => result.complete(null),
    );
    return result.future;
  }

  @override
  Future<bool> canRequestAds() => _info.canRequestAds();
}

class _UmpForm implements ConsentFormHandle {
  _UmpForm(this._form);
  final ConsentForm _form;

  @override
  Future<void> show() {
    final dismissed = Completer<void>();
    _form.show((FormError? _) {
      if (!dismissed.isCompleted) dismissed.complete();
    });
    return dismissed.future;
  }

  @override
  void dispose() => unawaited(_form.dispose());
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
