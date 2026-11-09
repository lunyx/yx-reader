import 'package:drift/drift.dart';

import '../converters.dart';

@DataClassName('RepositoryRow')
class Repository extends Table {
  TextColumn get url => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get addedAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {url};
}

@DataClassName('InstalledPluginRow')
class InstalledPlugin extends Table {
  TextColumn get pluginId => text()();
  TextColumn get repositoryUrl => text().nullable()();
  TextColumn get name => text()();
  TextColumn get version => text()();
  TextColumn get lang => text().nullable()();
  TextColumn get site => text().nullable()();
  TextColumn get iconUrl => text().nullable()();
  TextColumn get code => text()(); // device-local, not synced
  TextColumn get customJs => text().nullable()();
  TextColumn get customCss => text().nullable()();
  IntColumn get installedAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {pluginId};
}

/// App settings with JSON values.
@DataClassName('SettingRow')
class Setting extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {key};
}
