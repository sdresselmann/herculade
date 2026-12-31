import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('.fvmrc names the Flutter version that pubspec.yaml pins', () {
    final fvmrc = jsonDecode(File('.fvmrc').readAsStringSync()) as Map;
    final pubspecLines = File('pubspec.yaml').readAsLinesSync();

    expect(pubspecLines, contains('  flutter: ${fvmrc['flutter']}'));
  });
}
