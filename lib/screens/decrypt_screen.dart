/// VCTCrypt - Decrypt Screen
/// VCT file selection + password + triple AES-256-GCM decryption
/// v1.6.0: files encrypted to a recipient key (V3) can also be opened
/// here with the matching .vctkey private key instead of a password.

import 'dart:async' show unawaited;

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../crypto/vct_crypto.dart' as crypto;
import '../crypto/vct_keys.dart' as keys;
import '../i18n/strings.dart';
import '../main.dart';
import '../platform/pick_files.dart';
import '../platform/vfs.dart';
import '../ui/vct_ui.dart';
import '../utils/usage_stats.dart';
import '../widgets/file_drop_zone.dart';
import '../widgets/file_info_dialog.dart';
import 'help_screen.dart';

class DecryptScreen extends StatefulWidget {
  const DecryptScreen({super.key});

  @override
  State<DecryptScreen> createState() => _DecryptScreenState();
}

class _DecryptScreenState extends State<DecryptScreen> {
  String? _filePath;
  final _pwController = TextEditingController();
  bool _obscurePw = true;
  bool _processing = false;
  String _statusText = '';
  String? _resultText;
  bool _isError = false;
  String? _outputPath;
  String? _originalName;
  int? _outputSize;
  // v2.7.8 (audit AA-08): web downloadFile zeroizes and drops the stored
  // plaintext after the first download, so a second tap would silently fail.
  // Track it and disable the button instead.
  bool _webDownloaded = false;
  // v2.8.0 (AE-04): every plaintext output this screen produced on the web,
  // so dispose/reset wipes all of them - not only the most recent path.
  final Set<String> _ownedOutputs = <String>{};
  bool _lockBound = false;
  ValueNotifier<int>? _lockPulse;

  // ---- Private-key unlock state (v1.6.0) ----
  String? _keyPath;
  final _keyPwController = TextEditingController();
  bool _obscureKeyPw = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_lockBound) {
      _lockPulse = VCTCryptApp.of(context).lockPulse;
      _lockPulse!.addListener(_onAutoLock);
      _lockBound = true;
    }
  }

  @override
  void dispose() {
    _lockPulse?.removeListener(_onAutoLock);
    _pwController.dispose();
    _keyPwController.dispose();
    // v2.7.10 (audit AD-04): release this screen's in-memory plaintext and
    // picked-input copies instead of leaving them in the JS heap.
    if (isWebPlatform) {
      for (final path in <String?>{
        ..._ownedOutputs,
        _outputPath,
        _filePath,
      }) {
        if (path == null) continue;
        try {
          deleteAt(path);
        } catch (_) {}
      }
      _ownedOutputs.clear();
    }
    super.dispose();
  }

  /// v2.7.10 (audit AD-02): unlike the notes screen, this screen used to
  /// leave the decrypted result - output path, original file name and the
  /// web download button - in place after a panic lock / auto-lock. The
  /// password fields were cleared but the plaintext was still one tap away.
  /// Reuse the notes-screen pattern: drop every result field and wipe the
  /// in-memory web plaintext too.
  void _resetResult() {
    if (isWebPlatform) {
      for (final out in {..._ownedOutputs, if (_outputPath != null) _outputPath!}) {
        try {
          deleteAt(out);
        } catch (_) {}
      }
    }
    _ownedOutputs.clear();
    _resultText = null;
    _isError = false;
    _outputPath = null;
    _originalName = null;
    _outputSize = null;
    _webDownloaded = false;
  }

  /// v2.8.0 (AE-04): register a freshly produced plaintext output and drop
  /// the previous one right away, so repeated decrypts do not pile up
  /// unreachable plaintext copies in the web store.
  void _adoptOutput(String? path) {
    if (!isWebPlatform || path == null) return;
    final old = _outputPath;
    if (old != null && old != path) {
      try {
        deleteAt(old);
      } catch (_) {}
      _ownedOutputs.remove(old);
    }
    _ownedOutputs.add(path);
  }

  /// Auto-lock fired: clear the password fields AND the decrypted result.
  void _onAutoLock() {
    if (!mounted) return;
    _pwController.clear();
    _keyPwController.clear();
    _resetResult();
    _statusText = _strings.statusReady;
    setState(() {});
  }

  AppStrings get _strings => VCTCryptApp.of(context).strings;

  Future<void> _pickFile() async {
    // Desktop dialogs support extension masks (.VCT / .vct) natively.
    // On iOS the picker filters by system UTI types - ".vct" has no
    // registered UTI, so every file would be greyed out and unselectable
    // (Android's MIME mapping has the same gap for unknown extensions).
    // There we allow any file; the decrypt engine validates the VCT
    // magic bytes and reports a clear error for non-VCT picks.
    final picked = await pickFilesForApp(
      allowedExtensions: isMobileApp ? null : ['VCT', 'vct'],
    );
    if (picked == null || picked.isEmpty) {
      // v2.8.0 (AE-02): a web pick rejected for size used to look like a
      // no-op. Tell the user; a plain cancel leaves the flag false.
      if (lastPickRejectedOversize) {
        _showSnackBar(_strings.errPickTooLarge, isError: true);
      }
      return;
    }
    final next = picked.first.path;
    // v2.7.10 (audit AD-04): drop the previous web input copy.
    if (isWebPlatform && _filePath != null && _filePath != next) {
      try {
        deleteAt(_filePath!);
      } catch (_) {}
    }
    setState(() {
      _filePath = next;
      _resultText = null;
    });
  }

  /// v1.6.0: pick the recipient's .vctkey private key file. Mobile
  /// pickers cannot filter unknown extensions, so any file is allowed
  /// there and validated against the container magic + type byte.
  Future<void> _pickKeyFile() async {
    final strings = _strings;
    final picked = await pickFilesForApp(
      allowedExtensions: isMobileApp ? null : ['vctkey', 'VCTKEY'],
    );
    if (picked == null || picked.isEmpty) return;
    final path = picked.first.path;
    try {
      final bytes = readBytes(path);
      if (keys.sniffKeyType(bytes) != keys.keyTypePrivate) {
        _showSnackBar(strings.errBadKeyFile, isError: true);
        return;
      }
      setState(() {
        _keyPath = path;
        _resultText = null;
      });
    } catch (_) {
      _showSnackBar(strings.errBadKeyFile, isError: true);
    }
  }

  void _clearKeyFile() {
    setState(() {
      _keyPath = null;
      _resultText = null;
    });
  }

  /// v1.6.0: unwrap the .vctkey container with its wrap password and
  /// decrypt the selected V3 file through the ML-KEM channel.
  Future<void> _decryptWithKey() async {
    final strings = _strings;
    if (_filePath == null) {
      _showSnackBar(strings.errNotFound, isError: true);
      return;
    }
    if (_keyPath == null) {
      _showSnackBar(strings.errBadKeyFile, isError: true);
      return;
    }
    if (_keyPwController.text.isEmpty) {
      _showSnackBar(strings.errPwShort, isError: true);
      return;
    }

    setState(() {
      _processing = true;
      _statusText = strings.statusProcessing;
      _resultText = null;
      _isError = false;
    });

    // ---- Unwrap the private key (PBKDF2 600K + AES-256-GCM) ----
    keys.VctPrivateKey privateKey;
    try {
      final keyBytes = readBytes(_keyPath!);
      privateKey = await keys.VctPrivateKey.parseWrapped(
          keyBytes, _keyPwController.text);
    } on keys.KeyFileException catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _resultText = strings.errorMessage(e.code);
        _isError = true;
        _statusText = strings.statusReady;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _resultText = strings.errBadKeyFile;
        _isError = true;
        _statusText = strings.statusReady;
      });
      return;
    }

    final result = await crypto.decryptFileWithKey(
      _filePath!,
      privateKey,
      (msg) {
        if (mounted) setState(() => _statusText = _strings.progressMessage(msg));
      },
    );

    if (!mounted) return;

    if (result.success) {
      unawaited(UsageStats.recordDecrypt(bytes: result.outputSize ?? 0));
      _adoptOutput(result.outputPath);
    }

    setState(() {
      _processing = false;
      if (result.success) {
        _resultText = _strings.decSuccess;
        _isError = false;
        _outputPath = result.outputPath;
        _originalName = result.originalName;
        _outputSize = result.outputSize;
        _webDownloaded = false;
        _keyPwController.clear();
      } else {
        _resultText = _strings.errorMessage(result.error ?? '');
        _isError = true;
      }
      _statusText = _strings.statusReady;
    });
  }

  Future<void> _decrypt() async {
    if (_filePath == null) {
      _showSnackBar(_strings.errNotFound, isError: true);
      return;
    }
    if (_pwController.text.isEmpty) {
      _showSnackBar(_strings.errPwShort, isError: true);
      return;
    }

    setState(() {
      _processing = true;
      _statusText = _strings.statusProcessing;
      _resultText = null;
      _isError = false;
    });

    final result = await crypto.decryptFile(
      _filePath!,
      _pwController.text,
      (msg) {
        if (mounted) setState(() => _statusText = _strings.progressMessage(msg));
      },
    );

    if (!mounted) return;

    // v1.2.0: local usage statistics (aggregate numbers only).
    // v2.7.1 (audit N-01): a duress hit is deliberately NOT recorded
    // anywhere - a persisted counter would re-create the trace that the
    // identical error message exists to avoid.
    if (result.success) {
      unawaited(UsageStats.recordDecrypt(bytes: result.outputSize ?? 0));
      _adoptOutput(result.outputPath);
    }

    setState(() {
      _processing = false;
      if (result.success) {
        _resultText = _strings.decSuccess;
        _isError = false;
        _outputPath = result.outputPath;
        _originalName = result.originalName;
        _outputSize = result.outputSize;
        _webDownloaded = false;
        _pwController.clear();
      } else {
        _resultText = _strings.errorMessage(result.error ?? '');
        _isError = true;
      }
      _statusText = _strings.statusReady;
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    showVctBanner(context, message, isError: isError);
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      strings.decryptSubtitle,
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
                ],
              ),
              const SizedBox(height: 12),

              // File selection
              FileSelectionCard(
                filePath: _filePath,
                hint: strings.selectVctFile,
                icon: VctGlyphs.file_open,
                onTap: _pickFile,
                onFileDropped: (path) {
                  if (path.toLowerCase().endsWith('.vct')) {
                    setState(() {
                      _filePath = path;
                      _resultText = null;
                    });
                  } else {
                    _showSnackBar(_strings.errNotVct, isError: true);
                  }
                },
              ),
              // v1.2.0: file inspector - header metadata, no password
              if (_filePath != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => showFileInfoDialog(context, _filePath!),
                    icon: const GlyphIcon(VctGlyphs.info_outline, size: 18),
                    label: Text(strings.inspectTitle),
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Password field
              TextField(
                controller: _pwController,
                obscureText: _obscurePw,
                decoration: InputDecoration(
                  hintText: strings.passwordLabel,
                  prefixIcon: const GlyphIcon(VctGlyphs.lock),
                  suffixIcon: IconButton(
                    icon: GlyphIcon(_obscurePw
                        ? VctGlyphs.visibility_off
                        : VctGlyphs.visibility),
                    onPressed: () =>
                        setState(() => _obscurePw = !_obscurePw),
                  ),
                ),
              ),

              // ---- Unlock with private key (v1.6.0) ----
              const SizedBox(height: 16),
              VctExpansion(
                leading: GlyphIcon(
                  VctGlyphs.vpn_key_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: strings.keyUnlockSection,
                subtitle: Text(
                  _keyPath != null
                      ? strings.keyReady(p.basename(_keyPath!))
                      : strings.keyFilePickHint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _keyPath != null
                        ? theme.colorScheme.tertiary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight:
                        _keyPath != null ? FontWeight.w600 : null,
                  ),
                ),
                children: [
                  Text(
                    strings.keyFilePickHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickKeyFile,
                          icon: const GlyphIcon(
                            VctGlyphs.file_upload_outlined,
                            size: 18,
                          ),
                          label: Text(strings.keyFileLabel),
                        ),
                      ),
                      if (_keyPath != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _clearKeyFile,
                          child: Text(strings.recipientClear),
                        ),
                      ],
                    ],
                  ),
                  if (_keyPath != null) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _keyPwController,
                      obscureText: _obscureKeyPw,
                      decoration: InputDecoration(
                        hintText: strings.keyPwLabel,
                        prefixIcon: const GlyphIcon(VctGlyphs.key),
                        suffixIcon: IconButton(
                          icon: GlyphIcon(_obscureKeyPw
                              ? VctGlyphs.visibility_off
                              : VctGlyphs.visibility),
                          onPressed: () => setState(
                              () => _obscureKeyPw = !_obscureKeyPw),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _processing ? null : _decryptWithKey,
                        icon: const GlyphIcon(VctGlyphs.key),
                        label: Text(strings.keyUnlockBtn),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 28),

              // Decrypt button
              FilledButton.icon(
                onPressed: _processing ? null : _decrypt,
                icon: _processing
                    ? const ActivityIndicator(size: 20)
                    : const GlyphIcon(VctGlyphs.lock_open),
                label: Text(strings.navDecrypt),
              ),
              const SizedBox(height: 20),

              // Status / Progress
              if (_processing) ...[
                VctGlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const ActivityIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        _statusText,
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],

              // Result
              if (_resultText != null) ...[
                const SizedBox(height: 8),
                VctGlassCard(
                  liquid: true,
                  tint: _isError
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.primaryContainer,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GlyphIcon(
                            _isError ? VctGlyphs.error : VctGlyphs.check_circle,
                            color: _isError
                                ? theme.colorScheme.onErrorContainer
                                : theme.colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _resultText!,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: _isError
                                    ? theme.colorScheme.onErrorContainer
                                    : theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!_isError && _outputPath != null) ...[
                        const SizedBox(height: 12),
                        if (_originalName != null)
                          Text(
                            '${strings.originalFile}: $_originalName',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        Text(
                          '${strings.outputFile}: '
                          '${isWebPlatform ? p.basename(_outputPath!) : _outputPath}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        if (_outputSize != null)
                          Text(
                            '${strings.fileSize}: ${_formatSize(_outputSize!)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        if (isWebPlatform) ...[
                          const SizedBox(height: 8),
                          Text(
                            strings.webDownloadHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _webDownloaded
                                  ? null
                                  : () async {
                                      final ok = await downloadFile(
                                          _outputPath!,
                                          name: _originalName);
                                      if (ok && mounted) {
                                        setState(() => _webDownloaded = true);
                                      }
                                    },
                              icon: const GlyphIcon(
                                  VctGlyphs.download_outlined),
                              label: Text(strings.downloadBtn),
                            ),
                          ),
                        ],
                        if (isMobileApp) ...[
                          const SizedBox(height: 8),
                          Text(
                            strings.mobileOutputHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          // v1.4.0: share / save the decrypted file
                          // (v1.5.0: primary full-width action)
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => Share.shareXFiles(
                                [XFile(_outputPath!)],
                                text: _originalName,
                              ),
                              icon: const GlyphIcon(VctGlyphs.share_outlined),
                              label: Text(strings.shareBtn),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes ${_strings.bytes}';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }
}
