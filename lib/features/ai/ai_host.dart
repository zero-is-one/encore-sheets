import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/settings/app_prefs.dart';
import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_server.dart';

/// Wraps the app (in `MaterialApp.builder`): runs the assistant server
/// only while the app is in the foreground, stops it when Restrictions
/// lock connections, and shows a short note when an assistant changes
/// something.
class AiHost extends StatefulWidget {
  const AiHost({required this.child, super.key});

  final Widget child;

  @override
  State<AiHost> createState() => _AiHostState();
}

class _AiHostState extends State<AiHost> {
  late final _lifecycle = AppLifecycleListener(
    onPause: () => unawaited(AiServer.shared.pause()),
    onResume: () => unawaited(AiServer.shared.resume()),
  );
  AiActivity? _shown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    AiStore.shared.activity.addListener(_arrived);
    Restrictions.shared.addListener(_restrictions);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer?.cancel();
    AiStore.shared.activity.removeListener(_arrived);
    Restrictions.shared.removeListener(_restrictions);
    super.dispose();
  }

  void _restrictions() {
    if (AiServer.locked && AiServer.shared.running) {
      unawaited(AiServer.shared.stop());
    }
  }

  static String _text(AppLocalizations l10n, AiActivity a) => switch (a.kind) {
    AiActivityKind.setlistMade => l10n.aiMadeSetlist(a.assistant, a.name),
    AiActivityKind.setlistChanged => l10n.aiChangedSetlist(a.assistant, a.name),
    AiActivityKind.scoresChanged => l10n.aiChangedScores(a.assistant, a.count),
    AiActivityKind.setlistTrashed => l10n.aiTrashedSetlist(a.assistant, a.name),
    AiActivityKind.setlistRestored => l10n.aiRestoredSetlist(
      a.assistant,
      a.name,
    ),
    AiActivityKind.categoriesChanged => l10n.aiChangedCategories(a.assistant),
    AiActivityKind.backupMade => l10n.aiMadeBackup(a.assistant),
    AiActivityKind.bookmarksChanged => l10n.aiChangedBookmarks(
      a.assistant,
      a.name,
    ),
    AiActivityKind.scoresTrashed => l10n.aiTrashedScores(a.assistant, a.count),
    AiActivityKind.scoresRestored => l10n.aiRestoredScores(
      a.assistant,
      a.count,
    ),
    AiActivityKind.practiceLogged => l10n.aiLoggedPractice(a.assistant),
    AiActivityKind.goalsChanged => l10n.aiChangedGoals(a.assistant),
    AiActivityKind.practiceSettingsChanged => l10n.aiChangedPracticeSettings(
      a.assistant,
      a.count,
    ),
    AiActivityKind.practiceLogChanged => l10n.aiChangedPracticeLog(a.assistant),
    AiActivityKind.practiceLoggingOn => l10n.aiTurnedOnPracticeLog(a.assistant),
    AiActivityKind.markingsChanged => l10n.aiChangedMarkings(
      a.assistant,
      a.name,
    ),
    AiActivityKind.pagesChanged => l10n.aiChangedPages(a.assistant, a.name),
    AiActivityKind.librariesChanged => l10n.aiChangedLibraries(a.assistant),
  };

  void _arrived() {
    final p = AiStore.shared.activity.value;
    if (p == null || !mounted) return;
    _timer?.cancel();
    setState(() => _shown = p);
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _shown = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _shown;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (p != null)
          Positioned(
            left: 24,
            right: 24,
            bottom: 96 + MediaQuery.paddingOf(context).bottom,
            child: IgnorePointer(
              child: Material(
                type: MaterialType.transparency,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: EncoreColors.ink.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: EncoreColors.border),
                    ),
                    child: Text(
                      _text(context.l10n, p),
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
