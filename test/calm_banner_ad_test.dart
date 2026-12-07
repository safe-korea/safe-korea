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
import 'package:safe_korea/screens/drill_screen.dart';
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
}

class _OneBanner implements BannerAdSource {
  _OneBanner(this.banner);
  final LoadedBanner banner;
  @override
  Future<LoadedBanner?> load(double width) async => banner;
}
