import 'package:fl_clash/manager/app_manager.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    globalState.appEnv = 'stable';
  });

  Future<void> pump(WidgetTester tester, {required bool safeMode}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [safeModeProvider.overrideWithValue(safeMode)],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: AppEnvManager(child: SizedBox(key: Key('child'))),
        ),
      ),
    );
  }

  for (final channel in ['stable', 'pre']) {
    testWidgets('a $channel build carries no banner', (tester) async {
      globalState.appEnv = channel;
      await pump(tester, safeMode: false);

      expect(find.byKey(const Key('child')), findsOneWidget);
      expect(find.byType(Banner), findsNothing);
    });
  }

  testWidgets('development builds still show the debug banner', (tester) async {
    globalState.appEnv = 'dev';
    await pump(tester, safeMode: false);

    expect(tester.widget<Banner>(find.byType(Banner)).message, 'DEBUG');
  });

  for (final channel in ['stable', 'pre', 'dev']) {
    testWidgets('safe mode stays visible on $channel', (tester) async {
      globalState.appEnv = channel;
      await pump(tester, safeMode: true);

      final banner = tester.widget<Banner>(find.byType(Banner));
      expect(banner.message, 'SAFE MODE');
      expect(find.byKey(const Key('child')), findsOneWidget);
    });
  }
}
