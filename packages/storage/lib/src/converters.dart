import 'dart:convert';

import 'package:drift/drift.dart';

/// Stores [DateTime] as UTC Unix milliseconds. drift's built-in DateTime
/// storage uses seconds, too coarse for last-write-wins sync ordering.
class EpochMs extends TypeConverter<DateTime, int> {
  const EpochMs();
  @override
  DateTime fromSql(int fromDb) => DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);
  @override
  int toSql(DateTime value) => value.toUtc().millisecondsSinceEpoch;
}

/// A JSON array of strings.
class StringList extends TypeConverter<List<String>, String> {
  const StringList();
  @override
  List<String> fromSql(String fromDb) => List<String>.from(jsonDecode(fromDb) as List<Object?>);
  @override
  String toSql(List<String> value) => jsonEncode(value);
}
