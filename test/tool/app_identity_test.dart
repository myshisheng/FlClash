import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

String _read(String path) => File(path).readAsStringSync();

YamlMap _yaml(String path) => loadYaml(_read(path)) as YamlMap;

void main() {
  test('the app keeps its name', () {
    expect(appName, 'FlClash');
    final installer = _yaml('windows/packaging/exe/make_config.yaml');
    expect(
      installer['display_name'],
      appName,
      reason: 'the installer repoints the autostart Run value by this name',
    );
  });

  test('Windows names the installer, folders and data directory', () {
    const productDirectory = 'clash';
    const binary = appName;
    expect(
      _read('windows/CMakeLists.txt'),
      contains('set(BINARY_NAME "$binary")'),
    );
    final runner = _read('windows/runner/Runner.rc');
    expect(runner, contains('"FileDescription", "$appName"'));
    expect(runner, contains('"ProductName", "$productDirectory"'));
    expect(runner, contains('"OriginalFilename", "$binary.exe"'));
    expect(runner, contains('"InternalName", "clash"'));
    expect(
      _read('windows/runner/main.cpp'),
      contains('window.Create(L"$appName"'),
    );

    final installer = _yaml('windows/packaging/exe/make_config.yaml');
    expect(installer['app_name'], appName);
    expect(installer['display_name'], appName);
    expect(installer['executable_name'], '$binary.exe');
    expect(installer['app_id'], '728B3532-C74B-4870-9068-BE70FE12A3E6');
    expect(installer['install_dir_name'], isNull);
    expect(
      _read('windows/packaging/exe/inno_setup.iss'),
      contains(
        r'{userappdata}\com.follow\'
        '$productDirectory',
      ),
    );
  });

  test('Android installs and labels the launcher as the app', () {
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$appName</string>'),
    );
    expect(
      _read('android/app/build.gradle.kts'),
      contains('applicationId = "$packageName"'),
    );
  });
}
