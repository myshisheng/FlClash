import 'dart:convert';

import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

void main() {
  const first = Socks5Exit(
    server: 'first.test',
    port: 1080,
    username: 'proxy-user',
    password: 'proxy-secret',
  );
  const second = Socks5Exit(name: 'Second', server: '2001:db8::1', port: 8888);
  const third = Socks5Exit(server: 'third.test', port: 1234);

  test('old subscriptions merge once and keep the current exit and switch', () {
    const config = Config(currentProfileId: 2, themeProps: ThemeProps());
    const a = SubscriptionChain(exits: [first, second]);
    const b = SubscriptionChain(exits: [second, third], selectedIndex: 1);
    final profiles = [
      Profile.normal().copyWith(
        id: 1,
        overrides: const ProfileOverrides(subscriptionChain: a),
      ),
      Profile.normal().copyWith(
        id: 2,
        overrides: const ProfileOverrides(subscriptionChain: b),
      ),
    ];
    final migrated = migrateProfileExits(config, profiles);
    final saved = migrated.config.subscriptionChain;
    expect(saved.exits, [first, second, third]);
    expect(saved.active, third);
    expect(migrated.profiles.map((p) => p.overrides.subscriptionChain), [
      null,
      null,
    ]);
    expect(
      migrateProfileExits(migrated.config, profiles).config,
      migrated.config,
    );
    expect(
      migrateProfileExits(
        config.copyWith(currentProfileId: 3),
        profiles,
      ).config.subscriptionChain.active,
      isNull,
    );
    expect(
      migrateProfileExits(
        migrated.config.copyWith(
          subscriptionChain: saved.copyWith(enabled: false),
        ),
        profiles,
      ).config.subscriptionChain.active,
      isNull,
    );
  });

  test('a saved single exit migrates without losing credentials or switch', () {
    expect(ProfileOverrides.fromJson({}).subscriptionChain, isNull);
    for (final enabled in [true, false]) {
      final overrides = ProfileOverrides.fromJson({
        'subscription-chain': {...first.endpoint, 'enabled': enabled},
      });
      final migrated = SubscriptionChain(exits: [first], enabled: enabled);
      expect(overrides.subscriptionChain, migrated);
      final stored = jsonDecode(jsonEncode(overrides)) as Map<String, dynamic>;
      expect(stored['subscription-chain'], isNot(contains('server')));
      expect(ProfileOverrides.fromJson(stored).subscriptionChain, migrated);
      expect(overrides.toString(), isNot(contains(first.password)));
    }
    expect(SubscriptionChain.fromJson(first.endpoint).active, first);
  });

  test('labels fall back to the address and diagnostics hide credentials', () {
    expect(first.label, 'first.test:1080');
    expect(second.label, 'Second');
    expect(second.address, '[2001:db8::1]:8888');
    expect(second.copyWith(name: '').label, second.address);
    expect(first.toString(), isNot(contains(first.username)));
    expect(first.toString(), isNot(contains(first.password)));
  });

  test('adding, selecting and editing preserve the explicit switch', () {
    final chain = const SubscriptionChain(
      enabled: false,
    ).add(first).add(second);
    expect(chain.active, first);
    final off = chain.copyWith(enabled: false).select(1).add(third);
    expect(off.selected, second);
    expect(off.active, isNull);
    final edited = off.replace(1, first);
    expect(edited.active, isNull);
    expect(edited.selectedIndex, 1);
    expect(edited.copyWith(enabled: true).active, first);
    expect(chain.exits, [first, second]);
  });

  test('removing another exit tracks the selection, removing it turns off', () {
    const chain = SubscriptionChain(
      exits: [first, second, third],
      selectedIndex: 1,
    );
    expect(chain.remove(2)!.active, second);
    final shifted = chain.remove(0)!;
    expect(shifted.selectedIndex, 0);
    expect(shifted.active, second);
    final remaining = shifted.remove(0)!;
    expect(remaining.selected, third);
    expect(remaining.enabled, isFalse);
    expect(remaining.remove(0), isNull);
  });

  test('an out-of-range selection never activates another exit', () {
    for (final index in [-1, 1]) {
      final chain = SubscriptionChain(
        exits: const [first],
        selectedIndex: index,
      );
      expect(chain.selected, isNull);
      expect(chain.active, isNull);
      expect(chain.select(0).active, first);
    }
  });
}
