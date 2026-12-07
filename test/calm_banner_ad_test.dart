import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safe_korea/main.dart';
import 'package:safe_korea/models/alert_guidance.dart';
import 'package:safe_korea/screens/after_arrival_screen.dart';
import 'package:safe_korea/screens/alert_guide_screen.dart';
import 'package:safe_korea/screens/alert_preview_onboarding.dart';
import 'package:safe_korea/screens/civil_alert_screen.dart';
import 'package:safe_korea/screens/data_permissions_screen.dart';
import 'package:safe_korea/screens/drill_screen.dart';
import 'package:safe_korea/screens/offline_hub_screen.dart';
import 'package:safe_korea/screens/shelters_screen.dart';
import 'package:safe_korea/services/ad_consent_flow.dart';
import 'package:safe_korea/screens/family_screen.dart';
import 'package:safe_korea/screens/guidelines_screen.dart';
import 'package:safe_korea/screens/notification_test_screen.dart';
import 'package:safe_korea/screens/saved_shelters_screen.dart';
import 'package:safe_korea/screens/system_civil_alert_settings_screen.dart';
import 'package:safe_korea/services/civil_alert_ingress.dart';
import 'package:safe_korea/services/connection_monitor.dart';
import 'package:safe_korea/services/drill_notifications.dart';
import 'package:safe_korea/services/local_store.dart';
import 'package:safe_korea/services/saved_shelters_controller.dart';
import 'package:safe_korea/theme/app_theme.dart';
import 'package:safe_korea/widgets/calm_banner_ad.dart';

const _adKey = Key('fake-ad');

class FakeBanner implements LoadedBanner {
  bool disposed = false;
  @override
  Size get size => const Size(320, 50);
  @override
  Widget build(BuildContext context) =>
      const ColoredBox(key: _adKey, color: Colors.grey);
  @override
  void dispose() => disposed = true;
}

class FakeSource implements BannerAdSource {
  FakeSource({this.fill = true, this.error = false});
  final bool fill, error;
  int calls = 0;
  @override
  Future<LoadedBanner?> load(double width) async {
    calls++;
    if (error) throw StateError('test ad failure');
    return fill ? FakeBanner() : null;
  }
}

class PlanStore extends LocalStore {
  @override
  Future<FamilyPlan> load() async => const FamilyPlan();
  @override
  Future<List<Map<String, dynamic>>> loadSavedShelters() async => [];
}

CivilAlertNotice official(Duration age) {
  final issued = DateTime.now().subtract(age);
  return CivilAlertNotice(
    id: 'official-${issued.microsecondsSinceEpoch}',
    revision: '1',
    kind: AlertKind.air,
    issuedAt: issued,
    expiresAt: issued.add(CivilAlertNotice.recentWindow),
    agency: '합성 검증 자료',
    area: '합성 테스트 지역',
  );
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<void> mount(
  WidgetTester tester,
  Widget page, {
  bool settle = true,
}) async {
  phone(tester);
  await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: page));
  // Some emergency pages run endless attention animations.
  settle
      ? await tester.pumpAndSettle()
      : await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => CalmBannerAd.source = FakeSource());
  tearDown(CalmBannerAd.resetSource);

  group('banner widget', () {
    testWidgets('shows a loaded ad at its own size', (tester) async {
      await mount(tester, const Scaffold(bottomNavigationBar: CalmBannerAd()));
      expect(find.byKey(_adKey), findsOneWidget);
      expect(tester.getSize(find.byType(CalmBannerAd)).height, 50);
      expect(find.bySemanticsLabel('광고'), findsOneWidget);
    });

    for (final source in [FakeSource(fill: false), FakeSource(error: true)]) {
      testWidgets('takes no space when no ad loads (error ${source.error})', (
        tester,
      ) async {
        CalmBannerAd.source = source;
        await mount(
          tester,
          const Scaffold(bottomNavigationBar: CalmBannerAd()),
        );
        expect(source.calls, 1);
        expect(find.byKey(_adKey), findsNothing);
        expect(tester.getSize(find.byType(CalmBannerAd)).height, 0);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('draws nothing on iOS and never asks for an ad', (
      tester,
    ) async {
      final source = FakeSource();
      CalmBannerAd.source = source;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await mount(
          tester,
          const Scaffold(bottomNavigationBar: CalmBannerAd()),
        );
        expect(source.calls, 0);
        expect(tester.getSize(find.byType(CalmBannerAd)).height, 0);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('disposes the ad when the page closes', (tester) async {
      final banner = FakeBanner();
      CalmBannerAd.source = _OneBanner(banner);
      await mount(tester, const Scaffold(bottomNavigationBar: CalmBannerAd()));
      await tester.pumpWidget(const SizedBox());
      expect(banner.disposed, true);
    });
  });

  group('everyday screens carry the banner', () {
    Future<StreamController<CivilAlertNotice>> boot(WidgetTester tester) async {
      phone(tester);
      final events = StreamController<CivilAlertNotice>.broadcast();
      addTearDown(events.close);
      final monitor = ConnectionMonitor(
        readLink: () async => true,
        changes: const Stream<void>.empty(),
        probe: () async => true,
      );
      addTearDown(monitor.dispose);
      await tester.pumpWidget(
        SafeKoreaApp(officialAlertEvents: events.stream, monitor: monitor),
      );
      await tester.pumpAndSettle();
      return events;
    }

    testWidgets('home, shelters and readiness tabs show it; guidelines not', (
      tester,
    ) async {
      await boot(tester);
      expect(find.byKey(_adKey), findsOneWidget);
      for (final (tab, shown) in [
        ('대피소', true),
        ('행동강령', false),
        ('나의 준비', true),
        ('홈', true),
      ]) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(_adKey),
          shown ? findsOneWidget : findsNothing,
          reason: tab,
        );
      }
    });

    testWidgets('an alert response hides the banner, also after going back', (
      tester,
    ) async {
      final events = await boot(tester);
      expect(find.byKey(_adKey), findsOneWidget);
      events.add(official(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.byType(CivilAlertScreen), findsOneWidget);
      expect(find.byKey(_adKey), findsNothing);
      expect(find.byType(CalmBannerAd), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('공습경보 수신'), findsOneWidget);
      expect(find.byKey(_adKey), findsNothing);
    });

    testWidgets('family plan and saved shelters show it from everyday entry', (
      tester,
    ) async {
      await mount(tester, FamilyScreen(store: PlanStore(), showBanner: true));
      expect(find.byKey(_adKey), findsOneWidget);
      final saved = SavedSheltersController(store: PlanStore());
      addTearDown(saved.dispose);
      await mount(
        tester,
        SavedSheltersScreen(controller: saved, showBanner: true),
      );
      expect(find.byKey(_adKey), findsOneWidget);
    });
  });

  group('emergency screens never carry the banner', () {
    final screens = <String, Widget Function()>{
      'alert response': () => CivilAlertScreen(notice: official(Duration.zero)),
      'drill': () => const DrillScreen(),
      'guidelines': () => const GuidelinesScreen(),
      'after arrival': () => const AfterArrivalScreen(training: true),
      'alert guide': () => const AlertGuideScreen(),
      'notification test': () =>
          NotificationTestScreen(notifications: DrillNotifications()),
      'alert preview onboarding': () => AlertPreviewOnboarding(onDone: () {}),
      'system alert link settings': () =>
          const SystemCivilAlertSettingsScreen(),
      // Opened from drill / alert response: no banner by default.
      'saved shelters from a response': () => SavedSheltersScreen(
        controller: SavedSheltersController(store: PlanStore()),
      ),
      'family plan from offline hub': () => FamilyScreen(store: PlanStore()),
    };
    for (final entry in screens.entries) {
      testWidgets(entry.key, (tester) async {
        await mount(tester, entry.value(), settle: false);
        await tester.pump();
        expect(find.byType(CalmBannerAd), findsNothing);
        expect(find.byKey(_adKey), findsNothing);
      });
    }
  });

  group('real button paths', () {
    // Emergency pages animate forever, so step frames instead of settling.
    Future<void> go(WidgetTester tester, String label) async {
      final target = find.textContaining(label).last;
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    void noBanner() => expect(find.byType(CalmBannerAd), findsNothing);

    // Tests have no SQLite, so the shared saved-shelters controller's load
    // fails and re-notifies while the next page builds. That debug-only
    // assertion is unrelated to ads; ignore just that message here.
    void ignoreSharedLoadNoise() {
      final original = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('called during build')) {
          return;
        }
        original?.call(details);
      };
      addTearDown(() => FlutterError.onError = original);
    }

    testWidgets('drill → readiness → family plan has no banner', (
      tester,
    ) async {
      await mount(tester, const DrillScreen(), settle: false);
      await go(tester, '행동요령 보기');
      await go(tester, '평소에 비상배낭 준비하기');
      expect(find.text('비상배낭 체크리스트'), findsOneWidget);
      await go(tester, '가족 만남 장소');
      expect(find.byType(FamilyScreen), findsOneWidget);
      noBanner();
    });

    testWidgets('drill → saved shelters has no banner', (tester) async {
      ignoreSharedLoadNoise();
      await mount(tester, const DrillScreen(), settle: false);
      await go(tester, '행동요령 보기');
      await go(tester, '저장한 대피소 보기');
      expect(find.byType(SavedSheltersScreen), findsOneWidget);
      noBanner();
    });

    testWidgets('alert response → shelters → saved list has no banner', (
      tester,
    ) async {
      ignoreSharedLoadNoise();
      await mount(
        tester,
        CivilAlertScreen(notice: official(Duration.zero)),
        settle: false,
      );
      await go(tester, '주변 대피소 보기');
      expect(find.byType(SheltersScreen), findsOneWidget);
      await go(tester, '오프라인 목록');
      expect(find.byType(SavedSheltersScreen), findsOneWidget);
      noBanner();
    });

    for (final path in [
      ['저장한 대피소'],
      ['가족 만남 장소'],
      ['비상배낭 체크리스트', '가족 만남 장소'],
    ]) {
      testWidgets('offline hub → ${path.join(' → ')} has no banner', (
        tester,
      ) async {
        await mount(tester, const OfflineHubScreen(), settle: false);
        for (final label in path) {
          await go(tester, label);
        }
        noBanner();
      });
    }

    for (final (tab, button, page) in [
      ('나의 준비', '가족 만남 장소', FamilyScreen),
      ('대피소', '오프라인 목록', SavedSheltersScreen),
    ]) {
      testWidgets('$tab tab passes the ad on to $page', (tester) async {
        ignoreSharedLoadNoise();
        phone(tester);
        final monitor = onlineMonitor();
        addTearDown(monitor.dispose);
        await tester.pumpWidget(SafeKoreaApp(monitor: monitor));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await go(tester, button);
        expect(find.byType(page), findsOneWidget);
        expect(find.byType(CalmBannerAd), findsOneWidget);
        expect(find.byKey(_adKey), findsOneWidget);
      });
    }

    testWidgets('offline hides the banner and coming back reloads it', (
      tester,
    ) async {
      final source = FakeSource();
      CalmBannerAd.source = source;
      phone(tester);
      final monitor = onlineMonitor();
      addTearDown(monitor.dispose);
      await tester.pumpWidget(SafeKoreaApp(monitor: monitor));
      await tester.pumpAndSettle();
      expect(find.byKey(_adKey), findsOneWidget);
      expect(source.calls, 1);
      monitor.value = LinkStatus.offline;
      await tester.pumpAndSettle();
      expect(find.byType(CalmBannerAd), findsNothing);
      monitor.value = LinkStatus.available;
      await tester.pumpAndSettle();
      expect(find.byKey(_adKey), findsOneWidget);
      expect(source.calls, 2);
    });
  });

  group('ad consent form', () {
    testWidgets('emergency pages mark a quiet zone while mounted', (
      tester,
    ) async {
      expect(AdQuietZone.active, false);
      await mount(tester, const DrillScreen(), settle: false);
      expect(AdQuietZone.active, true);
      await tester.pumpWidget(const SizedBox());
      expect(AdQuietZone.active, false);
      await mount(tester, AlertPreviewOnboarding(onDone: () {}), settle: false);
      expect(AdQuietZone.active, true);
      await tester.pumpWidget(const SizedBox());
      expect(AdQuietZone.active, false);
    });

    test('shows the form when required and nothing is on screen', () async {
      final gateway = FakeConsent();
      expect(
        await collectAdConsent(gateway, emergencyVisible: () => false),
        true,
      );
      expect(gateway.log, ['update', 'required?', 'load', 'show', 'ads?']);
    });

    test('skips the form while an emergency page is visible', () async {
      final gateway = FakeConsent(allowed: false);
      expect(
        await collectAdConsent(gateway, emergencyVisible: () => true),
        false,
      );
      expect(gateway.log, ['update', 'ads?']);
    });

    test('drops a form loaded just as an alert opened', () async {
      var alert = false;
      final gateway = FakeConsent(onLoad: () => alert = true);
      await collectAdConsent(gateway, emergencyVisible: () => alert);
      expect(gateway.log, ['update', 'required?', 'load', 'dispose', 'ads?']);
    });

    test('failures never throw and mean no ads', () async {
      final gateway = FakeConsent(fail: true);
      expect(
        await collectAdConsent(gateway, emergencyVisible: () => false),
        false,
      );
    });

    testWidgets('ad privacy button appears only when Google requires it', (
      tester,
    ) async {
      var opened = 0;
      addTearDown(() {
        AdPrivacyOptions.required.value = false;
        AdPrivacyOptions.open = null;
      });
      AdPrivacyOptions.open = () async => opened++;
      await mount(tester, const DataPermissionsScreen());
      expect(find.text('광고 개인정보 설정'), findsNothing);
      AdPrivacyOptions.required.value = true;
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('광고 개인정보 설정'));
      await tester.tap(find.text('광고 개인정보 설정'));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });
  });
}

ConnectionMonitor onlineMonitor() => ConnectionMonitor(
  readLink: () async => true,
  changes: const Stream<void>.empty(),
  probe: () async => true,
);

class FakeConsent implements ConsentGateway {
  FakeConsent({this.allowed = true, this.fail = false, this.onLoad});
  final bool allowed, fail;
  final void Function()? onLoad;
  final log = <String>[];

  void _step(String name) {
    log.add(name);
    if (fail) throw StateError('test consent failure');
  }

  @override
  Future<void> requestUpdate() async => _step('update');
  @override
  Future<bool> formRequired() async {
    _step('required?');
    return true;
  }

  @override
  Future<ConsentFormHandle?> loadForm() async {
    _step('load');
    onLoad?.call();
    return _FakeForm(log);
  }

  @override
  Future<bool> canRequestAds() async {
    _step('ads?');
    return allowed;
  }
}

class _FakeForm implements ConsentFormHandle {
  _FakeForm(this.log);
  final List<String> log;
  @override
  Future<void> show() async => log.add('show');
  @override
  void dispose() => log.add('dispose');
}

class _OneBanner implements BannerAdSource {
  _OneBanner(this.banner);
  final LoadedBanner banner;
  @override
  Future<LoadedBanner?> load(double width) async => banner;
}
