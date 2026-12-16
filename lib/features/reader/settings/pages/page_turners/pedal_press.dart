import 'package:flutter/services.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/midi/midi_message.dart';
import '../../../../midi/midi_hub.dart';
import '../../app_prefs.dart';

/// A press heard on the Page turners page: a [KeyPress] (a keyboard pedal
/// sends keys too) or a [MidiPress]. Equal when they're the same key or
/// the same MIDI trigger.
sealed class PedalPress {
  const PedalPress();

  String label(AppLocalizations l10n);

  /// What it does now; null when it isn't set.
  ReaderAction? get action;

  /// Restrictions keep it as it is.
  bool get locked => false;

  /// Sets it to run [action], and nothing else.
  void bind(ReaderAction action);

  /// Makes it do nothing.
  void unbind();
}

class KeyPress extends PedalPress {
  const KeyPress(this.key);

  final LogicalKeyboardKey key;

  static InputBindings get _bindings => InputBindings.shared;

  @override
  String label(AppLocalizations l10n) => keyName(key, l10n);

  @override
  ReaderAction? get action => _bindings.actionFor(key);

  @override
  void bind(ReaderAction action) => _bindings.bind(action, key);

  @override
  void unbind() {
    if (action case final a?) _bindings.unbind(a, key);
  }

  @override
  bool operator ==(Object other) => other is KeyPress && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

class MidiPress extends PedalPress {
  const MidiPress(this.message, {this.device});

  final MidiMessage message;

  /// The name of the device it came from.
  final String? device;

  static MidiHub get _hub => MidiHub.shared;

  @override
  String label(AppLocalizations l10n) => message.triggerLabel(l10n);

  @override
  ReaderAction? get action => _hub.actionFor(message);

  /// The score it opens, which comes before any action.
  int? get opensScore => _hub.scoreFor(message);

  @override
  bool get locked => _hub.locked;

  @override
  void bind(ReaderAction action) => _hub.bind(action, message);

  @override
  void unbind() {
    if (action case final a?) _hub.unbind(a, message);
  }

  @override
  bool operator ==(Object other) =>
      other is MidiPress && triggerKey(other.message) == triggerKey(message);

  @override
  int get hashCode => triggerKey(message).hashCode;
}
