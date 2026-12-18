import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the app looks for the names the Helper is built with', () {
    final names = {
      for (final line in File('services/helper/names.txt').readAsLinesSync())
        line.split('=').first: line.substring(line.indexOf('=') + 1),
    };

    expect(names, {
      'HELPER_SERVICE_NAME': appHelperService,
      'HELPER_PORT_KEY': helperPortKey,
      'HELPER_PORT_VALUE': helperPortValue,
      'HELPER_UNIT_PATH': helperUnitPath,
      'HELPER_SOCKET_PATH': helperSocketPath,
    });
    expect(
      helperServiceKey,
      'SYSTEM\\CurrentControlSet\\Services\\${names['HELPER_SERVICE_NAME']}',
    );
  });

  group('every delivery step reads the names the hook publishes', () {
    final hook = {
      for (final match
          in RegExp(r"^const (\w+) = '([^']*)';$", multiLine: true).allMatches(
            File(
              'plugins/setup/setup_hooks/lib/src/artifact_set.dart',
            ).readAsStringSync(),
          ))
        match[1]!: match[2]!,
    };
    final root = hook['artifactsDir']!;
    final current = hook['currentName']!;
    final manifest = hook['manifestName']!;

    test('the hook publishes the names the app starts', () {
      expect(hook['coreName'], coreFileName);
      expect(hook['helperName'], appHelperService);
      expect(manifest, coreManifestName);
    });

    test('the Windows installer reads the set the hook publishes', () {
      const cmake = 'windows/CMakeLists.txt';
      expect(
        RegExp(
          r'^set\(CORE_ARTIFACTS_DIR "([^"]*)"\)$',
          multiLine: true,
        ).firstMatch(File(cmake).readAsStringSync())?[1],
        '\${CMAKE_CURRENT_SOURCE_DIR}/../$root/\${FLUTTER_TARGET_PLATFORM}',
      );
      const exe = '$appHelperService.exe';
      // Each fragment ends where the name does, so a longer name fails too.
      for (final MapEntry(key: path, value: fragments) in {
        cmake: [
          '\${CORE_ARTIFACTS_DIR}/$current\\"',
          'set(core_manifest_file \\"\\\${core_set_dir}/$manifest\\")',
        ],
        'windows/packaging/exe/inno_setup.iss': [
          '-Name FlClash,$coreFileName,$appHelperService -ErrorAction',
          "ExpandConstant('{app}\\\\$exe')",
        ],
      }.entries) {
        final script = File(path).readAsStringSync();
        for (final fragment in fragments) {
          expect(script, contains(fragment), reason: path);
        }
      }
    });
  });
}
