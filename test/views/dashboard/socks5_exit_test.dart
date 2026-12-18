import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/socks5_exit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

class _Setup extends SetupAction {
  final applied = <SubscriptionChain?>[];
  var fail = false;

  @override
  Future<bool> applyProfile({
    bool silence = false,
    bool force = false,
    Future<void> Function()? preloadInvoke,
  }) async {
    final id = ref.read(currentProfileIdProvider);
    applied.add(ref.read(profileOverridesProvider(id)).subscriptionChain);
    if (fail) throw StateError('apply failed');
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const first = Socks5Exit(server: 'a.test', port: 1080);
  const second = Socks5Exit(
    name: 'Office',
    server: 'b.test',
    port: 4080,
    password: 'hidden',
  );
  const exits = SubscriptionChain(exits: [first, second]);
  late ProviderContainer container;
  late _Setup setup;

  Future<void> pump(
    WidgetTester tester, {
    SubscriptionChain? chain = exits,
    DashboardDensity density = DashboardDensity.mobile,
  }) async {
    final mobile = !density.isDesktop;
    final size = Size(mobile ? 360 : 1200, 900);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profile = Profile.normal(
      url: 'https://example.test',
    ).copyWith(id: 1, overrides: ProfileOverrides(subscriptionChain: chain));
    setup = _Setup();
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(
          () => TestProfiles([
            profile,
            profile.copyWith(id: 2, type: ProfileType.custom),
          ]),
        ),
        setupActionProvider.overrideWith(() => setup),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.listen(currentProfileIdProvider, (_, _) {});
    container.read(currentProfileIdProvider.notifier).value = 1;
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: Center(
            child: DashboardDensityScope(
              density: density,
              scale: 1,
              child: SizedBox(
                width: mobile
                    ? size.width - 32
                    : density.isCompact
                    ? 171
                    : 250,
                height: mobile ? null : DashboardRowHeights(density, 1).control,
                child: const Socks5ExitCard(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SubscriptionChain? saved() =>
      container.read(profilesProvider).first.overrides.subscriptionChain;
  DashboardSwitch toggle(WidgetTester tester) =>
      tester.widget<DashboardSwitch>(find.byType(DashboardSwitch));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'selecting an exit applies only that exit and closes the picker',
    (tester) async {
      await pump(tester);
      expect(toggle(tester).value, isTrue);
      await tap(tester, find.text(first.label));
      expect(
        find.text(currentAppLocalizations.selectSocks5Exit),
        findsOneWidget,
      );
      expect(find.text(second.address), findsOneWidget);
      expect(find.text(second.password), findsNothing);
      await tap(tester, find.text(second.label));
      expect(find.text(first.label), findsNothing);
      expect(find.text(second.label), findsOneWidget);
      expect(saved(), exits.select(1));
      expect(setup.applied.single!.exits, [second.copyWith(name: '')]);
    },
  );

  testWidgets(
    'desktop shortcut remembers the selection without applying when off',
    (tester) async {
      await pump(tester, density: DashboardDensity.compact);
      await tap(tester, find.byType(DashboardSwitch));
      expect(toggle(tester).value, isFalse);
      expect(setup.applied, [null]);
      await tap(tester, find.text(first.label));
      await tap(tester, find.text(second.label));
      expect(saved()!.selected, second);
      expect(toggle(tester).value, isFalse);
      expect(setup.applied, [null]);
      await tap(tester, find.byType(DashboardSwitch));
      expect(setup.applied, hasLength(2));
      expect(setup.applied.last!.active!.address, second.address);
    },
  );

  testWidgets('add two exits and switch without leaving the dashboard', (
    tester,
  ) async {
    await pump(tester, chain: null, density: DashboardDensity.standard);
    final l = currentAppLocalizations;
    await tap(tester, find.text(l.addSocks5Exit));
    final server = find.descendant(
      of: find.widgetWithText(FormRow, l.server),
      matching: find.byType(EditableText),
    );
    await tester.enterText(server, first.server);
    await tap(tester, find.text(l.save));
    expect(saved()!.active, first);
    expect(toggle(tester).value, isTrue);
    expect(setup.applied.single!.active, first);
    await tap(tester, find.text(first.label));
    await tap(tester, find.byTooltip(l.addSocks5Exit));
    await tester.enterText(server, 'extra.test');
    await tap(tester, find.text(l.save));
    expect(saved()!.exits, hasLength(2));
    expect(setup.applied.single!.active, first);
    await tap(tester, find.text('extra.test:1080'));
    expect(setup.applied.last!.active!.server, 'extra.test');
    expect(saved()!.selectedIndex, 1);
  });

  testWidgets('a stale sheet cannot edit a different or custom profile', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text(first.label));
    container.read(currentProfileIdProvider.notifier).value = 2;
    await tester.pump();
    await tap(tester, find.text(second.label));
    expect(toggle(tester).onChanged, isNull);
    expect(saved(), exits);
    expect(setup.applied, isEmpty);
    container.read(currentProfileIdProvider.notifier).value = null;
    await tester.pumpAndSettle();
    expect(toggle(tester).onChanged, isNull);
    expect(
      find.text(currentAppLocalizations.socks5ExitProfileRequired),
      findsOneWidget,
    );
  });

  testWidgets('an apply exception does not lock the switch', (tester) async {
    await pump(tester);
    setup.fail = true;
    await tap(tester, find.byType(DashboardSwitch));
    expect(tester.takeException(), isNull);
    setup.fail = false;
    await tap(tester, find.byType(DashboardSwitch));
    expect(setup.applied, hasLength(2));
    expect(setup.applied.last!.active, first);
  });
}
