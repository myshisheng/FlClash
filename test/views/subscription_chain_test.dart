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
  const exit = SubscriptionChain(
    server: 'exit.test',
    port: 1080,
    username: 'user',
    password: 'secret',
  );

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
    expect(saved(), exit);
    expect(find.text('exit.test:1080'), findsOneWidget);
    expect(find.text('secret'), findsNothing);
    await tap(tester, l.socks5Exit);
    expect(saved(), exit.copyWith(enabled: false));
    await tap(tester, l.socks5Exit);
    expect(saved(), exit);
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
    expect(saved(), const SubscriptionChain(server: 'exit.test', port: 1080));
  });

  testWidgets('editing a disabled exit does not enable it, delete clears it', (
    tester,
  ) async {
    await pump(tester, exit.copyWith(enabled: false));
    final l = currentAppLocalizations;
    await tap(tester, l.server);
    await tester.enterText(field(l.server), '::1');
    await tap(tester, l.save);
    expect(saved(), exit.copyWith(enabled: false, server: '::1'));
    await tap(tester, '[::1]:1080');
    await tap(tester, l.delete);
    expect(saved(), isNotNull);
    await tester.tap(find.text(l.delete).last);
    await tester.pumpAndSettle();
    expect(saved(), isNull);
    expect(find.text(l.server), findsNothing);
  });
}
