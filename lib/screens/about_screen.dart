/// VCTCrypt - About Screen (v2.0.0)
/// Icon, name, version, website, author, license. Opened from the
/// Settings tab's "Other" section.

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';

import '../i18n/strings.dart';
import '../main.dart';
import '../ui/vct_ui.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _copyWebsite(BuildContext context, AppStrings strings) async {
    await Clipboard.setData(const ClipboardData(text: _website));
    if (!context.mounted) return;
    showVctBanner(context, strings.websiteCopied);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = VCTCryptApp.of(context).strings;
    final scheme = theme.colorScheme;

    return VctScaffold(
      title: strings.aboutTitle,
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + context.bottomInset),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                const SizedBox(height: 16),

                // ---- App icon ----
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: GlyphIcon(
                      VctGlyphs.shield,
                      size: 56,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ---- Name + version ----
                Text(
                  strings.appName,
                  style: theme.textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${strings.appVersion} · ${strings.guiVersion}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 28),

                // ---- Facts card ----
                generateGroup([
                  DecorationListItem(
                    leading: GlyphIcon(
                      VctGlyphs.language,
                      color: scheme.primary,
                    ),
                    title: Text(strings.aboutWebsite),
                    subtitle: Text(
                      _website,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    trailing: IconButton(
                      tooltip: strings.copyBtn,
                      icon: const GlyphIcon(VctGlyphs.copy, size: 20),
                      onPressed: () => _copyWebsite(context, strings),
                    ),
                    onPressed: () => _copyWebsite(context, strings),
                  ),
                  DecorationListItem(
                    leading: GlyphIcon(
                      VctGlyphs.person_outline,
                      color: scheme.primary,
                    ),
                    title: Text(strings.aboutAuthor),
                    subtitle: Text(
                      strings.author,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  DecorationListItem(
                    leading: GlyphIcon(
                      VctGlyphs.gavel_outlined,
                      color: scheme.primary,
                    ),
                    title: Text(strings.aboutLicense),
                    subtitle: Text(
                      strings.aboutLicenseValue,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),

                // ---- Algorithm summary ----
                VctGlassCard(
                  liquid: true,
                  tint: scheme.secondaryContainer,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GlyphIcon(
                            VctGlyphs.memory,
                            size: 20,
                            color: scheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            strings.aboutAlgo,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(color: scheme.onSecondaryContainer),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.aboutAlgoValue,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSecondaryContainer),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ---- Local-only note ----
                VctGlassCard(
                  liquid: true,
                  tint: scheme.tertiaryContainer,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlyphIcon(
                        VctGlyphs.security,
                        color: scheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          strings.aboutLocalNote,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onTertiaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _website = 'https://vctcrypt.pages.dev/';
