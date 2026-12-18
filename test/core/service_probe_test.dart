import 'dart:convert';

import 'package:fl_clash/common/constant.dart';
import 'package:fl_clash/core/service_probe.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/core_mocks.dart';
import '../helpers/probe_dtos.dart';

void main() {
  late CoreMocks mocks;
  late CoreController controller;

  setUp(() {
    mocks = coreMocks();
    controller = mocks.controller;
  });

  group('ServiceProbeStatus', () {
    test('maps every status the Core can report', () {
      for (final status in ServiceProbeStatus.values) {
        expect(ServiceProbeStatus.byId(status.id), status);
      }
    });

    test('an unknown status reads as a failure rather than throwing', () {
      expect(ServiceProbeStatus.byId('brand-new'), ServiceProbeStatus.failed);
    });
  });

  group('ServiceTarget', () {
    test('ids are unique', () {
      final ids = ServiceTarget.values.map((target) => target.id).toSet();
      expect(ids, hasLength(ServiceTarget.values.length));
    });

    test('resolves an id back to its target', () {
      expect(ServiceTarget.byId('disney-plus'), ServiceTarget.disneyPlus);
      expect(ServiceTarget.byId('nope'), isNull);
    });
  });

  group('orderServiceTargets', () {
    test('an empty order keeps the declared one', () {
      expect(orderServiceTargets(const []), ServiceTarget.values);
    });

    test('drops unknown and repeated ids and appends the missing', () {
      final ordered = orderServiceTargets(const [
        'netflix',
        'retired',
        'google',
        'netflix',
      ]);

      expect(ordered.take(2), [ServiceTarget.netflix, ServiceTarget.google]);
      expect(ordered.skip(2), [
        for (final target in ServiceTarget.values)
          if (target != ServiceTarget.netflix && target != ServiceTarget.google)
            target,
      ]);
    });
  });

  group('ServiceCheck.of', () {
    test('carries the region, address, node and check time across', () {
      final check = ServiceCheck.of(
        const ServiceCheckItem(
          name: 'netflix',
          status: 'originals-only',
          region: 'JP',
          ip: '198.51.100.9',
          delay: 87,
          chains: ['JP-02', 'auto'],
          checkedAt: 1700000000000,
          coreEpoch: 7,
          routeVersion: 42,
        ),
      );

      expect(check.status, ServiceProbeStatus.originalsOnly);
      expect(check.region, 'JP');
      expect(check.ip, '198.51.100.9');
      expect(check.delay, 87);
      expect(check.node, 'JP-02');
      expect(check.chains, ['JP-02', 'auto']);
      expect(check.coreEpoch, 7);
      expect(check.routeVersion, 42);
      expect(
        check.checkedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
    });

    test('drops the placeholders the Core sends for absent values', () {
      final check = ServiceCheck.of(
        const ServiceCheckItem(name: 'google', status: 'failed'),
      );

      expect(check.status, ServiceProbeStatus.failed);
      expect(check.delay, isNull);
      expect(check.region, isNull);
      expect(check.ip, isNull);
      expect(check.node, isNull);
      expect(check.checkedAt, isNull);
    });
  });

  group('checkServices', () {
    test(
      'asks the Core for the named targets and keys the answers back',
      () async {
        late ServiceSweep sent;
        stubCheckServices(mocks.api, (sweep) async {
          sent = sweep;
          return [
            serviceItem('claude', delay: 40, ip: '198.51.100.9'),
            serviceItem('gemini', status: 'unsupported-region'),
          ];
        });

        final checks = await checkServices(
          controller,
          proxyName: 'HK-01',
          targets: const [ServiceTarget.claude, ServiceTarget.gemini],
        );

        expect(sent.proxy, 'HK-01');
        expect(sent.names, ['claude', 'gemini']);
        expect(sent.timeout, probeTimeoutDuration.inMilliseconds);
        expect(
          checks[ServiceTarget.claude]?.status,
          ServiceProbeStatus.available,
        );
        expect(
          checks[ServiceTarget.gemini]?.status,
          ServiceProbeStatus.unsupportedRegion,
        );
        expect(checks[ServiceTarget.claude]?.ip, '198.51.100.9');
        expect(checks[ServiceTarget.gemini]?.ip, isNull);
      },
    );

    test('an empty target list asks for every service', () async {
      late ServiceSweep sent;
      stubCheckServices(mocks.api, (sweep) async {
        sent = sweep;
        return const [];
      });

      await checkServices(controller);

      expect(sent.names, isEmpty);
      expect(sent.proxy, isEmpty);
    });

    test('skips a name this build does not know', () async {
      stubCheckServices(
        mocks.api,
        (_) async => [serviceItem('someday-tv'), serviceItem('spotify')],
      );

      final checks = await checkServices(controller);

      expect(checks.keys, [ServiceTarget.spotify]);
    });
  });

  group('lookupOutboundIp', () {
    const ipPure = 'https://my.ippure.com/v1/info';

    test('only IPPure is queried for a complete answer', () async {
      final sent = <OutboundAsk>[];
      stubOutboundIp(mocks.api, (ask) async {
        sent.add(ask);
        return outboundIpOf(
          url: ipPure,
          body: jsonEncode({
            'ip': '203.0.113.7',
            'countryCode': 'us',
            'country': 'United States',
            'asn': 64500,
            'asOrganization': 'Example',
            'isResidential': true,
            'isBroadcast': false,
            'fraudScore': 27,
          }),
        );
      });

      final (_, info) = await lookupOutboundIp(controller, 'HK-01');

      expect(sent.single.urls, [ipPure]);
      expect(sent.single.proxy, 'HK-01');
      expect(
        sent.single.timeout,
        outboundIpTimeoutDuration.inMilliseconds ~/ 2,
      );
      expect(info?.ip, '203.0.113.7');
      expect(info?.countryCode, 'US');
      expect(info?.country, 'United States');
      final quality = info!.quality!;
      expect(quality.ip, info.ip);
      expect(quality.type, IpType.residential);
      expect(quality.organization, 'Example');
      expect(quality.asn, 64500);
      expect(quality.isBroadcast, isFalse);
      expect(quality.fraudScore, 27);
      expect(quality.reports.single.source, IpQualitySource.ipPure);
    });

    test('keeps an unscored IPv6 address and never guesses its type', () async {
      final fields = <String, Object>{
        'ip': '2001:db8::10',
        'countryCode': 'DE',
        'isResidential': false,
        'isBroadcast': true,
      };
      stubOutboundIp(
        mocks.api,
        (_) async => outboundIpOf(url: ipPure, body: jsonEncode(fields)),
      );
      final (_, hosting) = await lookupOutboundIp(controller, directOutbound);
      expect(hosting!.quality!.type, IpType.hosting);
      expect(hosting.quality!.fraudScore, isNull);
      expect(hosting.quality!.isBroadcast, isTrue);
      fields['fraudScore'] = 101;
      final (_, invalid) = await lookupOutboundIp(controller, directOutbound);
      expect(invalid!.quality!.fraudScore, isNull);
      fields.remove('isResidential');
      final (_, unknown) = await lookupOutboundIp(controller, directOutbound);
      expect(unknown!.ip, '2001:db8::10');
      expect(unknown.quality, isNull);
    });

    test(
      'a failed or malformed primary falls back on the same outbound',
      () async {
        for (final primary in [
          outboundIpOf(error: 'timeout'),
          outboundIpOf(error: 'failed'),
          outboundIpOf(url: ipPure, body: 'not json'),
          outboundIpOf(url: ipPure, body: '{"ip":"bad","countryCode":"DE"}'),
          outboundIpOf(
            url: ipPure,
            body: '{"ip":"192.0.2.2","countryCode":"../"}',
          ),
        ]) {
          final sent = <OutboundAsk>[];
          stubOutboundIp(mocks.api, (ask) async {
            sent.add(ask);
            if (sent.length == 1) return primary;
            return outboundIpOf(
              url: 'https://api.country.is',
              body: jsonEncode({'ip': '198.51.100.4', 'country': 'DE'}),
              version: 5,
              route: 'fallback',
            );
          });

          final (result, info) = await lookupOutboundIp(controller, 'DE-01');
          expect(sent.map((ask) => ask.proxy), ['DE-01', 'DE-01']);
          expect(sent.first.urls, [ipPure]);
          expect(sent.last.urls, isNot(contains(ipPure)));
          expect(sent.last.urls, contains(result.url));
          expect(result.routeVersion, 5);
          expect(result.route, 'fallback');
          expect(info, const IpInfo(ip: '198.51.100.4', countryCode: 'DE'));
        }
      },
    );

    test('gives up on an error, an empty body or an unparseable one', () async {
      final answers = <OutboundIp>[
        outboundIpOf(error: 'timeout'),
        outboundIpOf(url: 'https://api.country.is'),
        outboundIpOf(url: 'https://api.country.is', body: 'garbage'),
        outboundIpOf(url: 'https://unknown.example', body: 'ip=1.2.3.4'),
      ];
      stubOutboundIp(
        mocks.api,
        (ask) async => ask.urls.contains(ipPure)
            ? outboundIpOf(error: 'failed')
            : answers.removeAt(0),
      );

      for (var attempt = 0; attempt < 4; attempt++) {
        final (_, info) = await lookupOutboundIp(controller, 'HK-01');
        expect(info, isNull);
      }
    });
  });
}
