/// Reading the JSON of record files: strict about types, lenient about
/// what is missing.
library;

/// A JSON object of a record file, read field by field.
///
/// A field missing or null gives the default; a field of the wrong type is
/// an error ([FormatException]), since it means the file is not what it
/// says it is.
extension type const JsonObject(Map<String, Object?> map) {
  /// Reads [value] as an object.
  static JsonObject of(Object? value, String what) {
    if (value is Map<String, Object?>) return JsonObject(value);
    if (value is Map) return JsonObject(value.cast<String, Object?>());
    throw FormatException('$what is not an object');
  }

  String? string(String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is String) return v;
    throw FormatException('"$key" is not text');
  }

  String requireString(String key) =>
      string(key) ?? (throw FormatException('"$key" is missing'));

  int? integer(String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is int) return v;
    if (v is double && v == v.roundToDouble()) return v.toInt();
    throw FormatException('"$key" is not a whole number');
  }

  double? number(String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is num) return v.toDouble();
    throw FormatException('"$key" is not a number');
  }

  bool? boolean(String key) {
    final v = map[key];
    if (v == null) return null;
    if (v is bool) return v;
    throw FormatException('"$key" is not true or false');
  }

  JsonObject? object(String key) {
    final v = map[key];
    if (v == null) return null;
    return JsonObject.of(v, '"$key"');
  }

  List<String> strings(String key) {
    final v = map[key];
    if (v == null) return const <String>[];
    if (v is List) {
      return <String>[
        for (final item in v)
          if (item is String)
            item
          else
            throw FormatException('"$key" holds something not text'),
      ];
    }
    throw FormatException('"$key" is not a list');
  }

  List<JsonObject> objects(String key) {
    final v = map[key];
    if (v == null) return const <JsonObject>[];
    if (v is List) {
      return <JsonObject>[for (final item in v) JsonObject.of(item, key)];
    }
    throw FormatException('"$key" is not a list');
  }

  /// Reads [key] as one of [values] by name, or [fallback] when it is
  /// missing or a name this build does not know.
  T choice<T extends Enum>(String key, List<T> values, T fallback) {
    final name = string(key);
    if (name == null) return fallback;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }
}

/// Puts [value] in [map] under [key] unless it is null, empty or false,
/// so files hold only what is said.
void putIf(Map<String, Object?> map, String key, Object? value) {
  if (value == null) return;
  if (value is String && value.isEmpty) return;
  if (value is Iterable && value.isEmpty) return;
  if (value is Map && value.isEmpty) return;
  if (value == false) return;
  map[key] = value is Iterable && value is! List ? value.toList() : value;
}
