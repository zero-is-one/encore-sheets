import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/pages/settings_controls.dart';
import '../face_gesture.dart';
import '../face_turner.dart';
import 'face_camera_box.dart';
import 'face_camera_options.dart';
import 'face_gesture_detail.dart';
import 'face_gesture_list.dart';
import 'face_status_banner.dart';

enum _Tab { gestures, camera }

/// Tools › Face gestures: the on/off switch, a banner while they're off
/// (or can't run), and two tabs. Gestures lists all eleven with what each
/// does beside a live camera view, and edits the selected one; Camera
/// holds the camera options. While open the camera runs whenever face
/// gestures are on, and gestures are shown, never run.
class FaceGesturesPanel extends StatefulWidget {
  const FaceGesturesPanel({required this.onClose, this.turner, super.key});

  final VoidCallback onClose;

  /// The turner to show (tests pass their own); [FaceTurner.shared] if null.
  final FaceTurner? turner;

  @override
  State<FaceGesturesPanel> createState() => _FaceGesturesPanelState();
}

class _FaceGesturesPanelState extends State<FaceGesturesPanel> {
  // Kept so the same turner is detached even if `shared` is swapped.
  late final FaceTurner _turner = widget.turner ?? FaceTurner.shared;
  _Tab _tab = _Tab.gestures;
  FaceGesture _selected = FaceGesture.turnRight;

  /// Wide enough for the list and the selected gesture side by side.
  static const _twoPaneWidth = 720.0;

  @override
  void initState() {
    super.initState();
    _turner.attachPanel();
  }

  @override
  void dispose() {
    _turner.detachPanel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(color: Color(0x66000000)),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, c) => FrostedPanel(
                width: c.maxWidth.clamp(0, 960),
                radius: 24,
                padding: EdgeInsets.zero,
                child: SizedBox(
                  height: c.maxHeight.clamp(0, 720),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([_turner, _turner.settings]),
                    builder: (context, _) =>
                        _content(c.maxWidth >= _twoPaneWidth),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(bool wide) {
    final banner = FaceStatusBanner.forTurner(context, _turner);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        ?banner,
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: ChoiceChips<_Tab>(
            options: _Tab.values,
            selected: _tab,
            label: (t) => switch (t) {
              _Tab.gestures => context.l10n.faceTabGestures,
              _Tab.camera => context.l10n.faceTabCamera,
            },
            onSelect: (t) => setState(() => _tab = t),
          ),
        ),
        Container(height: 1, color: EncoreColors.white(0.06)),
        Expanded(
          child: switch (_tab) {
            _Tab.camera => FaceCameraOptions(settings: _turner.settings),
            _Tab.gestures when wide => _twoPanes(),
            _Tab.gestures => _onePane(),
          },
        ),
      ],
    );
  }

  Widget _header() {
    final l10n = context.l10n;
    final s = _turner.settings;
    final count = s.actionCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              l10n.settingsFaceGestures,
              style: EncoreText.serif(size: 20),
            ),
          ),
          if (s.on)
            Text(
              count == 0 ? l10n.faceNoneSet : l10n.faceCountSet(count),
              style: EncoreText.sans(
                size: 12.5,
                color: EncoreColors.white(0.45),
              ),
            ),
          if (_turner.supported) ...[
            Text(
              s.on ? l10n.commonOn : l10n.commonOff,
              style: EncoreText.sans(
                size: 13,
                weight: FontWeight.w600,
                color: s.on ? EncoreColors.emerald : EncoreColors.white(0.5),
              ),
            ),
            Semantics(
              label: l10n.settingsFaceGestures,
              toggled: s.on,
              child: EncoreSwitch(
                value: s.on,
                onTap: s.on ? _turner.disable : _turner.enable,
              ),
            ),
          ],
          RoundIconButton(
            icon: TablerIcons.x,
            size: 36,
            iconSize: 14,
            background: EncoreColors.white(0.08),
            onTap: widget.onClose,
          ),
        ],
      ),
    );
  }

  /// Gestures can be looked through while off, but not edited.
  bool get _editable => _turner.settings.on;

  Widget _list({FaceGesture? expanded}) => FaceGestureList(
    settings: _turner.settings,
    selected: _editable ? _selected : null,
    enabled: _editable,
    onSelect: (g) => setState(() => _selected = g),
    expandedChild: expanded == null ? null : _detail(),
  );

  Widget _detail() => _editable
      ? FaceGestureDetail(gesture: _selected, turner: _turner)
      : const _TurnOnFirst();

  Widget _twoPanes() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: FaceCameraBox(turner: _turner),
            ),
            if (_turner.settings.on && !_turner.settings.anyAction)
              const _NeedsActionHint(),
            Expanded(child: SingleChildScrollView(child: _list())),
          ],
        ),
      ),
      Container(width: 1, color: EncoreColors.white(0.06)),
      Expanded(child: SingleChildScrollView(child: _detail())),
    ],
  );

  /// Narrow (portrait phones, small windows): one column, the selected
  /// gesture opening under its row.
  Widget _onePane() => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: FaceCameraBox(turner: _turner),
        ),
        if (_turner.settings.on && !_turner.settings.anyAction)
          const _NeedsActionHint(),
        if (_editable) _list(expanded: _selected) else ...[
          _list(),
          const _TurnOnFirst(),
        ],
      ],
    ),
  );
}

/// Under the camera while face gestures are on but nothing has an action.
class _NeedsActionHint extends StatelessWidget {
  const _NeedsActionHint();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: AppIcon(
            TablerIcons.info_circle,
            size: 14,
            color: EncoreColors.amber,
          ),
        ),
        Expanded(
          child: Text(
            context.l10n.faceNeedsAction,
            style: EncoreText.sans(size: 12.5, color: EncoreColors.amber),
          ),
        ),
      ],
    ),
  );
}

/// Where the selected gesture's settings go while face gestures are off.
class _TurnOnFirst extends StatelessWidget {
  const _TurnOnFirst();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
    child: Column(
      spacing: 10,
      children: [
        AppIcon(TablerIcons.face_id, size: 32, color: EncoreColors.white(0.3)),
        Text(
          context.l10n.faceTurnOnToSetUp,
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: 14, color: EncoreColors.white(0.45)),
        ),
      ],
    ),
  );
}
