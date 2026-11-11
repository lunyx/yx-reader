/// Keep in sync with `version:` in pubspec.yaml (name+build). The compact
/// form goes in exported logs.
const appVersion = '0.1.25+26';

/// For people: "0.1.14 (build 15)".
String get appVersionLabel {
  final [name, ...build] = appVersion.split('+');
  return build.isEmpty ? name : '$name (build ${build.first})';
}
