/// VCTCrypt - Keys Screen (v1.6.0)
/// Manage ML-KEM-768 recipient key pairs:
///   .vctpub  public key  - others encrypt TO you with it
///   .vctkey  private key - password-wrapped, unlocks those files
///
/// Key files are plain files in the user-visible Documents folder so
/// they can be backed up and shared with any file manager. This screen
/// only lists/generates/moves them - no hidden key store, no network.

import 'dart:math' as math;

import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../crypto/vct_keys.dart' as keys;
import '../i18n/strings.dart';
import '../main.dart';
import '../platform/pick_files.dart';
import '../platform/vfs.dart';
import '../ui/vct_ui.dart';
import '../widgets/password_strength.dart';
import 'help_screen.dart';

class KeysScreen extends StatefulWidget {
  const KeysScreen({super.key});

  @override
  State<KeysScreen> createState() => _KeysScreenState();
}

/// v2.7.2 (audit N-02/N-03): the old single-class check was bypassed by
/// "1234567é" (non-ASCII escape) and by "abcd1234" (two classes, zero
/// real entropy). Strength now comes from the shared estimator, and a
/// weak wrap password needs an explicit second confirmation.
bool _weakWrapPassword(String pw) =>
    pw.runes.length >= 8 && PasswordStrength.estimateBits(pw) < 40;

/// Human-readable offline cracking time at the KDF's honest 10k
/// guesses/s (audit N-01) - not the old, wrong "months".
String _crackTime(AppStrings s, double bits) {
  final hours = math.pow(2, bits) / 10000 / 3600;
  if (hours < 1) {
    return '${(hours * 60).toStringAsFixed(1)} ${s.timeMinutes}';
  }
  if (hours < 48) return '${hours.toStringAsFixed(1)} ${s.timeHours}';
  final days = hours / 24;
  if (days < 365) return '${days.toStringAsFixed(1)} ${s.timeDays}';
  return '${(days / 365).toStringAsFixed(1)} ${s.timeYears}';
}

class _KeysScreenState extends State<KeysScreen> {
  List<_KeyEntry> _entries = [];
  bool _loading = true;
  String? _dir;

  AppStrings get _strings => VCTCryptApp.of(context).strings;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  /// Rescan the Documents folder for .vctpub / .vctkey files.
  Future<void> _reload() async {
    setState(() => _loading = true);
    String dir;
    try {
      dir = await keys.keysDirectory();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final entries = <_KeyEntry>[];
    try {
      for (final path in listKeyFiles(dir)) {
        final ext = p.extension(path).toLowerCase();
        if (ext != '.vctpub' && ext != '.vctkey') continue;
        entries.add(_entryFor(path, ext == '.vctpub'));
      }
    } catch (_) {/* unreadable dir - show empty */}
    entries.sort((a, b) => a.displayName.compareTo(b.displayName));
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _dir = dir;
      _loading = false;
    });
  }

  _KeyEntry _entryFor(String path, bool isPublic) {
    try {
      final bytes = readBytes(path);
      keys.sniffKeyType(bytes); // throws on bad magic/type
      if (isPublic) {
        final pub = keys.VctPublicKey.parse(bytes);
        return _KeyEntry(
          path: path,
          isPublic: true,
          displayName: pub.name,
          fingerprint: pub.fingerprint,
          valid: true,
        );
      }
      // Private: the name is inside the encrypted body; showing the
      // file name is enough (and honest - we cannot read it without
      // the password).
      return _KeyEntry(
        path: path,
        isPublic: false,
        displayName: p.basenameWithoutExtension(path),
        fingerprint: null,
        valid: true,
      );
    } catch (_) {
      return _KeyEntry(
        path: path,
        isPublic: isPublic,
        displayName: p.basename(path),
        fingerprint: null,
        valid: false,
      );
    }
  }

  // ---- Generate ----

  Future<void> _openGenerateDialog() async {
    final strings = _strings;
    final nameCtl = TextEditingController();
    final pwCtl = TextEditingController();
    final pw2Ctl = TextEditingController();
    var obscure = true;
    var working = false;

    // v2.7.5 (audit X-04): the wrap password protects a long-term ML-KEM
    // private key, yet this dialog ignored the auto-lock / panic pulse that
    // the other screens obey. Clear both fields when it fires.
    final lockPulse = VCTCryptApp.of(context).lockPulse;
    StateSetter? dialogSetState;
    var dialogOpen = true;
    void onLock() {
      if (!dialogOpen || !mounted) return;
      pwCtl.clear();
      pw2Ctl.clear();
      dialogSetState?.call(() {});
    }
    lockPulse.addListener(onLock);

    try {
      await showVctDialog<void>(
        context,
        dismissible: !working,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialog) {
            dialogSetState = setDialog;
            return AlertDialog(
              title: strings.genKeyBtn,
              hasFields: true,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtl,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: strings.keyNameLabel,
                        prefixIcon: const GlyphIcon(VctGlyphs.badge_outlined),
                      ),
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(60),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pwCtl,
                      obscureText: obscure,
                      onChanged: (_) => setDialog(() {}),
                      decoration: InputDecoration(
                        hintText: strings.keyPwLabel,
                        prefixIcon: const GlyphIcon(VctGlyphs.lock),
                        suffixIcon: IconButton(
                          icon: GlyphIcon(obscure
                              ? VctGlyphs.visibility_off
                              : VctGlyphs.visibility),
                          onPressed: () =>
                              setDialog(() => obscure = !obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: pw2Ctl,
                      obscureText: true,
                      decoration: InputDecoration(
                        hintText: strings.confirmPasswordLabel,
                        prefixIcon: const GlyphIcon(VctGlyphs.lock),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.keyPwHint,
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    if (_weakWrapPassword(pwCtl.text)) ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GlyphIcon(
                            VctGlyphs.warning_amber_rounded,
                            size: 18,
                            color: Theme.of(ctx).colorScheme.error,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              strings.keyPwWeakAt(
                                PasswordStrength.formatBits(
                                    PasswordStrength.estimateBits(pwCtl.text)),
                                _crackTime(
                                    strings,
                                    PasswordStrength.estimateBits(pwCtl.text)),
                              ),
                              style: Theme.of(ctx)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(ctx).colorScheme.error,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: working ? null : () => Navigator.of(ctx).pop(),
                  child: Text(strings.cancel),
                ),
                FilledButton.icon(
                  onPressed: working
                      ? null
                      : () async {
                          final name = nameCtl.text.trim();
                          final pw = pwCtl.text;
                          if (name.isEmpty) {
                            _snackIn(ctx, strings.keyNameLabel, error: true);
                            return;
                          }
                          if (pw.runes.length < 8) {
                            _snackIn(ctx, strings.errPwShort, error: true);
                            return;
                          }
                          if (pw != pw2Ctl.text) {
                            _snackIn(ctx, strings.errPwMismatch, error: true);
                            return;
                          }
                          // v2.7.2 (audit N-02): a weak wrap password is
                          // accepted only after an explicit second step.
                          if (_weakWrapPassword(pw)) {
                            final ok = await showVctDialog<bool>(
                              ctx,
                              builder: (c2) => AlertDialog(
                                title: strings.weakPwTitle,
                                child: Text(strings.keyPwWeakAt(
                                  PasswordStrength.formatBits(
                                      PasswordStrength.estimateBits(pw)),
                                  _crackTime(
                                      strings,
                                      PasswordStrength.estimateBits(pw)),
                                )),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(c2).pop(false),
                                    child: Text(strings.cancel),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(c2).pop(true),
                                    child: Text(strings.useAnyway),
                                  ),
                                ],
                              ),
                            );
                            if (ok != true) return;
                          }
                          setDialog(() => working = true);
                          try {
                            await _generate(name, pw);
                          } finally {
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          }
                        },
                  icon: working
                      ? const ActivityIndicator(size: 16)
                      : const GlyphIcon(VctGlyphs.key),
                  label: Text(strings.genKeyBtn),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      dialogOpen = false;
      lockPulse.removeListener(onLock);
    }
    nameCtl.dispose();
    pwCtl.dispose();
    pw2Ctl.dispose();
  }

  /// v2.7.2 (audit A-S-12): on the web a key can be generated but refused
  /// by localStorage (private mode, blocked site data, quota). Tell the
  /// user and offer an immediate backup download before the tab closes.
  Future<void> _warnIfNotPersisted(List<String> paths) async {
    final err = takeKeyPersistError();
    if (err == null || !mounted) return;
    final strings = _strings;
    await showVctDialog<void>(
      context,
      builder: (ctx) => AlertDialog(
        title: strings.keySaveFailedTitle,
        trailing: const GlyphIcon(VctGlyphs.warning_amber_rounded),
        child: Text(strings.keySaveFailedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton.icon(
            onPressed: () async {
              for (final path in paths) {
                await downloadFile(path, name: p.basename(path));
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            icon: const GlyphIcon(VctGlyphs.download_outlined),
            label: Text(strings.keyExportBackup),
          ),
        ],
      ),
    );
  }

  Future<void> _generate(String name, String password) async {
    final strings = _strings;
    try {
      final dir = await keys.keysDirectory();
      final (pub, priv) = keys.generateKeyPair(name);

      final pubPath = await keys.uniqueKeyPath(dir, name, '.vctpub');
      keys.writeKeyFile(pubPath, pub.serialize());

      final privPath = await keys.uniqueKeyPath(dir, name, '.vctkey');
      final wrapped = await priv.serializeWrapped(password);
      keys.writeKeyFile(privPath, wrapped);

      await _warnIfNotPersisted([pubPath, privPath]);
      await _reload();
      if (!mounted) return;
      showVctBanner(context, strings.keyGenOkBody(dir));
    } catch (e) {
      if (!mounted) return;
      showVctBanner(context, e.toString(), isError: true);
    }
  }

  // ---- Import ----

  Future<void> _import() async {
    final strings = _strings;
    // Unknown extensions have no UTI on iOS / MIME on Android, so allow
    // any file there and validate the container magic ourselves. The
    // browser build reads the picked bytes from memory.
    final picked = await pickFilesForApp(
      allowedExtensions: isMobileApp
          ? null
          : ['vctpub', 'vctkey', 'VCTPUB', 'VCTKEY'],
    );
    if (picked == null || picked.isEmpty) return;
    final srcPath = picked.first.path;
    final srcName = picked.first.name;

    try {
      final bytes = readBytes(srcPath);
      keys.sniffKeyType(bytes);
      final dir = await keys.keysDirectory();
      final ext = p.extension(srcName).toLowerCase();
      final extOk = ext == '.vctpub' || ext == '.vctkey';
      final useExt = extOk ? ext : '.vctkey';
      final dest = await keys.uniqueKeyPath(
          dir, p.basenameWithoutExtension(srcName), useExt);
      keys.writeKeyFile(dest, bytes);
      await _warnIfNotPersisted([dest]);
      await _reload();
      if (!mounted) return;
      showVctBanner(context, '${strings.keyImported}: ${p.basename(dest)}');
    } on keys.KeyFileException {
      if (!mounted) return;
      showVctBanner(context, strings.errBadKeyFile, isError: true);
    } catch (e) {
      if (!mounted) return;
      showVctBanner(context, e.toString(), isError: true);
    }
  }

  // ---- Share / delete ----

  Future<void> _share(_KeyEntry e) async {
    if (isWebPlatform) {
      await downloadFile(e.path, name: p.basename(e.path));
      return;
    }
    await Share.shareXFiles([XFile(e.path)], text: _strings.appName);
  }

  Future<void> _delete(_KeyEntry e) async {
    final strings = _strings;
    final confirmed = await showVctDialog<bool>(
      context,
      builder: (ctx) => AlertDialog(
        title: strings.deleteKeyConfirmTitle,
        destructive: true,
        child: Text(strings.deleteKeyConfirmBody(p.basename(e.path))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.deleteKeyBtn),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    deleteAt(e.path);
    await _reload();
    if (!mounted) return;
    showVctBanner(context, strings.keyDeleted);
  }

  void _snackIn(BuildContext ctx, String msg, {bool error = false}) {
    showVctBanner(ctx, msg, isError: error);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = _strings;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + context.bottomInset),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.keysSubtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.helpTitle,
                    icon: const GlyphIcon(VctGlyphs.help_outline),
                    onPressed: () => pushVctPage(context, const HelpScreen()),
                  ),
                  IconButton(
                    tooltip: strings.navKeys,
                    icon: const GlyphIcon(VctGlyphs.refresh),
                    onPressed: _reload,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Intro / how it works
              VctGlassCard(
                liquid: true,
                tint: theme.colorScheme.secondaryContainer,
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GlyphIcon(
                      VctGlyphs.key,
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.keysIntro,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Actions
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _openGenerateDialog,
                    icon: const GlyphIcon(VctGlyphs.key),
                    label: Text(strings.genKeyBtn),
                  ),
                  OutlinedButton.icon(
                    onPressed: _import,
                    icon: const GlyphIcon(VctGlyphs.download),
                    label: Text(strings.importKeyBtn),
                  ),
                ],
              ),
              if (_dir != null) ...[
                const SizedBox(height: 8),
                Text(
                  isWebPlatform ? strings.keysWebNote : _dir!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // Key list
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: ActivityIndicator()),
                )
              else if (_entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    strings.noKeysYet,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                generateGroup([
                  for (final e in _entries) _keyTile(theme, strings, e),
                ]),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _keyTile(ThemeData theme, AppStrings strings, _KeyEntry e) {
    final scheme = theme.colorScheme;
    return DecorationListItem(
      leading: GlyphIcon(
        e.valid
            ? (e.isPublic ? VctGlyphs.vpn_key_outlined : VctGlyphs.key)
            : VctGlyphs.error_outline,
        color: e.valid
            ? (e.isPublic ? scheme.primary : scheme.tertiary)
            : scheme.error,
      ),
      title: Text(
        e.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        e.valid
            ? (e.isPublic
                ? '${strings.keyTypePublicLabel}\n${strings.keyFingerprint}: ${e.fingerprint} · ${strings.mlkemLabel}'
                : '${strings.keyTypePrivateLabel} · ${strings.mlkemLabel}')
            : '${strings.keyInvalidFile} · ${p.basename(e.path)}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: e.valid ? scheme.onSurfaceVariant : scheme.error,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: strings.shareBtn,
            icon: GlyphIcon(
              VctGlyphs.share_outlined,
              size: 20,
              color: scheme.primary,
            ),
            onPressed: () => _share(e),
          ),
          IconButton(
            tooltip: strings.deleteKeyBtn,
            icon: GlyphIcon(
              VctGlyphs.delete_outline,
              size: 20,
              color: scheme.error,
            ),
            onPressed: () => _delete(e),
          ),
        ],
      ),
    );
  }
}

class _KeyEntry {
  final String path;
  final bool isPublic;
  final String displayName;
  final String? fingerprint;
  final bool valid;
  const _KeyEntry({
    required this.path,
    required this.isPublic,
    required this.displayName,
    this.fingerprint,
    required this.valid,
  });
}
