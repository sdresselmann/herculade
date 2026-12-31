import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('.fvmrc names the Flutter version that pubspec.yaml pins', () {
    expect(_versionInFvmrc(), _versionInPubspec());
  });
}

String _versionInFvmrc() {
  final fvmrc = jsonDecode(File('.fvmrc').readAsStringSync()) as Map;
  return fvmrc['flutter'] as String;
}

String _versionInPubspec() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final versionLine = RegExp(r'^  flutter: (\S+)$', multiLine: true);
  return versionLine.firstMatch(pubspec)!.group(1)!;
}
