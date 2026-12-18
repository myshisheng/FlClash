import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../tool/package.dart' as package;
import '../../tool/src/package/context.dart';
import '../../tool/src/package/manifest.dart';
import '../../tool/src/package/steps.dart';
import '../../tool/src/package/version.dart';
import '../../tool/src/package/windows.dart';

PackageContext _context(
  ReleaseOs os, {
  ReleaseArch arch = ReleaseArch.amd64,
  String output = 'dist',
}) {
  return PackageContext(
    root: Directory.current.path,
    os: os,
    arch: arch,
    version: '0.9.4-pre.2',
    channel: 'pre',
    commit: '394f5bb82a524db3838aa441a8a348d038666ad7',
    pubspecVersion: '0.9.4+2026111612',
    outputDirectory: output,
  );
}

void main() {
  test('parses -v, --env and several Android ABIs', () {
    final results = package.createPackageArgParser().parse([
      'android',
      '-v',
      '--env',
      'dev',
      '--arch',
      'arm64,universal',
    ]);

    expect(results['verbose'], isTrue);
    expect(results['env'], 'dev');
    expect(results['arch'], ['arm64', 'universal']);
    expect(results.rest, ['android']);
  });

  group('flutter build arguments', () {
    test('split the APK per ABI the run asks for', () {
      expect(
        package.flutterBuildArguments(
          _context(ReleaseOs.android),
          androidArches: [ReleaseArch.arm64, ReleaseArch.armv7],
          verbose: false,
        ),
        [
          'build',
          'apk',
          '--dart-define-from-file=env.json',
          '--split-per-abi',
          '--target-platform',
          'android-arm64,android-arm',
          '--build-name',
          '0.9.4',
          '--build-number',
          '2026111612',
        ],
      );
    });

    test('build a desktop bundle, verbose with -v', () {
      expect(
        package.flutterBuildArguments(
          _context(ReleaseOs.windows),
          verbose: true,
        ),
        [
          'build',
          'windows',
          '--dart-define-from-file=env.json',
          '--build-name',
          '0.9.4',
          '--build-number',
          '2026111612',
          '--verbose',
        ],
      );
    });
  });

  test('hands the build its tag only when it has one', () {
    expect(package.buildDefines(env: 'pre', tag: 'v0.9.4-pre.2+1'), {
      'APP_ENV': 'pre',
      'RELEASE_TAG': 'v0.9.4-pre.2+1',
    });
    expect(package.buildDefines(env: 'pre'), {'APP_ENV': 'pre'});
  });

  test('refuses to package while a native build hook is skipped', () {
    const pubspec = '''
hooks:
  user_defines:
    setup:
      build_assets: false
    rust_api:
      build_assets: true
''';

    expect(package.packagesNotBuildingAssets(pubspec), ['setup']);
    expect(package.packagesNotBuildingAssets('name: x\n'), isEmpty);
  });

  test('packages every format of a platform by default', () {
    expect(package.defaultTargets, {
      ReleaseOs.android: ['apk'],
      ReleaseOs.windows: ['exe', 'zip'],
    });
  });

  test('Windows and Android are the only package platforms', () {
    for (final host in ['windows', 'linux', 'macos']) {
      ReleaseOs platform(String? name, {bool dryRun = false}) =>
          package.packagePlatform(name, host: host, dryRun: dryRun);

      expect(
        platform(null),
        host == 'windows' ? ReleaseOs.windows : ReleaseOs.android,
      );
      expect(platform('android'), ReleaseOs.android);
      expect(platform('windows', dryRun: true), ReleaseOs.windows);
      if (host != 'windows') {
        expect(() => platform('windows'), throwsA(isA<PackageError>()));
      }
      for (final name in ['linux', 'macos']) {
        expect(
          () => platform(name, dryRun: true),
          throwsA(isA<PackageError>()),
        );
      }
    }
  });

  test('Windows builds only the host arch outside a dry run', () {
    ReleaseArch arch(
      List<ReleaseArch> requested, {
      ReleaseArch? host = ReleaseArch.arm64,
      bool dryRun = false,
    }) => package.windowsArch(requested, host: host, dryRun: dryRun);

    expect(arch(const []), ReleaseArch.arm64);
    expect(
      arch(const [ReleaseArch.amd64], host: null, dryRun: true),
      ReleaseArch.amd64,
    );
    expect(() => arch(const [ReleaseArch.amd64]), throwsA(isA<PackageError>()));
    expect(
      () => arch(const [ReleaseArch.armv7], dryRun: true),
      throwsA(isA<PackageError>()),
    );
  });

  test('packages only a tag the release workflow publishes', () {
    for (final tag in ['v0.9.6', 'v0.9.6-pre.1', 'v0.9.6-pre.1+2']) {
      expect(checkReleaseTag(tag), tag);
    }
    for (final tag in [
      'v0.9.5-rs.1',
      'v0.9.5-rs.1+2',
      '0.9.6',
      'v0.9.6+1',
      'v0.9.6-beta',
    ]) {
      expect(() => checkReleaseTag(tag), throwsA(isA<PackageError>()));
    }
  });

  test('plans every target under its release name', () {
    String names(ReleaseOs os, List<String> targets, {ReleaseArch? arch}) {
      final context = _context(os, arch: arch ?? ReleaseArch.amd64);
      return [
        for (final target in targets)
          ...package
              .planTarget(
                context,
                target,
                androidArches: const [
                  ReleaseArch.arm64,
                  ReleaseArch.armv7,
                  ReleaseArch.amd64,
                  ReleaseArch.universal,
                ],
              )
              .artifacts
              .map((artifact) => artifact.name),
      ].join(' ');
    }

    expect(
      names(ReleaseOs.windows, ['exe', 'zip'], arch: ReleaseArch.arm64),
      'FlClash-0.9.4-pre.2-windows-arm64-setup.exe '
      'FlClash-0.9.4-pre.2-windows-arm64-portable.zip',
    );
    expect(
      names(ReleaseOs.android, ['apk']),
      'FlClash-0.9.4-pre.2-android-arm64.apk '
      'FlClash-0.9.4-pre.2-android-armv7.apk '
      'FlClash-0.9.4-pre.2-android-amd64.apk '
      'FlClash-0.9.4-pre.2-android-universal.apk',
    );
    expect(
      () => names(ReleaseOs.windows, ['apk']),
      throwsA(isA<PackageError>()),
    );
  });

  group('Inno Setup script', () {
    test('fills placeholders and leaves Inno constants alone', () {
      expect(
        renderInnoScript(
          'AppId={{APP_ID}}\nDefaultDirName={autopf64}\\{{APP_NAME}}\n'
          'Check: {{{param:x}',
          {'APP_ID': 'GUID', 'APP_NAME': 'FlClash'},
        ),
        'AppId=GUID\nDefaultDirName={autopf64}\\FlClash\nCheck: {{{param:x}',
      );
    });

    test('refuses a placeholder without a value or a template tag', () {
      expect(
        () => renderInnoScript('{{MISSING}}', const {}),
        throwsA(isA<PackageError>()),
      );
      expect(
        () => renderInnoScript('{% if x %}', const {}),
        throwsA(isA<PackageError>()),
      );
    });

    test('the template has a value for every placeholder', () {
      final context = _context(ReleaseOs.windows, arch: ReleaseArch.arm64);
      final config = context.makeConfig('exe');
      final template = File(
        'windows/packaging/exe/${config['script_template']}',
      ).readAsStringSync();
      final variables = innoVariables(
        context,
        config,
        sourceDir: 'stage',
        outputBaseName: 'out',
      );

      expect(variables['ARCH'], 'arm64');
      expect(variables['APP_VERSION'], '0.9.4+2026111612');
      expect(
        RegExp(r'\{\{([A-Z_]+)\}\}')
            .allMatches(template)
            .map((match) => match[1])
            .where((name) => !variables.containsKey(name)),
        isEmpty,
      );
    });
  });

  group('manifest', () {
    late Directory temp;

    setUp(() => temp = Directory.systemTemp.createTempSync('package_test'));
    tearDown(() => temp.deleteSync(recursive: true));

    Future<ManifestEntry> artifact(
      String directory,
      ReleaseOs os,
      ReleaseArch arch,
      String extension, {
      String version = '0.9.4',
    }) {
      Directory(directory).createSync(recursive: true);
      final context = PackageContext(
        root: Directory.current.path,
        os: os,
        arch: arch,
        version: version,
        channel: 'stable',
        commit: 'c' * 40,
        pubspecVersion: '0.9.4+1',
        outputDirectory: directory,
      );
      final form = os == ReleaseOs.windows ? ReleaseForm.setup : null;
      final name = context.assetName(arch, extension, form: form);
      File(p.join(directory, name)).writeAsStringSync(name);
      return describeArtifact(
        context,
        PlannedArtifact(name: name, arch: arch, form: form),
      );
    }

    test('records each artifact and writes the checksum file', () async {
      final dir = p.join(temp.path, 'android');
      final entry = await artifact(
        dir,
        ReleaseOs.android,
        ReleaseArch.arm64,
        'apk',
      );
      final checksums = writeManifest(dir, [entry]);

      expect(checksums, 'FlClash-0.9.4-SHA256SUMS');
      expect(
        File(p.join(dir, checksums)).readAsStringSync(),
        '${sha256.convert(utf8.encode(entry.name))}  ${entry.name}\n',
      );
      final json = jsonDecode(
        File(p.join(dir, manifestName)).readAsStringSync(),
      );
      expect(json['checksums'], checksums);
      expect(json['artifacts'], [
        {
          'name': 'FlClash-0.9.4-android-arm64.apk',
          'sha256': entry.sha256,
          'size': entry.name.length,
          'version': '0.9.4',
          'channel': 'stable',
          'os': 'android',
          'arch': 'arm64',
          'form': null,
          'commit': 'c' * 40,
        },
      ]);
    });

    test('merges the manifests of several runs into one', () async {
      final android = p.join(temp.path, 'a');
      final windows = p.join(temp.path, 'b');
      final out = p.join(temp.path, 'dist');
      writeManifest(android, [
        await artifact(android, ReleaseOs.android, ReleaseArch.arm64, 'apk'),
      ]);
      writeManifest(windows, [
        await artifact(windows, ReleaseOs.windows, ReleaseArch.arm64, 'exe'),
      ]);

      final checksums = await mergeManifests([android, windows], out);

      expect(readManifest(out).map((entry) => entry.name), [
        'FlClash-0.9.4-android-arm64.apk',
        'FlClash-0.9.4-windows-arm64-setup.exe',
      ]);
      expect(
        File(
          p.join(out, checksums),
        ).readAsLinesSync().map((l) => l.split('  ').last),
        [
          'FlClash-0.9.4-android-arm64.apk',
          'FlClash-0.9.4-windows-arm64-setup.exe',
        ],
      );
      expect(
        File(p.join(out, 'FlClash-0.9.4-windows-arm64-setup.exe')).existsSync(),
        isTrue,
      );
    });

    test('refuses a file that changed after its run', () async {
      final dir = p.join(temp.path, 'a');
      final entry = await artifact(
        dir,
        ReleaseOs.android,
        ReleaseArch.arm64,
        'apk',
      );
      writeManifest(dir, [entry]);
      File(p.join(dir, entry.name)).writeAsStringSync('changed');

      expect(
        mergeManifests([dir], p.join(temp.path, 'dist')),
        throwsA(isA<PackageError>()),
      );
    });

    test('keeps one version per manifest', () async {
      final dir = p.join(temp.path, 'a');
      final old = await artifact(
        dir,
        ReleaseOs.android,
        ReleaseArch.arm64,
        'apk',
      );
      final newer = await artifact(
        dir,
        ReleaseOs.android,
        ReleaseArch.arm64,
        'apk',
        version: '0.9.5',
      );

      expect(
        () => writeManifest(dir, [old, newer]),
        throwsA(isA<PackageError>()),
      );
    });
  });
}
