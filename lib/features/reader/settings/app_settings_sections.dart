part of 'app_settings_card.dart';

/// The Settings card's sections and their rows.
extension _Sections on _AppSettingsCardState {
  List<SettingsSection> _sections() {
    final l10n = context.l10n;
    SettingsSection section(
      SettingsCategory c, {
      List<Widget> rows = const [],
      String? note,
      Widget? body,
    }) => SettingsSection(
      icon: c.icon,
      title: c.title(l10n),
      rows: rows,
      note: note,
      body: body,
    );
    // Every entry of [c], in order.
    List<Widget> entries(SettingsCategory c) => [
      for (final e in SettingEntry.values)
        if (e.category == c) _entry(e),
    ];
    final sections = [
      for (final c in SettingsCategory.values)
        switch (c) {
          SettingsCategory.general => section(
            c,
            rows: [...entries(c), ..._resetRows()],
          ),
          SettingsCategory.presets => section(
            c,
            note: l10n.settingsPresetsNote,
            rows: _presetRows(),
          ),
          SettingsCategory.accessibility => section(
            c,
            body: const AccessibilityPage(),
          ),
          SettingsCategory.restrictions => section(
            c,
            body: const RestrictionsPage(),
          ),
          SettingsCategory.storage => section(c, body: const StoragePage()),
          SettingsCategory.support => section(
            c,
            body: SupportPage(onGestures: widget.onGestures),
          ),
          _ => section(c, rows: entries(c)),
        },
    ];
    return sections;
  }

  /// Each saved preset, then Save current as.
  List<Widget> _presetRows() {
    final l10n = context.l10n;
    return [
      for (final p in Profiles.shared.items)
        _row(
          Profiles.shared.active == p
              ? TablerIcons.circle_check
              : TablerIcons.stack_2,
          p.nameIn,
          value: Profiles.shared.active == p ? l10n.settingsPresetActive : null,
          page: ProfilePage(profile: p, onDone: _closePage),
        ),
      _row(
        TablerIcons.plus,
        (l10n) => l10n.settingsSaveCurrentAs,
        page: ProfilePage(onDone: _closePage),
      ),
    ];
  }

  /// Reset, at the end of General: asks first.
  List<Widget> _resetRows() {
    final l10n = context.l10n;
    return [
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
    ];
  }
}
