import 'package:meta/meta.dart';

import 'json_read.dart';

@immutable
final class SelectOption {
  const SelectOption(this.label, this.value);
  final String label;
  final String value;

  static List<SelectOption> listFrom(Object? v) => [
        for (final o in readList(v) ?? const <Object?>[])
          if (readMap(o) case final m? when readString(m['value']) != null)
            SelectOption(readString(m['label']) ?? readString(m['value'])!, readString(m['value'])!),
      ];
}

/// A browse filter a plugin declares (LNReader `FilterTypes`). [defaultValue]
/// is the plugin's initial value, typed per filter kind.
@immutable
sealed class FilterDefinition {
  const FilterDefinition(this.label);
  final String label;

  /// LNReader's type string (`Text`, `Picker`, `Checkbox`, `Switch`, `XCheckbox`).
  String get type;
  Object? get defaultValue;

  /// Null for unknown types or malformed definitions.
  static FilterDefinition? tryParse(Object? json) {
    final m = readMap(json);
    if (m == null) return null;
    final label = readString(m['label']) ?? '';
    final value = m['value'];
    return switch (readString(m['type'])) {
      'Text' => TextFilter(label, readString(value) ?? ''),
      'Picker' => PickerFilter(label, readString(value) ?? '', SelectOption.listFrom(m['options'])),
      'Checkbox' => CheckboxFilter(label, readStringList(value), SelectOption.listFrom(m['options'])),
      'Switch' => SwitchFilter(label, readBool(value) ?? false),
      'XCheckbox' => ExcludableCheckboxFilter(label,
          include: readStringList(readMap(value)?['include']),
          exclude: readStringList(readMap(value)?['exclude']),
          options: SelectOption.listFrom(m['options'])),
      _ => null,
    };
  }
}

final class TextFilter extends FilterDefinition {
  const TextFilter(super.label, this.defaultValue);
  @override
  String get type => 'Text';
  @override
  final String defaultValue;
}

final class PickerFilter extends FilterDefinition {
  const PickerFilter(super.label, this.defaultValue, this.options);
  @override
  String get type => 'Picker';
  @override
  final String defaultValue;
  final List<SelectOption> options;
}

final class CheckboxFilter extends FilterDefinition {
  const CheckboxFilter(super.label, this.defaultValue, this.options);
  @override
  String get type => 'Checkbox';
  @override
  final List<String> defaultValue;
  final List<SelectOption> options;
}

final class SwitchFilter extends FilterDefinition {
  const SwitchFilter(super.label, this.defaultValue);
  @override
  String get type => 'Switch';
  @override
  final bool defaultValue;
}

final class ExcludableCheckboxFilter extends FilterDefinition {
  const ExcludableCheckboxFilter(super.label,
      {required this.include, required this.exclude, required this.options});
  @override
  String get type => 'XCheckbox';
  final List<String> include;
  final List<String> exclude;
  final List<SelectOption> options;
  @override
  Map<String, List<String>> get defaultValue => {'include': include, 'exclude': exclude};
}

/// A user setting a plugin declares (LNReader `pluginSettings`). Values are
/// stored in the plugin's `@libs/storage` under the setting key.
@immutable
sealed class PluginSettingDefinition {
  const PluginSettingDefinition(this.label);
  final String label;
  Object? get defaultValue;

  static PluginSettingDefinition? tryParse(Object? json) {
    final m = readMap(json);
    if (m == null) return null;
    final label = readString(m['label']) ?? '';
    final value = m['value'];
    return switch (readString(m['type']) ?? 'Text') {
      'Text' => TextSetting(label, readString(value) ?? ''),
      'Switch' => SwitchSetting(label, readBool(value) ?? false),
      'Select' => SelectSetting(label, readString(value) ?? '', SelectOption.listFrom(m['options'])),
      'CheckboxGroup' => CheckboxGroupSetting(label, readStringList(value), SelectOption.listFrom(m['options'])),
      _ => null,
    };
  }
}

final class TextSetting extends PluginSettingDefinition {
  const TextSetting(super.label, this.defaultValue);
  @override
  final String defaultValue;
}

final class SwitchSetting extends PluginSettingDefinition {
  const SwitchSetting(super.label, this.defaultValue);
  @override
  final bool defaultValue;
}

final class SelectSetting extends PluginSettingDefinition {
  const SelectSetting(super.label, this.defaultValue, this.options);
  @override
  final String defaultValue;
  final List<SelectOption> options;
}

final class CheckboxGroupSetting extends PluginSettingDefinition {
  const CheckboxGroupSetting(super.label, this.defaultValue, this.options);
  @override
  final List<String> defaultValue;
  final List<SelectOption> options;
}

/// Request details for cover images (LNReader `imageRequestInit`).
@immutable
final class ImageRequestInit {
  const ImageRequestInit({this.method = 'GET', this.headers = const {}, this.body});
  final String method;
  final Map<String, String> headers;
  final String? body;
}

/// What a loaded plugin declares about itself.
@immutable
final class PluginMetadata {
  const PluginMetadata({
    required this.id,
    required this.name,
    required this.site,
    required this.version,
    required this.methods,
    this.icon,
    this.iconUrl,
    this.lang,
    this.filters = const {},
    this.filterSource,
    this.settings = const {},
    this.imageRequestInit = const ImageRequestInit(),
    this.webStorageUtilized = false,
    this.customJS,
    this.customCSS,
  });

  final String id;
  final String name;
  final String site;
  final String version;
  final String? icon;
  final String? iconUrl;
  final String? lang;

  /// Filters in the plugin's declared order.
  final Map<String, FilterDefinition> filters;

  /// The plugin's raw `filters` object. LNReader passes it (with selected
  /// values merged in) to `popularNovels`, so it's kept verbatim.
  final Map<String, Object?>? filterSource;
  final Map<String, PluginSettingDefinition> settings;
  final ImageRequestInit imageRequestInit;
  final bool webStorageUtilized;
  final String? customJS;
  final String? customCSS;

  /// Optional methods it implements (`parsePage`, `resolveUrl`) plus the required ones.
  final Set<String> methods;

  bool get hasParsePage => methods.contains('parsePage');
  bool get hasResolveUrl => methods.contains('resolveUrl');

  /// Parses `__yx.load` output. Returns null if required fields are missing.
  static PluginMetadata? tryParse(Map<String, Object?> json, {void Function(String)? warn}) {
    final id = readNonEmpty(json['id']);
    final name = readNonEmpty(json['name']);
    final site = readNonEmpty(json['site']);
    final version = readNonEmpty(json['version']);
    if (id == null || name == null || site == null || version == null) return null;

    final filterSource = readMap(json['filters']);
    final filters = <String, FilterDefinition>{};
    filterSource?.forEach((key, def) {
      final parsed = FilterDefinition.tryParse(def);
      parsed == null ? warn?.call('ignoring unsupported filter "$key"') : filters[key] = parsed;
    });
    final settings = <String, PluginSettingDefinition>{};
    readMap(json['pluginSettings'])?.forEach((key, def) {
      final parsed = PluginSettingDefinition.tryParse(def);
      parsed == null ? warn?.call('ignoring unsupported setting "$key"') : settings[key] = parsed;
    });
    final image = readMap(json['imageRequestInit']);
    return PluginMetadata(
      id: id,
      name: name,
      site: site,
      version: version,
      icon: readNonEmpty(json['icon']),
      iconUrl: readNonEmpty(json['iconUrl']),
      lang: readNonEmpty(json['lang']),
      filters: filters,
      filterSource: filterSource,
      settings: settings,
      imageRequestInit: ImageRequestInit(
        method: readNonEmpty(image?['method'])?.toUpperCase() ?? 'GET',
        headers: {
          for (final e in (readMap(image?['headers']) ?? const <String, Object?>{}).entries)
            e.key: ?readString(e.value),
        },
        body: readString(image?['body']),
      ),
      webStorageUtilized: readBool(json['webStorageUtilized']) ?? false,
      customJS: readNonEmpty(json['customJS']),
      customCSS: readNonEmpty(json['customCSS']),
      methods: readStringList(json['methods']).toSet(),
    );
  }
}
