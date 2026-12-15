import 'package:edit_tree/src/dirty_mark_state.dart';

class Field<V, T> {
  Field({
    required T? Function(V value) get,
    required V Function(V value, T next) set,
    bool Function(V value)? test,
    this.defaultValue,
    V Function(V value)? clear,
    TextAdapter<T>? adapter,
  }) : _get = get,
       _set = set,
       _test = test,
       _clear = clear,
       adapter = adapter ?? TextAdapter<T>.identity();

  final T? Function(V value) _get;
  final V Function(V value, T next) _set;
  final bool Function(V value)? _test;
  final V Function(V value)? _clear;
  final T? defaultValue;
  final TextAdapter<T> adapter;

  bool canRead(V value) => _test?.call(value) ?? true;

  T read(V value) => (_get(value) ?? defaultValue) as T;

  V write(V value, T next) => _set(value, next);

  V restore(V value, V saved) {
    if (_clear != null && _get(saved) == null) return _clear(value);
    return write(value, read(saved));
  }

  T? _comparable(V value) => _clear == null ? read(value) : _get(value);

  V normalize(V value) =>
      _clear != null || defaultValue == null || !canRead(value)
      ? value
      : write(value, read(value));

  /// An unreadable side reads as null; the baseline backs the field only when
  /// it can be read there.
  DirtyMarkState dirtyBetween(V value, V? baseline) {
    final current = canRead(value) ? _comparable(value) : null;
    final backed = baseline != null && canRead(baseline);
    final saved = backed ? _comparable(baseline) : null;
    if (deepEquals(current, saved)) return DirtyMarkState.clean;
    return backed ? DirtyMarkState.changedFromSaved : DirtyMarkState.newUnsaved;
  }

  bool changedBetween(V before, V after) {
    final readable = canRead(before);
    if (readable != canRead(after)) return true;
    return readable && !deepEquals(_comparable(before), _comparable(after));
  }

  /// A field one step inside [V], reached through [get] and [set].
  Field<W, T> inside<W>(
    V Function(W outer) get,
    W Function(W outer, V inner) set, {
    bool Function(W outer)? test,
  }) => Field<W, T>(
    get: (outer) => _get(get(outer)),
    set: (outer, next) => set(outer, write(get(outer), next)),
    test: (outer) => (test?.call(outer) ?? true) && canRead(get(outer)),
    defaultValue: defaultValue,
    clear: _clear == null ? null : (outer) => set(outer, _clear(get(outer))),
    adapter: adapter,
  );
}

/// How a field reads and writes as text. A null parse rejects the text.
final class TextAdapter<T> {
  const TextAdapter._(this.format, this.parse);

  factory TextAdapter.identity() => TextAdapter._(
    (value) => value is String ? value : value.toString(),
    (text) => (text as T,),
  );

  factory TextAdapter.nullableText() => TextAdapter._(
    (value) => (value as String?) ?? '',
    (text) => ((text.isEmpty ? null : text) as T,),
  );

  factory TextAdapter.nullableInt() =>
      TextAdapter._((value) => (value as int?)?.toString() ?? '', (text) {
        if (text.isEmpty) return (null as T,);
        final parsed = int.tryParse(text);
        return parsed == null ? null : (parsed as T,);
      });

  factory TextAdapter.nullableDouble() =>
      TextAdapter._((value) => (value as double?)?.toString() ?? '', (text) {
        if (text.isEmpty) return (null as T,);
        final parsed = double.tryParse(text);
        return parsed == null ? null : (parsed as T,);
      });

  final String Function(T value) format;
  final (T,)? Function(String text) parse;
}
