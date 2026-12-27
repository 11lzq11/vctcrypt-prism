/// VCTCrypt - Settings Screen
/// Language, Theme, Security, Usage Statistics, Other
///
/// v2.0.0: the old inline "About" card was replaced by the "Other"
/// section - About / Donate / Policies & Terms / Changelog each open
/// a dedicated screen.

import 'package:flutter/widgets.dart';

import '../i18n/strings.dart';
import '../main.dart';
import '../ui/vct_ui.dart';
import '../utils/usage_stats.dart';
import '../utils/update_checker.dart';
import '../widgets/onboarding.dart';
import 'about_screen.dart';
import 'changelog_screen.dart';
import 'donate_screen.dart';
import 'hash_screen.dart';
import 'help_screen.dart';
import 'policy_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppStrings strings;

  const SettingsScreen({super.key, required this.strings});

  @override
  Widget build(BuildContext context) {
    final appState = VCTCryptApp.of(context);
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + context.bottomInset),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Language ----
              _SectionHeader(
                icon: VctGlyphs.language,
                title: strings.languageSection,
              ),
              const SizedBox(height: 12),
              // v2.2.5: vertical list - every language name reads in
              // full horizontally, no cramped pill row.
              generateGroup([
                for (final lang in AppLanguage.values)
                  DecorationListItem(
                    title: Text(lang.displayName),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          lang.code.toUpperCase(),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Checkbox(
                          value: appState.lang == lang,
                          isCircle: true,
                          onChanged: (_) => appState.changeLanguage(lang),
                        ),
                      ],
                    ),
                    onPressed: () => appState.changeLanguage(lang),
                  ),
              ]),
              const SizedBox(height: 32),

              // ---- Theme ----
              _SectionHeader(
                icon: VctGlyphs.palette_outlined,
                title: strings.themeSection,
              ),
              const SizedBox(height: 12),
              SegmentedControl<int>(
                segments: [
                  (0, strings.themeLight),
                  (1, strings.themeDark),
                  (2, strings.themeSystem),
                ],
                value: appState.themeIndex,
                onChanged: appState.changeTheme,
              ),
              const SizedBox(height: 16),
              // Liquid-glass strength: off / frosted / liquid.
              VctGlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(
                          VctGlyphs.auto_mode,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.glassLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.glassHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedControl<int>(
                      segments: [
                        (0, strings.glassOff),
                        (1, strings.glassFrosted),
                        (2, strings.glassLiquid),
                      ],
                      value: appState.glassIndex,
                      onChanged: appState.setGlassIndex,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // v1.3.0: accent (seed) color picker
              VctGlassCard(
                liquid: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(
                          VctGlyphs.colorize,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.accentColorLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.accentColorHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in _kSeedColors)
                          _SeedSwatch(
                            color: c,
                            selected:
                                (appState.seedColor ?? _defaultSeed).value ==
                                    c.value,
                            onTap: (_) => appState.setSeedColor(c),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // ---- Security / Auto-lock (v1.1.0) ----
              _SectionHeader(
                icon: VctGlyphs.security,
                title: strings.securitySection,
              ),
              const SizedBox(height: 12),
              VctGlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(
                          VctGlyphs.timer_outlined,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.autoLockLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.autoLockHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final minutes in const [-1, 1, 5, 10, 30])
                          Chip(
                            label: minutes < 0
                                ? strings.autoLockOff
                                : strings.autoLockMinutes(minutes),
                            selected: appState.autoLockMinutes == minutes,
                            onPressed: () =>
                                appState.setAutoLockMinutes(minutes),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // ---- Usage statistics (v1.2.0) ----
              _SectionHeader(
                icon: VctGlyphs.bar_chart,
                title: strings.statsSection,
              ),
              const SizedBox(height: 12),
              _StatsCard(strings: strings),
              const SizedBox(height: 32),

              // ---- Personalization (v1.3.0) ----
              _SectionHeader(
                icon: VctGlyphs.tune,
                title: strings.behaviorSection,
              ),
              const SizedBox(height: 12),
              VctGlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(
                          VctGlyphs.start,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.startPageLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.startPageHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // v1.6.0: five tabs, including Keys.
                        for (final (i, label) in <(int, String)>[
                          (0, strings.navEncrypt),
                          (1, strings.navDecrypt),
                          (2, strings.navKeys),
                          (3, strings.navNotes),
                          (4, strings.navSettings),
                        ])
                          Chip(
                            label: label,
                            selected: appState.startTab == i,
                            onPressed: () => appState.setStartTab(i),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              VctGlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GlyphIcon(
                          VctGlyphs.content_paste,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.clipboardClearLabel,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.clipboardClearHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final seconds in const [-1, 15, 30, 60])
                          Chip(
                            label: seconds < 0
                                ? strings.autoLockOff
                                : strings.clipSeconds(seconds),
                            selected:
                                appState.clipboardClearSeconds == seconds,
                            onPressed: () =>
                                appState.setClipboardClearSeconds(seconds),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // ---- Guide & help (v1.3.0) ----
              _SectionHeader(
                icon: VctGlyphs.school,
                title: strings.guideSection,
              ),
              const SizedBox(height: 12),
              generateGroup([
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.replay,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.showOnboardingBtn),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => showOnboarding(context),
                ),
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.menu_book_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.helpTitle),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => pushVctPage(context, const HelpScreen()),
                ),
              ]),
              const SizedBox(height: 32),

              // ---- Other (v2.0.0: About / Donate / Policies / Changelog) ----
              _SectionHeader(
                icon: VctGlyphs.more_horiz,
                title: strings.otherSection,
              ),
              const SizedBox(height: 12),
              generateGroup([
                // 0. Checksum / Hash (v2.3.0)
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.fingerprint,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.hashEntry),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => pushVctPage(context, const HashScreen()),
                ),
                // 1. About
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.info_outline,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.aboutEntry),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => pushVctPage(context, const AboutScreen()),
                ),
                // 2. Donate
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.favorite_outline,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.donateEntry),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => pushVctPage(context, const DonateScreen()),
                ),
                // 3. Policies & terms
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.policy_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.policyEntry),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () => pushVctPage(context, const PolicyScreen()),
                ),
                // 4. Changelog
                DecorationListItem(
                  leading: GlyphIcon(
                    VctGlyphs.history,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(strings.changelogEntry),
                  trailing: const GlyphIcon(VctGlyphs.chevron_right),
                  onPressed: () =>
                      pushVctPage(context, const ChangelogScreen()),
                ),
                // 5. In-app update check (v2.7.6)
                _UpdateTile(strings: strings),
              ]),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final Glyph icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        GlyphIcon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// v1.3.0: selectable accent (seed) colors.
const Color _defaultSeed = Color(0xFF4A148C);
const List<Color> _kSeedColors = [
  Color(0xFF4A148C), // deep purple (default)
  Color(0xFF1A237E), // indigo
  Color(0xFF01579B), // blue
  Color(0xFF00695C), // teal
  Color(0xFF1B5E20), // green
  Color(0xFFE65100), // orange
  Color(0xFF8D6E63), // brown
  Color(0xFFAD1457), // pink
];

/// v1.3.0: one circular color swatch in the accent color picker.
class _SeedSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final ValueChanged<Color> onTap;

  const _SeedSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressRegion(
      onTap: () => onTap(color),
      shape: AppShape.circle,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
        child: selected
            ? const Center(
                child: GlyphIcon(
                  VctGlyphs.check,
                  color: Color(0xFFFFFFFF),
                  size: 20,
                ),
              )
            : null,
      ),
    );
  }
}

/// v2.7.6: explicit, user-initiated update check. Nothing runs in the
/// background; the only network call is a single GET to the public
/// GitHub Releases API (see update_checker.dart).
class _UpdateTile extends StatefulWidget {
  final AppStrings strings;

  const _UpdateTile({required this.strings});

  @override
  State<_UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends State<_UpdateTile> {
  bool _busy = false;

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    final s = widget.strings;
    try {
      final info = await UpdateChecker.check(s.appVersion);
      if (!mounted) return;
      if (info == null) {
        _info(s.updateUpToDate);
        return;
      }
      // 0 = later, 1 = GitHub / releases page, 2 = gh.dpik.top mirror.
      // AB-01: only offer the third-party mirror when we can also show a
      // SHA-256 to verify against — never send users to a mirror blind.
      final hasMirror =
          info.mirrorUrl != null && (info.sha256 ?? '').isNotEmpty;
      final choice = await showVctDialog<int>(
        context,
        builder: (ctx) => AlertDialog(
          title: s.updateAvailableTitle,
          trailing: const GlyphIcon(VctGlyphs.system_update),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.updateAvailableBody(info.tag, s.appVersion)),
                if (info.body.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    info.body,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
                if ((info.sha256 ?? '').isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    s.updateSha256Label,
                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  SelectableText(
                    info.sha256!,
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                  ),
                ],
                if (hasMirror) ...[
                  const SizedBox(height: 12),
                  Text(
                    s.updateMirrorHint,
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(0),
              child: Text(s.updateLater),
            ),
            if (hasMirror)
              TextButton.icon(
                onPressed: () => Navigator.of(ctx).pop(2),
                icon: const GlyphIcon(VctGlyphs.cloud_download_outlined),
                label: Text(s.updateMirror),
              ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(1),
              icon: const GlyphIcon(VctGlyphs.download_outlined),
              label: Text(s.updateDownload),
            ),
          ],
        ),
      );
      if (choice == 1) {
        await UpdateChecker.open(info.assetUrl ?? info.pageUrl);
      } else if (choice == 2 && info.mirrorUrl != null) {
        await UpdateChecker.open(info.mirrorUrl!);
      }
    } on UpdateCheckException catch (e) {
      if (!mounted) return;
      switch (e.failure) {
        case UpdateFailure.network:
          _info(s.updateFailNetwork);
          break;
        case UpdateFailure.http:
          _info(s.updateFailHttp);
          break;
        case UpdateFailure.parse:
        case UpdateFailure.tooLarge:
        case UpdateFailure.invalidResponse:
          _info(s.updateFailParse);
          break;
      }
    } catch (_) {
      if (mounted) _info(s.updateFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _info(String msg) {
    showVctBanner(context, msg, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final theme = Theme.of(context);
    return DecorationListItem(
      leading: GlyphIcon(
        VctGlyphs.system_update_alt,
        color: theme.colorScheme.primary,
      ),
      title: Text(s.updateEntry),
      subtitle: Text(s.updatePrivacy),
      trailing: _busy
          ? const ActivityIndicator(size: 20)
          : const GlyphIcon(VctGlyphs.refresh),
      onPressed: _busy ? null : _check,
    );
  }
}

/// v1.2.0: local usage statistics card. Loads counters from
/// SharedPreferences and renders them with a reset action.
class _StatsCard extends StatefulWidget {
  final AppStrings strings;

  const _StatsCard({required this.strings});

  @override
  State<_StatsCard> createState() => _StatsCardState();
}

class _StatsCardState extends State<_StatsCard> {
  UsageStats? _stats;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final stats = await UsageStats.load();
    if (mounted) setState(() => _stats = stats);
  }

  Future<void> _confirmReset() async {
    final strings = widget.strings;
    final confirmed = await showVctDialog<bool>(
      context,
      builder: (ctx) => AlertDialog(
        title: strings.statsResetConfirmTitle,
        destructive: true,
        child: Text(strings.statsResetConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.statsReset),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await UsageStats.reset();
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = widget.strings;
    final stats = _stats;

    return VctGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stats == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: ActivityIndicator()),
            )
          else if (stats.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                strings.statsEmpty,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else ...[
            _StatRow(
              icon: VctGlyphs.lock,
              label: strings.statsEncrypted,
              value: '${stats.filesEncrypted}',
            ),
            _StatRow(
              icon: VctGlyphs.lock_open,
              label: strings.statsDecrypted,
              value: '${stats.filesDecrypted}',
            ),
            _StatRow(
              icon: VctGlyphs.cloud_upload_outlined,
              label: strings.statsDataEnc,
              value:
                  UsageStats.formatBytes(stats.bytesEncrypted, strings.bytes),
            ),
            _StatRow(
              icon: VctGlyphs.cloud_download_outlined,
              label: strings.statsDataDec,
              value:
                  UsageStats.formatBytes(stats.bytesDecrypted, strings.bytes),
            ),
            // v2.5.0 (H3) hid the decoy / duress / shred counters because
            // showing them handed an observer exactly the fact deniability
            // is supposed to hide. v2.7.1 (audit N-01) removed the counters
            // themselves - they were write-only, and on the web they lived
            // in readable localStorage.
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _confirmReset,
                icon: const GlyphIcon(VctGlyphs.restart_alt, size: 18),
                label: Text(strings.statsReset),
              ),
            ),
          ],
          const Divider(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlyphIcon(
                VctGlyphs.privacy_tip_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.statsPrivacyNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One label/value row inside the statistics card.
class _StatRow extends StatelessWidget {
  final Glyph icon;
  final String label;
  final String value;
  final bool highlight;

  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = highlight ? theme.colorScheme.error : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          GlyphIcon(
            icon,
            size: 18,
            color: color ?? theme.colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
