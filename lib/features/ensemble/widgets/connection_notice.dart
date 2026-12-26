import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../ensemble_session.dart';

/// Over the score while the leader can't be reached: "Reconnecting…", then
/// for a few seconds that the player turns pages by hand, then only the
/// short form again. While performing ([quiet]), only a small icon.
///
/// It takes no taps: the page under it turns as anywhere else.
class ConnectionNotice extends StatefulWidget {
  const ConnectionNotice({required this.quiet, this.session, super.key});

  final bool quiet;

  /// The session to show (tests); the app's own otherwise.
  final Ensemble? session;

  /// How long "Lost the leader" shows in full.
  static const showFor = Duration(seconds: 12);

  @override
  State<ConnectionNotice> createState() => _ConnectionNoticeState();
}

class _ConnectionNoticeState extends State<ConnectionNotice> {
  Ensemble get _e => widget.session ?? Ensemble.shared;
  Timer? _shorten;

  /// "Lost the leader" has been shown in full.
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _e.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _e.removeListener(_changed);
    _shorten?.cancel();
    super.dispose();
  }

  void _changed() {
    if (_e.away && _e.connection == EnsembleConnection.lost) {
      _shorten ??= Timer(ConnectionNotice.showFor, () {
        if (mounted) setState(() => _told = true);
      });
    } else {
      _shorten?.cancel();
      _shorten = null;
      _told = false;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_e.away) return const SizedBox.shrink();
    final l10n = context.l10n;
    final lost = _e.connection == EnsembleConnection.lost;
    final icon = lost ? TablerIcons.wifi_off : TablerIcons.refresh;
    final short = lost ? l10n.ensembleLostTitle : l10n.ensembleReconnecting;
    return IgnorePointer(
      child: Semantics(
        container: true,
        liveRegion: true,
        label: short,
        excludeSemantics: widget.quiet,
        child: widget.quiet
            ? Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: EncoreColors.ink.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: AppIcon(icon, size: 15, color: EncoreColors.attention),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.ink.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      AppIcon(icon, size: 16, color: EncoreColors.attention),
                      Flexible(
                        child: lost && !_told
                            ? _lost(l10n)
                            : Text(
                                short,
                                style: EncoreText.sans(
                                  size: TextSize.callout,
                                  weight: FontWeight.w500,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _lost(AppLocalizations l10n) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        l10n.ensembleLostTitle,
        style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
      ),
      Text(
        l10n.ensembleLostBody,
        style: EncoreText.sans(
          size: TextSize.callout,
          color: EncoreColors.textSecondary,
        ),
      ),
    ],
  );
}
