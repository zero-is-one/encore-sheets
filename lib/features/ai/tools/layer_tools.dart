import '../../../core/models/score.dart';
import '../../../core/values/value_match.dart';
import '../../reader/annotation/annotation_session.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/layer_moves.dart';
import '../../reader/annotation/layers/score_layers.dart';
import '../../reader/settings/prefs_store.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

/// The layers markings are on: renaming, hiding, showing and deleting them,
/// as the reader's Layers list does. A layer is one score's own or on every
/// score, and a change to one of those shows on all of them.
abstract final class LayerTools {
  static final all = [
    McpTool(
      name: 'update_layer',
      title: 'Update marking layer',
      description:
          'Renames a layer of markings, or hides or shows it. Give only '
          'what changes. list_markings without page lists the layers; one '
          'that is on every score changes on all of them. Renaming needs a '
          'recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'layer_id': Schema.integer('From list_markings'),
        'name': Schema.string('New name'),
        'visible': {
          'type': 'boolean',
          'description': 'false hides its markings, true shows them',
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'layer_id'],
      destructive: true,
      run: _update,
    ),
    McpTool(
      name: 'delete_layer',
      title: 'Delete marking layer',
      description:
          'Deletes a layer with all the markings on it. One that is on '
          'every score goes from all of them: say so and ask the user '
          'first, then set every_score. To only put markings out of sight, '
          'hide the layer with update_layer. A score keeps at least one '
          'layer. Needs a recent backup: see get_backup_status.',
      properties: {
        'score_id': Schema.scoreId,
        'layer_id': Schema.integer('From list_markings'),
        'every_score': {
          'type': 'boolean',
          'description':
              'true once the user has agreed to delete a layer that is on '
              'every score',
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['score_id', 'layer_id'],
      destructive: true,
      run: _delete,
    ),
  ];

  /// The layers of [ink], as list_markings gives them.
  static List<Map<String, Object?>> describe(ScoreInk ink) => [
    for (final l in ink.layers)
      {
        'layer_id': l.id,
        'name': l.name,
        'on': ink.owns(l) ? 'this score' : 'every score',
        if (!l.visible) 'hidden': true,
      },
  ];

  static AnnotationLayer _layer(Map<String, Object?> args, ScoreInk ink) {
    final id = args.integer('layer_id');
    if (id == null) throw ToolError('layer_id is required');
    return ink.layerById(id) ??
        (throw ToolError(
          'This score has no layer with id $id. Use list_markings.',
        ));
  }

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final s = args.score('score_id');
    final ink = ScoreInk.of(s.id);
    final l = _layer(args, ink);
    final name = args.text('name')?.trim();
    final visible = args['visible'];
    if (visible != null && visible is! bool) {
      throw ToolError('visible must be true or false');
    }
    if (name == null && visible == null) {
      throw ToolError('Give a name, or visible');
    }
    if (name != null) {
      if (name.isEmpty) throw ToolError('name can\'t be empty');
      if (name.length > 60) throw ToolError('name is too long');
      // Markings are put on a layer by its name.
      if (ink.layers.any((o) => o != l && sameValue(o.name, name))) {
        throw ToolError('This score already has a layer called "$name"');
      }
      BackupTools.guard(args, by);
      l.name = name;
    }
    if (visible is bool) l.visible = visible;
    if (ink.owns(l)) ink.saveLayers();
    return _done(s, ink, by);
  }

  static Map<String, Object?> _delete(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final s = args.score('score_id');
    final ink = ScoreInk.of(s.id);
    final l = _layer(args, ink);
    if (ink.layers.length < 2) {
      throw ToolError(
        'It\'s the only layer, and a score keeps at least one. Hide it with '
        'update_layer, or remove its markings with remove_markings.',
      );
    }
    if (!ink.owns(l) && !args.flag('every_score')) {
      throw ToolError(
        'Nothing was deleted. "${l.name}" is on every score, so deleting it '
        'removes its markings from all of them. Ask the user, and if they '
        'agree repeat this call with every_score: true.',
      );
    }
    BackupTools.guard(args, by);
    ink.deleteLayer(l);
    return {'deleted': l.name, ..._done(s, ink, by)};
  }

  /// Saves the layers on every score, redraws the pages and tells the user.
  static Map<String, Object?> _done(Score s, ScoreInk ink, AiAssistant by) {
    PrefsStore.save();
    // The layer may be on every score.
    ScoreInk.touchAll();
    AnnotationSession.inkEditedElsewhere(s.id);
    AnnotationSession.layersChanged();
    AiStore.shared.report(by, AiActivityKind.markingsChanged, name: s.title);
    return {'score_id': s.id, 'layers': describe(ink)};
  }
}
