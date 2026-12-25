import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ai/ai_models.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/tools/score_edit_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tag taken out and added back spelled otherwise is kept', () async {
    Library.shared = Library.sample();
    addTearDown(() => Library.shared = Library.sample());
    AiStore.shared = AiStore();
    final s = Library.shared.scores.first;
    Library.shared.update(s.copyWith(tags: ['jazz', 'Duo']));
    await ScoreEditTools.all.single.run(
      {
        'skip_backup': true,
        'changes': [
          {
            'id': s.id,
            'remove_tags': ['jazz'],
            'add_tags': ['Jazz', 'duo', 'jazz'],
          },
        ],
      },
      AiAssistant(name: 'Claude', token: 'token', connectedAt: DateTime(2026)),
    );
    expect(Library.shared.byId(s.id).tags, ['Duo', 'Jazz']);
  });
}
