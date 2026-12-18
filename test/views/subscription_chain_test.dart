import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/profiles/extend/subscription_chain.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  const exit = Socks5Exit(
    server: 'exit.test',
    port: 1080,
    username: 'user',
    password: 'secret',
  );
  const first = SubscriptionChain(exits: [exit]);
  const second = Socks5Exit(name: 'Work', server: 'work.test', port: 1081);

  Future<void> pump(WidgetTester tester, [SubscriptionChain? chain]) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profile = Profile.normal(
      url: 'https://example.com',
    ).copyWith(id: 1, overrides: ProfileOverrides(subscriptionChain: chain));
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(() => TestProfiles([profile])),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(viewSizeProvider.notifier).value = tester.view.physicalSize;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          child: ProfileIdProvider(
            profileId: 1,
            child: CustomScrollView(slivers: [SubscriptionChainContent()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SubscriptionChain? saved() =>
      container.read(profilesProvider).single.overrides.subscriptionChain;

  Finder field(String title) => find.descendant(
    of: find.widgetWithText(FormRow, title),
    matching: find.byType(EditableText),
  );

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> edit(WidgetTester tester, {int index = 0}) async {
    await tester.tap(find.byTooltip(currentAppLocalizations.edit).at(index));
    await tester.pumpAndSettle();
  }

  List<bool> selections(WidgetTester tester) => [
    for (final check in tester.widgetList<SelectionCheck>(
      find.byType(SelectionCheck),
    ))
      check.visible,
  ];

  testWidgets('first toggle sets one exit, disabling retains the credentials', (
    tester,
  ) async {
    await pump(tester);
    final l = currentAppLocalizations;
    await tap(tester, l.socks5Exit);
    expect(saved(), isNull);
    await tester.enterText(field(l.server), ' exit.test ');
    await tester.enterText(field(l.port), '1080');
    await tester.enterText(field(l.username), 'user');
    await tester.enterText(field(l.password), 'secret');
    expect(tester.widget<EditableText>(field(l.password)).obscureText, isTrue);
    await tap(tester, l.save);
    expect(saved(), first);
    expect(selections(tester), [true]);
    expect(find.text('exit.test:1080'), findsOneWidget);
    expect(find.text('secret'), findsNothing);
    await tap(tester, l.socks5Exit);
    expect(saved(), first.copyWith(enabled: false));
    await tap(tester, l.socks5Exit);
    expect(saved(), first);
  });

  testWidgets('adding a named exit keeps the selection, even when disabled', (
    tester,
  ) async {
    final disabled = first.copyWith(enabled: false);
    await pump(tester, disabled);
    final l = currentAppLocalizations;
    await tester.tap(find.byTooltip(l.addSocks5Exit));
    await tester.pumpAndSettle();
    await tester.enterText(field(l.name), ' Work ');
    await tester.enterText(field(l.server), 'work.test');
    await tester.enterText(field(l.port), '1081');
    await tap(tester, l.save);
    expect(saved(), disabled.add(second));
    expect(find.text(second.address), findsOneWidget);
    expect(selections(tester), [true, false]);
    await tap(tester, second.name);
    expect(saved()!.selected, second);
    expect(saved()!.active, isNull);
    expect(selections(tester), [false, true]);
    await tap(tester, l.socks5Exit);
    expect(saved()!.active, second);
    await tap(tester, exit.address);
    expect(saved()!.active, exit);
    expect(selections(tester), [true, false]);
    expect(find.text('secret'), findsNothing);
  });

  testWidgets('editing a different exit does not switch to it', (tester) async {
    await pump(tester, first.add(second));
    final l = currentAppLocalizations;
    await edit(tester, index: 1);
    expect(tester.widget<EditableText>(field(l.name)).controller.text, 'Work');
    await tester.enterText(field(l.name), 'Travel');
    await tap(tester, l.save);
    expect(saved()!.exits, [exit, second.copyWith(name: 'Travel')]);
    expect(saved()!.active, exit);
    expect(selections(tester), [true, false]);
  });

  testWidgets('an invalid selection must be fixed before enabling the exit', (
    tester,
  ) async {
    await pump(tester, first.copyWith(selectedIndex: 9, enabled: false));
    expect(selections(tester), [false]);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    await tap(tester, exit.address);
    expect(saved()!.selected, exit);
    expect(saved()!.enabled, isFalse);
    await tap(tester, currentAppLocalizations.socks5Exit);
    expect(saved()!.active, exit);
  });

  testWidgets('the quick picker delegates changes and closes on selection', (
    tester,
  ) async {
    final initial = first.add(second).copyWith(enabled: false);
    await pump(tester, initial);
    final changes = <SubscriptionChain?>[];
    final navigator = Navigator.of(
      tester.element(find.byType(SubscriptionChainContent)),
    );
    final closed = navigator.push<void>(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => ProfileIdProvider(
          profileId: 1,
          child: CustomScrollView(
            slivers: [SubscriptionChainContent(onChanged: changes.add)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);
    await tap(tester, second.name);
    expect(changes, [initial.select(1)]);
    expect(saved(), initial);
    expect(find.byType(Switch), findsOneWidget);
    await closed;
  });

  testWidgets('deleting the active exit leaves remaining exits disabled', (
    tester,
  ) async {
    await pump(tester, first.add(second).select(1));
    final l = currentAppLocalizations;
    await edit(tester, index: 1);
    await tap(tester, l.delete);
    expect(saved()!.active, second);
    await tester.tap(find.text(l.delete).last);
    await tester.pumpAndSettle();
    expect(saved(), first.copyWith(enabled: false));
    expect(selections(tester), [true]);
    expect(find.text(second.name), findsNothing);
  });

  testWidgets('rejects invalid endpoints and unencodable SOCKS5 credentials', (
    tester,
  ) async {
    await pump(tester);
    final l = currentAppLocalizations;
    await tap(tester, l.socks5Exit);
    await tester.enterText(field(l.server), 'socks5://exit.test');
    await tap(tester, l.save);
    expect(find.text(l.invalidHostContent), findsOneWidget);
    await tester.enterText(field(l.server), 'exit.test');
    await tester.enterText(field(l.port), '65536');
    await tap(tester, l.save);
    expect(find.text(l.numberRangeTip(l.port, 1, 65535)), findsOneWidget);
    await tester.enterText(field(l.port), '1080');
    await tester.enterText(field(l.password), 'secret');
    await tap(tester, l.save);
    expect(find.text(l.emptyTip(l.username)), findsOneWidget);
    await tester.enterText(field(l.username), 'é' * 128);
    await tap(tester, l.save);
    expect(find.text(l.socks5AuthLength), findsOneWidget);
    expect(saved(), isNull);
    await tester.enterText(field(l.username), '');
    await tester.enterText(field(l.password), '');
    await tap(tester, l.save);
    expect(saved()!.active, const Socks5Exit(server: 'exit.test', port: 1080));
  });

  testWidgets('editing a disabled exit does not enable it, delete clears it', (
    tester,
  ) async {
    await pump(tester, first.copyWith(enabled: false));
    final l = currentAppLocalizations;
    await edit(tester);
    await tester.enterText(field(l.server), '::1');
    await tap(tester, l.save);
    expect(saved()!.selected, exit.copyWith(server: '::1'));
    expect(saved()!.enabled, isFalse);
    expect(find.text('[::1]:1080'), findsOneWidget);
    await edit(tester);
    await tap(tester, l.delete);
    expect(saved(), isNotNull);
    await tester.tap(find.text(l.delete).last);
    await tester.pumpAndSettle();
    expect(saved(), isNull);
    expect(find.text(l.server), findsNothing);
  });
}
