import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;

import 'context.dart';
import 'steps.dart';
import 'windows.dart';

Task? verifyTsnetPin(PackageContext context) {
  if (context.os != ReleaseOs.windows) return null;
  const library = 'concord_tsnet.dll';
  const core = '$coreFileName.exe';
  return Task('check that $core pins the $library beside it', () async {
    final bundle = windowsBundlePath(context);
    final hash = unpinnedHash(
      core: File(p.join(bundle, core)).readAsBytesSync(),
      library: File(p.join(bundle, library)).readAsBytesSync(),
    );
    if (hash != null) {
      throw PackageError(
        '$core in $bundle does not pin $library (sha256 $hash); '
        'the library was rebuilt or re-signed after the Core',
      );
    }
  });
}

/// The library's SHA-256 when [core] does not carry it, else null.
String? unpinnedHash({required List<int> core, required List<int> library}) {
  final hash = sha256.convert(library).toString();
  return latin1.decode(core).contains(hash) ? null : hash;
}
