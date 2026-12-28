/// Small helpers for (de)serialising immutable models.
Map<String, int> intMap(Object? raw) {
  if (raw is! Map) return <String, int>{};
  return {
    for (final e in raw.entries)
      if (e.value is num) e.key.toString(): (e.value as num).toInt(),
  };
}

List<String> stringList(Object? raw) =>
    raw is List ? raw.map((e) => e.toString()).toList() : <String>[];

Set<String> stringSet(Object? raw) => stringList(raw).toSet();

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// Adds [delta] to [key] in an int map, dropping entries that reach zero.
Map<String, int> bump(Map<String, int> m, String key, int delta) {
  final next = Map<String, int>.of(m);
  final v = (next[key] ?? 0) + delta;
  if (v <= 0) {
    next.remove(key);
  } else {
    next[key] = v;
  }
  return next;
}
