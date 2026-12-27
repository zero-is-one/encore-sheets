import 'package:flutter/foundation.dart';

/// Notes shows its Setlist tab while a setlist is played, not the Score
/// tab: the one used last. Saved with the preferences (`PrefsStore`).
final setlistNotesTab = ValueNotifier(false);
