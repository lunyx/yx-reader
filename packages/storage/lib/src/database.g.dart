// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $NovelTable extends Novel with TableInfo<$NovelTable, NovelRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NovelTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> cover = GeneratedColumn<String>(
    'cover',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('Unknown'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String> genres =
      GeneratedColumn<String>(
        'genres',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      ).withConverter<List<String>>($NovelTable.$convertergenres);
  @override
  late final GeneratedColumn<String> customName = GeneratedColumn<String>(
    'custom_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> customCover = GeneratedColumn<String>(
    'custom_cover',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<bool> inLibrary = GeneratedColumn<bool>(
    'in_library',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("in_library" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> addedAt =
      GeneratedColumn<int>(
        'added_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($NovelTable.$converteraddedAtn);
  @override
  late final GeneratedColumn<int> totalPages = GeneratedColumn<int>(
    'total_pages',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> fetchedAt =
      GeneratedColumn<int>(
        'fetched_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($NovelTable.$converterfetchedAtn);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($NovelTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($NovelTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($NovelTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    pluginId,
    path,
    name,
    cover,
    summary,
    author,
    artist,
    status,
    genres,
    customName,
    customCover,
    inLibrary,
    addedAt,
    totalPages,
    fetchedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'novel';
  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NovelRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NovelRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      cover: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover'],
      ),
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      ),
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      ),
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      genres: $NovelTable.$convertergenres.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}genres'],
        )!,
      ),
      customName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_name'],
      ),
      customCover: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_cover'],
      ),
      inLibrary: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}in_library'],
      )!,
      addedAt: $NovelTable.$converteraddedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}added_at'],
        ),
      ),
      totalPages: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_pages'],
      ),
      fetchedAt: $NovelTable.$converterfetchedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}fetched_at'],
        ),
      ),
      createdAt: $NovelTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}created_at'],
        )!,
      ),
      updatedAt: $NovelTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $NovelTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
    );
  }

  @override
  $NovelTable createAlias(String alias) {
    return $NovelTable(attachedDatabase, alias);
  }

  static TypeConverter<List<String>, String> $convertergenres =
      const StringList();
  static TypeConverter<DateTime, int> $converteraddedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converteraddedAtn =
      NullAwareTypeConverter.wrap($converteraddedAt);
  static TypeConverter<DateTime, int> $converterfetchedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterfetchedAtn =
      NullAwareTypeConverter.wrap($converterfetchedAt);
  static TypeConverter<DateTime, int> $convertercreatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterdeletedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class NovelRow extends DataClass implements Insertable<NovelRow> {
  final String id;
  final String pluginId;
  final String path;
  final String name;
  final String? cover;
  final String? summary;
  final String? author;
  final String? artist;
  final String status;
  final List<String> genres;
  final String? customName;
  final String? customCover;
  final bool inLibrary;
  final DateTime? addedAt;
  final int? totalPages;
  final DateTime? fetchedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const NovelRow({
    required this.id,
    required this.pluginId,
    required this.path,
    required this.name,
    this.cover,
    this.summary,
    this.author,
    this.artist,
    required this.status,
    required this.genres,
    this.customName,
    this.customCover,
    required this.inLibrary,
    this.addedAt,
    this.totalPages,
    this.fetchedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['plugin_id'] = Variable<String>(pluginId);
    map['path'] = Variable<String>(path);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || cover != null) {
      map['cover'] = Variable<String>(cover);
    }
    if (!nullToAbsent || summary != null) {
      map['summary'] = Variable<String>(summary);
    }
    if (!nullToAbsent || author != null) {
      map['author'] = Variable<String>(author);
    }
    if (!nullToAbsent || artist != null) {
      map['artist'] = Variable<String>(artist);
    }
    map['status'] = Variable<String>(status);
    {
      map['genres'] = Variable<String>(
        $NovelTable.$convertergenres.toSql(genres),
      );
    }
    if (!nullToAbsent || customName != null) {
      map['custom_name'] = Variable<String>(customName);
    }
    if (!nullToAbsent || customCover != null) {
      map['custom_cover'] = Variable<String>(customCover);
    }
    map['in_library'] = Variable<bool>(inLibrary);
    if (!nullToAbsent || addedAt != null) {
      map['added_at'] = Variable<int>(
        $NovelTable.$converteraddedAtn.toSql(addedAt),
      );
    }
    if (!nullToAbsent || totalPages != null) {
      map['total_pages'] = Variable<int>(totalPages);
    }
    if (!nullToAbsent || fetchedAt != null) {
      map['fetched_at'] = Variable<int>(
        $NovelTable.$converterfetchedAtn.toSql(fetchedAt),
      );
    }
    {
      map['created_at'] = Variable<int>(
        $NovelTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    {
      map['updated_at'] = Variable<int>(
        $NovelTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
        $NovelTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    return map;
  }

  NovelCompanion toCompanion(bool nullToAbsent) {
    return NovelCompanion(
      id: Value(id),
      pluginId: Value(pluginId),
      path: Value(path),
      name: Value(name),
      cover: cover == null && nullToAbsent
          ? const Value.absent()
          : Value(cover),
      summary: summary == null && nullToAbsent
          ? const Value.absent()
          : Value(summary),
      author: author == null && nullToAbsent
          ? const Value.absent()
          : Value(author),
      artist: artist == null && nullToAbsent
          ? const Value.absent()
          : Value(artist),
      status: Value(status),
      genres: Value(genres),
      customName: customName == null && nullToAbsent
          ? const Value.absent()
          : Value(customName),
      customCover: customCover == null && nullToAbsent
          ? const Value.absent()
          : Value(customCover),
      inLibrary: Value(inLibrary),
      addedAt: addedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(addedAt),
      totalPages: totalPages == null && nullToAbsent
          ? const Value.absent()
          : Value(totalPages),
      fetchedAt: fetchedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(fetchedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory NovelRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NovelRow(
      id: serializer.fromJson<String>(json['id']),
      pluginId: serializer.fromJson<String>(json['pluginId']),
      path: serializer.fromJson<String>(json['path']),
      name: serializer.fromJson<String>(json['name']),
      cover: serializer.fromJson<String?>(json['cover']),
      summary: serializer.fromJson<String?>(json['summary']),
      author: serializer.fromJson<String?>(json['author']),
      artist: serializer.fromJson<String?>(json['artist']),
      status: serializer.fromJson<String>(json['status']),
      genres: serializer.fromJson<List<String>>(json['genres']),
      customName: serializer.fromJson<String?>(json['customName']),
      customCover: serializer.fromJson<String?>(json['customCover']),
      inLibrary: serializer.fromJson<bool>(json['inLibrary']),
      addedAt: serializer.fromJson<DateTime?>(json['addedAt']),
      totalPages: serializer.fromJson<int?>(json['totalPages']),
      fetchedAt: serializer.fromJson<DateTime?>(json['fetchedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'pluginId': serializer.toJson<String>(pluginId),
      'path': serializer.toJson<String>(path),
      'name': serializer.toJson<String>(name),
      'cover': serializer.toJson<String?>(cover),
      'summary': serializer.toJson<String?>(summary),
      'author': serializer.toJson<String?>(author),
      'artist': serializer.toJson<String?>(artist),
      'status': serializer.toJson<String>(status),
      'genres': serializer.toJson<List<String>>(genres),
      'customName': serializer.toJson<String?>(customName),
      'customCover': serializer.toJson<String?>(customCover),
      'inLibrary': serializer.toJson<bool>(inLibrary),
      'addedAt': serializer.toJson<DateTime?>(addedAt),
      'totalPages': serializer.toJson<int?>(totalPages),
      'fetchedAt': serializer.toJson<DateTime?>(fetchedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  NovelRow copyWith({
    String? id,
    String? pluginId,
    String? path,
    String? name,
    Value<String?> cover = const Value.absent(),
    Value<String?> summary = const Value.absent(),
    Value<String?> author = const Value.absent(),
    Value<String?> artist = const Value.absent(),
    String? status,
    List<String>? genres,
    Value<String?> customName = const Value.absent(),
    Value<String?> customCover = const Value.absent(),
    bool? inLibrary,
    Value<DateTime?> addedAt = const Value.absent(),
    Value<int?> totalPages = const Value.absent(),
    Value<DateTime?> fetchedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => NovelRow(
    id: id ?? this.id,
    pluginId: pluginId ?? this.pluginId,
    path: path ?? this.path,
    name: name ?? this.name,
    cover: cover.present ? cover.value : this.cover,
    summary: summary.present ? summary.value : this.summary,
    author: author.present ? author.value : this.author,
    artist: artist.present ? artist.value : this.artist,
    status: status ?? this.status,
    genres: genres ?? this.genres,
    customName: customName.present ? customName.value : this.customName,
    customCover: customCover.present ? customCover.value : this.customCover,
    inLibrary: inLibrary ?? this.inLibrary,
    addedAt: addedAt.present ? addedAt.value : this.addedAt,
    totalPages: totalPages.present ? totalPages.value : this.totalPages,
    fetchedAt: fetchedAt.present ? fetchedAt.value : this.fetchedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  NovelRow copyWithCompanion(NovelCompanion data) {
    return NovelRow(
      id: data.id.present ? data.id.value : this.id,
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      path: data.path.present ? data.path.value : this.path,
      name: data.name.present ? data.name.value : this.name,
      cover: data.cover.present ? data.cover.value : this.cover,
      summary: data.summary.present ? data.summary.value : this.summary,
      author: data.author.present ? data.author.value : this.author,
      artist: data.artist.present ? data.artist.value : this.artist,
      status: data.status.present ? data.status.value : this.status,
      genres: data.genres.present ? data.genres.value : this.genres,
      customName: data.customName.present
          ? data.customName.value
          : this.customName,
      customCover: data.customCover.present
          ? data.customCover.value
          : this.customCover,
      inLibrary: data.inLibrary.present ? data.inLibrary.value : this.inLibrary,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      totalPages: data.totalPages.present
          ? data.totalPages.value
          : this.totalPages,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NovelRow(')
          ..write('id: $id, ')
          ..write('pluginId: $pluginId, ')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('cover: $cover, ')
          ..write('summary: $summary, ')
          ..write('author: $author, ')
          ..write('artist: $artist, ')
          ..write('status: $status, ')
          ..write('genres: $genres, ')
          ..write('customName: $customName, ')
          ..write('customCover: $customCover, ')
          ..write('inLibrary: $inLibrary, ')
          ..write('addedAt: $addedAt, ')
          ..write('totalPages: $totalPages, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    pluginId,
    path,
    name,
    cover,
    summary,
    author,
    artist,
    status,
    genres,
    customName,
    customCover,
    inLibrary,
    addedAt,
    totalPages,
    fetchedAt,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NovelRow &&
          other.id == this.id &&
          other.pluginId == this.pluginId &&
          other.path == this.path &&
          other.name == this.name &&
          other.cover == this.cover &&
          other.summary == this.summary &&
          other.author == this.author &&
          other.artist == this.artist &&
          other.status == this.status &&
          other.genres == this.genres &&
          other.customName == this.customName &&
          other.customCover == this.customCover &&
          other.inLibrary == this.inLibrary &&
          other.addedAt == this.addedAt &&
          other.totalPages == this.totalPages &&
          other.fetchedAt == this.fetchedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class NovelCompanion extends UpdateCompanion<NovelRow> {
  final Value<String> id;
  final Value<String> pluginId;
  final Value<String> path;
  final Value<String> name;
  final Value<String?> cover;
  final Value<String?> summary;
  final Value<String?> author;
  final Value<String?> artist;
  final Value<String> status;
  final Value<List<String>> genres;
  final Value<String?> customName;
  final Value<String?> customCover;
  final Value<bool> inLibrary;
  final Value<DateTime?> addedAt;
  final Value<int?> totalPages;
  final Value<DateTime?> fetchedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const NovelCompanion({
    this.id = const Value.absent(),
    this.pluginId = const Value.absent(),
    this.path = const Value.absent(),
    this.name = const Value.absent(),
    this.cover = const Value.absent(),
    this.summary = const Value.absent(),
    this.author = const Value.absent(),
    this.artist = const Value.absent(),
    this.status = const Value.absent(),
    this.genres = const Value.absent(),
    this.customName = const Value.absent(),
    this.customCover = const Value.absent(),
    this.inLibrary = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.totalPages = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NovelCompanion.insert({
    required String id,
    required String pluginId,
    required String path,
    required String name,
    this.cover = const Value.absent(),
    this.summary = const Value.absent(),
    this.author = const Value.absent(),
    this.artist = const Value.absent(),
    this.status = const Value.absent(),
    this.genres = const Value.absent(),
    this.customName = const Value.absent(),
    this.customCover = const Value.absent(),
    this.inLibrary = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.totalPages = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       pluginId = Value(pluginId),
       path = Value(path),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<NovelRow> custom({
    Expression<String>? id,
    Expression<String>? pluginId,
    Expression<String>? path,
    Expression<String>? name,
    Expression<String>? cover,
    Expression<String>? summary,
    Expression<String>? author,
    Expression<String>? artist,
    Expression<String>? status,
    Expression<String>? genres,
    Expression<String>? customName,
    Expression<String>? customCover,
    Expression<bool>? inLibrary,
    Expression<int>? addedAt,
    Expression<int>? totalPages,
    Expression<int>? fetchedAt,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (pluginId != null) 'plugin_id': pluginId,
      if (path != null) 'path': path,
      if (name != null) 'name': name,
      if (cover != null) 'cover': cover,
      if (summary != null) 'summary': summary,
      if (author != null) 'author': author,
      if (artist != null) 'artist': artist,
      if (status != null) 'status': status,
      if (genres != null) 'genres': genres,
      if (customName != null) 'custom_name': customName,
      if (customCover != null) 'custom_cover': customCover,
      if (inLibrary != null) 'in_library': inLibrary,
      if (addedAt != null) 'added_at': addedAt,
      if (totalPages != null) 'total_pages': totalPages,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NovelCompanion copyWith({
    Value<String>? id,
    Value<String>? pluginId,
    Value<String>? path,
    Value<String>? name,
    Value<String?>? cover,
    Value<String?>? summary,
    Value<String?>? author,
    Value<String?>? artist,
    Value<String>? status,
    Value<List<String>>? genres,
    Value<String?>? customName,
    Value<String?>? customCover,
    Value<bool>? inLibrary,
    Value<DateTime?>? addedAt,
    Value<int?>? totalPages,
    Value<DateTime?>? fetchedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return NovelCompanion(
      id: id ?? this.id,
      pluginId: pluginId ?? this.pluginId,
      path: path ?? this.path,
      name: name ?? this.name,
      cover: cover ?? this.cover,
      summary: summary ?? this.summary,
      author: author ?? this.author,
      artist: artist ?? this.artist,
      status: status ?? this.status,
      genres: genres ?? this.genres,
      customName: customName ?? this.customName,
      customCover: customCover ?? this.customCover,
      inLibrary: inLibrary ?? this.inLibrary,
      addedAt: addedAt ?? this.addedAt,
      totalPages: totalPages ?? this.totalPages,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (cover.present) {
      map['cover'] = Variable<String>(cover.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (genres.present) {
      map['genres'] = Variable<String>(
        $NovelTable.$convertergenres.toSql(genres.value),
      );
    }
    if (customName.present) {
      map['custom_name'] = Variable<String>(customName.value);
    }
    if (customCover.present) {
      map['custom_cover'] = Variable<String>(customCover.value);
    }
    if (inLibrary.present) {
      map['in_library'] = Variable<bool>(inLibrary.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(
        $NovelTable.$converteraddedAtn.toSql(addedAt.value),
      );
    }
    if (totalPages.present) {
      map['total_pages'] = Variable<int>(totalPages.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(
        $NovelTable.$converterfetchedAtn.toSql(fetchedAt.value),
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
        $NovelTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $NovelTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
        $NovelTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NovelCompanion(')
          ..write('id: $id, ')
          ..write('pluginId: $pluginId, ')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('cover: $cover, ')
          ..write('summary: $summary, ')
          ..write('author: $author, ')
          ..write('artist: $artist, ')
          ..write('status: $status, ')
          ..write('genres: $genres, ')
          ..write('customName: $customName, ')
          ..write('customCover: $customCover, ')
          ..write('inLibrary: $inLibrary, ')
          ..write('addedAt: $addedAt, ')
          ..write('totalPages: $totalPages, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChapterStateTable extends ChapterState
    with TableInfo<$ChapterStateTable, ChapterStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChapterStateTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> chapterPath = GeneratedColumn<String>(
    'chapter_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<bool> read = GeneratedColumn<bool>(
    'read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumn<bool> bookmark = GeneratedColumn<bool>(
    'bookmark',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("bookmark" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumn<int> posOffset = GeneratedColumn<int>(
    'pos_offset',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<int> posLength = GeneratedColumn<int>(
    'pos_length',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> posPrefix = GeneratedColumn<String>(
    'pos_prefix',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> posSuffix = GeneratedColumn<String>(
    'pos_suffix',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<int> posVersion = GeneratedColumn<int>(
    'pos_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> lastReadAt =
      GeneratedColumn<int>(
        'last_read_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($ChapterStateTable.$converterlastReadAtn);
  @override
  late final GeneratedColumn<int> timeSpentMs = GeneratedColumn<int>(
    'time_spent_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumn<bool> orphaned = GeneratedColumn<bool>(
    'orphaned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("orphaned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ChapterStateTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [
    novelId,
    chapterPath,
    read,
    bookmark,
    posOffset,
    posLength,
    posPrefix,
    posSuffix,
    posVersion,
    lastReadAt,
    timeSpentMs,
    orphaned,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapter_state';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, chapterPath};
  @override
  ChapterStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterStateRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_path'],
      )!,
      read: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}read'],
      )!,
      bookmark: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}bookmark'],
      )!,
      posOffset: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pos_offset'],
      ),
      posLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pos_length'],
      ),
      posPrefix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pos_prefix'],
      ),
      posSuffix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pos_suffix'],
      ),
      posVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pos_version'],
      ),
      lastReadAt: $ChapterStateTable.$converterlastReadAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}last_read_at'],
        ),
      ),
      timeSpentMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_spent_ms'],
      )!,
      orphaned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}orphaned'],
      )!,
      updatedAt: $ChapterStateTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
    );
  }

  @override
  $ChapterStateTable createAlias(String alias) {
    return $ChapterStateTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterlastReadAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterlastReadAtn =
      NullAwareTypeConverter.wrap($converterlastReadAt);
  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
}

class ChapterStateRow extends DataClass implements Insertable<ChapterStateRow> {
  final String novelId;
  final String chapterPath;
  final bool read;
  final bool bookmark;
  final int? posOffset;
  final int? posLength;
  final String? posPrefix;
  final String? posSuffix;
  final int? posVersion;
  final DateTime? lastReadAt;
  final int timeSpentMs;
  final bool orphaned;
  final DateTime updatedAt;
  const ChapterStateRow({
    required this.novelId,
    required this.chapterPath,
    required this.read,
    required this.bookmark,
    this.posOffset,
    this.posLength,
    this.posPrefix,
    this.posSuffix,
    this.posVersion,
    this.lastReadAt,
    required this.timeSpentMs,
    required this.orphaned,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_path'] = Variable<String>(chapterPath);
    map['read'] = Variable<bool>(read);
    map['bookmark'] = Variable<bool>(bookmark);
    if (!nullToAbsent || posOffset != null) {
      map['pos_offset'] = Variable<int>(posOffset);
    }
    if (!nullToAbsent || posLength != null) {
      map['pos_length'] = Variable<int>(posLength);
    }
    if (!nullToAbsent || posPrefix != null) {
      map['pos_prefix'] = Variable<String>(posPrefix);
    }
    if (!nullToAbsent || posSuffix != null) {
      map['pos_suffix'] = Variable<String>(posSuffix);
    }
    if (!nullToAbsent || posVersion != null) {
      map['pos_version'] = Variable<int>(posVersion);
    }
    if (!nullToAbsent || lastReadAt != null) {
      map['last_read_at'] = Variable<int>(
        $ChapterStateTable.$converterlastReadAtn.toSql(lastReadAt),
      );
    }
    map['time_spent_ms'] = Variable<int>(timeSpentMs);
    map['orphaned'] = Variable<bool>(orphaned);
    {
      map['updated_at'] = Variable<int>(
        $ChapterStateTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    return map;
  }

  ChapterStateCompanion toCompanion(bool nullToAbsent) {
    return ChapterStateCompanion(
      novelId: Value(novelId),
      chapterPath: Value(chapterPath),
      read: Value(read),
      bookmark: Value(bookmark),
      posOffset: posOffset == null && nullToAbsent
          ? const Value.absent()
          : Value(posOffset),
      posLength: posLength == null && nullToAbsent
          ? const Value.absent()
          : Value(posLength),
      posPrefix: posPrefix == null && nullToAbsent
          ? const Value.absent()
          : Value(posPrefix),
      posSuffix: posSuffix == null && nullToAbsent
          ? const Value.absent()
          : Value(posSuffix),
      posVersion: posVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(posVersion),
      lastReadAt: lastReadAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReadAt),
      timeSpentMs: Value(timeSpentMs),
      orphaned: Value(orphaned),
      updatedAt: Value(updatedAt),
    );
  }

  factory ChapterStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterStateRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      chapterPath: serializer.fromJson<String>(json['chapterPath']),
      read: serializer.fromJson<bool>(json['read']),
      bookmark: serializer.fromJson<bool>(json['bookmark']),
      posOffset: serializer.fromJson<int?>(json['posOffset']),
      posLength: serializer.fromJson<int?>(json['posLength']),
      posPrefix: serializer.fromJson<String?>(json['posPrefix']),
      posSuffix: serializer.fromJson<String?>(json['posSuffix']),
      posVersion: serializer.fromJson<int?>(json['posVersion']),
      lastReadAt: serializer.fromJson<DateTime?>(json['lastReadAt']),
      timeSpentMs: serializer.fromJson<int>(json['timeSpentMs']),
      orphaned: serializer.fromJson<bool>(json['orphaned']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'chapterPath': serializer.toJson<String>(chapterPath),
      'read': serializer.toJson<bool>(read),
      'bookmark': serializer.toJson<bool>(bookmark),
      'posOffset': serializer.toJson<int?>(posOffset),
      'posLength': serializer.toJson<int?>(posLength),
      'posPrefix': serializer.toJson<String?>(posPrefix),
      'posSuffix': serializer.toJson<String?>(posSuffix),
      'posVersion': serializer.toJson<int?>(posVersion),
      'lastReadAt': serializer.toJson<DateTime?>(lastReadAt),
      'timeSpentMs': serializer.toJson<int>(timeSpentMs),
      'orphaned': serializer.toJson<bool>(orphaned),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ChapterStateRow copyWith({
    String? novelId,
    String? chapterPath,
    bool? read,
    bool? bookmark,
    Value<int?> posOffset = const Value.absent(),
    Value<int?> posLength = const Value.absent(),
    Value<String?> posPrefix = const Value.absent(),
    Value<String?> posSuffix = const Value.absent(),
    Value<int?> posVersion = const Value.absent(),
    Value<DateTime?> lastReadAt = const Value.absent(),
    int? timeSpentMs,
    bool? orphaned,
    DateTime? updatedAt,
  }) => ChapterStateRow(
    novelId: novelId ?? this.novelId,
    chapterPath: chapterPath ?? this.chapterPath,
    read: read ?? this.read,
    bookmark: bookmark ?? this.bookmark,
    posOffset: posOffset.present ? posOffset.value : this.posOffset,
    posLength: posLength.present ? posLength.value : this.posLength,
    posPrefix: posPrefix.present ? posPrefix.value : this.posPrefix,
    posSuffix: posSuffix.present ? posSuffix.value : this.posSuffix,
    posVersion: posVersion.present ? posVersion.value : this.posVersion,
    lastReadAt: lastReadAt.present ? lastReadAt.value : this.lastReadAt,
    timeSpentMs: timeSpentMs ?? this.timeSpentMs,
    orphaned: orphaned ?? this.orphaned,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ChapterStateRow copyWithCompanion(ChapterStateCompanion data) {
    return ChapterStateRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterPath: data.chapterPath.present
          ? data.chapterPath.value
          : this.chapterPath,
      read: data.read.present ? data.read.value : this.read,
      bookmark: data.bookmark.present ? data.bookmark.value : this.bookmark,
      posOffset: data.posOffset.present ? data.posOffset.value : this.posOffset,
      posLength: data.posLength.present ? data.posLength.value : this.posLength,
      posPrefix: data.posPrefix.present ? data.posPrefix.value : this.posPrefix,
      posSuffix: data.posSuffix.present ? data.posSuffix.value : this.posSuffix,
      posVersion: data.posVersion.present
          ? data.posVersion.value
          : this.posVersion,
      lastReadAt: data.lastReadAt.present
          ? data.lastReadAt.value
          : this.lastReadAt,
      timeSpentMs: data.timeSpentMs.present
          ? data.timeSpentMs.value
          : this.timeSpentMs,
      orphaned: data.orphaned.present ? data.orphaned.value : this.orphaned,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterStateRow(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('read: $read, ')
          ..write('bookmark: $bookmark, ')
          ..write('posOffset: $posOffset, ')
          ..write('posLength: $posLength, ')
          ..write('posPrefix: $posPrefix, ')
          ..write('posSuffix: $posSuffix, ')
          ..write('posVersion: $posVersion, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('timeSpentMs: $timeSpentMs, ')
          ..write('orphaned: $orphaned, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    novelId,
    chapterPath,
    read,
    bookmark,
    posOffset,
    posLength,
    posPrefix,
    posSuffix,
    posVersion,
    lastReadAt,
    timeSpentMs,
    orphaned,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterStateRow &&
          other.novelId == this.novelId &&
          other.chapterPath == this.chapterPath &&
          other.read == this.read &&
          other.bookmark == this.bookmark &&
          other.posOffset == this.posOffset &&
          other.posLength == this.posLength &&
          other.posPrefix == this.posPrefix &&
          other.posSuffix == this.posSuffix &&
          other.posVersion == this.posVersion &&
          other.lastReadAt == this.lastReadAt &&
          other.timeSpentMs == this.timeSpentMs &&
          other.orphaned == this.orphaned &&
          other.updatedAt == this.updatedAt);
}

class ChapterStateCompanion extends UpdateCompanion<ChapterStateRow> {
  final Value<String> novelId;
  final Value<String> chapterPath;
  final Value<bool> read;
  final Value<bool> bookmark;
  final Value<int?> posOffset;
  final Value<int?> posLength;
  final Value<String?> posPrefix;
  final Value<String?> posSuffix;
  final Value<int?> posVersion;
  final Value<DateTime?> lastReadAt;
  final Value<int> timeSpentMs;
  final Value<bool> orphaned;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ChapterStateCompanion({
    this.novelId = const Value.absent(),
    this.chapterPath = const Value.absent(),
    this.read = const Value.absent(),
    this.bookmark = const Value.absent(),
    this.posOffset = const Value.absent(),
    this.posLength = const Value.absent(),
    this.posPrefix = const Value.absent(),
    this.posSuffix = const Value.absent(),
    this.posVersion = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.timeSpentMs = const Value.absent(),
    this.orphaned = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChapterStateCompanion.insert({
    required String novelId,
    required String chapterPath,
    this.read = const Value.absent(),
    this.bookmark = const Value.absent(),
    this.posOffset = const Value.absent(),
    this.posLength = const Value.absent(),
    this.posPrefix = const Value.absent(),
    this.posSuffix = const Value.absent(),
    this.posVersion = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.timeSpentMs = const Value.absent(),
    this.orphaned = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       chapterPath = Value(chapterPath),
       updatedAt = Value(updatedAt);
  static Insertable<ChapterStateRow> custom({
    Expression<String>? novelId,
    Expression<String>? chapterPath,
    Expression<bool>? read,
    Expression<bool>? bookmark,
    Expression<int>? posOffset,
    Expression<int>? posLength,
    Expression<String>? posPrefix,
    Expression<String>? posSuffix,
    Expression<int>? posVersion,
    Expression<int>? lastReadAt,
    Expression<int>? timeSpentMs,
    Expression<bool>? orphaned,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (chapterPath != null) 'chapter_path': chapterPath,
      if (read != null) 'read': read,
      if (bookmark != null) 'bookmark': bookmark,
      if (posOffset != null) 'pos_offset': posOffset,
      if (posLength != null) 'pos_length': posLength,
      if (posPrefix != null) 'pos_prefix': posPrefix,
      if (posSuffix != null) 'pos_suffix': posSuffix,
      if (posVersion != null) 'pos_version': posVersion,
      if (lastReadAt != null) 'last_read_at': lastReadAt,
      if (timeSpentMs != null) 'time_spent_ms': timeSpentMs,
      if (orphaned != null) 'orphaned': orphaned,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChapterStateCompanion copyWith({
    Value<String>? novelId,
    Value<String>? chapterPath,
    Value<bool>? read,
    Value<bool>? bookmark,
    Value<int?>? posOffset,
    Value<int?>? posLength,
    Value<String?>? posPrefix,
    Value<String?>? posSuffix,
    Value<int?>? posVersion,
    Value<DateTime?>? lastReadAt,
    Value<int>? timeSpentMs,
    Value<bool>? orphaned,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ChapterStateCompanion(
      novelId: novelId ?? this.novelId,
      chapterPath: chapterPath ?? this.chapterPath,
      read: read ?? this.read,
      bookmark: bookmark ?? this.bookmark,
      posOffset: posOffset ?? this.posOffset,
      posLength: posLength ?? this.posLength,
      posPrefix: posPrefix ?? this.posPrefix,
      posSuffix: posSuffix ?? this.posSuffix,
      posVersion: posVersion ?? this.posVersion,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      timeSpentMs: timeSpentMs ?? this.timeSpentMs,
      orphaned: orphaned ?? this.orphaned,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterPath.present) {
      map['chapter_path'] = Variable<String>(chapterPath.value);
    }
    if (read.present) {
      map['read'] = Variable<bool>(read.value);
    }
    if (bookmark.present) {
      map['bookmark'] = Variable<bool>(bookmark.value);
    }
    if (posOffset.present) {
      map['pos_offset'] = Variable<int>(posOffset.value);
    }
    if (posLength.present) {
      map['pos_length'] = Variable<int>(posLength.value);
    }
    if (posPrefix.present) {
      map['pos_prefix'] = Variable<String>(posPrefix.value);
    }
    if (posSuffix.present) {
      map['pos_suffix'] = Variable<String>(posSuffix.value);
    }
    if (posVersion.present) {
      map['pos_version'] = Variable<int>(posVersion.value);
    }
    if (lastReadAt.present) {
      map['last_read_at'] = Variable<int>(
        $ChapterStateTable.$converterlastReadAtn.toSql(lastReadAt.value),
      );
    }
    if (timeSpentMs.present) {
      map['time_spent_ms'] = Variable<int>(timeSpentMs.value);
    }
    if (orphaned.present) {
      map['orphaned'] = Variable<bool>(orphaned.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $ChapterStateTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChapterStateCompanion(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('read: $read, ')
          ..write('bookmark: $bookmark, ')
          ..write('posOffset: $posOffset, ')
          ..write('posLength: $posLength, ')
          ..write('posPrefix: $posPrefix, ')
          ..write('posSuffix: $posSuffix, ')
          ..write('posVersion: $posVersion, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('timeSpentMs: $timeSpentMs, ')
          ..write('orphaned: $orphaned, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NovelSettingTable extends NovelSetting
    with TableInfo<$NovelSettingTable, NovelSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NovelSettingTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($NovelSettingTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [novelId, key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'novel_setting';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, key};
  @override
  NovelSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NovelSettingRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: $NovelSettingTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
    );
  }

  @override
  $NovelSettingTable createAlias(String alias) {
    return $NovelSettingTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
}

class NovelSettingRow extends DataClass implements Insertable<NovelSettingRow> {
  final String novelId;
  final String key;
  final String value;
  final DateTime updatedAt;
  const NovelSettingRow({
    required this.novelId,
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    {
      map['updated_at'] = Variable<int>(
        $NovelSettingTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    return map;
  }

  NovelSettingCompanion toCompanion(bool nullToAbsent) {
    return NovelSettingCompanion(
      novelId: Value(novelId),
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory NovelSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NovelSettingRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  NovelSettingRow copyWith({
    String? novelId,
    String? key,
    String? value,
    DateTime? updatedAt,
  }) => NovelSettingRow(
    novelId: novelId ?? this.novelId,
    key: key ?? this.key,
    value: value ?? this.value,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  NovelSettingRow copyWithCompanion(NovelSettingCompanion data) {
    return NovelSettingRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NovelSettingRow(')
          ..write('novelId: $novelId, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(novelId, key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NovelSettingRow &&
          other.novelId == this.novelId &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class NovelSettingCompanion extends UpdateCompanion<NovelSettingRow> {
  final Value<String> novelId;
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const NovelSettingCompanion({
    this.novelId = const Value.absent(),
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NovelSettingCompanion.insert({
    required String novelId,
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<NovelSettingRow> custom({
    Expression<String>? novelId,
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NovelSettingCompanion copyWith({
    Value<String>? novelId,
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return NovelSettingCompanion(
      novelId: novelId ?? this.novelId,
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $NovelSettingTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NovelSettingCompanion(')
          ..write('novelId: $novelId, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryTable extends Category
    with TableInfo<$CategoryTable, CategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<int> sort = GeneratedColumn<int>(
    'sort',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<bool> excludeFromUpdates = GeneratedColumn<bool>(
    'exclude_from_updates',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_from_updates" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> createdAt =
      GeneratedColumn<int>(
        'created_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CategoryTable.$convertercreatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($CategoryTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($CategoryTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    sort,
    excludeFromUpdates,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category';
  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort'],
      )!,
      excludeFromUpdates: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_from_updates'],
      )!,
      createdAt: $CategoryTable.$convertercreatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}created_at'],
        )!,
      ),
      updatedAt: $CategoryTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $CategoryTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
    );
  }

  @override
  $CategoryTable createAlias(String alias) {
    return $CategoryTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercreatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterdeletedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class CategoryRow extends DataClass implements Insertable<CategoryRow> {
  final String id;
  final String name;
  final int sort;

  /// Novels in this category are left out of library updates (e.g. Dropped, Archive).
  final bool excludeFromUpdates;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const CategoryRow({
    required this.id,
    required this.name,
    required this.sort,
    required this.excludeFromUpdates,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['sort'] = Variable<int>(sort);
    map['exclude_from_updates'] = Variable<bool>(excludeFromUpdates);
    {
      map['created_at'] = Variable<int>(
        $CategoryTable.$convertercreatedAt.toSql(createdAt),
      );
    }
    {
      map['updated_at'] = Variable<int>(
        $CategoryTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
        $CategoryTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    return map;
  }

  CategoryCompanion toCompanion(bool nullToAbsent) {
    return CategoryCompanion(
      id: Value(id),
      name: Value(name),
      sort: Value(sort),
      excludeFromUpdates: Value(excludeFromUpdates),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory CategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      sort: serializer.fromJson<int>(json['sort']),
      excludeFromUpdates: serializer.fromJson<bool>(json['excludeFromUpdates']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'sort': serializer.toJson<int>(sort),
      'excludeFromUpdates': serializer.toJson<bool>(excludeFromUpdates),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  CategoryRow copyWith({
    String? id,
    String? name,
    int? sort,
    bool? excludeFromUpdates,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => CategoryRow(
    id: id ?? this.id,
    name: name ?? this.name,
    sort: sort ?? this.sort,
    excludeFromUpdates: excludeFromUpdates ?? this.excludeFromUpdates,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  CategoryRow copyWithCompanion(CategoryCompanion data) {
    return CategoryRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      sort: data.sort.present ? data.sort.value : this.sort,
      excludeFromUpdates: data.excludeFromUpdates.present
          ? data.excludeFromUpdates.value
          : this.excludeFromUpdates,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sort: $sort, ')
          ..write('excludeFromUpdates: $excludeFromUpdates, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    sort,
    excludeFromUpdates,
    createdAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.sort == this.sort &&
          other.excludeFromUpdates == this.excludeFromUpdates &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class CategoryCompanion extends UpdateCompanion<CategoryRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> sort;
  final Value<bool> excludeFromUpdates;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const CategoryCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.sort = const Value.absent(),
    this.excludeFromUpdates = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryCompanion.insert({
    required String id,
    required String name,
    required int sort,
    this.excludeFromUpdates = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       sort = Value(sort),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CategoryRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? sort,
    Expression<bool>? excludeFromUpdates,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (sort != null) 'sort': sort,
      if (excludeFromUpdates != null)
        'exclude_from_updates': excludeFromUpdates,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? sort,
    Value<bool>? excludeFromUpdates,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return CategoryCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      sort: sort ?? this.sort,
      excludeFromUpdates: excludeFromUpdates ?? this.excludeFromUpdates,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sort.present) {
      map['sort'] = Variable<int>(sort.value);
    }
    if (excludeFromUpdates.present) {
      map['exclude_from_updates'] = Variable<bool>(excludeFromUpdates.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(
        $CategoryTable.$convertercreatedAt.toSql(createdAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $CategoryTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
        $CategoryTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sort: $sort, ')
          ..write('excludeFromUpdates: $excludeFromUpdates, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NovelCategoryTable extends NovelCategory
    with TableInfo<$NovelCategoryTable, NovelCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NovelCategoryTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES category (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($NovelCategoryTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($NovelCategoryTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    novelId,
    categoryId,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'novel_category';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, categoryId};
  @override
  NovelCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NovelCategoryRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      updatedAt: $NovelCategoryTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $NovelCategoryTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
    );
  }

  @override
  $NovelCategoryTable createAlias(String alias) {
    return $NovelCategoryTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterdeletedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class NovelCategoryRow extends DataClass
    implements Insertable<NovelCategoryRow> {
  final String novelId;
  final String categoryId;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const NovelCategoryRow({
    required this.novelId,
    required this.categoryId,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    map['category_id'] = Variable<String>(categoryId);
    {
      map['updated_at'] = Variable<int>(
        $NovelCategoryTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
        $NovelCategoryTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    return map;
  }

  NovelCategoryCompanion toCompanion(bool nullToAbsent) {
    return NovelCategoryCompanion(
      novelId: Value(novelId),
      categoryId: Value(categoryId),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory NovelCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NovelCategoryRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'categoryId': serializer.toJson<String>(categoryId),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  NovelCategoryRow copyWith({
    String? novelId,
    String? categoryId,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => NovelCategoryRow(
    novelId: novelId ?? this.novelId,
    categoryId: categoryId ?? this.categoryId,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  NovelCategoryRow copyWithCompanion(NovelCategoryCompanion data) {
    return NovelCategoryRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NovelCategoryRow(')
          ..write('novelId: $novelId, ')
          ..write('categoryId: $categoryId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(novelId, categoryId, updatedAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NovelCategoryRow &&
          other.novelId == this.novelId &&
          other.categoryId == this.categoryId &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class NovelCategoryCompanion extends UpdateCompanion<NovelCategoryRow> {
  final Value<String> novelId;
  final Value<String> categoryId;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const NovelCategoryCompanion({
    this.novelId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NovelCategoryCompanion.insert({
    required String novelId,
    required String categoryId,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       categoryId = Value(categoryId),
       updatedAt = Value(updatedAt);
  static Insertable<NovelCategoryRow> custom({
    Expression<String>? novelId,
    Expression<String>? categoryId,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (categoryId != null) 'category_id': categoryId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NovelCategoryCompanion copyWith({
    Value<String>? novelId,
    Value<String>? categoryId,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return NovelCategoryCompanion(
      novelId: novelId ?? this.novelId,
      categoryId: categoryId ?? this.categoryId,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $NovelCategoryTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
        $NovelCategoryTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NovelCategoryCompanion(')
          ..write('novelId: $novelId, ')
          ..write('categoryId: $categoryId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RepositoryTable extends Repository
    with TableInfo<$RepositoryTable, RepositoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RepositoryTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> addedAt =
      GeneratedColumn<int>(
        'added_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RepositoryTable.$converteraddedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RepositoryTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($RepositoryTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    url,
    enabled,
    addedAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'repository';
  @override
  Set<GeneratedColumn> get $primaryKey => {url};
  @override
  RepositoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RepositoryRow(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      addedAt: $RepositoryTable.$converteraddedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}added_at'],
        )!,
      ),
      updatedAt: $RepositoryTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $RepositoryTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
    );
  }

  @override
  $RepositoryTable createAlias(String alias) {
    return $RepositoryTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converteraddedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterdeletedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class RepositoryRow extends DataClass implements Insertable<RepositoryRow> {
  final String url;
  final bool enabled;
  final DateTime addedAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const RepositoryRow({
    required this.url,
    required this.enabled,
    required this.addedAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['enabled'] = Variable<bool>(enabled);
    {
      map['added_at'] = Variable<int>(
        $RepositoryTable.$converteraddedAt.toSql(addedAt),
      );
    }
    {
      map['updated_at'] = Variable<int>(
        $RepositoryTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
        $RepositoryTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    return map;
  }

  RepositoryCompanion toCompanion(bool nullToAbsent) {
    return RepositoryCompanion(
      url: Value(url),
      enabled: Value(enabled),
      addedAt: Value(addedAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory RepositoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RepositoryRow(
      url: serializer.fromJson<String>(json['url']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'enabled': serializer.toJson<bool>(enabled),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  RepositoryRow copyWith({
    String? url,
    bool? enabled,
    DateTime? addedAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => RepositoryRow(
    url: url ?? this.url,
    enabled: enabled ?? this.enabled,
    addedAt: addedAt ?? this.addedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  RepositoryRow copyWithCompanion(RepositoryCompanion data) {
    return RepositoryRow(
      url: data.url.present ? data.url.value : this.url,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RepositoryRow(')
          ..write('url: $url, ')
          ..write('enabled: $enabled, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(url, enabled, addedAt, updatedAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RepositoryRow &&
          other.url == this.url &&
          other.enabled == this.enabled &&
          other.addedAt == this.addedAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class RepositoryCompanion extends UpdateCompanion<RepositoryRow> {
  final Value<String> url;
  final Value<bool> enabled;
  final Value<DateTime> addedAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const RepositoryCompanion({
    this.url = const Value.absent(),
    this.enabled = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RepositoryCompanion.insert({
    required String url,
    this.enabled = const Value.absent(),
    required DateTime addedAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       addedAt = Value(addedAt),
       updatedAt = Value(updatedAt);
  static Insertable<RepositoryRow> custom({
    Expression<String>? url,
    Expression<bool>? enabled,
    Expression<int>? addedAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (enabled != null) 'enabled': enabled,
      if (addedAt != null) 'added_at': addedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RepositoryCompanion copyWith({
    Value<String>? url,
    Value<bool>? enabled,
    Value<DateTime>? addedAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return RepositoryCompanion(
      url: url ?? this.url,
      enabled: enabled ?? this.enabled,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(
        $RepositoryTable.$converteraddedAt.toSql(addedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $RepositoryTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
        $RepositoryTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RepositoryCompanion(')
          ..write('url: $url, ')
          ..write('enabled: $enabled, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InstalledPluginTable extends InstalledPlugin
    with TableInfo<$InstalledPluginTable, InstalledPluginRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InstalledPluginTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> repositoryUrl = GeneratedColumn<String>(
    'repository_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> lang = GeneratedColumn<String>(
    'lang',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> site = GeneratedColumn<String>(
    'site',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> iconUrl = GeneratedColumn<String>(
    'icon_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> customJs = GeneratedColumn<String>(
    'custom_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> customCss = GeneratedColumn<String>(
    'custom_css',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> installedAt =
      GeneratedColumn<int>(
        'installed_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($InstalledPluginTable.$converterinstalledAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($InstalledPluginTable.$converterupdatedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> deletedAt =
      GeneratedColumn<int>(
        'deleted_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($InstalledPluginTable.$converterdeletedAtn);
  @override
  List<GeneratedColumn> get $columns => [
    pluginId,
    repositoryUrl,
    name,
    version,
    lang,
    site,
    iconUrl,
    code,
    customJs,
    customCss,
    installedAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'installed_plugin';
  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId};
  @override
  InstalledPluginRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InstalledPluginRow(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      repositoryUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repository_url'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      lang: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lang'],
      ),
      site: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}site'],
      ),
      iconUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_url'],
      ),
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      customJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_js'],
      ),
      customCss: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_css'],
      ),
      installedAt: $InstalledPluginTable.$converterinstalledAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}installed_at'],
        )!,
      ),
      updatedAt: $InstalledPluginTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
      deletedAt: $InstalledPluginTable.$converterdeletedAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}deleted_at'],
        ),
      ),
    );
  }

  @override
  $InstalledPluginTable createAlias(String alias) {
    return $InstalledPluginTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterinstalledAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterdeletedAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterdeletedAtn =
      NullAwareTypeConverter.wrap($converterdeletedAt);
}

class InstalledPluginRow extends DataClass
    implements Insertable<InstalledPluginRow> {
  final String pluginId;
  final String? repositoryUrl;
  final String name;
  final String version;
  final String? lang;
  final String? site;
  final String? iconUrl;
  final String code;
  final String? customJs;
  final String? customCss;
  final DateTime installedAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  const InstalledPluginRow({
    required this.pluginId,
    this.repositoryUrl,
    required this.name,
    required this.version,
    this.lang,
    this.site,
    this.iconUrl,
    required this.code,
    this.customJs,
    this.customCss,
    required this.installedAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    if (!nullToAbsent || repositoryUrl != null) {
      map['repository_url'] = Variable<String>(repositoryUrl);
    }
    map['name'] = Variable<String>(name);
    map['version'] = Variable<String>(version);
    if (!nullToAbsent || lang != null) {
      map['lang'] = Variable<String>(lang);
    }
    if (!nullToAbsent || site != null) {
      map['site'] = Variable<String>(site);
    }
    if (!nullToAbsent || iconUrl != null) {
      map['icon_url'] = Variable<String>(iconUrl);
    }
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || customJs != null) {
      map['custom_js'] = Variable<String>(customJs);
    }
    if (!nullToAbsent || customCss != null) {
      map['custom_css'] = Variable<String>(customCss);
    }
    {
      map['installed_at'] = Variable<int>(
        $InstalledPluginTable.$converterinstalledAt.toSql(installedAt),
      );
    }
    {
      map['updated_at'] = Variable<int>(
        $InstalledPluginTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(
        $InstalledPluginTable.$converterdeletedAtn.toSql(deletedAt),
      );
    }
    return map;
  }

  InstalledPluginCompanion toCompanion(bool nullToAbsent) {
    return InstalledPluginCompanion(
      pluginId: Value(pluginId),
      repositoryUrl: repositoryUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(repositoryUrl),
      name: Value(name),
      version: Value(version),
      lang: lang == null && nullToAbsent ? const Value.absent() : Value(lang),
      site: site == null && nullToAbsent ? const Value.absent() : Value(site),
      iconUrl: iconUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(iconUrl),
      code: Value(code),
      customJs: customJs == null && nullToAbsent
          ? const Value.absent()
          : Value(customJs),
      customCss: customCss == null && nullToAbsent
          ? const Value.absent()
          : Value(customCss),
      installedAt: Value(installedAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory InstalledPluginRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InstalledPluginRow(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      repositoryUrl: serializer.fromJson<String?>(json['repositoryUrl']),
      name: serializer.fromJson<String>(json['name']),
      version: serializer.fromJson<String>(json['version']),
      lang: serializer.fromJson<String?>(json['lang']),
      site: serializer.fromJson<String?>(json['site']),
      iconUrl: serializer.fromJson<String?>(json['iconUrl']),
      code: serializer.fromJson<String>(json['code']),
      customJs: serializer.fromJson<String?>(json['customJs']),
      customCss: serializer.fromJson<String?>(json['customCss']),
      installedAt: serializer.fromJson<DateTime>(json['installedAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'repositoryUrl': serializer.toJson<String?>(repositoryUrl),
      'name': serializer.toJson<String>(name),
      'version': serializer.toJson<String>(version),
      'lang': serializer.toJson<String?>(lang),
      'site': serializer.toJson<String?>(site),
      'iconUrl': serializer.toJson<String?>(iconUrl),
      'code': serializer.toJson<String>(code),
      'customJs': serializer.toJson<String?>(customJs),
      'customCss': serializer.toJson<String?>(customCss),
      'installedAt': serializer.toJson<DateTime>(installedAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
    };
  }

  InstalledPluginRow copyWith({
    String? pluginId,
    Value<String?> repositoryUrl = const Value.absent(),
    String? name,
    String? version,
    Value<String?> lang = const Value.absent(),
    Value<String?> site = const Value.absent(),
    Value<String?> iconUrl = const Value.absent(),
    String? code,
    Value<String?> customJs = const Value.absent(),
    Value<String?> customCss = const Value.absent(),
    DateTime? installedAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
  }) => InstalledPluginRow(
    pluginId: pluginId ?? this.pluginId,
    repositoryUrl: repositoryUrl.present
        ? repositoryUrl.value
        : this.repositoryUrl,
    name: name ?? this.name,
    version: version ?? this.version,
    lang: lang.present ? lang.value : this.lang,
    site: site.present ? site.value : this.site,
    iconUrl: iconUrl.present ? iconUrl.value : this.iconUrl,
    code: code ?? this.code,
    customJs: customJs.present ? customJs.value : this.customJs,
    customCss: customCss.present ? customCss.value : this.customCss,
    installedAt: installedAt ?? this.installedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  InstalledPluginRow copyWithCompanion(InstalledPluginCompanion data) {
    return InstalledPluginRow(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      repositoryUrl: data.repositoryUrl.present
          ? data.repositoryUrl.value
          : this.repositoryUrl,
      name: data.name.present ? data.name.value : this.name,
      version: data.version.present ? data.version.value : this.version,
      lang: data.lang.present ? data.lang.value : this.lang,
      site: data.site.present ? data.site.value : this.site,
      iconUrl: data.iconUrl.present ? data.iconUrl.value : this.iconUrl,
      code: data.code.present ? data.code.value : this.code,
      customJs: data.customJs.present ? data.customJs.value : this.customJs,
      customCss: data.customCss.present ? data.customCss.value : this.customCss,
      installedAt: data.installedAt.present
          ? data.installedAt.value
          : this.installedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPluginRow(')
          ..write('pluginId: $pluginId, ')
          ..write('repositoryUrl: $repositoryUrl, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('lang: $lang, ')
          ..write('site: $site, ')
          ..write('iconUrl: $iconUrl, ')
          ..write('code: $code, ')
          ..write('customJs: $customJs, ')
          ..write('customCss: $customCss, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    pluginId,
    repositoryUrl,
    name,
    version,
    lang,
    site,
    iconUrl,
    code,
    customJs,
    customCss,
    installedAt,
    updatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InstalledPluginRow &&
          other.pluginId == this.pluginId &&
          other.repositoryUrl == this.repositoryUrl &&
          other.name == this.name &&
          other.version == this.version &&
          other.lang == this.lang &&
          other.site == this.site &&
          other.iconUrl == this.iconUrl &&
          other.code == this.code &&
          other.customJs == this.customJs &&
          other.customCss == this.customCss &&
          other.installedAt == this.installedAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class InstalledPluginCompanion extends UpdateCompanion<InstalledPluginRow> {
  final Value<String> pluginId;
  final Value<String?> repositoryUrl;
  final Value<String> name;
  final Value<String> version;
  final Value<String?> lang;
  final Value<String?> site;
  final Value<String?> iconUrl;
  final Value<String> code;
  final Value<String?> customJs;
  final Value<String?> customCss;
  final Value<DateTime> installedAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rowid;
  const InstalledPluginCompanion({
    this.pluginId = const Value.absent(),
    this.repositoryUrl = const Value.absent(),
    this.name = const Value.absent(),
    this.version = const Value.absent(),
    this.lang = const Value.absent(),
    this.site = const Value.absent(),
    this.iconUrl = const Value.absent(),
    this.code = const Value.absent(),
    this.customJs = const Value.absent(),
    this.customCss = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InstalledPluginCompanion.insert({
    required String pluginId,
    this.repositoryUrl = const Value.absent(),
    required String name,
    required String version,
    this.lang = const Value.absent(),
    this.site = const Value.absent(),
    this.iconUrl = const Value.absent(),
    required String code,
    this.customJs = const Value.absent(),
    this.customCss = const Value.absent(),
    required DateTime installedAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       name = Value(name),
       version = Value(version),
       code = Value(code),
       installedAt = Value(installedAt),
       updatedAt = Value(updatedAt);
  static Insertable<InstalledPluginRow> custom({
    Expression<String>? pluginId,
    Expression<String>? repositoryUrl,
    Expression<String>? name,
    Expression<String>? version,
    Expression<String>? lang,
    Expression<String>? site,
    Expression<String>? iconUrl,
    Expression<String>? code,
    Expression<String>? customJs,
    Expression<String>? customCss,
    Expression<int>? installedAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (repositoryUrl != null) 'repository_url': repositoryUrl,
      if (name != null) 'name': name,
      if (version != null) 'version': version,
      if (lang != null) 'lang': lang,
      if (site != null) 'site': site,
      if (iconUrl != null) 'icon_url': iconUrl,
      if (code != null) 'code': code,
      if (customJs != null) 'custom_js': customJs,
      if (customCss != null) 'custom_css': customCss,
      if (installedAt != null) 'installed_at': installedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InstalledPluginCompanion copyWith({
    Value<String>? pluginId,
    Value<String?>? repositoryUrl,
    Value<String>? name,
    Value<String>? version,
    Value<String?>? lang,
    Value<String?>? site,
    Value<String?>? iconUrl,
    Value<String>? code,
    Value<String?>? customJs,
    Value<String?>? customCss,
    Value<DateTime>? installedAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rowid,
  }) {
    return InstalledPluginCompanion(
      pluginId: pluginId ?? this.pluginId,
      repositoryUrl: repositoryUrl ?? this.repositoryUrl,
      name: name ?? this.name,
      version: version ?? this.version,
      lang: lang ?? this.lang,
      site: site ?? this.site,
      iconUrl: iconUrl ?? this.iconUrl,
      code: code ?? this.code,
      customJs: customJs ?? this.customJs,
      customCss: customCss ?? this.customCss,
      installedAt: installedAt ?? this.installedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (repositoryUrl.present) {
      map['repository_url'] = Variable<String>(repositoryUrl.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (lang.present) {
      map['lang'] = Variable<String>(lang.value);
    }
    if (site.present) {
      map['site'] = Variable<String>(site.value);
    }
    if (iconUrl.present) {
      map['icon_url'] = Variable<String>(iconUrl.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (customJs.present) {
      map['custom_js'] = Variable<String>(customJs.value);
    }
    if (customCss.present) {
      map['custom_css'] = Variable<String>(customCss.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<int>(
        $InstalledPluginTable.$converterinstalledAt.toSql(installedAt.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $InstalledPluginTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(
        $InstalledPluginTable.$converterdeletedAtn.toSql(deletedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InstalledPluginCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('repositoryUrl: $repositoryUrl, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('lang: $lang, ')
          ..write('site: $site, ')
          ..write('iconUrl: $iconUrl, ')
          ..write('code: $code, ')
          ..write('customJs: $customJs, ')
          ..write('customCss: $customCss, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookFolderVolumeTable extends BookFolderVolume
    with TableInfo<$BookFolderVolumeTable, BookFolderVolumeRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookFolderVolumeTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('local'),
  );
  @override
  late final GeneratedColumn<String> novelFolder = GeneratedColumn<String>(
    'novel_folder',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<int> modifiedMs = GeneratedColumn<int>(
    'modified_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> book = GeneratedColumn<String>(
    'book',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<bool> missing = GeneratedColumn<bool>(
    'missing',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("missing" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    folderId,
    novelFolder,
    fileName,
    size,
    modifiedMs,
    sha256,
    book,
    missing,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_folder_volume';
  @override
  Set<GeneratedColumn> get $primaryKey => {folderId, novelFolder, fileName};
  @override
  BookFolderVolumeRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookFolderVolumeRow(
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      novelFolder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_folder'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      modifiedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}modified_ms'],
      ),
      sha256: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256'],
      )!,
      book: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book'],
      )!,
      missing: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}missing'],
      )!,
    );
  }

  @override
  $BookFolderVolumeTable createAlias(String alias) {
    return $BookFolderVolumeTable(attachedDatabase, alias);
  }
}

class BookFolderVolumeRow extends DataClass
    implements Insertable<BookFolderVolumeRow> {
  /// The book folder (its source id): 'local' or 'folder:<uuid>' (v8).
  final String folderId;
  final String novelFolder;
  final String fileName;

  /// Bytes; -1 when the folder didn't say.
  final int size;

  /// Null when the folder didn't say.
  final int? modifiedMs;
  final String sha256;

  /// The parsed book (JSON): spine, chapters, series position, cover.
  final String book;
  final bool missing;
  const BookFolderVolumeRow({
    required this.folderId,
    required this.novelFolder,
    required this.fileName,
    required this.size,
    this.modifiedMs,
    required this.sha256,
    required this.book,
    required this.missing,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['folder_id'] = Variable<String>(folderId);
    map['novel_folder'] = Variable<String>(novelFolder);
    map['file_name'] = Variable<String>(fileName);
    map['size'] = Variable<int>(size);
    if (!nullToAbsent || modifiedMs != null) {
      map['modified_ms'] = Variable<int>(modifiedMs);
    }
    map['sha256'] = Variable<String>(sha256);
    map['book'] = Variable<String>(book);
    map['missing'] = Variable<bool>(missing);
    return map;
  }

  BookFolderVolumeCompanion toCompanion(bool nullToAbsent) {
    return BookFolderVolumeCompanion(
      folderId: Value(folderId),
      novelFolder: Value(novelFolder),
      fileName: Value(fileName),
      size: Value(size),
      modifiedMs: modifiedMs == null && nullToAbsent
          ? const Value.absent()
          : Value(modifiedMs),
      sha256: Value(sha256),
      book: Value(book),
      missing: Value(missing),
    );
  }

  factory BookFolderVolumeRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookFolderVolumeRow(
      folderId: serializer.fromJson<String>(json['folderId']),
      novelFolder: serializer.fromJson<String>(json['novelFolder']),
      fileName: serializer.fromJson<String>(json['fileName']),
      size: serializer.fromJson<int>(json['size']),
      modifiedMs: serializer.fromJson<int?>(json['modifiedMs']),
      sha256: serializer.fromJson<String>(json['sha256']),
      book: serializer.fromJson<String>(json['book']),
      missing: serializer.fromJson<bool>(json['missing']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'folderId': serializer.toJson<String>(folderId),
      'novelFolder': serializer.toJson<String>(novelFolder),
      'fileName': serializer.toJson<String>(fileName),
      'size': serializer.toJson<int>(size),
      'modifiedMs': serializer.toJson<int?>(modifiedMs),
      'sha256': serializer.toJson<String>(sha256),
      'book': serializer.toJson<String>(book),
      'missing': serializer.toJson<bool>(missing),
    };
  }

  BookFolderVolumeRow copyWith({
    String? folderId,
    String? novelFolder,
    String? fileName,
    int? size,
    Value<int?> modifiedMs = const Value.absent(),
    String? sha256,
    String? book,
    bool? missing,
  }) => BookFolderVolumeRow(
    folderId: folderId ?? this.folderId,
    novelFolder: novelFolder ?? this.novelFolder,
    fileName: fileName ?? this.fileName,
    size: size ?? this.size,
    modifiedMs: modifiedMs.present ? modifiedMs.value : this.modifiedMs,
    sha256: sha256 ?? this.sha256,
    book: book ?? this.book,
    missing: missing ?? this.missing,
  );
  BookFolderVolumeRow copyWithCompanion(BookFolderVolumeCompanion data) {
    return BookFolderVolumeRow(
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      novelFolder: data.novelFolder.present
          ? data.novelFolder.value
          : this.novelFolder,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      size: data.size.present ? data.size.value : this.size,
      modifiedMs: data.modifiedMs.present
          ? data.modifiedMs.value
          : this.modifiedMs,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      book: data.book.present ? data.book.value : this.book,
      missing: data.missing.present ? data.missing.value : this.missing,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookFolderVolumeRow(')
          ..write('folderId: $folderId, ')
          ..write('novelFolder: $novelFolder, ')
          ..write('fileName: $fileName, ')
          ..write('size: $size, ')
          ..write('modifiedMs: $modifiedMs, ')
          ..write('sha256: $sha256, ')
          ..write('book: $book, ')
          ..write('missing: $missing')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    folderId,
    novelFolder,
    fileName,
    size,
    modifiedMs,
    sha256,
    book,
    missing,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookFolderVolumeRow &&
          other.folderId == this.folderId &&
          other.novelFolder == this.novelFolder &&
          other.fileName == this.fileName &&
          other.size == this.size &&
          other.modifiedMs == this.modifiedMs &&
          other.sha256 == this.sha256 &&
          other.book == this.book &&
          other.missing == this.missing);
}

class BookFolderVolumeCompanion extends UpdateCompanion<BookFolderVolumeRow> {
  final Value<String> folderId;
  final Value<String> novelFolder;
  final Value<String> fileName;
  final Value<int> size;
  final Value<int?> modifiedMs;
  final Value<String> sha256;
  final Value<String> book;
  final Value<bool> missing;
  final Value<int> rowid;
  const BookFolderVolumeCompanion({
    this.folderId = const Value.absent(),
    this.novelFolder = const Value.absent(),
    this.fileName = const Value.absent(),
    this.size = const Value.absent(),
    this.modifiedMs = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.book = const Value.absent(),
    this.missing = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookFolderVolumeCompanion.insert({
    this.folderId = const Value.absent(),
    required String novelFolder,
    required String fileName,
    required int size,
    this.modifiedMs = const Value.absent(),
    required String sha256,
    required String book,
    this.missing = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : novelFolder = Value(novelFolder),
       fileName = Value(fileName),
       size = Value(size),
       sha256 = Value(sha256),
       book = Value(book);
  static Insertable<BookFolderVolumeRow> custom({
    Expression<String>? folderId,
    Expression<String>? novelFolder,
    Expression<String>? fileName,
    Expression<int>? size,
    Expression<int>? modifiedMs,
    Expression<String>? sha256,
    Expression<String>? book,
    Expression<bool>? missing,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (folderId != null) 'folder_id': folderId,
      if (novelFolder != null) 'novel_folder': novelFolder,
      if (fileName != null) 'file_name': fileName,
      if (size != null) 'size': size,
      if (modifiedMs != null) 'modified_ms': modifiedMs,
      if (sha256 != null) 'sha256': sha256,
      if (book != null) 'book': book,
      if (missing != null) 'missing': missing,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookFolderVolumeCompanion copyWith({
    Value<String>? folderId,
    Value<String>? novelFolder,
    Value<String>? fileName,
    Value<int>? size,
    Value<int?>? modifiedMs,
    Value<String>? sha256,
    Value<String>? book,
    Value<bool>? missing,
    Value<int>? rowid,
  }) {
    return BookFolderVolumeCompanion(
      folderId: folderId ?? this.folderId,
      novelFolder: novelFolder ?? this.novelFolder,
      fileName: fileName ?? this.fileName,
      size: size ?? this.size,
      modifiedMs: modifiedMs ?? this.modifiedMs,
      sha256: sha256 ?? this.sha256,
      book: book ?? this.book,
      missing: missing ?? this.missing,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (novelFolder.present) {
      map['novel_folder'] = Variable<String>(novelFolder.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (modifiedMs.present) {
      map['modified_ms'] = Variable<int>(modifiedMs.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (book.present) {
      map['book'] = Variable<String>(book.value);
    }
    if (missing.present) {
      map['missing'] = Variable<bool>(missing.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookFolderVolumeCompanion(')
          ..write('folderId: $folderId, ')
          ..write('novelFolder: $novelFolder, ')
          ..write('fileName: $fileName, ')
          ..write('size: $size, ')
          ..write('modifiedMs: $modifiedMs, ')
          ..write('sha256: $sha256, ')
          ..write('book: $book, ')
          ..write('missing: $missing, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookFolderTable extends BookFolder
    with TableInfo<$BookFolderTable, BookFolderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookFolderTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
    'location',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> display = GeneratedColumn<String>(
    'display',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    kind,
    location,
    display,
    username,
    enabled,
    position,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_folder';
  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BookFolderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookFolderRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      location: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}location'],
      ),
      display: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display'],
      ),
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $BookFolderTable createAlias(String alias) {
    return $BookFolderTable(attachedDatabase, alias);
  }
}

class BookFolderRow extends DataClass implements Insertable<BookFolderRow> {
  final String id;
  final String name;

  /// 'device' or 'webdav'.
  final String kind;

  /// A path or Android folder URI, or the WebDAV address (ending with '/').
  final String? location;

  /// Where it is, for people ("primary:Books", "books.example.lan/").
  final String? display;

  /// WebDAV only; null means no login.
  final String? username;
  final bool enabled;

  /// Order in Repositories and Sources.
  final int position;
  const BookFolderRow({
    required this.id,
    required this.name,
    required this.kind,
    this.location,
    this.display,
    this.username,
    required this.enabled,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || location != null) {
      map['location'] = Variable<String>(location);
    }
    if (!nullToAbsent || display != null) {
      map['display'] = Variable<String>(display);
    }
    if (!nullToAbsent || username != null) {
      map['username'] = Variable<String>(username);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['position'] = Variable<int>(position);
    return map;
  }

  BookFolderCompanion toCompanion(bool nullToAbsent) {
    return BookFolderCompanion(
      id: Value(id),
      name: Value(name),
      kind: Value(kind),
      location: location == null && nullToAbsent
          ? const Value.absent()
          : Value(location),
      display: display == null && nullToAbsent
          ? const Value.absent()
          : Value(display),
      username: username == null && nullToAbsent
          ? const Value.absent()
          : Value(username),
      enabled: Value(enabled),
      position: Value(position),
    );
  }

  factory BookFolderRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookFolderRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      location: serializer.fromJson<String?>(json['location']),
      display: serializer.fromJson<String?>(json['display']),
      username: serializer.fromJson<String?>(json['username']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'location': serializer.toJson<String?>(location),
      'display': serializer.toJson<String?>(display),
      'username': serializer.toJson<String?>(username),
      'enabled': serializer.toJson<bool>(enabled),
      'position': serializer.toJson<int>(position),
    };
  }

  BookFolderRow copyWith({
    String? id,
    String? name,
    String? kind,
    Value<String?> location = const Value.absent(),
    Value<String?> display = const Value.absent(),
    Value<String?> username = const Value.absent(),
    bool? enabled,
    int? position,
  }) => BookFolderRow(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    location: location.present ? location.value : this.location,
    display: display.present ? display.value : this.display,
    username: username.present ? username.value : this.username,
    enabled: enabled ?? this.enabled,
    position: position ?? this.position,
  );
  BookFolderRow copyWithCompanion(BookFolderCompanion data) {
    return BookFolderRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      location: data.location.present ? data.location.value : this.location,
      display: data.display.present ? data.display.value : this.display,
      username: data.username.present ? data.username.value : this.username,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookFolderRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('location: $location, ')
          ..write('display: $display, ')
          ..write('username: $username, ')
          ..write('enabled: $enabled, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    kind,
    location,
    display,
    username,
    enabled,
    position,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookFolderRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.location == this.location &&
          other.display == this.display &&
          other.username == this.username &&
          other.enabled == this.enabled &&
          other.position == this.position);
}

class BookFolderCompanion extends UpdateCompanion<BookFolderRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> kind;
  final Value<String?> location;
  final Value<String?> display;
  final Value<String?> username;
  final Value<bool> enabled;
  final Value<int> position;
  final Value<int> rowid;
  const BookFolderCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.location = const Value.absent(),
    this.display = const Value.absent(),
    this.username = const Value.absent(),
    this.enabled = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookFolderCompanion.insert({
    required String id,
    required String name,
    required String kind,
    this.location = const Value.absent(),
    this.display = const Value.absent(),
    this.username = const Value.absent(),
    this.enabled = const Value.absent(),
    required int position,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       kind = Value(kind),
       position = Value(position);
  static Insertable<BookFolderRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<String>? location,
    Expression<String>? display,
    Expression<String>? username,
    Expression<bool>? enabled,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (location != null) 'location': location,
      if (display != null) 'display': display,
      if (username != null) 'username': username,
      if (enabled != null) 'enabled': enabled,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookFolderCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? kind,
    Value<String?>? location,
    Value<String?>? display,
    Value<String?>? username,
    Value<bool>? enabled,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return BookFolderCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      location: location ?? this.location,
      display: display ?? this.display,
      username: username ?? this.username,
      enabled: enabled ?? this.enabled,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (display.present) {
      map['display'] = Variable<String>(display.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookFolderCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('location: $location, ')
          ..write('display: $display, ')
          ..write('username: $username, ')
          ..write('enabled: $enabled, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingTable extends Setting with TableInfo<$SettingTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> updatedAt =
      GeneratedColumn<int>(
        'updated_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SettingTable.$converterupdatedAt);
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'setting';
  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: $SettingTable.$converterupdatedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}updated_at'],
        )!,
      ),
    );
  }

  @override
  $SettingTable createAlias(String alias) {
    return $SettingTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterupdatedAt = const EpochMs();
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  final DateTime updatedAt;
  const SettingRow({
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    {
      map['updated_at'] = Variable<int>(
        $SettingTable.$converterupdatedAt.toSql(updatedAt),
      );
    }
    return map;
  }

  SettingCompanion toCompanion(bool nullToAbsent) {
    return SettingCompanion(
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SettingRow copyWith({String? key, String? value, DateTime? updatedAt}) =>
      SettingRow(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SettingRow copyWithCompanion(SettingCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class SettingCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SettingCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingCompanion.insert({
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SettingCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(
        $SettingTable.$converterupdatedAt.toSql(updatedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChapterTable extends Chapter with TableInfo<$ChapterTable, ChapterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChapterTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<double> number = GeneratedColumn<double>(
    'number',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> section = GeneratedColumn<String>(
    'section',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('1'),
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> releaseTime = GeneratedColumn<String>(
    'release_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> scanlator = GeneratedColumn<String>(
    'scanlator',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    novelId,
    path,
    name,
    number,
    section,
    position,
    releaseTime,
    scanlator,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapter';
  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {novelId, path},
  ];
  @override
  ChapterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      number: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}number'],
      ),
      section: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}section'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      releaseTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}release_time'],
      ),
      scanlator: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scanlator'],
      ),
    );
  }

  @override
  $ChapterTable createAlias(String alias) {
    return $ChapterTable(attachedDatabase, alias);
  }
}

class ChapterRow extends DataClass implements Insertable<ChapterRow> {
  final int id;
  final String novelId;
  final String path;
  final String name;
  final double? number;
  final String section;
  final int position;
  final String? releaseTime;
  final String? scanlator;
  const ChapterRow({
    required this.id,
    required this.novelId,
    required this.path,
    required this.name,
    this.number,
    required this.section,
    required this.position,
    this.releaseTime,
    this.scanlator,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['novel_id'] = Variable<String>(novelId);
    map['path'] = Variable<String>(path);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || number != null) {
      map['number'] = Variable<double>(number);
    }
    map['section'] = Variable<String>(section);
    map['position'] = Variable<int>(position);
    if (!nullToAbsent || releaseTime != null) {
      map['release_time'] = Variable<String>(releaseTime);
    }
    if (!nullToAbsent || scanlator != null) {
      map['scanlator'] = Variable<String>(scanlator);
    }
    return map;
  }

  ChapterCompanion toCompanion(bool nullToAbsent) {
    return ChapterCompanion(
      id: Value(id),
      novelId: Value(novelId),
      path: Value(path),
      name: Value(name),
      number: number == null && nullToAbsent
          ? const Value.absent()
          : Value(number),
      section: Value(section),
      position: Value(position),
      releaseTime: releaseTime == null && nullToAbsent
          ? const Value.absent()
          : Value(releaseTime),
      scanlator: scanlator == null && nullToAbsent
          ? const Value.absent()
          : Value(scanlator),
    );
  }

  factory ChapterRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterRow(
      id: serializer.fromJson<int>(json['id']),
      novelId: serializer.fromJson<String>(json['novelId']),
      path: serializer.fromJson<String>(json['path']),
      name: serializer.fromJson<String>(json['name']),
      number: serializer.fromJson<double?>(json['number']),
      section: serializer.fromJson<String>(json['section']),
      position: serializer.fromJson<int>(json['position']),
      releaseTime: serializer.fromJson<String?>(json['releaseTime']),
      scanlator: serializer.fromJson<String?>(json['scanlator']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'novelId': serializer.toJson<String>(novelId),
      'path': serializer.toJson<String>(path),
      'name': serializer.toJson<String>(name),
      'number': serializer.toJson<double?>(number),
      'section': serializer.toJson<String>(section),
      'position': serializer.toJson<int>(position),
      'releaseTime': serializer.toJson<String?>(releaseTime),
      'scanlator': serializer.toJson<String?>(scanlator),
    };
  }

  ChapterRow copyWith({
    int? id,
    String? novelId,
    String? path,
    String? name,
    Value<double?> number = const Value.absent(),
    String? section,
    int? position,
    Value<String?> releaseTime = const Value.absent(),
    Value<String?> scanlator = const Value.absent(),
  }) => ChapterRow(
    id: id ?? this.id,
    novelId: novelId ?? this.novelId,
    path: path ?? this.path,
    name: name ?? this.name,
    number: number.present ? number.value : this.number,
    section: section ?? this.section,
    position: position ?? this.position,
    releaseTime: releaseTime.present ? releaseTime.value : this.releaseTime,
    scanlator: scanlator.present ? scanlator.value : this.scanlator,
  );
  ChapterRow copyWithCompanion(ChapterCompanion data) {
    return ChapterRow(
      id: data.id.present ? data.id.value : this.id,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      path: data.path.present ? data.path.value : this.path,
      name: data.name.present ? data.name.value : this.name,
      number: data.number.present ? data.number.value : this.number,
      section: data.section.present ? data.section.value : this.section,
      position: data.position.present ? data.position.value : this.position,
      releaseTime: data.releaseTime.present
          ? data.releaseTime.value
          : this.releaseTime,
      scanlator: data.scanlator.present ? data.scanlator.value : this.scanlator,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterRow(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('number: $number, ')
          ..write('section: $section, ')
          ..write('position: $position, ')
          ..write('releaseTime: $releaseTime, ')
          ..write('scanlator: $scanlator')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    novelId,
    path,
    name,
    number,
    section,
    position,
    releaseTime,
    scanlator,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterRow &&
          other.id == this.id &&
          other.novelId == this.novelId &&
          other.path == this.path &&
          other.name == this.name &&
          other.number == this.number &&
          other.section == this.section &&
          other.position == this.position &&
          other.releaseTime == this.releaseTime &&
          other.scanlator == this.scanlator);
}

class ChapterCompanion extends UpdateCompanion<ChapterRow> {
  final Value<int> id;
  final Value<String> novelId;
  final Value<String> path;
  final Value<String> name;
  final Value<double?> number;
  final Value<String> section;
  final Value<int> position;
  final Value<String?> releaseTime;
  final Value<String?> scanlator;
  const ChapterCompanion({
    this.id = const Value.absent(),
    this.novelId = const Value.absent(),
    this.path = const Value.absent(),
    this.name = const Value.absent(),
    this.number = const Value.absent(),
    this.section = const Value.absent(),
    this.position = const Value.absent(),
    this.releaseTime = const Value.absent(),
    this.scanlator = const Value.absent(),
  });
  ChapterCompanion.insert({
    this.id = const Value.absent(),
    required String novelId,
    required String path,
    required String name,
    this.number = const Value.absent(),
    this.section = const Value.absent(),
    required int position,
    this.releaseTime = const Value.absent(),
    this.scanlator = const Value.absent(),
  }) : novelId = Value(novelId),
       path = Value(path),
       name = Value(name),
       position = Value(position);
  static Insertable<ChapterRow> custom({
    Expression<int>? id,
    Expression<String>? novelId,
    Expression<String>? path,
    Expression<String>? name,
    Expression<double>? number,
    Expression<String>? section,
    Expression<int>? position,
    Expression<String>? releaseTime,
    Expression<String>? scanlator,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (novelId != null) 'novel_id': novelId,
      if (path != null) 'path': path,
      if (name != null) 'name': name,
      if (number != null) 'number': number,
      if (section != null) 'section': section,
      if (position != null) 'position': position,
      if (releaseTime != null) 'release_time': releaseTime,
      if (scanlator != null) 'scanlator': scanlator,
    });
  }

  ChapterCompanion copyWith({
    Value<int>? id,
    Value<String>? novelId,
    Value<String>? path,
    Value<String>? name,
    Value<double?>? number,
    Value<String>? section,
    Value<int>? position,
    Value<String?>? releaseTime,
    Value<String?>? scanlator,
  }) {
    return ChapterCompanion(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      path: path ?? this.path,
      name: name ?? this.name,
      number: number ?? this.number,
      section: section ?? this.section,
      position: position ?? this.position,
      releaseTime: releaseTime ?? this.releaseTime,
      scanlator: scanlator ?? this.scanlator,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (number.present) {
      map['number'] = Variable<double>(number.value);
    }
    if (section.present) {
      map['section'] = Variable<String>(section.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (releaseTime.present) {
      map['release_time'] = Variable<String>(releaseTime.value);
    }
    if (scanlator.present) {
      map['scanlator'] = Variable<String>(scanlator.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChapterCompanion(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('path: $path, ')
          ..write('name: $name, ')
          ..write('number: $number, ')
          ..write('section: $section, ')
          ..write('position: $position, ')
          ..write('releaseTime: $releaseTime, ')
          ..write('scanlator: $scanlator')
          ..write(')'))
        .toString();
  }
}

class $DownloadTable extends Download
    with TableInfo<$DownloadTable, DownloadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> chapterPath = GeneratedColumn<String>(
    'chapter_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DownloadOrigin, String> origin =
      GeneratedColumn<String>(
        'origin',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DownloadOrigin>($DownloadTable.$converterorigin);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> downloadedAt =
      GeneratedColumn<int>(
        'downloaded_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($DownloadTable.$converterdownloadedAt);
  @override
  List<GeneratedColumn> get $columns => [
    novelId,
    chapterPath,
    filePath,
    sizeBytes,
    origin,
    downloadedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'download';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, chapterPath};
  @override
  DownloadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_path'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      origin: $DownloadTable.$converterorigin.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}origin'],
        )!,
      ),
      downloadedAt: $DownloadTable.$converterdownloadedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}downloaded_at'],
        )!,
      ),
    );
  }

  @override
  $DownloadTable createAlias(String alias) {
    return $DownloadTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<DownloadOrigin, String, String> $converterorigin =
      const EnumNameConverter<DownloadOrigin>(DownloadOrigin.values);
  static TypeConverter<DateTime, int> $converterdownloadedAt = const EpochMs();
}

class DownloadRow extends DataClass implements Insertable<DownloadRow> {
  final String novelId;
  final String chapterPath;
  final String filePath;
  final int sizeBytes;
  final DownloadOrigin origin;
  final DateTime downloadedAt;
  const DownloadRow({
    required this.novelId,
    required this.chapterPath,
    required this.filePath,
    required this.sizeBytes,
    required this.origin,
    required this.downloadedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_path'] = Variable<String>(chapterPath);
    map['file_path'] = Variable<String>(filePath);
    map['size_bytes'] = Variable<int>(sizeBytes);
    {
      map['origin'] = Variable<String>(
        $DownloadTable.$converterorigin.toSql(origin),
      );
    }
    {
      map['downloaded_at'] = Variable<int>(
        $DownloadTable.$converterdownloadedAt.toSql(downloadedAt),
      );
    }
    return map;
  }

  DownloadCompanion toCompanion(bool nullToAbsent) {
    return DownloadCompanion(
      novelId: Value(novelId),
      chapterPath: Value(chapterPath),
      filePath: Value(filePath),
      sizeBytes: Value(sizeBytes),
      origin: Value(origin),
      downloadedAt: Value(downloadedAt),
    );
  }

  factory DownloadRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      chapterPath: serializer.fromJson<String>(json['chapterPath']),
      filePath: serializer.fromJson<String>(json['filePath']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      origin: $DownloadTable.$converterorigin.fromJson(
        serializer.fromJson<String>(json['origin']),
      ),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'chapterPath': serializer.toJson<String>(chapterPath),
      'filePath': serializer.toJson<String>(filePath),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'origin': serializer.toJson<String>(
        $DownloadTable.$converterorigin.toJson(origin),
      ),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
    };
  }

  DownloadRow copyWith({
    String? novelId,
    String? chapterPath,
    String? filePath,
    int? sizeBytes,
    DownloadOrigin? origin,
    DateTime? downloadedAt,
  }) => DownloadRow(
    novelId: novelId ?? this.novelId,
    chapterPath: chapterPath ?? this.chapterPath,
    filePath: filePath ?? this.filePath,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    origin: origin ?? this.origin,
    downloadedAt: downloadedAt ?? this.downloadedAt,
  );
  DownloadRow copyWithCompanion(DownloadCompanion data) {
    return DownloadRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterPath: data.chapterPath.present
          ? data.chapterPath.value
          : this.chapterPath,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      origin: data.origin.present ? data.origin.value : this.origin,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRow(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('filePath: $filePath, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('origin: $origin, ')
          ..write('downloadedAt: $downloadedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    novelId,
    chapterPath,
    filePath,
    sizeBytes,
    origin,
    downloadedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRow &&
          other.novelId == this.novelId &&
          other.chapterPath == this.chapterPath &&
          other.filePath == this.filePath &&
          other.sizeBytes == this.sizeBytes &&
          other.origin == this.origin &&
          other.downloadedAt == this.downloadedAt);
}

class DownloadCompanion extends UpdateCompanion<DownloadRow> {
  final Value<String> novelId;
  final Value<String> chapterPath;
  final Value<String> filePath;
  final Value<int> sizeBytes;
  final Value<DownloadOrigin> origin;
  final Value<DateTime> downloadedAt;
  final Value<int> rowid;
  const DownloadCompanion({
    this.novelId = const Value.absent(),
    this.chapterPath = const Value.absent(),
    this.filePath = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.origin = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadCompanion.insert({
    required String novelId,
    required String chapterPath,
    required String filePath,
    required int sizeBytes,
    required DownloadOrigin origin,
    required DateTime downloadedAt,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       chapterPath = Value(chapterPath),
       filePath = Value(filePath),
       sizeBytes = Value(sizeBytes),
       origin = Value(origin),
       downloadedAt = Value(downloadedAt);
  static Insertable<DownloadRow> custom({
    Expression<String>? novelId,
    Expression<String>? chapterPath,
    Expression<String>? filePath,
    Expression<int>? sizeBytes,
    Expression<String>? origin,
    Expression<int>? downloadedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (chapterPath != null) 'chapter_path': chapterPath,
      if (filePath != null) 'file_path': filePath,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (origin != null) 'origin': origin,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadCompanion copyWith({
    Value<String>? novelId,
    Value<String>? chapterPath,
    Value<String>? filePath,
    Value<int>? sizeBytes,
    Value<DownloadOrigin>? origin,
    Value<DateTime>? downloadedAt,
    Value<int>? rowid,
  }) {
    return DownloadCompanion(
      novelId: novelId ?? this.novelId,
      chapterPath: chapterPath ?? this.chapterPath,
      filePath: filePath ?? this.filePath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      origin: origin ?? this.origin,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterPath.present) {
      map['chapter_path'] = Variable<String>(chapterPath.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(
        $DownloadTable.$converterorigin.toSql(origin.value),
      );
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<int>(
        $DownloadTable.$converterdownloadedAt.toSql(downloadedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadCompanion(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('filePath: $filePath, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('origin: $origin, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavedImageTable extends SavedImage
    with TableInfo<$SavedImageTable, SavedImageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedImageTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, sizeBytes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_image';
  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SavedImageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedImageRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
    );
  }

  @override
  $SavedImageTable createAlias(String alias) {
    return $SavedImageTable(attachedDatabase, alias);
  }
}

class SavedImageRow extends DataClass implements Insertable<SavedImageRow> {
  final String key;
  final int sizeBytes;
  const SavedImageRow({required this.key, required this.sizeBytes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['size_bytes'] = Variable<int>(sizeBytes);
    return map;
  }

  SavedImageCompanion toCompanion(bool nullToAbsent) {
    return SavedImageCompanion(key: Value(key), sizeBytes: Value(sizeBytes));
  }

  factory SavedImageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedImageRow(
      key: serializer.fromJson<String>(json['key']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
    };
  }

  SavedImageRow copyWith({String? key, int? sizeBytes}) => SavedImageRow(
    key: key ?? this.key,
    sizeBytes: sizeBytes ?? this.sizeBytes,
  );
  SavedImageRow copyWithCompanion(SavedImageCompanion data) {
    return SavedImageRow(
      key: data.key.present ? data.key.value : this.key,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedImageRow(')
          ..write('key: $key, ')
          ..write('sizeBytes: $sizeBytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, sizeBytes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedImageRow &&
          other.key == this.key &&
          other.sizeBytes == this.sizeBytes);
}

class SavedImageCompanion extends UpdateCompanion<SavedImageRow> {
  final Value<String> key;
  final Value<int> sizeBytes;
  final Value<int> rowid;
  const SavedImageCompanion({
    this.key = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedImageCompanion.insert({
    required String key,
    required int sizeBytes,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       sizeBytes = Value(sizeBytes);
  static Insertable<SavedImageRow> custom({
    Expression<String>? key,
    Expression<int>? sizeBytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedImageCompanion copyWith({
    Value<String>? key,
    Value<int>? sizeBytes,
    Value<int>? rowid,
  }) {
    return SavedImageCompanion(
      key: key ?? this.key,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedImageCompanion(')
          ..write('key: $key, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChapterImageTable extends ChapterImage
    with TableInfo<$ChapterImageTable, ChapterImageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChapterImageTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> chapterPath = GeneratedColumn<String>(
    'chapter_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> imageKey = GeneratedColumn<String>(
    'image_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [novelId, chapterPath, imageKey];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapter_image';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, chapterPath, imageKey};
  @override
  ChapterImageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterImageRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_path'],
      )!,
      imageKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_key'],
      )!,
    );
  }

  @override
  $ChapterImageTable createAlias(String alias) {
    return $ChapterImageTable(attachedDatabase, alias);
  }
}

class ChapterImageRow extends DataClass implements Insertable<ChapterImageRow> {
  final String novelId;
  final String chapterPath;
  final String imageKey;
  const ChapterImageRow({
    required this.novelId,
    required this.chapterPath,
    required this.imageKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_path'] = Variable<String>(chapterPath);
    map['image_key'] = Variable<String>(imageKey);
    return map;
  }

  ChapterImageCompanion toCompanion(bool nullToAbsent) {
    return ChapterImageCompanion(
      novelId: Value(novelId),
      chapterPath: Value(chapterPath),
      imageKey: Value(imageKey),
    );
  }

  factory ChapterImageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterImageRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      chapterPath: serializer.fromJson<String>(json['chapterPath']),
      imageKey: serializer.fromJson<String>(json['imageKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'chapterPath': serializer.toJson<String>(chapterPath),
      'imageKey': serializer.toJson<String>(imageKey),
    };
  }

  ChapterImageRow copyWith({
    String? novelId,
    String? chapterPath,
    String? imageKey,
  }) => ChapterImageRow(
    novelId: novelId ?? this.novelId,
    chapterPath: chapterPath ?? this.chapterPath,
    imageKey: imageKey ?? this.imageKey,
  );
  ChapterImageRow copyWithCompanion(ChapterImageCompanion data) {
    return ChapterImageRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterPath: data.chapterPath.present
          ? data.chapterPath.value
          : this.chapterPath,
      imageKey: data.imageKey.present ? data.imageKey.value : this.imageKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterImageRow(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('imageKey: $imageKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(novelId, chapterPath, imageKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterImageRow &&
          other.novelId == this.novelId &&
          other.chapterPath == this.chapterPath &&
          other.imageKey == this.imageKey);
}

class ChapterImageCompanion extends UpdateCompanion<ChapterImageRow> {
  final Value<String> novelId;
  final Value<String> chapterPath;
  final Value<String> imageKey;
  final Value<int> rowid;
  const ChapterImageCompanion({
    this.novelId = const Value.absent(),
    this.chapterPath = const Value.absent(),
    this.imageKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChapterImageCompanion.insert({
    required String novelId,
    required String chapterPath,
    required String imageKey,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       chapterPath = Value(chapterPath),
       imageKey = Value(imageKey);
  static Insertable<ChapterImageRow> custom({
    Expression<String>? novelId,
    Expression<String>? chapterPath,
    Expression<String>? imageKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (chapterPath != null) 'chapter_path': chapterPath,
      if (imageKey != null) 'image_key': imageKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChapterImageCompanion copyWith({
    Value<String>? novelId,
    Value<String>? chapterPath,
    Value<String>? imageKey,
    Value<int>? rowid,
  }) {
    return ChapterImageCompanion(
      novelId: novelId ?? this.novelId,
      chapterPath: chapterPath ?? this.chapterPath,
      imageKey: imageKey ?? this.imageKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterPath.present) {
      map['chapter_path'] = Variable<String>(chapterPath.value);
    }
    if (imageKey.present) {
      map['image_key'] = Variable<String>(imageKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChapterImageCompanion(')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('imageKey: $imageKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UpdateLogTable extends UpdateLog
    with TableInfo<$UpdateLogTable, UpdateLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UpdateLogTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumn<String> chapterPath = GeneratedColumn<String>(
    'chapter_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> foundAt =
      GeneratedColumn<int>(
        'found_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($UpdateLogTable.$converterfoundAt);
  @override
  List<GeneratedColumn> get $columns => [id, novelId, chapterPath, foundAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'update_log';
  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {novelId, chapterPath},
  ];
  @override
  UpdateLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UpdateLogRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      chapterPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_path'],
      )!,
      foundAt: $UpdateLogTable.$converterfoundAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}found_at'],
        )!,
      ),
    );
  }

  @override
  $UpdateLogTable createAlias(String alias) {
    return $UpdateLogTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterfoundAt = const EpochMs();
}

class UpdateLogRow extends DataClass implements Insertable<UpdateLogRow> {
  final int id;
  final String novelId;
  final String chapterPath;
  final DateTime foundAt;
  const UpdateLogRow({
    required this.id,
    required this.novelId,
    required this.chapterPath,
    required this.foundAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['novel_id'] = Variable<String>(novelId);
    map['chapter_path'] = Variable<String>(chapterPath);
    {
      map['found_at'] = Variable<int>(
        $UpdateLogTable.$converterfoundAt.toSql(foundAt),
      );
    }
    return map;
  }

  UpdateLogCompanion toCompanion(bool nullToAbsent) {
    return UpdateLogCompanion(
      id: Value(id),
      novelId: Value(novelId),
      chapterPath: Value(chapterPath),
      foundAt: Value(foundAt),
    );
  }

  factory UpdateLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UpdateLogRow(
      id: serializer.fromJson<int>(json['id']),
      novelId: serializer.fromJson<String>(json['novelId']),
      chapterPath: serializer.fromJson<String>(json['chapterPath']),
      foundAt: serializer.fromJson<DateTime>(json['foundAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'novelId': serializer.toJson<String>(novelId),
      'chapterPath': serializer.toJson<String>(chapterPath),
      'foundAt': serializer.toJson<DateTime>(foundAt),
    };
  }

  UpdateLogRow copyWith({
    int? id,
    String? novelId,
    String? chapterPath,
    DateTime? foundAt,
  }) => UpdateLogRow(
    id: id ?? this.id,
    novelId: novelId ?? this.novelId,
    chapterPath: chapterPath ?? this.chapterPath,
    foundAt: foundAt ?? this.foundAt,
  );
  UpdateLogRow copyWithCompanion(UpdateLogCompanion data) {
    return UpdateLogRow(
      id: data.id.present ? data.id.value : this.id,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      chapterPath: data.chapterPath.present
          ? data.chapterPath.value
          : this.chapterPath,
      foundAt: data.foundAt.present ? data.foundAt.value : this.foundAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UpdateLogRow(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('foundAt: $foundAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, novelId, chapterPath, foundAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UpdateLogRow &&
          other.id == this.id &&
          other.novelId == this.novelId &&
          other.chapterPath == this.chapterPath &&
          other.foundAt == this.foundAt);
}

class UpdateLogCompanion extends UpdateCompanion<UpdateLogRow> {
  final Value<int> id;
  final Value<String> novelId;
  final Value<String> chapterPath;
  final Value<DateTime> foundAt;
  const UpdateLogCompanion({
    this.id = const Value.absent(),
    this.novelId = const Value.absent(),
    this.chapterPath = const Value.absent(),
    this.foundAt = const Value.absent(),
  });
  UpdateLogCompanion.insert({
    this.id = const Value.absent(),
    required String novelId,
    required String chapterPath,
    required DateTime foundAt,
  }) : novelId = Value(novelId),
       chapterPath = Value(chapterPath),
       foundAt = Value(foundAt);
  static Insertable<UpdateLogRow> custom({
    Expression<int>? id,
    Expression<String>? novelId,
    Expression<String>? chapterPath,
    Expression<int>? foundAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (novelId != null) 'novel_id': novelId,
      if (chapterPath != null) 'chapter_path': chapterPath,
      if (foundAt != null) 'found_at': foundAt,
    });
  }

  UpdateLogCompanion copyWith({
    Value<int>? id,
    Value<String>? novelId,
    Value<String>? chapterPath,
    Value<DateTime>? foundAt,
  }) {
    return UpdateLogCompanion(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      chapterPath: chapterPath ?? this.chapterPath,
      foundAt: foundAt ?? this.foundAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (chapterPath.present) {
      map['chapter_path'] = Variable<String>(chapterPath.value);
    }
    if (foundAt.present) {
      map['found_at'] = Variable<int>(
        $UpdateLogTable.$converterfoundAt.toSql(foundAt.value),
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UpdateLogCompanion(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('chapterPath: $chapterPath, ')
          ..write('foundAt: $foundAt')
          ..write(')'))
        .toString();
  }
}

class $ChapterListFetchTable extends ChapterListFetch
    with TableInfo<$ChapterListFetchTable, ChapterListFetchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChapterListFetchTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> novelId = GeneratedColumn<String>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novel (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> fetchedAt =
      GeneratedColumn<int>(
        'fetched_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ChapterListFetchTable.$converterfetchedAt);
  @override
  List<GeneratedColumn> get $columns => [novelId, fetchedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapter_list_fetch';
  @override
  Set<GeneratedColumn> get $primaryKey => {novelId};
  @override
  ChapterListFetchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterListFetchRow(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}novel_id'],
      )!,
      fetchedAt: $ChapterListFetchTable.$converterfetchedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}fetched_at'],
        )!,
      ),
    );
  }

  @override
  $ChapterListFetchTable createAlias(String alias) {
    return $ChapterListFetchTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterfetchedAt = const EpochMs();
}

class ChapterListFetchRow extends DataClass
    implements Insertable<ChapterListFetchRow> {
  final String novelId;
  final DateTime fetchedAt;
  const ChapterListFetchRow({required this.novelId, required this.fetchedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<String>(novelId);
    {
      map['fetched_at'] = Variable<int>(
        $ChapterListFetchTable.$converterfetchedAt.toSql(fetchedAt),
      );
    }
    return map;
  }

  ChapterListFetchCompanion toCompanion(bool nullToAbsent) {
    return ChapterListFetchCompanion(
      novelId: Value(novelId),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory ChapterListFetchRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterListFetchRow(
      novelId: serializer.fromJson<String>(json['novelId']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<String>(novelId),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  ChapterListFetchRow copyWith({String? novelId, DateTime? fetchedAt}) =>
      ChapterListFetchRow(
        novelId: novelId ?? this.novelId,
        fetchedAt: fetchedAt ?? this.fetchedAt,
      );
  ChapterListFetchRow copyWithCompanion(ChapterListFetchCompanion data) {
    return ChapterListFetchRow(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterListFetchRow(')
          ..write('novelId: $novelId, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(novelId, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterListFetchRow &&
          other.novelId == this.novelId &&
          other.fetchedAt == this.fetchedAt);
}

class ChapterListFetchCompanion extends UpdateCompanion<ChapterListFetchRow> {
  final Value<String> novelId;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const ChapterListFetchCompanion({
    this.novelId = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChapterListFetchCompanion.insert({
    required String novelId,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       fetchedAt = Value(fetchedAt);
  static Insertable<ChapterListFetchRow> custom({
    Expression<String>? novelId,
    Expression<int>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChapterListFetchCompanion copyWith({
    Value<String>? novelId,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return ChapterListFetchCompanion(
      novelId: novelId ?? this.novelId,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<String>(novelId.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<int>(
        $ChapterListFetchTable.$converterfetchedAt.toSql(fetchedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChapterListFetchCompanion(')
          ..write('novelId: $novelId, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginStorageTable extends PluginStorage
    with TableInfo<$PluginStorageTable, PluginStorageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginStorageTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> item = GeneratedColumn<String>(
    'item',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [pluginId, key, item];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_storage';
  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId, key};
  @override
  PluginStorageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginStorageRow(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      item: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item'],
      )!,
    );
  }

  @override
  $PluginStorageTable createAlias(String alias) {
    return $PluginStorageTable(attachedDatabase, alias);
  }
}

class PluginStorageRow extends DataClass
    implements Insertable<PluginStorageRow> {
  final String pluginId;
  final String key;
  final String item;
  const PluginStorageRow({
    required this.pluginId,
    required this.key,
    required this.item,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['key'] = Variable<String>(key);
    map['item'] = Variable<String>(item);
    return map;
  }

  PluginStorageCompanion toCompanion(bool nullToAbsent) {
    return PluginStorageCompanion(
      pluginId: Value(pluginId),
      key: Value(key),
      item: Value(item),
    );
  }

  factory PluginStorageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginStorageRow(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      key: serializer.fromJson<String>(json['key']),
      item: serializer.fromJson<String>(json['item']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'key': serializer.toJson<String>(key),
      'item': serializer.toJson<String>(item),
    };
  }

  PluginStorageRow copyWith({String? pluginId, String? key, String? item}) =>
      PluginStorageRow(
        pluginId: pluginId ?? this.pluginId,
        key: key ?? this.key,
        item: item ?? this.item,
      );
  PluginStorageRow copyWithCompanion(PluginStorageCompanion data) {
    return PluginStorageRow(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      key: data.key.present ? data.key.value : this.key,
      item: data.item.present ? data.item.value : this.item,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginStorageRow(')
          ..write('pluginId: $pluginId, ')
          ..write('key: $key, ')
          ..write('item: $item')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pluginId, key, item);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginStorageRow &&
          other.pluginId == this.pluginId &&
          other.key == this.key &&
          other.item == this.item);
}

class PluginStorageCompanion extends UpdateCompanion<PluginStorageRow> {
  final Value<String> pluginId;
  final Value<String> key;
  final Value<String> item;
  final Value<int> rowid;
  const PluginStorageCompanion({
    this.pluginId = const Value.absent(),
    this.key = const Value.absent(),
    this.item = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginStorageCompanion.insert({
    required String pluginId,
    required String key,
    required String item,
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       key = Value(key),
       item = Value(item);
  static Insertable<PluginStorageRow> custom({
    Expression<String>? pluginId,
    Expression<String>? key,
    Expression<String>? item,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (key != null) 'key': key,
      if (item != null) 'item': item,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginStorageCompanion copyWith({
    Value<String>? pluginId,
    Value<String>? key,
    Value<String>? item,
    Value<int>? rowid,
  }) {
    return PluginStorageCompanion(
      pluginId: pluginId ?? this.pluginId,
      key: key ?? this.key,
      item: item ?? this.item,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (item.present) {
      map['item'] = Variable<String>(item.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginStorageCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('key: $key, ')
          ..write('item: $item, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginWebStorageTable extends PluginWebStorage
    with TableInfo<$PluginWebStorageTable, PluginWebStorageRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginWebStorageTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> localStorage = GeneratedColumn<String>(
    'local_storage',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumn<String> sessionStorage = GeneratedColumn<String>(
    'session_storage',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> capturedAt =
      GeneratedColumn<int>(
        'captured_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($PluginWebStorageTable.$convertercapturedAt);
  @override
  List<GeneratedColumn> get $columns => [
    pluginId,
    localStorage,
    sessionStorage,
    capturedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_web_storage';
  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId};
  @override
  PluginWebStorageRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginWebStorageRow(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      localStorage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_storage'],
      ),
      sessionStorage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_storage'],
      ),
      capturedAt: $PluginWebStorageTable.$convertercapturedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}captured_at'],
        )!,
      ),
    );
  }

  @override
  $PluginWebStorageTable createAlias(String alias) {
    return $PluginWebStorageTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercapturedAt = const EpochMs();
}

class PluginWebStorageRow extends DataClass
    implements Insertable<PluginWebStorageRow> {
  final String pluginId;
  final String? localStorage;
  final String? sessionStorage;
  final DateTime capturedAt;
  const PluginWebStorageRow({
    required this.pluginId,
    this.localStorage,
    this.sessionStorage,
    required this.capturedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    if (!nullToAbsent || localStorage != null) {
      map['local_storage'] = Variable<String>(localStorage);
    }
    if (!nullToAbsent || sessionStorage != null) {
      map['session_storage'] = Variable<String>(sessionStorage);
    }
    {
      map['captured_at'] = Variable<int>(
        $PluginWebStorageTable.$convertercapturedAt.toSql(capturedAt),
      );
    }
    return map;
  }

  PluginWebStorageCompanion toCompanion(bool nullToAbsent) {
    return PluginWebStorageCompanion(
      pluginId: Value(pluginId),
      localStorage: localStorage == null && nullToAbsent
          ? const Value.absent()
          : Value(localStorage),
      sessionStorage: sessionStorage == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionStorage),
      capturedAt: Value(capturedAt),
    );
  }

  factory PluginWebStorageRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginWebStorageRow(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      localStorage: serializer.fromJson<String?>(json['localStorage']),
      sessionStorage: serializer.fromJson<String?>(json['sessionStorage']),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'localStorage': serializer.toJson<String?>(localStorage),
      'sessionStorage': serializer.toJson<String?>(sessionStorage),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
    };
  }

  PluginWebStorageRow copyWith({
    String? pluginId,
    Value<String?> localStorage = const Value.absent(),
    Value<String?> sessionStorage = const Value.absent(),
    DateTime? capturedAt,
  }) => PluginWebStorageRow(
    pluginId: pluginId ?? this.pluginId,
    localStorage: localStorage.present ? localStorage.value : this.localStorage,
    sessionStorage: sessionStorage.present
        ? sessionStorage.value
        : this.sessionStorage,
    capturedAt: capturedAt ?? this.capturedAt,
  );
  PluginWebStorageRow copyWithCompanion(PluginWebStorageCompanion data) {
    return PluginWebStorageRow(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      localStorage: data.localStorage.present
          ? data.localStorage.value
          : this.localStorage,
      sessionStorage: data.sessionStorage.present
          ? data.sessionStorage.value
          : this.sessionStorage,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginWebStorageRow(')
          ..write('pluginId: $pluginId, ')
          ..write('localStorage: $localStorage, ')
          ..write('sessionStorage: $sessionStorage, ')
          ..write('capturedAt: $capturedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(pluginId, localStorage, sessionStorage, capturedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginWebStorageRow &&
          other.pluginId == this.pluginId &&
          other.localStorage == this.localStorage &&
          other.sessionStorage == this.sessionStorage &&
          other.capturedAt == this.capturedAt);
}

class PluginWebStorageCompanion extends UpdateCompanion<PluginWebStorageRow> {
  final Value<String> pluginId;
  final Value<String?> localStorage;
  final Value<String?> sessionStorage;
  final Value<DateTime> capturedAt;
  final Value<int> rowid;
  const PluginWebStorageCompanion({
    this.pluginId = const Value.absent(),
    this.localStorage = const Value.absent(),
    this.sessionStorage = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginWebStorageCompanion.insert({
    required String pluginId,
    this.localStorage = const Value.absent(),
    this.sessionStorage = const Value.absent(),
    required DateTime capturedAt,
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       capturedAt = Value(capturedAt);
  static Insertable<PluginWebStorageRow> custom({
    Expression<String>? pluginId,
    Expression<String>? localStorage,
    Expression<String>? sessionStorage,
    Expression<int>? capturedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (localStorage != null) 'local_storage': localStorage,
      if (sessionStorage != null) 'session_storage': sessionStorage,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginWebStorageCompanion copyWith({
    Value<String>? pluginId,
    Value<String?>? localStorage,
    Value<String?>? sessionStorage,
    Value<DateTime>? capturedAt,
    Value<int>? rowid,
  }) {
    return PluginWebStorageCompanion(
      pluginId: pluginId ?? this.pluginId,
      localStorage: localStorage ?? this.localStorage,
      sessionStorage: sessionStorage ?? this.sessionStorage,
      capturedAt: capturedAt ?? this.capturedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (localStorage.present) {
      map['local_storage'] = Variable<String>(localStorage.value);
    }
    if (sessionStorage.present) {
      map['session_storage'] = Variable<String>(sessionStorage.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<int>(
        $PluginWebStorageTable.$convertercapturedAt.toSql(capturedAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginWebStorageCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('localStorage: $localStorage, ')
          ..write('sessionStorage: $sessionStorage, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SiteSessionTable extends SiteSession
    with TableInfo<$SiteSessionTable, SiteSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SiteSessionTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> host = GeneratedColumn<String>(
    'host',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> capturedAt =
      GeneratedColumn<int>(
        'captured_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($SiteSessionTable.$convertercapturedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, int> expiresAt =
      GeneratedColumn<int>(
        'expires_at',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($SiteSessionTable.$converterexpiresAtn);
  @override
  List<GeneratedColumn> get $columns => [
    pluginId,
    host,
    header,
    value,
    capturedAt,
    expiresAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'site_session';
  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId, host, header};
  @override
  SiteSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SiteSessionRow(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      host: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host'],
      )!,
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      capturedAt: $SiteSessionTable.$convertercapturedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}captured_at'],
        )!,
      ),
      expiresAt: $SiteSessionTable.$converterexpiresAtn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}expires_at'],
        ),
      ),
    );
  }

  @override
  $SiteSessionTable createAlias(String alias) {
    return $SiteSessionTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $convertercapturedAt = const EpochMs();
  static TypeConverter<DateTime, int> $converterexpiresAt = const EpochMs();
  static TypeConverter<DateTime?, int?> $converterexpiresAtn =
      NullAwareTypeConverter.wrap($converterexpiresAt);
}

class SiteSessionRow extends DataClass implements Insertable<SiteSessionRow> {
  final String pluginId;
  final String host;
  final String header;
  final String value;
  final DateTime capturedAt;
  final DateTime? expiresAt;
  const SiteSessionRow({
    required this.pluginId,
    required this.host,
    required this.header,
    required this.value,
    required this.capturedAt,
    this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['host'] = Variable<String>(host);
    map['header'] = Variable<String>(header);
    map['value'] = Variable<String>(value);
    {
      map['captured_at'] = Variable<int>(
        $SiteSessionTable.$convertercapturedAt.toSql(capturedAt),
      );
    }
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<int>(
        $SiteSessionTable.$converterexpiresAtn.toSql(expiresAt),
      );
    }
    return map;
  }

  SiteSessionCompanion toCompanion(bool nullToAbsent) {
    return SiteSessionCompanion(
      pluginId: Value(pluginId),
      host: Value(host),
      header: Value(header),
      value: Value(value),
      capturedAt: Value(capturedAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
    );
  }

  factory SiteSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SiteSessionRow(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      host: serializer.fromJson<String>(json['host']),
      header: serializer.fromJson<String>(json['header']),
      value: serializer.fromJson<String>(json['value']),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
      expiresAt: serializer.fromJson<DateTime?>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'host': serializer.toJson<String>(host),
      'header': serializer.toJson<String>(header),
      'value': serializer.toJson<String>(value),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
      'expiresAt': serializer.toJson<DateTime?>(expiresAt),
    };
  }

  SiteSessionRow copyWith({
    String? pluginId,
    String? host,
    String? header,
    String? value,
    DateTime? capturedAt,
    Value<DateTime?> expiresAt = const Value.absent(),
  }) => SiteSessionRow(
    pluginId: pluginId ?? this.pluginId,
    host: host ?? this.host,
    header: header ?? this.header,
    value: value ?? this.value,
    capturedAt: capturedAt ?? this.capturedAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
  );
  SiteSessionRow copyWithCompanion(SiteSessionCompanion data) {
    return SiteSessionRow(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      host: data.host.present ? data.host.value : this.host,
      header: data.header.present ? data.header.value : this.header,
      value: data.value.present ? data.value.value : this.value,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SiteSessionRow(')
          ..write('pluginId: $pluginId, ')
          ..write('host: $host, ')
          ..write('header: $header, ')
          ..write('value: $value, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(pluginId, host, header, value, capturedAt, expiresAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SiteSessionRow &&
          other.pluginId == this.pluginId &&
          other.host == this.host &&
          other.header == this.header &&
          other.value == this.value &&
          other.capturedAt == this.capturedAt &&
          other.expiresAt == this.expiresAt);
}

class SiteSessionCompanion extends UpdateCompanion<SiteSessionRow> {
  final Value<String> pluginId;
  final Value<String> host;
  final Value<String> header;
  final Value<String> value;
  final Value<DateTime> capturedAt;
  final Value<DateTime?> expiresAt;
  final Value<int> rowid;
  const SiteSessionCompanion({
    this.pluginId = const Value.absent(),
    this.host = const Value.absent(),
    this.header = const Value.absent(),
    this.value = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SiteSessionCompanion.insert({
    required String pluginId,
    required String host,
    required String header,
    required String value,
    required DateTime capturedAt,
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       host = Value(host),
       header = Value(header),
       value = Value(value),
       capturedAt = Value(capturedAt);
  static Insertable<SiteSessionRow> custom({
    Expression<String>? pluginId,
    Expression<String>? host,
    Expression<String>? header,
    Expression<String>? value,
    Expression<int>? capturedAt,
    Expression<int>? expiresAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (host != null) 'host': host,
      if (header != null) 'header': header,
      if (value != null) 'value': value,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SiteSessionCompanion copyWith({
    Value<String>? pluginId,
    Value<String>? host,
    Value<String>? header,
    Value<String>? value,
    Value<DateTime>? capturedAt,
    Value<DateTime?>? expiresAt,
    Value<int>? rowid,
  }) {
    return SiteSessionCompanion(
      pluginId: pluginId ?? this.pluginId,
      host: host ?? this.host,
      header: header ?? this.header,
      value: value ?? this.value,
      capturedAt: capturedAt ?? this.capturedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (host.present) {
      map['host'] = Variable<String>(host.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<int>(
        $SiteSessionTable.$convertercapturedAt.toSql(capturedAt.value),
      );
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<int>(
        $SiteSessionTable.$converterexpiresAtn.toSql(expiresAt.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SiteSessionCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('host: $host, ')
          ..write('header: $header, ')
          ..write('value: $value, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NovelTable novel = $NovelTable(this);
  late final $ChapterStateTable chapterState = $ChapterStateTable(this);
  late final $NovelSettingTable novelSetting = $NovelSettingTable(this);
  late final $CategoryTable category = $CategoryTable(this);
  late final $NovelCategoryTable novelCategory = $NovelCategoryTable(this);
  late final $RepositoryTable repository = $RepositoryTable(this);
  late final $InstalledPluginTable installedPlugin = $InstalledPluginTable(
    this,
  );
  late final $BookFolderVolumeTable bookFolderVolume = $BookFolderVolumeTable(
    this,
  );
  late final $BookFolderTable bookFolder = $BookFolderTable(this);
  late final $SettingTable setting = $SettingTable(this);
  late final $ChapterTable chapter = $ChapterTable(this);
  late final $DownloadTable download = $DownloadTable(this);
  late final $SavedImageTable savedImage = $SavedImageTable(this);
  late final $ChapterImageTable chapterImage = $ChapterImageTable(this);
  late final $UpdateLogTable updateLog = $UpdateLogTable(this);
  late final $ChapterListFetchTable chapterListFetch = $ChapterListFetchTable(
    this,
  );
  late final $PluginStorageTable pluginStorage = $PluginStorageTable(this);
  late final $PluginWebStorageTable pluginWebStorage = $PluginWebStorageTable(
    this,
  );
  late final $SiteSessionTable siteSession = $SiteSessionTable(this);
  late final Index novelSource = Index(
    'novel_source',
    'CREATE UNIQUE INDEX novel_source ON novel (plugin_id, path) WHERE deleted_at IS NULL',
  );
  late final Index novelLibrary = Index(
    'novel_library',
    'CREATE INDEX novel_library ON novel (in_library) WHERE deleted_at IS NULL',
  );
  late final Index chapterStateRecent = Index(
    'chapter_state_recent',
    'CREATE INDEX chapter_state_recent ON chapter_state (novel_id, last_read_at)',
  );
  late final Index chapterStateHistory = Index(
    'chapter_state_history',
    'CREATE INDEX chapter_state_history ON chapter_state (last_read_at) WHERE last_read_at IS NOT NULL',
  );
  late final Index categoryName = Index(
    'category_name',
    'CREATE UNIQUE INDEX category_name ON category (name) WHERE deleted_at IS NULL',
  );
  late final Index chapterOrder = Index(
    'chapter_order',
    'CREATE INDEX chapter_order ON chapter (novel_id, position)',
  );
  late final Index updateLogFound = Index(
    'update_log_found',
    'CREATE INDEX update_log_found ON update_log (found_at)',
  );
  late final LibraryDao libraryDao = LibraryDao(this as AppDatabase);
  late final CategoriesDao categoriesDao = CategoriesDao(this as AppDatabase);
  late final SourcesDao sourcesDao = SourcesDao(this as AppDatabase);
  late final SettingsDao settingsDao = SettingsDao(this as AppDatabase);
  late final DownloadsDao downloadsDao = DownloadsDao(this as AppDatabase);
  late final PluginDataDao pluginDataDao = PluginDataDao(this as AppDatabase);
  late final MaintenanceDao maintenanceDao = MaintenanceDao(
    this as AppDatabase,
  );
  late final UpdatesDao updatesDao = UpdatesDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    novel,
    chapterState,
    novelSetting,
    category,
    novelCategory,
    repository,
    installedPlugin,
    bookFolderVolume,
    bookFolder,
    setting,
    chapter,
    download,
    savedImage,
    chapterImage,
    updateLog,
    chapterListFetch,
    pluginStorage,
    pluginWebStorage,
    siteSession,
    novelSource,
    novelLibrary,
    chapterStateRecent,
    chapterStateHistory,
    categoryName,
    chapterOrder,
    updateLogFound,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chapter_state', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('novel_setting', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('novel_category', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'category',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('novel_category', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chapter', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('download', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chapter_image', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('update_log', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novel',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chapter_list_fetch', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$NovelTableCreateCompanionBuilder =
    NovelCompanion Function({
      required String id,
      required String pluginId,
      required String path,
      required String name,
      Value<String?> cover,
      Value<String?> summary,
      Value<String?> author,
      Value<String?> artist,
      Value<String> status,
      Value<List<String>> genres,
      Value<String?> customName,
      Value<String?> customCover,
      Value<bool> inLibrary,
      Value<DateTime?> addedAt,
      Value<int?> totalPages,
      Value<DateTime?> fetchedAt,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$NovelTableUpdateCompanionBuilder =
    NovelCompanion Function({
      Value<String> id,
      Value<String> pluginId,
      Value<String> path,
      Value<String> name,
      Value<String?> cover,
      Value<String?> summary,
      Value<String?> author,
      Value<String?> artist,
      Value<String> status,
      Value<List<String>> genres,
      Value<String?> customName,
      Value<String?> customCover,
      Value<bool> inLibrary,
      Value<DateTime?> addedAt,
      Value<int?> totalPages,
      Value<DateTime?> fetchedAt,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

final class $$NovelTableReferences
    extends BaseReferences<_$AppDatabase, $NovelTable, NovelRow> {
  $$NovelTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ChapterStateTable, List<ChapterStateRow>>
  _chapterStateRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chapterState,
    aliasName: 'novel__id__chapter_state__novel_id',
  );

  $$ChapterStateTableProcessedTableManager get chapterStateRefs {
    final manager = $$ChapterStateTableTableManager(
      $_db,
      $_db.chapterState,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chapterStateRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$NovelSettingTable, List<NovelSettingRow>>
  _novelSettingRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.novelSetting,
    aliasName: 'novel__id__novel_setting__novel_id',
  );

  $$NovelSettingTableProcessedTableManager get novelSettingRefs {
    final manager = $$NovelSettingTableTableManager(
      $_db,
      $_db.novelSetting,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_novelSettingRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$NovelCategoryTable, List<NovelCategoryRow>>
  _novelCategoryRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.novelCategory,
    aliasName: 'novel__id__novel_category__novel_id',
  );

  $$NovelCategoryTableProcessedTableManager get novelCategoryRefs {
    final manager = $$NovelCategoryTableTableManager(
      $_db,
      $_db.novelCategory,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_novelCategoryRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ChapterTable, List<ChapterRow>> _chapterRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.chapter,
    aliasName: 'novel__id__chapter__novel_id',
  );

  $$ChapterTableProcessedTableManager get chapterRefs {
    final manager = $$ChapterTableTableManager(
      $_db,
      $_db.chapter,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chapterRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DownloadTable, List<DownloadRow>>
  _downloadRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.download,
    aliasName: 'novel__id__download__novel_id',
  );

  $$DownloadTableProcessedTableManager get downloadRefs {
    final manager = $$DownloadTableTableManager(
      $_db,
      $_db.download,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_downloadRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ChapterImageTable, List<ChapterImageRow>>
  _chapterImageRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chapterImage,
    aliasName: 'novel__id__chapter_image__novel_id',
  );

  $$ChapterImageTableProcessedTableManager get chapterImageRefs {
    final manager = $$ChapterImageTableTableManager(
      $_db,
      $_db.chapterImage,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_chapterImageRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$UpdateLogTable, List<UpdateLogRow>>
  _updateLogRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.updateLog,
    aliasName: 'novel__id__update_log__novel_id',
  );

  $$UpdateLogTableProcessedTableManager get updateLogRefs {
    final manager = $$UpdateLogTableTableManager(
      $_db,
      $_db.updateLog,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_updateLogRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ChapterListFetchTable, List<ChapterListFetchRow>>
  _chapterListFetchRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chapterListFetch,
    aliasName: 'novel__id__chapter_list_fetch__novel_id',
  );

  $$ChapterListFetchTableProcessedTableManager get chapterListFetchRefs {
    final manager = $$ChapterListFetchTableTableManager(
      $_db,
      $_db.chapterListFetch,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _chapterListFetchRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$NovelTableFilterComposer extends Composer<_$AppDatabase, $NovelTable> {
  $$NovelTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customCover => $composableBuilder(
    column: $table.customCover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get inLibrary => $composableBuilder(
    column: $table.inLibrary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get addedAt =>
      $composableBuilder(
        column: $table.addedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get totalPages => $composableBuilder(
    column: $table.totalPages,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get fetchedAt =>
      $composableBuilder(
        column: $table.fetchedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  Expression<bool> chapterStateRefs(
    Expression<bool> Function($$ChapterStateTableFilterComposer f) f,
  ) {
    final $$ChapterStateTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterState,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterStateTableFilterComposer(
            $db: $db,
            $table: $db.chapterState,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> novelSettingRefs(
    Expression<bool> Function($$NovelSettingTableFilterComposer f) f,
  ) {
    final $$NovelSettingTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelSetting,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelSettingTableFilterComposer(
            $db: $db,
            $table: $db.novelSetting,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> novelCategoryRefs(
    Expression<bool> Function($$NovelCategoryTableFilterComposer f) f,
  ) {
    final $$NovelCategoryTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategory,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoryTableFilterComposer(
            $db: $db,
            $table: $db.novelCategory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> chapterRefs(
    Expression<bool> Function($$ChapterTableFilterComposer f) f,
  ) {
    final $$ChapterTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapter,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterTableFilterComposer(
            $db: $db,
            $table: $db.chapter,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> downloadRefs(
    Expression<bool> Function($$DownloadTableFilterComposer f) f,
  ) {
    final $$DownloadTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.download,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadTableFilterComposer(
            $db: $db,
            $table: $db.download,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> chapterImageRefs(
    Expression<bool> Function($$ChapterImageTableFilterComposer f) f,
  ) {
    final $$ChapterImageTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterImage,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterImageTableFilterComposer(
            $db: $db,
            $table: $db.chapterImage,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> updateLogRefs(
    Expression<bool> Function($$UpdateLogTableFilterComposer f) f,
  ) {
    final $$UpdateLogTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.updateLog,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UpdateLogTableFilterComposer(
            $db: $db,
            $table: $db.updateLog,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> chapterListFetchRefs(
    Expression<bool> Function($$ChapterListFetchTableFilterComposer f) f,
  ) {
    final $$ChapterListFetchTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterListFetch,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterListFetchTableFilterComposer(
            $db: $db,
            $table: $db.chapterListFetch,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NovelTableOrderingComposer
    extends Composer<_$AppDatabase, $NovelTable> {
  $$NovelTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customCover => $composableBuilder(
    column: $table.customCover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inLibrary => $composableBuilder(
    column: $table.inLibrary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalPages => $composableBuilder(
    column: $table.totalPages,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NovelTableAnnotationComposer
    extends Composer<_$AppDatabase, $NovelTable> {
  $$NovelTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get cover =>
      $composableBuilder(column: $table.cover, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<String>, String> get genres =>
      $composableBuilder(column: $table.genres, builder: (column) => column);

  GeneratedColumn<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customCover => $composableBuilder(
    column: $table.customCover,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get inLibrary =>
      $composableBuilder(column: $table.inLibrary, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<int> get totalPages => $composableBuilder(
    column: $table.totalPages,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  Expression<T> chapterStateRefs<T extends Object>(
    Expression<T> Function($$ChapterStateTableAnnotationComposer a) f,
  ) {
    final $$ChapterStateTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterState,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterStateTableAnnotationComposer(
            $db: $db,
            $table: $db.chapterState,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> novelSettingRefs<T extends Object>(
    Expression<T> Function($$NovelSettingTableAnnotationComposer a) f,
  ) {
    final $$NovelSettingTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelSetting,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelSettingTableAnnotationComposer(
            $db: $db,
            $table: $db.novelSetting,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> novelCategoryRefs<T extends Object>(
    Expression<T> Function($$NovelCategoryTableAnnotationComposer a) f,
  ) {
    final $$NovelCategoryTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategory,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoryTableAnnotationComposer(
            $db: $db,
            $table: $db.novelCategory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> chapterRefs<T extends Object>(
    Expression<T> Function($$ChapterTableAnnotationComposer a) f,
  ) {
    final $$ChapterTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapter,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterTableAnnotationComposer(
            $db: $db,
            $table: $db.chapter,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> downloadRefs<T extends Object>(
    Expression<T> Function($$DownloadTableAnnotationComposer a) f,
  ) {
    final $$DownloadTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.download,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadTableAnnotationComposer(
            $db: $db,
            $table: $db.download,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> chapterImageRefs<T extends Object>(
    Expression<T> Function($$ChapterImageTableAnnotationComposer a) f,
  ) {
    final $$ChapterImageTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterImage,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterImageTableAnnotationComposer(
            $db: $db,
            $table: $db.chapterImage,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> updateLogRefs<T extends Object>(
    Expression<T> Function($$UpdateLogTableAnnotationComposer a) f,
  ) {
    final $$UpdateLogTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.updateLog,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$UpdateLogTableAnnotationComposer(
            $db: $db,
            $table: $db.updateLog,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> chapterListFetchRefs<T extends Object>(
    Expression<T> Function($$ChapterListFetchTableAnnotationComposer a) f,
  ) {
    final $$ChapterListFetchTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapterListFetch,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChapterListFetchTableAnnotationComposer(
            $db: $db,
            $table: $db.chapterListFetch,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NovelTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NovelTable,
          NovelRow,
          $$NovelTableFilterComposer,
          $$NovelTableOrderingComposer,
          $$NovelTableAnnotationComposer,
          $$NovelTableCreateCompanionBuilder,
          $$NovelTableUpdateCompanionBuilder,
          (NovelRow, $$NovelTableReferences),
          NovelRow,
          PrefetchHooks Function({
            bool chapterStateRefs,
            bool novelSettingRefs,
            bool novelCategoryRefs,
            bool chapterRefs,
            bool downloadRefs,
            bool chapterImageRefs,
            bool updateLogRefs,
            bool chapterListFetchRefs,
          })
        > {
  $$NovelTableTableManager(_$AppDatabase db, $NovelTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NovelTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NovelTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NovelTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> pluginId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> cover = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<String?> author = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<List<String>> genres = const Value.absent(),
                Value<String?> customName = const Value.absent(),
                Value<String?> customCover = const Value.absent(),
                Value<bool> inLibrary = const Value.absent(),
                Value<DateTime?> addedAt = const Value.absent(),
                Value<int?> totalPages = const Value.absent(),
                Value<DateTime?> fetchedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelCompanion(
                id: id,
                pluginId: pluginId,
                path: path,
                name: name,
                cover: cover,
                summary: summary,
                author: author,
                artist: artist,
                status: status,
                genres: genres,
                customName: customName,
                customCover: customCover,
                inLibrary: inLibrary,
                addedAt: addedAt,
                totalPages: totalPages,
                fetchedAt: fetchedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String pluginId,
                required String path,
                required String name,
                Value<String?> cover = const Value.absent(),
                Value<String?> summary = const Value.absent(),
                Value<String?> author = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<List<String>> genres = const Value.absent(),
                Value<String?> customName = const Value.absent(),
                Value<String?> customCover = const Value.absent(),
                Value<bool> inLibrary = const Value.absent(),
                Value<DateTime?> addedAt = const Value.absent(),
                Value<int?> totalPages = const Value.absent(),
                Value<DateTime?> fetchedAt = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelCompanion.insert(
                id: id,
                pluginId: pluginId,
                path: path,
                name: name,
                cover: cover,
                summary: summary,
                author: author,
                artist: artist,
                status: status,
                genres: genres,
                customName: customName,
                customCover: customCover,
                inLibrary: inLibrary,
                addedAt: addedAt,
                totalPages: totalPages,
                fetchedAt: fetchedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NovelTable, NovelRow>(table),
                  $$NovelTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                chapterStateRefs = false,
                novelSettingRefs = false,
                novelCategoryRefs = false,
                chapterRefs = false,
                downloadRefs = false,
                chapterImageRefs = false,
                updateLogRefs = false,
                chapterListFetchRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (chapterStateRefs) db.chapterState,
                    if (novelSettingRefs) db.novelSetting,
                    if (novelCategoryRefs) db.novelCategory,
                    if (chapterRefs) db.chapter,
                    if (downloadRefs) db.download,
                    if (chapterImageRefs) db.chapterImage,
                    if (updateLogRefs) db.updateLog,
                    if (chapterListFetchRefs) db.chapterListFetch,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (chapterStateRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          ChapterStateRow,
                          $ChapterStateTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._chapterStateRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).chapterStateRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (novelSettingRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          NovelSettingRow,
                          $NovelSettingTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._novelSettingRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).novelSettingRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (novelCategoryRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          NovelCategoryRow,
                          $NovelCategoryTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._novelCategoryRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).novelCategoryRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (chapterRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          ChapterRow,
                          $ChapterTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._chapterRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(db, table, p0).chapterRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (downloadRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          DownloadRow,
                          $DownloadTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._downloadRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).downloadRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (chapterImageRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          ChapterImageRow,
                          $ChapterImageTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._chapterImageRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).chapterImageRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (updateLogRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          UpdateLogRow,
                          $UpdateLogTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._updateLogRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).updateLogRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                      if (chapterListFetchRefs)
                        await $_getPrefetchedDataByColumns<
                          NovelRow,
                          $NovelTable,
                          ChapterListFetchRow,
                          $ChapterListFetchTable
                        >(
                          currentTable: table,
                          referencedTable: $$NovelTableReferences
                              ._chapterListFetchRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelTableReferences(
                                db,
                                table,
                                p0,
                              ).chapterListFetchRefs,
                          currentColumn: 'id',
                          referencedColumn: 'novel_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$NovelTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NovelTable,
      NovelRow,
      $$NovelTableFilterComposer,
      $$NovelTableOrderingComposer,
      $$NovelTableAnnotationComposer,
      $$NovelTableCreateCompanionBuilder,
      $$NovelTableUpdateCompanionBuilder,
      (NovelRow, $$NovelTableReferences),
      NovelRow,
      PrefetchHooks Function({
        bool chapterStateRefs,
        bool novelSettingRefs,
        bool novelCategoryRefs,
        bool chapterRefs,
        bool downloadRefs,
        bool chapterImageRefs,
        bool updateLogRefs,
        bool chapterListFetchRefs,
      })
    >;
typedef $$ChapterStateTableCreateCompanionBuilder =
    ChapterStateCompanion Function({
      required String novelId,
      required String chapterPath,
      Value<bool> read,
      Value<bool> bookmark,
      Value<int?> posOffset,
      Value<int?> posLength,
      Value<String?> posPrefix,
      Value<String?> posSuffix,
      Value<int?> posVersion,
      Value<DateTime?> lastReadAt,
      Value<int> timeSpentMs,
      Value<bool> orphaned,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ChapterStateTableUpdateCompanionBuilder =
    ChapterStateCompanion Function({
      Value<String> novelId,
      Value<String> chapterPath,
      Value<bool> read,
      Value<bool> bookmark,
      Value<int?> posOffset,
      Value<int?> posLength,
      Value<String?> posPrefix,
      Value<String?> posSuffix,
      Value<int?> posVersion,
      Value<DateTime?> lastReadAt,
      Value<int> timeSpentMs,
      Value<bool> orphaned,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$ChapterStateTableReferences
    extends BaseReferences<_$AppDatabase, $ChapterStateTable, ChapterStateRow> {
  $$ChapterStateTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('chapter_state__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChapterStateTableFilterComposer
    extends Composer<_$AppDatabase, $ChapterStateTable> {
  $$ChapterStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get bookmark => $composableBuilder(
    column: $table.bookmark,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get posOffset => $composableBuilder(
    column: $table.posOffset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get posLength => $composableBuilder(
    column: $table.posLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get posPrefix => $composableBuilder(
    column: $table.posPrefix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get posSuffix => $composableBuilder(
    column: $table.posSuffix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get posVersion => $composableBuilder(
    column: $table.posVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get lastReadAt =>
      $composableBuilder(
        column: $table.lastReadAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get timeSpentMs => $composableBuilder(
    column: $table.timeSpentMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get orphaned => $composableBuilder(
    column: $table.orphaned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterStateTableOrderingComposer
    extends Composer<_$AppDatabase, $ChapterStateTable> {
  $$ChapterStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get bookmark => $composableBuilder(
    column: $table.bookmark,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get posOffset => $composableBuilder(
    column: $table.posOffset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get posLength => $composableBuilder(
    column: $table.posLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get posPrefix => $composableBuilder(
    column: $table.posPrefix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get posSuffix => $composableBuilder(
    column: $table.posSuffix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get posVersion => $composableBuilder(
    column: $table.posVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeSpentMs => $composableBuilder(
    column: $table.timeSpentMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get orphaned => $composableBuilder(
    column: $table.orphaned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChapterStateTable> {
  $$ChapterStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get read =>
      $composableBuilder(column: $table.read, builder: (column) => column);

  GeneratedColumn<bool> get bookmark =>
      $composableBuilder(column: $table.bookmark, builder: (column) => column);

  GeneratedColumn<int> get posOffset =>
      $composableBuilder(column: $table.posOffset, builder: (column) => column);

  GeneratedColumn<int> get posLength =>
      $composableBuilder(column: $table.posLength, builder: (column) => column);

  GeneratedColumn<String> get posPrefix =>
      $composableBuilder(column: $table.posPrefix, builder: (column) => column);

  GeneratedColumn<String> get posSuffix =>
      $composableBuilder(column: $table.posSuffix, builder: (column) => column);

  GeneratedColumn<int> get posVersion => $composableBuilder(
    column: $table.posVersion,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, int> get lastReadAt =>
      $composableBuilder(
        column: $table.lastReadAt,
        builder: (column) => column,
      );

  GeneratedColumn<int> get timeSpentMs => $composableBuilder(
    column: $table.timeSpentMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get orphaned =>
      $composableBuilder(column: $table.orphaned, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChapterStateTable,
          ChapterStateRow,
          $$ChapterStateTableFilterComposer,
          $$ChapterStateTableOrderingComposer,
          $$ChapterStateTableAnnotationComposer,
          $$ChapterStateTableCreateCompanionBuilder,
          $$ChapterStateTableUpdateCompanionBuilder,
          (ChapterStateRow, $$ChapterStateTableReferences),
          ChapterStateRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$ChapterStateTableTableManager(_$AppDatabase db, $ChapterStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChapterStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChapterStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChapterStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<String> chapterPath = const Value.absent(),
                Value<bool> read = const Value.absent(),
                Value<bool> bookmark = const Value.absent(),
                Value<int?> posOffset = const Value.absent(),
                Value<int?> posLength = const Value.absent(),
                Value<String?> posPrefix = const Value.absent(),
                Value<String?> posSuffix = const Value.absent(),
                Value<int?> posVersion = const Value.absent(),
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<int> timeSpentMs = const Value.absent(),
                Value<bool> orphaned = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChapterStateCompanion(
                novelId: novelId,
                chapterPath: chapterPath,
                read: read,
                bookmark: bookmark,
                posOffset: posOffset,
                posLength: posLength,
                posPrefix: posPrefix,
                posSuffix: posSuffix,
                posVersion: posVersion,
                lastReadAt: lastReadAt,
                timeSpentMs: timeSpentMs,
                orphaned: orphaned,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required String chapterPath,
                Value<bool> read = const Value.absent(),
                Value<bool> bookmark = const Value.absent(),
                Value<int?> posOffset = const Value.absent(),
                Value<int?> posLength = const Value.absent(),
                Value<String?> posPrefix = const Value.absent(),
                Value<String?> posSuffix = const Value.absent(),
                Value<int?> posVersion = const Value.absent(),
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<int> timeSpentMs = const Value.absent(),
                Value<bool> orphaned = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChapterStateCompanion.insert(
                novelId: novelId,
                chapterPath: chapterPath,
                read: read,
                bookmark: bookmark,
                posOffset: posOffset,
                posLength: posLength,
                posPrefix: posPrefix,
                posSuffix: posSuffix,
                posVersion: posVersion,
                lastReadAt: lastReadAt,
                timeSpentMs: timeSpentMs,
                orphaned: orphaned,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChapterStateTable, ChapterStateRow>(table),
                  $$ChapterStateTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$ChapterStateTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$ChapterStateTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChapterStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChapterStateTable,
      ChapterStateRow,
      $$ChapterStateTableFilterComposer,
      $$ChapterStateTableOrderingComposer,
      $$ChapterStateTableAnnotationComposer,
      $$ChapterStateTableCreateCompanionBuilder,
      $$ChapterStateTableUpdateCompanionBuilder,
      (ChapterStateRow, $$ChapterStateTableReferences),
      ChapterStateRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$NovelSettingTableCreateCompanionBuilder =
    NovelSettingCompanion Function({
      required String novelId,
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$NovelSettingTableUpdateCompanionBuilder =
    NovelSettingCompanion Function({
      Value<String> novelId,
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$NovelSettingTableReferences
    extends BaseReferences<_$AppDatabase, $NovelSettingTable, NovelSettingRow> {
  $$NovelSettingTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('novel_setting__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$NovelSettingTableFilterComposer
    extends Composer<_$AppDatabase, $NovelSettingTable> {
  $$NovelSettingTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelSettingTableOrderingComposer
    extends Composer<_$AppDatabase, $NovelSettingTable> {
  $$NovelSettingTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelSettingTableAnnotationComposer
    extends Composer<_$AppDatabase, $NovelSettingTable> {
  $$NovelSettingTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelSettingTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NovelSettingTable,
          NovelSettingRow,
          $$NovelSettingTableFilterComposer,
          $$NovelSettingTableOrderingComposer,
          $$NovelSettingTableAnnotationComposer,
          $$NovelSettingTableCreateCompanionBuilder,
          $$NovelSettingTableUpdateCompanionBuilder,
          (NovelSettingRow, $$NovelSettingTableReferences),
          NovelSettingRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$NovelSettingTableTableManager(_$AppDatabase db, $NovelSettingTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NovelSettingTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NovelSettingTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NovelSettingTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelSettingCompanion(
                novelId: novelId,
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => NovelSettingCompanion.insert(
                novelId: novelId,
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NovelSettingTable, NovelSettingRow>(table),
                  $$NovelSettingTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$NovelSettingTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$NovelSettingTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$NovelSettingTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NovelSettingTable,
      NovelSettingRow,
      $$NovelSettingTableFilterComposer,
      $$NovelSettingTableOrderingComposer,
      $$NovelSettingTableAnnotationComposer,
      $$NovelSettingTableCreateCompanionBuilder,
      $$NovelSettingTableUpdateCompanionBuilder,
      (NovelSettingRow, $$NovelSettingTableReferences),
      NovelSettingRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$CategoryTableCreateCompanionBuilder =
    CategoryCompanion Function({
      required String id,
      required String name,
      required int sort,
      Value<bool> excludeFromUpdates,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$CategoryTableUpdateCompanionBuilder =
    CategoryCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> sort,
      Value<bool> excludeFromUpdates,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

final class $$CategoryTableReferences
    extends BaseReferences<_$AppDatabase, $CategoryTable, CategoryRow> {
  $$CategoryTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$NovelCategoryTable, List<NovelCategoryRow>>
  _novelCategoryRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.novelCategory,
    aliasName: 'category__id__novel_category__category_id',
  );

  $$NovelCategoryTableProcessedTableManager get novelCategoryRefs {
    final manager = $$NovelCategoryTableTableManager(
      $_db,
      $_db.novelCategory,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_novelCategoryRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoryTableFilterComposer
    extends Composer<_$AppDatabase, $CategoryTable> {
  $$CategoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get excludeFromUpdates => $composableBuilder(
    column: $table.excludeFromUpdates,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get createdAt =>
      $composableBuilder(
        column: $table.createdAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  Expression<bool> novelCategoryRefs(
    Expression<bool> Function($$NovelCategoryTableFilterComposer f) f,
  ) {
    final $$NovelCategoryTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategory,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoryTableFilterComposer(
            $db: $db,
            $table: $db.novelCategory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoryTable> {
  $$CategoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeFromUpdates => $composableBuilder(
    column: $table.excludeFromUpdates,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoryTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoryTable> {
  $$CategoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<bool> get excludeFromUpdates => $composableBuilder(
    column: $table.excludeFromUpdates,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  Expression<T> novelCategoryRefs<T extends Object>(
    Expression<T> Function($$NovelCategoryTableAnnotationComposer a) f,
  ) {
    final $$NovelCategoryTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategory,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoryTableAnnotationComposer(
            $db: $db,
            $table: $db.novelCategory,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoryTable,
          CategoryRow,
          $$CategoryTableFilterComposer,
          $$CategoryTableOrderingComposer,
          $$CategoryTableAnnotationComposer,
          $$CategoryTableCreateCompanionBuilder,
          $$CategoryTableUpdateCompanionBuilder,
          (CategoryRow, $$CategoryTableReferences),
          CategoryRow,
          PrefetchHooks Function({bool novelCategoryRefs})
        > {
  $$CategoryTableTableManager(_$AppDatabase db, $CategoryTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sort = const Value.absent(),
                Value<bool> excludeFromUpdates = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryCompanion(
                id: id,
                name: name,
                sort: sort,
                excludeFromUpdates: excludeFromUpdates,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required int sort,
                Value<bool> excludeFromUpdates = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryCompanion.insert(
                id: id,
                name: name,
                sort: sort,
                excludeFromUpdates: excludeFromUpdates,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoryTable, CategoryRow>(table),
                  $$CategoryTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelCategoryRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (novelCategoryRefs) db.novelCategory,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (novelCategoryRefs)
                    await $_getPrefetchedDataByColumns<
                      CategoryRow,
                      $CategoryTable,
                      NovelCategoryRow,
                      $NovelCategoryTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoryTableReferences
                          ._novelCategoryRefsTable(db),
                      managerFromTypedResult: (p0) => $$CategoryTableReferences(
                        db,
                        table,
                        p0,
                      ).novelCategoryRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoryTable,
      CategoryRow,
      $$CategoryTableFilterComposer,
      $$CategoryTableOrderingComposer,
      $$CategoryTableAnnotationComposer,
      $$CategoryTableCreateCompanionBuilder,
      $$CategoryTableUpdateCompanionBuilder,
      (CategoryRow, $$CategoryTableReferences),
      CategoryRow,
      PrefetchHooks Function({bool novelCategoryRefs})
    >;
typedef $$NovelCategoryTableCreateCompanionBuilder =
    NovelCategoryCompanion Function({
      required String novelId,
      required String categoryId,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$NovelCategoryTableUpdateCompanionBuilder =
    NovelCategoryCompanion Function({
      Value<String> novelId,
      Value<String> categoryId,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

final class $$NovelCategoryTableReferences
    extends
        BaseReferences<_$AppDatabase, $NovelCategoryTable, NovelCategoryRow> {
  $$NovelCategoryTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('novel_category__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryTable _categoryIdTable(_$AppDatabase db) =>
      db.category.createAlias('novel_category__category_id__category__id');

  $$CategoryTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<String>('category_id')!;

    final manager = $$CategoryTableTableManager(
      $_db,
      $_db.category,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$NovelCategoryTableFilterComposer
    extends Composer<_$AppDatabase, $NovelCategoryTable> {
  $$NovelCategoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableFilterComposer get categoryId {
    final $$CategoryTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.category,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableFilterComposer(
            $db: $db,
            $table: $db.category,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoryTableOrderingComposer
    extends Composer<_$AppDatabase, $NovelCategoryTable> {
  $$NovelCategoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableOrderingComposer get categoryId {
    final $$CategoryTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.category,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableOrderingComposer(
            $db: $db,
            $table: $db.category,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoryTableAnnotationComposer
    extends Composer<_$AppDatabase, $NovelCategoryTable> {
  $$NovelCategoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryTableAnnotationComposer get categoryId {
    final $$CategoryTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.category,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryTableAnnotationComposer(
            $db: $db,
            $table: $db.category,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NovelCategoryTable,
          NovelCategoryRow,
          $$NovelCategoryTableFilterComposer,
          $$NovelCategoryTableOrderingComposer,
          $$NovelCategoryTableAnnotationComposer,
          $$NovelCategoryTableCreateCompanionBuilder,
          $$NovelCategoryTableUpdateCompanionBuilder,
          (NovelCategoryRow, $$NovelCategoryTableReferences),
          NovelCategoryRow,
          PrefetchHooks Function({bool novelId, bool categoryId})
        > {
  $$NovelCategoryTableTableManager(_$AppDatabase db, $NovelCategoryTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NovelCategoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NovelCategoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NovelCategoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelCategoryCompanion(
                novelId: novelId,
                categoryId: categoryId,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required String categoryId,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelCategoryCompanion.insert(
                novelId: novelId,
                categoryId: categoryId,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NovelCategoryTable, NovelCategoryRow>(table),
                  $$NovelCategoryTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false, categoryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$NovelCategoryTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$NovelCategoryTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (categoryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.categoryId,
                                referencedTable: $$NovelCategoryTableReferences
                                    ._categoryIdTable(db),
                                referencedColumn: $$NovelCategoryTableReferences
                                    ._categoryIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$NovelCategoryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NovelCategoryTable,
      NovelCategoryRow,
      $$NovelCategoryTableFilterComposer,
      $$NovelCategoryTableOrderingComposer,
      $$NovelCategoryTableAnnotationComposer,
      $$NovelCategoryTableCreateCompanionBuilder,
      $$NovelCategoryTableUpdateCompanionBuilder,
      (NovelCategoryRow, $$NovelCategoryTableReferences),
      NovelCategoryRow,
      PrefetchHooks Function({bool novelId, bool categoryId})
    >;
typedef $$RepositoryTableCreateCompanionBuilder =
    RepositoryCompanion Function({
      required String url,
      Value<bool> enabled,
      required DateTime addedAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$RepositoryTableUpdateCompanionBuilder =
    RepositoryCompanion Function({
      Value<String> url,
      Value<bool> enabled,
      Value<DateTime> addedAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

class $$RepositoryTableFilterComposer
    extends Composer<_$AppDatabase, $RepositoryTable> {
  $$RepositoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get addedAt =>
      $composableBuilder(
        column: $table.addedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$RepositoryTableOrderingComposer
    extends Composer<_$AppDatabase, $RepositoryTable> {
  $$RepositoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RepositoryTableAnnotationComposer
    extends Composer<_$AppDatabase, $RepositoryTable> {
  $$RepositoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$RepositoryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RepositoryTable,
          RepositoryRow,
          $$RepositoryTableFilterComposer,
          $$RepositoryTableOrderingComposer,
          $$RepositoryTableAnnotationComposer,
          $$RepositoryTableCreateCompanionBuilder,
          $$RepositoryTableUpdateCompanionBuilder,
          (
            RepositoryRow,
            BaseReferences<_$AppDatabase, $RepositoryTable, RepositoryRow>,
          ),
          RepositoryRow,
          PrefetchHooks Function()
        > {
  $$RepositoryTableTableManager(_$AppDatabase db, $RepositoryTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RepositoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RepositoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RepositoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RepositoryCompanion(
                url: url,
                enabled: enabled,
                addedAt: addedAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                Value<bool> enabled = const Value.absent(),
                required DateTime addedAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RepositoryCompanion.insert(
                url: url,
                enabled: enabled,
                addedAt: addedAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RepositoryTable, RepositoryRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RepositoryTable,
                    RepositoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RepositoryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RepositoryTable,
      RepositoryRow,
      $$RepositoryTableFilterComposer,
      $$RepositoryTableOrderingComposer,
      $$RepositoryTableAnnotationComposer,
      $$RepositoryTableCreateCompanionBuilder,
      $$RepositoryTableUpdateCompanionBuilder,
      (
        RepositoryRow,
        BaseReferences<_$AppDatabase, $RepositoryTable, RepositoryRow>,
      ),
      RepositoryRow,
      PrefetchHooks Function()
    >;
typedef $$InstalledPluginTableCreateCompanionBuilder =
    InstalledPluginCompanion Function({
      required String pluginId,
      Value<String?> repositoryUrl,
      required String name,
      required String version,
      Value<String?> lang,
      Value<String?> site,
      Value<String?> iconUrl,
      required String code,
      Value<String?> customJs,
      Value<String?> customCss,
      required DateTime installedAt,
      required DateTime updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });
typedef $$InstalledPluginTableUpdateCompanionBuilder =
    InstalledPluginCompanion Function({
      Value<String> pluginId,
      Value<String?> repositoryUrl,
      Value<String> name,
      Value<String> version,
      Value<String?> lang,
      Value<String?> site,
      Value<String?> iconUrl,
      Value<String> code,
      Value<String?> customJs,
      Value<String?> customCss,
      Value<DateTime> installedAt,
      Value<DateTime> updatedAt,
      Value<DateTime?> deletedAt,
      Value<int> rowid,
    });

class $$InstalledPluginTableFilterComposer
    extends Composer<_$AppDatabase, $InstalledPluginTable> {
  $$InstalledPluginTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get site => $composableBuilder(
    column: $table.site,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconUrl => $composableBuilder(
    column: $table.iconUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customJs => $composableBuilder(
    column: $table.customJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customCss => $composableBuilder(
    column: $table.customCss,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get installedAt =>
      $composableBuilder(
        column: $table.installedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get deletedAt =>
      $composableBuilder(
        column: $table.deletedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$InstalledPluginTableOrderingComposer
    extends Composer<_$AppDatabase, $InstalledPluginTable> {
  $$InstalledPluginTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lang => $composableBuilder(
    column: $table.lang,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get site => $composableBuilder(
    column: $table.site,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconUrl => $composableBuilder(
    column: $table.iconUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customJs => $composableBuilder(
    column: $table.customJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customCss => $composableBuilder(
    column: $table.customCss,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$InstalledPluginTableAnnotationComposer
    extends Composer<_$AppDatabase, $InstalledPluginTable> {
  $$InstalledPluginTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get repositoryUrl => $composableBuilder(
    column: $table.repositoryUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get lang =>
      $composableBuilder(column: $table.lang, builder: (column) => column);

  GeneratedColumn<String> get site =>
      $composableBuilder(column: $table.site, builder: (column) => column);

  GeneratedColumn<String> get iconUrl =>
      $composableBuilder(column: $table.iconUrl, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get customJs =>
      $composableBuilder(column: $table.customJs, builder: (column) => column);

  GeneratedColumn<String> get customCss =>
      $composableBuilder(column: $table.customCss, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get installedAt =>
      $composableBuilder(
        column: $table.installedAt,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$InstalledPluginTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $InstalledPluginTable,
          InstalledPluginRow,
          $$InstalledPluginTableFilterComposer,
          $$InstalledPluginTableOrderingComposer,
          $$InstalledPluginTableAnnotationComposer,
          $$InstalledPluginTableCreateCompanionBuilder,
          $$InstalledPluginTableUpdateCompanionBuilder,
          (
            InstalledPluginRow,
            BaseReferences<
              _$AppDatabase,
              $InstalledPluginTable,
              InstalledPluginRow
            >,
          ),
          InstalledPluginRow,
          PrefetchHooks Function()
        > {
  $$InstalledPluginTableTableManager(
    _$AppDatabase db,
    $InstalledPluginTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InstalledPluginTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InstalledPluginTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InstalledPluginTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String?> repositoryUrl = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> version = const Value.absent(),
                Value<String?> lang = const Value.absent(),
                Value<String?> site = const Value.absent(),
                Value<String?> iconUrl = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String?> customJs = const Value.absent(),
                Value<String?> customCss = const Value.absent(),
                Value<DateTime> installedAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InstalledPluginCompanion(
                pluginId: pluginId,
                repositoryUrl: repositoryUrl,
                name: name,
                version: version,
                lang: lang,
                site: site,
                iconUrl: iconUrl,
                code: code,
                customJs: customJs,
                customCss: customCss,
                installedAt: installedAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                Value<String?> repositoryUrl = const Value.absent(),
                required String name,
                required String version,
                Value<String?> lang = const Value.absent(),
                Value<String?> site = const Value.absent(),
                Value<String?> iconUrl = const Value.absent(),
                required String code,
                Value<String?> customJs = const Value.absent(),
                Value<String?> customCss = const Value.absent(),
                required DateTime installedAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => InstalledPluginCompanion.insert(
                pluginId: pluginId,
                repositoryUrl: repositoryUrl,
                name: name,
                version: version,
                lang: lang,
                site: site,
                iconUrl: iconUrl,
                code: code,
                customJs: customJs,
                customCss: customCss,
                installedAt: installedAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$InstalledPluginTable, InstalledPluginRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $InstalledPluginTable,
                    InstalledPluginRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$InstalledPluginTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $InstalledPluginTable,
      InstalledPluginRow,
      $$InstalledPluginTableFilterComposer,
      $$InstalledPluginTableOrderingComposer,
      $$InstalledPluginTableAnnotationComposer,
      $$InstalledPluginTableCreateCompanionBuilder,
      $$InstalledPluginTableUpdateCompanionBuilder,
      (
        InstalledPluginRow,
        BaseReferences<
          _$AppDatabase,
          $InstalledPluginTable,
          InstalledPluginRow
        >,
      ),
      InstalledPluginRow,
      PrefetchHooks Function()
    >;
typedef $$BookFolderVolumeTableCreateCompanionBuilder =
    BookFolderVolumeCompanion Function({
      Value<String> folderId,
      required String novelFolder,
      required String fileName,
      required int size,
      Value<int?> modifiedMs,
      required String sha256,
      required String book,
      Value<bool> missing,
      Value<int> rowid,
    });
typedef $$BookFolderVolumeTableUpdateCompanionBuilder =
    BookFolderVolumeCompanion Function({
      Value<String> folderId,
      Value<String> novelFolder,
      Value<String> fileName,
      Value<int> size,
      Value<int?> modifiedMs,
      Value<String> sha256,
      Value<String> book,
      Value<bool> missing,
      Value<int> rowid,
    });

class $$BookFolderVolumeTableFilterComposer
    extends Composer<_$AppDatabase, $BookFolderVolumeTable> {
  $$BookFolderVolumeTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get novelFolder => $composableBuilder(
    column: $table.novelFolder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get modifiedMs => $composableBuilder(
    column: $table.modifiedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get missing => $composableBuilder(
    column: $table.missing,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookFolderVolumeTableOrderingComposer
    extends Composer<_$AppDatabase, $BookFolderVolumeTable> {
  $$BookFolderVolumeTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get novelFolder => $composableBuilder(
    column: $table.novelFolder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get modifiedMs => $composableBuilder(
    column: $table.modifiedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256 => $composableBuilder(
    column: $table.sha256,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get book => $composableBuilder(
    column: $table.book,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get missing => $composableBuilder(
    column: $table.missing,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookFolderVolumeTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookFolderVolumeTable> {
  $$BookFolderVolumeTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get novelFolder => $composableBuilder(
    column: $table.novelFolder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get modifiedMs => $composableBuilder(
    column: $table.modifiedMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get book =>
      $composableBuilder(column: $table.book, builder: (column) => column);

  GeneratedColumn<bool> get missing =>
      $composableBuilder(column: $table.missing, builder: (column) => column);
}

class $$BookFolderVolumeTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookFolderVolumeTable,
          BookFolderVolumeRow,
          $$BookFolderVolumeTableFilterComposer,
          $$BookFolderVolumeTableOrderingComposer,
          $$BookFolderVolumeTableAnnotationComposer,
          $$BookFolderVolumeTableCreateCompanionBuilder,
          $$BookFolderVolumeTableUpdateCompanionBuilder,
          (
            BookFolderVolumeRow,
            BaseReferences<
              _$AppDatabase,
              $BookFolderVolumeTable,
              BookFolderVolumeRow
            >,
          ),
          BookFolderVolumeRow,
          PrefetchHooks Function()
        > {
  $$BookFolderVolumeTableTableManager(
    _$AppDatabase db,
    $BookFolderVolumeTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookFolderVolumeTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookFolderVolumeTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookFolderVolumeTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> folderId = const Value.absent(),
                Value<String> novelFolder = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int?> modifiedMs = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> book = const Value.absent(),
                Value<bool> missing = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookFolderVolumeCompanion(
                folderId: folderId,
                novelFolder: novelFolder,
                fileName: fileName,
                size: size,
                modifiedMs: modifiedMs,
                sha256: sha256,
                book: book,
                missing: missing,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> folderId = const Value.absent(),
                required String novelFolder,
                required String fileName,
                required int size,
                Value<int?> modifiedMs = const Value.absent(),
                required String sha256,
                required String book,
                Value<bool> missing = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookFolderVolumeCompanion.insert(
                folderId: folderId,
                novelFolder: novelFolder,
                fileName: fileName,
                size: size,
                modifiedMs: modifiedMs,
                sha256: sha256,
                book: book,
                missing: missing,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookFolderVolumeTable, BookFolderVolumeRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $BookFolderVolumeTable,
                    BookFolderVolumeRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookFolderVolumeTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookFolderVolumeTable,
      BookFolderVolumeRow,
      $$BookFolderVolumeTableFilterComposer,
      $$BookFolderVolumeTableOrderingComposer,
      $$BookFolderVolumeTableAnnotationComposer,
      $$BookFolderVolumeTableCreateCompanionBuilder,
      $$BookFolderVolumeTableUpdateCompanionBuilder,
      (
        BookFolderVolumeRow,
        BaseReferences<
          _$AppDatabase,
          $BookFolderVolumeTable,
          BookFolderVolumeRow
        >,
      ),
      BookFolderVolumeRow,
      PrefetchHooks Function()
    >;
typedef $$BookFolderTableCreateCompanionBuilder =
    BookFolderCompanion Function({
      required String id,
      required String name,
      required String kind,
      Value<String?> location,
      Value<String?> display,
      Value<String?> username,
      Value<bool> enabled,
      required int position,
      Value<int> rowid,
    });
typedef $$BookFolderTableUpdateCompanionBuilder =
    BookFolderCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> kind,
      Value<String?> location,
      Value<String?> display,
      Value<String?> username,
      Value<bool> enabled,
      Value<int> position,
      Value<int> rowid,
    });

class $$BookFolderTableFilterComposer
    extends Composer<_$AppDatabase, $BookFolderTable> {
  $$BookFolderTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get display => $composableBuilder(
    column: $table.display,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookFolderTableOrderingComposer
    extends Composer<_$AppDatabase, $BookFolderTable> {
  $$BookFolderTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get location => $composableBuilder(
    column: $table.location,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get display => $composableBuilder(
    column: $table.display,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookFolderTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookFolderTable> {
  $$BookFolderTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get display =>
      $composableBuilder(column: $table.display, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$BookFolderTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookFolderTable,
          BookFolderRow,
          $$BookFolderTableFilterComposer,
          $$BookFolderTableOrderingComposer,
          $$BookFolderTableAnnotationComposer,
          $$BookFolderTableCreateCompanionBuilder,
          $$BookFolderTableUpdateCompanionBuilder,
          (
            BookFolderRow,
            BaseReferences<_$AppDatabase, $BookFolderTable, BookFolderRow>,
          ),
          BookFolderRow,
          PrefetchHooks Function()
        > {
  $$BookFolderTableTableManager(_$AppDatabase db, $BookFolderTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookFolderTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookFolderTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookFolderTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> location = const Value.absent(),
                Value<String?> display = const Value.absent(),
                Value<String?> username = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookFolderCompanion(
                id: id,
                name: name,
                kind: kind,
                location: location,
                display: display,
                username: username,
                enabled: enabled,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String kind,
                Value<String?> location = const Value.absent(),
                Value<String?> display = const Value.absent(),
                Value<String?> username = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => BookFolderCompanion.insert(
                id: id,
                name: name,
                kind: kind,
                location: location,
                display: display,
                username: username,
                enabled: enabled,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookFolderTable, BookFolderRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BookFolderTable,
                    BookFolderRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookFolderTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookFolderTable,
      BookFolderRow,
      $$BookFolderTableFilterComposer,
      $$BookFolderTableOrderingComposer,
      $$BookFolderTableAnnotationComposer,
      $$BookFolderTableCreateCompanionBuilder,
      $$BookFolderTableUpdateCompanionBuilder,
      (
        BookFolderRow,
        BaseReferences<_$AppDatabase, $BookFolderTable, BookFolderRow>,
      ),
      BookFolderRow,
      PrefetchHooks Function()
    >;
typedef $$SettingTableCreateCompanionBuilder =
    SettingCompanion Function({
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SettingTableUpdateCompanionBuilder =
    SettingCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SettingTableFilterComposer
    extends Composer<_$AppDatabase, $SettingTable> {
  $$SettingTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get updatedAt =>
      $composableBuilder(
        column: $table.updatedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$SettingTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingTable> {
  $$SettingTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingTable> {
  $$SettingTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SettingTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingTable,
          SettingRow,
          $$SettingTableFilterComposer,
          $$SettingTableOrderingComposer,
          $$SettingTableAnnotationComposer,
          $$SettingTableCreateCompanionBuilder,
          $$SettingTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $SettingTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$SettingTableTableManager(_$AppDatabase db, $SettingTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SettingCompanion(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SettingCompanion.insert(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingTable, SettingRow>(table),
                  BaseReferences<_$AppDatabase, $SettingTable, SettingRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingTable,
      SettingRow,
      $$SettingTableFilterComposer,
      $$SettingTableOrderingComposer,
      $$SettingTableAnnotationComposer,
      $$SettingTableCreateCompanionBuilder,
      $$SettingTableUpdateCompanionBuilder,
      (SettingRow, BaseReferences<_$AppDatabase, $SettingTable, SettingRow>),
      SettingRow,
      PrefetchHooks Function()
    >;
typedef $$ChapterTableCreateCompanionBuilder =
    ChapterCompanion Function({
      Value<int> id,
      required String novelId,
      required String path,
      required String name,
      Value<double?> number,
      Value<String> section,
      required int position,
      Value<String?> releaseTime,
      Value<String?> scanlator,
    });
typedef $$ChapterTableUpdateCompanionBuilder =
    ChapterCompanion Function({
      Value<int> id,
      Value<String> novelId,
      Value<String> path,
      Value<String> name,
      Value<double?> number,
      Value<String> section,
      Value<int> position,
      Value<String?> releaseTime,
      Value<String?> scanlator,
    });

final class $$ChapterTableReferences
    extends BaseReferences<_$AppDatabase, $ChapterTable, ChapterRow> {
  $$ChapterTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('chapter__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChapterTableFilterComposer
    extends Composer<_$AppDatabase, $ChapterTable> {
  $$ChapterTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get section => $composableBuilder(
    column: $table.section,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get releaseTime => $composableBuilder(
    column: $table.releaseTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scanlator => $composableBuilder(
    column: $table.scanlator,
    builder: (column) => ColumnFilters(column),
  );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterTableOrderingComposer
    extends Composer<_$AppDatabase, $ChapterTable> {
  $$ChapterTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get number => $composableBuilder(
    column: $table.number,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get section => $composableBuilder(
    column: $table.section,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get releaseTime => $composableBuilder(
    column: $table.releaseTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scanlator => $composableBuilder(
    column: $table.scanlator,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChapterTable> {
  $$ChapterTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get number =>
      $composableBuilder(column: $table.number, builder: (column) => column);

  GeneratedColumn<String> get section =>
      $composableBuilder(column: $table.section, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get releaseTime => $composableBuilder(
    column: $table.releaseTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scanlator =>
      $composableBuilder(column: $table.scanlator, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChapterTable,
          ChapterRow,
          $$ChapterTableFilterComposer,
          $$ChapterTableOrderingComposer,
          $$ChapterTableAnnotationComposer,
          $$ChapterTableCreateCompanionBuilder,
          $$ChapterTableUpdateCompanionBuilder,
          (ChapterRow, $$ChapterTableReferences),
          ChapterRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$ChapterTableTableManager(_$AppDatabase db, $ChapterTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChapterTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChapterTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChapterTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double?> number = const Value.absent(),
                Value<String> section = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String?> releaseTime = const Value.absent(),
                Value<String?> scanlator = const Value.absent(),
              }) => ChapterCompanion(
                id: id,
                novelId: novelId,
                path: path,
                name: name,
                number: number,
                section: section,
                position: position,
                releaseTime: releaseTime,
                scanlator: scanlator,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String novelId,
                required String path,
                required String name,
                Value<double?> number = const Value.absent(),
                Value<String> section = const Value.absent(),
                required int position,
                Value<String?> releaseTime = const Value.absent(),
                Value<String?> scanlator = const Value.absent(),
              }) => ChapterCompanion.insert(
                id: id,
                novelId: novelId,
                path: path,
                name: name,
                number: number,
                section: section,
                position: position,
                releaseTime: releaseTime,
                scanlator: scanlator,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChapterTable, ChapterRow>(table),
                  $$ChapterTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$ChapterTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$ChapterTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChapterTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChapterTable,
      ChapterRow,
      $$ChapterTableFilterComposer,
      $$ChapterTableOrderingComposer,
      $$ChapterTableAnnotationComposer,
      $$ChapterTableCreateCompanionBuilder,
      $$ChapterTableUpdateCompanionBuilder,
      (ChapterRow, $$ChapterTableReferences),
      ChapterRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$DownloadTableCreateCompanionBuilder =
    DownloadCompanion Function({
      required String novelId,
      required String chapterPath,
      required String filePath,
      required int sizeBytes,
      required DownloadOrigin origin,
      required DateTime downloadedAt,
      Value<int> rowid,
    });
typedef $$DownloadTableUpdateCompanionBuilder =
    DownloadCompanion Function({
      Value<String> novelId,
      Value<String> chapterPath,
      Value<String> filePath,
      Value<int> sizeBytes,
      Value<DownloadOrigin> origin,
      Value<DateTime> downloadedAt,
      Value<int> rowid,
    });

final class $$DownloadTableReferences
    extends BaseReferences<_$AppDatabase, $DownloadTable, DownloadRow> {
  $$DownloadTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('download__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DownloadTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadTable> {
  $$DownloadTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DownloadOrigin, DownloadOrigin, String>
  get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get downloadedAt =>
      $composableBuilder(
        column: $table.downloadedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadTable> {
  $$DownloadTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadTable> {
  $$DownloadTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DownloadOrigin, String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get downloadedAt =>
      $composableBuilder(
        column: $table.downloadedAt,
        builder: (column) => column,
      );

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadTable,
          DownloadRow,
          $$DownloadTableFilterComposer,
          $$DownloadTableOrderingComposer,
          $$DownloadTableAnnotationComposer,
          $$DownloadTableCreateCompanionBuilder,
          $$DownloadTableUpdateCompanionBuilder,
          (DownloadRow, $$DownloadTableReferences),
          DownloadRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$DownloadTableTableManager(_$AppDatabase db, $DownloadTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<String> chapterPath = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<DownloadOrigin> origin = const Value.absent(),
                Value<DateTime> downloadedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadCompanion(
                novelId: novelId,
                chapterPath: chapterPath,
                filePath: filePath,
                sizeBytes: sizeBytes,
                origin: origin,
                downloadedAt: downloadedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required String chapterPath,
                required String filePath,
                required int sizeBytes,
                required DownloadOrigin origin,
                required DateTime downloadedAt,
                Value<int> rowid = const Value.absent(),
              }) => DownloadCompanion.insert(
                novelId: novelId,
                chapterPath: chapterPath,
                filePath: filePath,
                sizeBytes: sizeBytes,
                origin: origin,
                downloadedAt: downloadedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadTable, DownloadRow>(table),
                  $$DownloadTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$DownloadTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$DownloadTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DownloadTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadTable,
      DownloadRow,
      $$DownloadTableFilterComposer,
      $$DownloadTableOrderingComposer,
      $$DownloadTableAnnotationComposer,
      $$DownloadTableCreateCompanionBuilder,
      $$DownloadTableUpdateCompanionBuilder,
      (DownloadRow, $$DownloadTableReferences),
      DownloadRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$SavedImageTableCreateCompanionBuilder =
    SavedImageCompanion Function({
      required String key,
      required int sizeBytes,
      Value<int> rowid,
    });
typedef $$SavedImageTableUpdateCompanionBuilder =
    SavedImageCompanion Function({
      Value<String> key,
      Value<int> sizeBytes,
      Value<int> rowid,
    });

class $$SavedImageTableFilterComposer
    extends Composer<_$AppDatabase, $SavedImageTable> {
  $$SavedImageTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedImageTableOrderingComposer
    extends Composer<_$AppDatabase, $SavedImageTable> {
  $$SavedImageTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedImageTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavedImageTable> {
  $$SavedImageTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);
}

class $$SavedImageTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavedImageTable,
          SavedImageRow,
          $$SavedImageTableFilterComposer,
          $$SavedImageTableOrderingComposer,
          $$SavedImageTableAnnotationComposer,
          $$SavedImageTableCreateCompanionBuilder,
          $$SavedImageTableUpdateCompanionBuilder,
          (
            SavedImageRow,
            BaseReferences<_$AppDatabase, $SavedImageTable, SavedImageRow>,
          ),
          SavedImageRow,
          PrefetchHooks Function()
        > {
  $$SavedImageTableTableManager(_$AppDatabase db, $SavedImageTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedImageTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedImageTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedImageTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedImageCompanion(
                key: key,
                sizeBytes: sizeBytes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required int sizeBytes,
                Value<int> rowid = const Value.absent(),
              }) => SavedImageCompanion.insert(
                key: key,
                sizeBytes: sizeBytes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedImageTable, SavedImageRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SavedImageTable,
                    SavedImageRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedImageTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavedImageTable,
      SavedImageRow,
      $$SavedImageTableFilterComposer,
      $$SavedImageTableOrderingComposer,
      $$SavedImageTableAnnotationComposer,
      $$SavedImageTableCreateCompanionBuilder,
      $$SavedImageTableUpdateCompanionBuilder,
      (
        SavedImageRow,
        BaseReferences<_$AppDatabase, $SavedImageTable, SavedImageRow>,
      ),
      SavedImageRow,
      PrefetchHooks Function()
    >;
typedef $$ChapterImageTableCreateCompanionBuilder =
    ChapterImageCompanion Function({
      required String novelId,
      required String chapterPath,
      required String imageKey,
      Value<int> rowid,
    });
typedef $$ChapterImageTableUpdateCompanionBuilder =
    ChapterImageCompanion Function({
      Value<String> novelId,
      Value<String> chapterPath,
      Value<String> imageKey,
      Value<int> rowid,
    });

final class $$ChapterImageTableReferences
    extends BaseReferences<_$AppDatabase, $ChapterImageTable, ChapterImageRow> {
  $$ChapterImageTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('chapter_image__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChapterImageTableFilterComposer
    extends Composer<_$AppDatabase, $ChapterImageTable> {
  $$ChapterImageTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageKey => $composableBuilder(
    column: $table.imageKey,
    builder: (column) => ColumnFilters(column),
  );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterImageTableOrderingComposer
    extends Composer<_$AppDatabase, $ChapterImageTable> {
  $$ChapterImageTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageKey => $composableBuilder(
    column: $table.imageKey,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterImageTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChapterImageTable> {
  $$ChapterImageTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get imageKey =>
      $composableBuilder(column: $table.imageKey, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterImageTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChapterImageTable,
          ChapterImageRow,
          $$ChapterImageTableFilterComposer,
          $$ChapterImageTableOrderingComposer,
          $$ChapterImageTableAnnotationComposer,
          $$ChapterImageTableCreateCompanionBuilder,
          $$ChapterImageTableUpdateCompanionBuilder,
          (ChapterImageRow, $$ChapterImageTableReferences),
          ChapterImageRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$ChapterImageTableTableManager(_$AppDatabase db, $ChapterImageTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChapterImageTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChapterImageTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChapterImageTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<String> chapterPath = const Value.absent(),
                Value<String> imageKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChapterImageCompanion(
                novelId: novelId,
                chapterPath: chapterPath,
                imageKey: imageKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required String chapterPath,
                required String imageKey,
                Value<int> rowid = const Value.absent(),
              }) => ChapterImageCompanion.insert(
                novelId: novelId,
                chapterPath: chapterPath,
                imageKey: imageKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChapterImageTable, ChapterImageRow>(table),
                  $$ChapterImageTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$ChapterImageTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$ChapterImageTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChapterImageTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChapterImageTable,
      ChapterImageRow,
      $$ChapterImageTableFilterComposer,
      $$ChapterImageTableOrderingComposer,
      $$ChapterImageTableAnnotationComposer,
      $$ChapterImageTableCreateCompanionBuilder,
      $$ChapterImageTableUpdateCompanionBuilder,
      (ChapterImageRow, $$ChapterImageTableReferences),
      ChapterImageRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$UpdateLogTableCreateCompanionBuilder =
    UpdateLogCompanion Function({
      Value<int> id,
      required String novelId,
      required String chapterPath,
      required DateTime foundAt,
    });
typedef $$UpdateLogTableUpdateCompanionBuilder =
    UpdateLogCompanion Function({
      Value<int> id,
      Value<String> novelId,
      Value<String> chapterPath,
      Value<DateTime> foundAt,
    });

final class $$UpdateLogTableReferences
    extends BaseReferences<_$AppDatabase, $UpdateLogTable, UpdateLogRow> {
  $$UpdateLogTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('update_log__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$UpdateLogTableFilterComposer
    extends Composer<_$AppDatabase, $UpdateLogTable> {
  $$UpdateLogTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get foundAt =>
      $composableBuilder(
        column: $table.foundAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UpdateLogTableOrderingComposer
    extends Composer<_$AppDatabase, $UpdateLogTable> {
  $$UpdateLogTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UpdateLogTableAnnotationComposer
    extends Composer<_$AppDatabase, $UpdateLogTable> {
  $$UpdateLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get chapterPath => $composableBuilder(
    column: $table.chapterPath,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, int> get foundAt =>
      $composableBuilder(column: $table.foundAt, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$UpdateLogTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UpdateLogTable,
          UpdateLogRow,
          $$UpdateLogTableFilterComposer,
          $$UpdateLogTableOrderingComposer,
          $$UpdateLogTableAnnotationComposer,
          $$UpdateLogTableCreateCompanionBuilder,
          $$UpdateLogTableUpdateCompanionBuilder,
          (UpdateLogRow, $$UpdateLogTableReferences),
          UpdateLogRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$UpdateLogTableTableManager(_$AppDatabase db, $UpdateLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UpdateLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UpdateLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UpdateLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> novelId = const Value.absent(),
                Value<String> chapterPath = const Value.absent(),
                Value<DateTime> foundAt = const Value.absent(),
              }) => UpdateLogCompanion(
                id: id,
                novelId: novelId,
                chapterPath: chapterPath,
                foundAt: foundAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String novelId,
                required String chapterPath,
                required DateTime foundAt,
              }) => UpdateLogCompanion.insert(
                id: id,
                novelId: novelId,
                chapterPath: chapterPath,
                foundAt: foundAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UpdateLogTable, UpdateLogRow>(table),
                  $$UpdateLogTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable: $$UpdateLogTableReferences
                                    ._novelIdTable(db),
                                referencedColumn: $$UpdateLogTableReferences
                                    ._novelIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$UpdateLogTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UpdateLogTable,
      UpdateLogRow,
      $$UpdateLogTableFilterComposer,
      $$UpdateLogTableOrderingComposer,
      $$UpdateLogTableAnnotationComposer,
      $$UpdateLogTableCreateCompanionBuilder,
      $$UpdateLogTableUpdateCompanionBuilder,
      (UpdateLogRow, $$UpdateLogTableReferences),
      UpdateLogRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$ChapterListFetchTableCreateCompanionBuilder =
    ChapterListFetchCompanion Function({
      required String novelId,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$ChapterListFetchTableUpdateCompanionBuilder =
    ChapterListFetchCompanion Function({
      Value<String> novelId,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

final class $$ChapterListFetchTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ChapterListFetchTable,
          ChapterListFetchRow
        > {
  $$ChapterListFetchTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $NovelTable _novelIdTable(_$AppDatabase db) =>
      db.novel.createAlias('chapter_list_fetch__novel_id__novel__id');

  $$NovelTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<String>('novel_id')!;

    final manager = $$NovelTableTableManager(
      $_db,
      $_db.novel,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChapterListFetchTableFilterComposer
    extends Composer<_$AppDatabase, $ChapterListFetchTable> {
  $$ChapterListFetchTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get fetchedAt =>
      $composableBuilder(
        column: $table.fetchedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$NovelTableFilterComposer get novelId {
    final $$NovelTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableFilterComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterListFetchTableOrderingComposer
    extends Composer<_$AppDatabase, $ChapterListFetchTable> {
  $$ChapterListFetchTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelTableOrderingComposer get novelId {
    final $$NovelTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableOrderingComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterListFetchTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChapterListFetchTable> {
  $$ChapterListFetchTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<DateTime, int> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);

  $$NovelTableAnnotationComposer get novelId {
    final $$NovelTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novel,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelTableAnnotationComposer(
            $db: $db,
            $table: $db.novel,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChapterListFetchTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChapterListFetchTable,
          ChapterListFetchRow,
          $$ChapterListFetchTableFilterComposer,
          $$ChapterListFetchTableOrderingComposer,
          $$ChapterListFetchTableAnnotationComposer,
          $$ChapterListFetchTableCreateCompanionBuilder,
          $$ChapterListFetchTableUpdateCompanionBuilder,
          (ChapterListFetchRow, $$ChapterListFetchTableReferences),
          ChapterListFetchRow,
          PrefetchHooks Function({bool novelId})
        > {
  $$ChapterListFetchTableTableManager(
    _$AppDatabase db,
    $ChapterListFetchTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChapterListFetchTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChapterListFetchTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChapterListFetchTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> novelId = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChapterListFetchCompanion(
                novelId: novelId,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String novelId,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => ChapterListFetchCompanion.insert(
                novelId: novelId,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChapterListFetchTable, ChapterListFetchRow>(
                    table,
                  ),
                  $$ChapterListFetchTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable:
                                    $$ChapterListFetchTableReferences
                                        ._novelIdTable(db),
                                referencedColumn:
                                    $$ChapterListFetchTableReferences
                                        ._novelIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChapterListFetchTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChapterListFetchTable,
      ChapterListFetchRow,
      $$ChapterListFetchTableFilterComposer,
      $$ChapterListFetchTableOrderingComposer,
      $$ChapterListFetchTableAnnotationComposer,
      $$ChapterListFetchTableCreateCompanionBuilder,
      $$ChapterListFetchTableUpdateCompanionBuilder,
      (ChapterListFetchRow, $$ChapterListFetchTableReferences),
      ChapterListFetchRow,
      PrefetchHooks Function({bool novelId})
    >;
typedef $$PluginStorageTableCreateCompanionBuilder =
    PluginStorageCompanion Function({
      required String pluginId,
      required String key,
      required String item,
      Value<int> rowid,
    });
typedef $$PluginStorageTableUpdateCompanionBuilder =
    PluginStorageCompanion Function({
      Value<String> pluginId,
      Value<String> key,
      Value<String> item,
      Value<int> rowid,
    });

class $$PluginStorageTableFilterComposer
    extends Composer<_$AppDatabase, $PluginStorageTable> {
  $$PluginStorageTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get item => $composableBuilder(
    column: $table.item,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PluginStorageTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginStorageTable> {
  $$PluginStorageTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get item => $composableBuilder(
    column: $table.item,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginStorageTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginStorageTable> {
  $$PluginStorageTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get item =>
      $composableBuilder(column: $table.item, builder: (column) => column);
}

class $$PluginStorageTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginStorageTable,
          PluginStorageRow,
          $$PluginStorageTableFilterComposer,
          $$PluginStorageTableOrderingComposer,
          $$PluginStorageTableAnnotationComposer,
          $$PluginStorageTableCreateCompanionBuilder,
          $$PluginStorageTableUpdateCompanionBuilder,
          (
            PluginStorageRow,
            BaseReferences<
              _$AppDatabase,
              $PluginStorageTable,
              PluginStorageRow
            >,
          ),
          PluginStorageRow,
          PrefetchHooks Function()
        > {
  $$PluginStorageTableTableManager(_$AppDatabase db, $PluginStorageTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginStorageTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginStorageTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginStorageTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> item = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginStorageCompanion(
                pluginId: pluginId,
                key: key,
                item: item,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                required String key,
                required String item,
                Value<int> rowid = const Value.absent(),
              }) => PluginStorageCompanion.insert(
                pluginId: pluginId,
                key: key,
                item: item,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PluginStorageTable, PluginStorageRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PluginStorageTable,
                    PluginStorageRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PluginStorageTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginStorageTable,
      PluginStorageRow,
      $$PluginStorageTableFilterComposer,
      $$PluginStorageTableOrderingComposer,
      $$PluginStorageTableAnnotationComposer,
      $$PluginStorageTableCreateCompanionBuilder,
      $$PluginStorageTableUpdateCompanionBuilder,
      (
        PluginStorageRow,
        BaseReferences<_$AppDatabase, $PluginStorageTable, PluginStorageRow>,
      ),
      PluginStorageRow,
      PrefetchHooks Function()
    >;
typedef $$PluginWebStorageTableCreateCompanionBuilder =
    PluginWebStorageCompanion Function({
      required String pluginId,
      Value<String?> localStorage,
      Value<String?> sessionStorage,
      required DateTime capturedAt,
      Value<int> rowid,
    });
typedef $$PluginWebStorageTableUpdateCompanionBuilder =
    PluginWebStorageCompanion Function({
      Value<String> pluginId,
      Value<String?> localStorage,
      Value<String?> sessionStorage,
      Value<DateTime> capturedAt,
      Value<int> rowid,
    });

class $$PluginWebStorageTableFilterComposer
    extends Composer<_$AppDatabase, $PluginWebStorageTable> {
  $$PluginWebStorageTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localStorage => $composableBuilder(
    column: $table.localStorage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionStorage => $composableBuilder(
    column: $table.sessionStorage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get capturedAt =>
      $composableBuilder(
        column: $table.capturedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$PluginWebStorageTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginWebStorageTable> {
  $$PluginWebStorageTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localStorage => $composableBuilder(
    column: $table.localStorage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionStorage => $composableBuilder(
    column: $table.sessionStorage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginWebStorageTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginWebStorageTable> {
  $$PluginWebStorageTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get localStorage => $composableBuilder(
    column: $table.localStorage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sessionStorage => $composableBuilder(
    column: $table.sessionStorage,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime, int> get capturedAt =>
      $composableBuilder(
        column: $table.capturedAt,
        builder: (column) => column,
      );
}

class $$PluginWebStorageTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginWebStorageTable,
          PluginWebStorageRow,
          $$PluginWebStorageTableFilterComposer,
          $$PluginWebStorageTableOrderingComposer,
          $$PluginWebStorageTableAnnotationComposer,
          $$PluginWebStorageTableCreateCompanionBuilder,
          $$PluginWebStorageTableUpdateCompanionBuilder,
          (
            PluginWebStorageRow,
            BaseReferences<
              _$AppDatabase,
              $PluginWebStorageTable,
              PluginWebStorageRow
            >,
          ),
          PluginWebStorageRow,
          PrefetchHooks Function()
        > {
  $$PluginWebStorageTableTableManager(
    _$AppDatabase db,
    $PluginWebStorageTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginWebStorageTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginWebStorageTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginWebStorageTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String?> localStorage = const Value.absent(),
                Value<String?> sessionStorage = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginWebStorageCompanion(
                pluginId: pluginId,
                localStorage: localStorage,
                sessionStorage: sessionStorage,
                capturedAt: capturedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                Value<String?> localStorage = const Value.absent(),
                Value<String?> sessionStorage = const Value.absent(),
                required DateTime capturedAt,
                Value<int> rowid = const Value.absent(),
              }) => PluginWebStorageCompanion.insert(
                pluginId: pluginId,
                localStorage: localStorage,
                sessionStorage: sessionStorage,
                capturedAt: capturedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PluginWebStorageTable, PluginWebStorageRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PluginWebStorageTable,
                    PluginWebStorageRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PluginWebStorageTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginWebStorageTable,
      PluginWebStorageRow,
      $$PluginWebStorageTableFilterComposer,
      $$PluginWebStorageTableOrderingComposer,
      $$PluginWebStorageTableAnnotationComposer,
      $$PluginWebStorageTableCreateCompanionBuilder,
      $$PluginWebStorageTableUpdateCompanionBuilder,
      (
        PluginWebStorageRow,
        BaseReferences<
          _$AppDatabase,
          $PluginWebStorageTable,
          PluginWebStorageRow
        >,
      ),
      PluginWebStorageRow,
      PrefetchHooks Function()
    >;
typedef $$SiteSessionTableCreateCompanionBuilder =
    SiteSessionCompanion Function({
      required String pluginId,
      required String host,
      required String header,
      required String value,
      required DateTime capturedAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });
typedef $$SiteSessionTableUpdateCompanionBuilder =
    SiteSessionCompanion Function({
      Value<String> pluginId,
      Value<String> host,
      Value<String> header,
      Value<String> value,
      Value<DateTime> capturedAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });

class $$SiteSessionTableFilterComposer
    extends Composer<_$AppDatabase, $SiteSessionTable> {
  $$SiteSessionTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get capturedAt =>
      $composableBuilder(
        column: $table.capturedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, int> get expiresAt =>
      $composableBuilder(
        column: $table.expiresAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );
}

class $$SiteSessionTableOrderingComposer
    extends Composer<_$AppDatabase, $SiteSessionTable> {
  $$SiteSessionTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SiteSessionTableAnnotationComposer
    extends Composer<_$AppDatabase, $SiteSessionTable> {
  $$SiteSessionTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<String> get host =>
      $composableBuilder(column: $table.host, builder: (column) => column);

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get capturedAt =>
      $composableBuilder(
        column: $table.capturedAt,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateTime?, int> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$SiteSessionTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SiteSessionTable,
          SiteSessionRow,
          $$SiteSessionTableFilterComposer,
          $$SiteSessionTableOrderingComposer,
          $$SiteSessionTableAnnotationComposer,
          $$SiteSessionTableCreateCompanionBuilder,
          $$SiteSessionTableUpdateCompanionBuilder,
          (
            SiteSessionRow,
            BaseReferences<_$AppDatabase, $SiteSessionTable, SiteSessionRow>,
          ),
          SiteSessionRow,
          PrefetchHooks Function()
        > {
  $$SiteSessionTableTableManager(_$AppDatabase db, $SiteSessionTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SiteSessionTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SiteSessionTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SiteSessionTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String> host = const Value.absent(),
                Value<String> header = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SiteSessionCompanion(
                pluginId: pluginId,
                host: host,
                header: header,
                value: value,
                capturedAt: capturedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                required String host,
                required String header,
                required String value,
                required DateTime capturedAt,
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SiteSessionCompanion.insert(
                pluginId: pluginId,
                host: host,
                header: header,
                value: value,
                capturedAt: capturedAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SiteSessionTable, SiteSessionRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SiteSessionTable,
                    SiteSessionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SiteSessionTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SiteSessionTable,
      SiteSessionRow,
      $$SiteSessionTableFilterComposer,
      $$SiteSessionTableOrderingComposer,
      $$SiteSessionTableAnnotationComposer,
      $$SiteSessionTableCreateCompanionBuilder,
      $$SiteSessionTableUpdateCompanionBuilder,
      (
        SiteSessionRow,
        BaseReferences<_$AppDatabase, $SiteSessionTable, SiteSessionRow>,
      ),
      SiteSessionRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db, _db.novel);
  $$ChapterStateTableTableManager get chapterState =>
      $$ChapterStateTableTableManager(_db, _db.chapterState);
  $$NovelSettingTableTableManager get novelSetting =>
      $$NovelSettingTableTableManager(_db, _db.novelSetting);
  $$CategoryTableTableManager get category =>
      $$CategoryTableTableManager(_db, _db.category);
  $$NovelCategoryTableTableManager get novelCategory =>
      $$NovelCategoryTableTableManager(_db, _db.novelCategory);
  $$RepositoryTableTableManager get repository =>
      $$RepositoryTableTableManager(_db, _db.repository);
  $$InstalledPluginTableTableManager get installedPlugin =>
      $$InstalledPluginTableTableManager(_db, _db.installedPlugin);
  $$BookFolderVolumeTableTableManager get bookFolderVolume =>
      $$BookFolderVolumeTableTableManager(_db, _db.bookFolderVolume);
  $$BookFolderTableTableManager get bookFolder =>
      $$BookFolderTableTableManager(_db, _db.bookFolder);
  $$SettingTableTableManager get setting =>
      $$SettingTableTableManager(_db, _db.setting);
  $$ChapterTableTableManager get chapter =>
      $$ChapterTableTableManager(_db, _db.chapter);
  $$DownloadTableTableManager get download =>
      $$DownloadTableTableManager(_db, _db.download);
  $$SavedImageTableTableManager get savedImage =>
      $$SavedImageTableTableManager(_db, _db.savedImage);
  $$ChapterImageTableTableManager get chapterImage =>
      $$ChapterImageTableTableManager(_db, _db.chapterImage);
  $$UpdateLogTableTableManager get updateLog =>
      $$UpdateLogTableTableManager(_db, _db.updateLog);
  $$ChapterListFetchTableTableManager get chapterListFetch =>
      $$ChapterListFetchTableTableManager(_db, _db.chapterListFetch);
  $$PluginStorageTableTableManager get pluginStorage =>
      $$PluginStorageTableTableManager(_db, _db.pluginStorage);
  $$PluginWebStorageTableTableManager get pluginWebStorage =>
      $$PluginWebStorageTableTableManager(_db, _db.pluginWebStorage);
  $$SiteSessionTableTableManager get siteSession =>
      $$SiteSessionTableTableManager(_db, _db.siteSession);
}
