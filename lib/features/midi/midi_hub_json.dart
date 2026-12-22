part of 'midi_hub.dart';

/// Loading and saving [MidiHub] (`midi.json`).
extension MidiHubJson on MidiHub {
  static List<MidiMessage> _messages(Object? list) => [
    for (final m in (list as List?) ?? const [])
      MidiMessage.fromJson((m as Map).cast<String, Object?>()),
  ];

  Map<String, Object?> toJson() => {
    'bindings': {
      for (final e in bindings.entries)
        if (e.value.isNotEmpty)
          e.key.name: [for (final m in e.value) m.toJson()],
    },
    'remembered': remembered.toList(),
    'scores': {
      for (final e in scores.entries)
        if (!e.value.isEmpty)
          '${e.key}': {
            'output': e.value.output,
            'messages': [for (final m in e.value.messages) m.toJson()],
            'trigger': e.value.trigger?.toJson(),
          },
    },
  };

  void applyJson(Map<String, Object?> j) {
    final b = (j['bindings'] as Map?)?.cast<String, Object?>() ?? const {};
    for (final a in ReaderAction.values) {
      bindings[a] = _messages(b[a.name]);
    }
    remembered
      ..clear()
      ..addAll([for (final n in (j['remembered'] as List?) ?? const []) '$n']);
    scores.clear();
    final s = (j['scores'] as Map?)?.cast<String, Object?>() ?? const {};
    for (final MapEntry(:key, :value) in s.entries) {
      final id = int.tryParse(key);
      if (id == null || value is! Map) continue;
      final m = value.cast<String, Object?>();
      final t = m['trigger'];
      scores[id] = ScoreMidi(
        output: m['output'] as String?,
        messages: _messages(m['messages']),
        trigger: t is Map
            ? MidiMessage.fromJson(t.cast<String, Object?>())
            : null,
      );
    }
  }

  /// Reads `midi.json`. With none, nothing stays of a library that was
  /// replaced (at launch there's nothing yet).
  void load() => applyJson(AppStorage.read('midi') ?? const {});

  void save() {
    if (AppStorage.persistent) AppStorage.write('midi', toJson());
  }
}
