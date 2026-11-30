import 'package:material_ui/material_ui.dart';

import 'general_pages.dart';

/// Settings › General › MIDI.
class MidiPage extends StatelessWidget {
  const MidiPage({super.key});

  @override
  Widget build(BuildContext context) => const NotAvailablePage(
    'MIDI devices aren\'t connected in this build: it has no MIDI plugin '
    'yet, so messages set up in a score\'s MIDI pane are saved but not '
    'sent. Pedals that act as keyboards work under Page turners and '
    'shortcuts.',
  );
}
