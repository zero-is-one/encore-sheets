part of 'app_settings_card.dart';

/// The Settings card's sections and their rows.
extension _Sections on _AppSettingsCardState {
  List<SettingsSection> _sections() {
    final turners = PageTurnersPage(
      onMidi: () => _push('MIDI', const MidiPage()),
    );
    final g = _g;
    return [
      SettingsSection(
        icon: TablerIcons.adjustments,
        title: 'General',
        rows: [
          _toggle(
            TablerIcons.lock,
            'Auto-lock',
            (g) => g.autoLock,
            (g, on) => g.autoLock = on,
          ),
          _row(
            TablerIcons.language,
            'Language',
            value: languageLabel(context, appLanguage.value),
            page: const LanguagePage(),
          ),
          _row(TablerIcons.search, 'Search', page: const SearchSettingsPage()),
          _row(TablerIcons.devices, 'Devices', page: turners),
          _row(TablerIcons.plug_connected, 'MIDI', page: const MidiPage()),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.arrows_left_right,
        title: 'Page turning',
        rows: [
          _toggle(
            TablerIcons.binoculars,
            'Up next',
            (g) => g.upNext,
            (g, on) => g.upNext = on,
          ),
          _row(
            TablerIcons.hand_finger,
            'Gestures',
            page: GesturesPage(onShowGuide: widget.onShowGuide),
          ),
          _row(
            TablerIcons.command,
            'Page turners and shortcuts',
            page: turners,
          ),
          _row(
            TablerIcons.face_id,
            'Face gestures',
            value: FaceTurns.shared.on ? 'On' : 'Off',
            page: const FaceGesturesPage(),
          ),
          _choice(
            TablerIcons.files,
            'Page transitions',
            PageTransition.values,
            g.transition,
            (v) => v.label,
            (v) => g.transition = v,
          ),
          _choice(
            TablerIcons.list_details,
            'Flip between scores',
            FlipScores.values,
            g.flip,
            (v) => v.label,
            (v) => g.flip = v,
          ),
          _choice(
            TablerIcons.columns_2,
            'Page advance',
            PageAdvance.values,
            g.advance,
            (v) => v.label,
            (v) => g.advance = v,
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.palette,
        title: 'Display',
        rows: [
          _toggle(
            TablerIcons.app_window,
            'Show status bar',
            (g) => g.statusBar,
            (g, on) => g.statusBar = on,
          ),
          _pref(
            TablerIcons.dots,
            'Always show seek bar',
            (p) => p.alwaysShowSeek,
            (p, on) => p.alwaysShowSeek = on,
          ),
          _pref(
            TablerIcons.eye_off,
            'Auto-hide controls on open',
            (p) => p.autoHide,
            (p, on) => p.autoHide = on,
          ),
          _pref(
            TablerIcons.hash,
            'Show page number on turn',
            (p) => p.pagePill,
            (p, on) => p.pagePill = on,
          ),
          _row(
            TablerIcons.palette,
            'Theme',
            value: EncoreColors.stages[g.stage].name,
            page: const ThemePage(),
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.brush,
        title: 'Annotation',
        rows: [
          _toggle(
            TablerIcons.zoom,
            'Exit two-up mode',
            (g) => g.exitTwoUpToAnnotate,
            (g, on) => g.exitTwoUpToAnnotate = on,
          ),
          _row(TablerIcons.ballpen, 'Stylus', page: const StylusPage()),
          _row(
            TablerIcons.tools,
            'Annotation tools',
            page: const AnnotationToolsPage(),
          ),
          _choice(
            TablerIcons.signature,
            'Variable width',
            VariableWidth.values,
            g.variableWidth,
            (v) => v.label,
            (v) => g.variableWidth = v,
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.stack_2,
        title: 'Setting presets',
        note:
            'Save your current settings under a name, then switch back to '
            'them in one tap.',
        rows: [
          for (final p in Profiles.shared.items)
            _row(
              Profiles.shared.active == p
                  ? TablerIcons.circle_check
                  : TablerIcons.stack_2,
              p.name,
              value: Profiles.shared.active == p ? 'Active' : null,
              page: ProfilePage(profile: p, onDone: _closePage),
            ),
          _row(
            TablerIcons.plus,
            'Save current settings as…',
            page: ProfilePage(onDone: _closePage),
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.dots,
        title: 'More',
        rows: [
          _row(
            TablerIcons.accessible,
            'Accessibility',
            page: const AccessibilityPage(),
          ),
          _row(
            TablerIcons.square,
            'App icon',
            value: AppIconSwitcher.instance.supported ? g.appIcon.label : null,
            page: const AppIconPage(),
          ),
          _row(
            TablerIcons.adjustments_cog,
            'Advanced options',
            page: AdvancedPage(
              onAiConnections: () =>
                  _push('AI connections', const AiConnectionsPage()),
            ),
          ),
          _row(
            TablerIcons.shield_lock,
            'Restrictions',
            value: Restrictions.shared.any ? 'On' : 'Off',
            page: const RestrictionsPage(),
          ),
          if (_confirmReset)
            InlineConfirm(
              message:
                  'Reset every setting to how it was on first run? Scores, '
                  'setlists and markings stay.',
              confirmLabel: 'Reset',
              destructive: true,
              onCancel: () => _set(() => _confirmReset = false),
              onConfirm: _reset,
            )
          else
            SettingsRow(
              icon: TablerIcons.circle_x,
              label: 'Reset',
              action: 'Reset…',
              onTap: () => _set(() => _confirmReset = true),
            ),
        ],
      ),
    ];
  }
}
