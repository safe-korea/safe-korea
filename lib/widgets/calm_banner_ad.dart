import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'civil_alert_navigation.dart';

/// A banner that finished loading and can be placed on screen.
abstract class LoadedBanner {
  Size get size;
  Widget build(BuildContext context);
  void dispose();
}

/// Where banners come from. The Android app installs the AdMob source after
/// the first frame; tests install a fake. Until then nothing is shown.
abstract class BannerAdSource {
  /// Returns null when no ad is available (offline, no consent, no fill).
  Future<LoadedBanner?> load(double width);
}

class _NoBanners implements BannerAdSource {
  const _NoBanners();
  @override
  Future<LoadedBanner?> load(double width) async => null;
}

/// Ad privacy choices (UMP). The AdMob setup fills these in when the consent
/// SDK says a privacy options entry point is required.
class AdPrivacyOptions {
  AdPrivacyOptions._();
  static final required = ValueNotifier<bool>(false);
  static Future<void> Function()? open;
}

/// Marks an emergency page (alert response, drill, first-run alert preview,
/// alert guide, after arrival, notification test). While any is mounted the
/// ad consent form is not shown over it. Adds nothing to layout.
class AdQuietZone extends StatefulWidget {
  const AdQuietZone({super.key, required this.child});
  final Widget child;

  static int _mounted = 0;

  /// True while an emergency page is on screen or in the route stack.
  static bool get active => _mounted > 0;

  @override
  State<AdQuietZone> createState() => _AdQuietZoneState();
}

class _AdQuietZoneState extends State<AdQuietZone> {
  @override
  void initState() {
    super.initState();
    AdQuietZone._mounted++;
  }

  @override
  void dispose() {
    AdQuietZone._mounted--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Bottom banner for everyday screens only (home, shelters, readiness,
/// family plan, saved shelters). Never place it on alert response, drill,
/// guideline or full-screen map pages.
///
/// Draws nothing on web and iOS, nothing while no ad has loaded (so an
/// offline or failed load leaves no empty space), and nothing while a
/// received alert is still recent.
class CalmBannerAd extends StatefulWidget {
  const CalmBannerAd({super.key});

  static BannerAdSource source = const _NoBanners();

  /// Restore the default (no ads) source; for tests.
  @visibleForTesting
  static void resetSource() => source = const _NoBanners();

  static bool get platformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  State<CalmBannerAd> createState() => _CalmBannerAdState();
}

class _CalmBannerAdState extends State<CalmBannerAd> {
  LoadedBanner? _banner;
  double? _requestedWidth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!CalmBannerAd.platformSupported) return;
    final width = MediaQuery.sizeOf(context).width;
    if (width <= 0 || width == _requestedWidth) return;
    _requestedWidth = width;
    unawaited(_load(width));
  }

  Future<void> _load(double width) async {
    LoadedBanner? banner;
    try {
      banner = await CalmBannerAd.source.load(width);
    } catch (_) {
      banner = null;
    }
    if (!mounted || width != _requestedWidth) {
      banner?.dispose();
      return;
    }
    final old = _banner;
    setState(() => _banner = banner);
    old?.dispose();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (banner == null || !CalmBannerAd.platformSupported) {
      return const SizedBox.shrink();
    }
    return ValueListenableBuilder(
      valueListenable: CivilAlertNavigation.recentOf(context),
      builder: (context, recent, child) =>
          recent == null ? child! : const SizedBox.shrink(),
      child: Semantics(
        container: true,
        label: '광고',
        child: SizedBox(
          height: banner.size.height,
          child: Center(
            child: SizedBox(
              width: banner.size.width,
              height: banner.size.height,
              child: banner.build(context),
            ),
          ),
        ),
      ),
    );
  }
}
