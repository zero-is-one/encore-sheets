import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/settings/app_prefs.dart';
import 'ai_models.dart';
import 'ai_store.dart';
import 'mcp_server.dart';

/// Wraps the app (in `MaterialApp.builder`): runs the assistant server
/// only while the app is in the foreground, stops it when Restrictions
/// lock connections, and shows a short note when a proposal arrives.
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
  SetlistProposal? _shown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    AiStore.shared.arrivals.addListener(_arrived);
    Restrictions.shared.addListener(_restrictions);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer?.cancel();
    AiStore.shared.arrivals.removeListener(_arrived);
    Restrictions.shared.removeListener(_restrictions);
    super.dispose();
  }

  void _restrictions() {
    if (AiServer.locked && AiServer.shared.running) {
      unawaited(AiServer.shared.stop());
    }
  }

  void _arrived() {
    final p = AiStore.shared.arrivals.value;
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
                      border: Border.all(color: EncoreColors.white(0.1)),
                    ),
                    child: Text(
                      '${p.assistant} proposed “${p.name}”. Approve it in '
                      'Settings › Advanced options › AI connections.',
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: 12.5,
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
