part of 'app_settings_card.dart';

/// The Settings card's sections and their rows.
extension _Sections on _AppSettingsCardState {
  List<SettingsSection> _sections() {
    final l10n = context.l10n;
    final turners = PageTurnersPage(
      onMidi: () => _push('MIDI', const MidiPage()),
    );
    final g = _g;
    return [
      SettingsSection(
        icon: TablerIcons.adjustments,
        title: l10n.settingsSectionGeneral,
        rows: [
          _toggle(
            TablerIcons.lock,
            l10n.settingsAutoLock,
            (g) => g.autoLock,
            (g, on) => g.autoLock = on,
          ),
          _row(
            TablerIcons.language,
            l10n.settingsLanguage,
            value: languageLabel(context, appLanguage.value),
            page: const LanguagePage(),
          ),
          _row(
            TablerIcons.search,
            l10n.settingsSearch,
            page: const SearchSettingsPage(),
          ),
          _row(TablerIcons.devices, l10n.settingsDevices, page: turners),
          _row(TablerIcons.plug_connected, 'MIDI', page: const MidiPage()),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.arrows_left_right,
        title: l10n.settingsSectionPageTurning,
        rows: [
          _row(
            TablerIcons.hand_finger,
            l10n.settingsGestures,
            page: GesturesPage(onShowGuide: widget.onShowGuide),
          ),
          _row(TablerIcons.command, l10n.settingsPageTurners, page: turners),
          _row(
            TablerIcons.face_id,
            l10n.settingsFaceGestures,
            value: FaceTurns.shared.on ? l10n.commonOn : l10n.commonOff,
            page: const FaceGesturesPage(),
          ),
          _choice(
            TablerIcons.files,
            l10n.settingsPageTransitions,
            PageTransition.values,
            g.transition,
            (v) => v.label(l10n),
            (v) => g.transition = v,
          ),
          _choice(
            TablerIcons.list_details,
            l10n.settingsFlipScores,
            FlipScores.values,
            g.flip,
            (v) => v.label(l10n),
            (v) => g.flip = v,
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.palette,
        title: l10n.settingsSectionDisplay,
        rows: [
          _toggle(
            TablerIcons.app_window,
            l10n.settingsShowStatusBar,
            (g) => g.statusBar,
            (g, on) => g.statusBar = on,
          ),
          _pref(
            TablerIcons.dots,
            l10n.settingsAlwaysShowSeek,
            (p) => p.alwaysShowSeek,
            (p, on) => p.alwaysShowSeek = on,
          ),
          _pref(
            TablerIcons.eye_off,
            l10n.settingsAutoHideControls,
            (p) => p.autoHide,
            (p, on) => p.autoHide = on,
          ),
          // The Display card offers Page, Width and Auto; Height and
          // Stretch are here too.
          _choice(
            TablerIcons.arrows_maximize,
            l10n.settingsPageFit,
            FitMode.values,
            DisplayOptions.shared.fit,
            (v) => v.label(l10n),
            (v) => DisplayOptions.shared.fit = v,
          ),
          _choice(
            TablerIcons.layout_align_middle,
            l10n.settingsPageAlign,
            PageAlign.values,
            g.align,
            (v) => v.label(l10n),
            (v) => g.align = v,
          ),
          _toggle(
            TablerIcons.zoom_out,
            l10n.settingsZoomOut,
            (g) => g.zoomOut,
            (g, on) => g.zoomOut = on,
          ),
          _row(
            TablerIcons.palette,
            l10n.settingsTheme,
            value: stageName(l10n, g.stage),
            page: const ThemePage(),
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.brush,
        title: l10n.settingsSectionAnnotation,
        rows: [
          _toggle(
            TablerIcons.zoom,
            l10n.settingsExitTwoUp,
            (g) => g.exitTwoUpToAnnotate,
            (g, on) => g.exitTwoUpToAnnotate = on,
          ),
          _row(
            TablerIcons.ballpen,
            l10n.settingsStylus,
            page: const StylusPage(),
          ),
          _row(
            TablerIcons.tools,
            l10n.settingsAnnotationTools,
            page: const AnnotationToolsPage(),
          ),
          _choice(
            TablerIcons.signature,
            l10n.settingsVariableWidth,
            VariableWidth.values,
            g.variableWidth,
            (v) => v.label(l10n),
            (v) => g.variableWidth = v,
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.stack_2,
        title: l10n.settingsSectionPresets,
        note: l10n.settingsPresetsNote,
        rows: [
          for (final p in Profiles.shared.items)
            _row(
              Profiles.shared.active == p
                  ? TablerIcons.circle_check
                  : TablerIcons.stack_2,
              p.name,
              value: Profiles.shared.active == p
                  ? l10n.settingsPresetActive
                  : null,
              page: ProfilePage(profile: p, onDone: _closePage),
            ),
          _row(
            TablerIcons.plus,
            l10n.settingsSaveCurrentAs,
            page: ProfilePage(onDone: _closePage),
          ),
        ],
      ),
      SettingsSection(
        icon: TablerIcons.dots,
        title: l10n.settingsSectionMore,
        rows: [
          _row(
            TablerIcons.accessible,
            l10n.settingsAccessibility,
            page: const AccessibilityPage(),
          ),
          _row(
            TablerIcons.square,
            l10n.settingsAppIcon,
            value: AppIconSwitcher.instance.supported
                ? g.appIcon.label(l10n)
                : null,
            page: const AppIconPage(),
          ),
          _row(
            TablerIcons.adjustments_cog,
            l10n.settingsAdvanced,
            page: AdvancedPage(
              onAiConnections: () =>
                  _push(l10n.settingsAiConnections, const AiConnectionsPage()),
            ),
          ),
          _row(
            TablerIcons.shield_lock,
            l10n.settingsRestrictions,
            value: Restrictions.shared.any ? l10n.commonOn : l10n.commonOff,
            page: const RestrictionsPage(),
          ),
          if (_confirmReset)
            InlineConfirm(
              message: l10n.settingsResetConfirm,
              confirmLabel: l10n.commonReset,
              destructive: true,
              onCancel: () => _set(() => _confirmReset = false),
              onConfirm: _reset,
            )
          else
            SettingsRow(
              icon: TablerIcons.circle_x,
              label: l10n.commonReset,
              action: l10n.settingsResetAction,
              onTap: () => _set(() => _confirmReset = true),
            ),
        ],
      ),
    ];
  }
}
