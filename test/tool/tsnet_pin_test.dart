import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../tool/src/package/context.dart';
import '../../tool/src/package/steps.dart';
import '../../tool/src/package/tsnet_pin.dart';

PackageContext _context(Directory root, ReleaseOs os) {
  return PackageContext(
    root: root.path,
    os: os,
    arch: ReleaseArch.arm64,
    version: '1.0.0',
    channel: 'pre',
    commit: '1234567',
    pubspecVersion: '1.0.0+1',
    outputDirectory: p.join(root.path, 'dist'),
  );
}

void main() {
  test('a Core passes only with the SHA-256 of the library beside it', () {
    final library = utf8.encode('library');
    final pinned = utf8.encode('core ${sha256.convert(library)} core');

    expect(unpinnedHash(core: pinned, library: library), isNull);
    expect(
      unpinnedHash(core: pinned, library: utf8.encode('rebuilt')),
      sha256.convert(utf8.encode('rebuilt')).toString(),
    );
  });

  test('verifyTsnetPin skips Android and checks the Windows bundle', () async {
    final root = Directory.systemTemp.createTempSync('tsnet_pin_test_');
    addTearDown(() => root.deleteSync(recursive: true));

    expect(verifyTsnetPin(_context(root, ReleaseOs.android)), isNull);

    final dir = Directory(
      p.join(root.path, 'build/windows/arm64/runner/Release'),
    )..createSync(recursive: true);
    final bytes = utf8.encode('lib-windows');
    final hash = sha256.convert(bytes).toString();
    final library = File(p.join(dir.path, 'concord_tsnet.dll'));
    library.writeAsBytesSync(bytes);
    File(p.join(dir.path, 'FlClashCore.exe')).writeAsStringSync('core $hash');

    final task = verifyTsnetPin(_context(root, ReleaseOs.windows))!;
    await task.run(verbose: false);

    library.writeAsStringSync('tampered');
    await expectLater(task.run(verbose: false), throwsA(isA<PackageError>()));
  });
}
