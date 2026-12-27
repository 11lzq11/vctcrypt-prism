/// VCTCrypt - Secure Notes screen (v1.5.0)
///
/// Encrypt text straight into a .VCT file and decrypt notes back to
/// text in memory. The plaintext lives in memory while the screen is
/// unlocked; it reaches disk only when the user explicitly chooses
/// "Save as file" (which warns that the copy is plaintext). 100% offline.

import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../crypto/vct_crypto.dart' as crypto;
import '../i18n/strings.dart';
import '../main.dart';
import '../platform/pick_files.dart';
import '../platform/vfs.dart';
import '../ui/vct_ui.dart';
import '../utils/password_generator.dart';
import '../utils/usage_stats.dart';
import '../widgets/password_strength.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  bool _encryptMode = true;

  // ---- encrypt ----
  final _textController = TextEditingController();
  final _pwController = TextEditingController();
  final _pw2Controller = TextEditingController();
  bool _obscurePw = true;

  // ---- decrypt ----
  String? _filePath;
  final _dPwController = TextEditingController();
  bool _obscureDPw = true;

  // ---- shared state ----
  bool _processing = false;
  String _statusText = '';
  String? _resultText;
  bool _isError = false;
  String? _outputPath; // encrypt: the .VCT produced
  String? _noteText; // decrypt: decrypted note content
  String? _noteName; // decrypt: embedded original name
  bool _lockBound = false;
  ValueNotifier<int>? _lockPulse;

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
    _textController.dispose();
    _pwController.dispose();
    _pw2Controller.dispose();
    _dPwController.dispose();
    super.dispose();
  }

  /// Auto-lock fired: drop every secret on this screen, including the
  /// plaintext being typed and any decrypted note (audit A-S-1). Before
  /// v2.7.2 only the password fields were cleared, so a locked screen
  /// left the last decrypted note readable in state.
  void _onAutoLock() {
    if (!mounted) return;
    _pwController.clear();
    _pw2Controller.clear();
    _dPwController.clear();
    _textController.clear();
    _statusText = '';
    _resetResult();
    setState(() {});
  }

  AppStrings get _strings => VCTCryptApp.of(context).strings;

  void _showSnackBar(String msg, {bool isError = false}) {
    showVctBanner(context, msg, isError: isError);
  }

  void _resetResult() {
    _resultText = null;
    _isError = false;
    _outputPath = null;
    _noteText = null;
    _noteName = null;
  }

  Future<void> _encryptNote() async {
    final text = _textController.text;
    final pw = _pwController.text;
    if (text.isEmpty) {
      _showSnackBar(_strings.noteEmpty, isError: true);
      return;
    }
    if (pw.runes.length < 8) {
      _showSnackBar(_strings.errPwShort, isError: true);
      return;
    }
    if (pw != _pw2Controller.text) {
      _showSnackBar(_strings.errPwMismatch, isError: true);
      return;
    }

    // Desktop: ask where to save the .VCT. Mobile: Documents (same as
    // regular encryption) + share button afterwards. Browser: download.
    String? outputPath;
    if (!isWebPlatform && !isMobileApp) {
      final ts = DateTime.now();
      final suggested =
          'VCTCrypt-Note-${ts.year}${_two(ts.month)}${_two(ts.day)}-'
          '${_two(ts.hour)}${_two(ts.minute)}${_two(ts.second)}.VCT';
      // file_picker 13 writes the supplied bytes and returns the chosen
      // location. Save an empty placeholder to obtain the destination the
      // user picked, then let the engine write the container there.
      final uri = await FilePicker.saveFile(
        fileName: suggested,
        bytes: Uint8List(0),
      );
      if (uri == null) return; // cancelled
      outputPath = uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
    }

    setState(() {
      _processing = true;
      _statusText = _strings.statusProcessing;
      _resetResult();
    });

    final result = await crypto.encryptText(
      text,
      pw,
      (msg) {
        if (mounted) setState(() => _statusText = _strings.progressMessage(msg));
      },
      outputPath: outputPath,
    );

    if (!mounted) return;

    setState(() {
      _processing = false;
      if (result.success) {
        _resultText = _strings.noteEncrypted;
        _isError = false;
        _outputPath = result.outputPath;
        _textController.clear();
        _pwController.clear();
        _pw2Controller.clear();
        UsageStats.recordEncrypt(bytes: text.length);
      } else {
        _resultText = _strings.errorMessage(result.error ?? '');
        _isError = true;
      }
      _statusText = _strings.statusReady;
    });
  }

  Future<void> _pickFile() async {
    // Same rationale as the decrypt screen: iOS/Android pickers cannot
    // filter by the unregistered .vct extension.
    final picked = await pickFilesForApp(
      allowedExtensions: isMobileApp ? null : ['VCT', 'vct'],
    );
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        _filePath = picked.first.path;
        _resetResult();
      });
    }
  }

  Future<void> _decryptNote() async {
    if (_filePath == null) {
      _showSnackBar(_strings.errNotFound, isError: true);
      return;
    }
    if (_dPwController.text.isEmpty) {
      _showSnackBar(_strings.errPwShort, isError: true);
      return;
    }

    setState(() {
      _processing = true;
      _statusText = _strings.statusProcessing;
      _resetResult();
    });

    final result = await crypto.decryptFileToText(
      _filePath!,
      _dPwController.text,
      (msg) {
        if (mounted) setState(() => _statusText = _strings.progressMessage(msg));
      },
    );

    if (!mounted) return;

    // Deniability contract: decoy and duress behave exactly like the
    // decrypt screen - decoy is a normal success, duress reports
    // WRONG_PASSWORD.
    setState(() {
      _processing = false;
      if (result.success) {
        _resultText = _strings.noteDecrypted;
        _isError = false;
        _noteText = result.text;
        _noteName = result.originalName;
        _dPwController.clear();
        UsageStats.recordDecrypt(bytes: result.text?.length ?? 0);
      } else {
        _resultText = _strings.errorMessage(result.error ?? '');
        _isError = true;
      }
      _statusText = _strings.statusReady;
    });
  }

  Future<void> _shareEncrypted() async {
    if (_outputPath == null) return;
    if (isWebPlatform) {
      await downloadFile(_outputPath!);
      return;
    }
    await Share.shareXFiles([XFile(_outputPath!)], text: _strings.appName);
  }

  Future<void> _copyNote() async {
    if (_noteText == null) return;
    await Clipboard.setData(ClipboardData(text: _noteText!));
    if (mounted) _showSnackBar(_strings.genCopied);
  }

  Future<void> _shareNote() async {
    if (_noteText == null) return;
    // Share sheet accepts plain text directly - nothing is written to
    // disk at all.
    await Share.share(_noteText!, subject: _noteName);
  }

  /// v2.7.2 (audit A-S-2): "Save as file" writes the decrypted note as a
  /// PLAINTEXT file. The old label implied the note stayed protected, so
  /// the user now has to confirm that the saved copy is unencrypted.
  Future<void> _saveNoteAsFile() async {
    if (_noteText == null) return;
    final confirmed = await showVctDialog<bool>(
      context,
      builder: (ctx) => AlertDialog(
        title: _strings.noteSaveAsWarnTitle,
        trailing: const GlyphIcon(VctGlyphs.warning_amber_rounded),
        child: Text(_strings.noteSaveAsWarnBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_strings.noteSaveAsFile),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final base = p.basenameWithoutExtension(_noteName ?? 'note');
    final name = crypto.sanitizeFileName('$base.txt');
    if (isWebPlatform) {
      await saveBytes(name, utf8.encode(_noteText!));
      if (mounted) _showSnackBar(_strings.noteSavedAs);
      return;
    }
    try {
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: Uint8List.fromList(utf8.encode(_noteText!)),
      );
      if (uri == null) return;
      if (mounted) _showSnackBar(_strings.noteSavedAs);
    } catch (_) {
      if (mounted) _showSnackBar(_strings.errWrite, isError: true);
    }
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = _strings;

    return _processing
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ActivityIndicator(),
                const SizedBox(height: 16),
                Text(_statusText),
              ],
            ),
          )
        : ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + context.bottomInset),
            children: [
              SegmentedControl<bool>(
                segments: [
                  (true, strings.noteEncrypt),
                  (false, strings.noteDecrypt),
                ],
                value: _encryptMode,
                onChanged: (v) => setState(() => _encryptMode = v),
              ),
              const SizedBox(height: 16),
              VctGlassCard(
                liquid: true,
                padding: const EdgeInsets.all(16),
                child: _encryptMode
                    ? _buildEncryptForm(theme, strings)
                    : _buildDecryptForm(theme, strings),
              ),
              if (_resultText != null) ...[
                const SizedBox(height: 16),
                _buildResultCard(theme, strings),
              ],
            ],
          );
  }

  Widget _buildEncryptForm(ThemeData theme, AppStrings strings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GlyphIcon(
              VctGlyphs.sticky_note_2_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(strings.noteEncrypt, style: theme.textTheme.titleMedium),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(strings.noteHint, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        TextField(
          controller: _textController,
          maxLines: 7,
          minLines: 4,
          decoration: InputDecoration(
            hintText: strings.noteContentLabel,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pwController,
          obscureText: _obscurePw,
          decoration: InputDecoration(
            hintText: strings.passwordLabel,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: strings.generatorTitle,
                  icon: const GlyphIcon(VctGlyphs.casino_outlined),
                  onPressed: () async {
                    final pw = await showPasswordGeneratorSheet(context);
                    if (pw != null && pw.isNotEmpty && mounted) {
                      setState(() {
                        _pwController.text = pw;
                        _pw2Controller.text = pw;
                      });
                    }
                  },
                ),
                IconButton(
                  icon: GlyphIcon(
                    _obscurePw
                        ? VctGlyphs.visibility_off
                        : VctGlyphs.visibility,
                  ),
                  onPressed: () => setState(() => _obscurePw = !_obscurePw),
                ),
              ],
            ),
          ),
        ),
        PasswordStrength(controller: _pwController),
        const SizedBox(height: 12),
        TextField(
          controller: _pw2Controller,
          obscureText: _obscurePw,
          decoration: InputDecoration(
            hintText: strings.confirmPasswordLabel,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _encryptNote,
            icon: const GlyphIcon(VctGlyphs.lock_outline),
            label: Text(strings.encryptBtn),
          ),
        ),
      ],
    );
  }

  Widget _buildDecryptForm(ThemeData theme, AppStrings strings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GlyphIcon(
              VctGlyphs.lock_open_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(strings.noteDecrypt, style: theme.textTheme.titleMedium),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickFile,
          icon: const GlyphIcon(VctGlyphs.folder_open),
          label: Text(
            _filePath == null ? strings.selectVctFile : strings.fileSelected,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dPwController,
          obscureText: _obscureDPw,
          decoration: InputDecoration(
            hintText: strings.passwordLabel,
            suffixIcon: IconButton(
              icon: GlyphIcon(
                _obscureDPw
                    ? VctGlyphs.visibility_off
                    : VctGlyphs.visibility,
              ),
              onPressed: () => setState(() => _obscureDPw = !_obscureDPw),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _decryptNote,
            icon: const GlyphIcon(VctGlyphs.lock_open_outlined),
            label: Text(strings.navDecrypt),
          ),
        ),
      ],
    );
  }

  Widget _buildResultCard(ThemeData theme, AppStrings strings) {
    final color = _isError
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.primaryContainer;
    final fg = _isError
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onPrimaryContainer;

    return VctGlassCard(
      liquid: true,
      tint: color,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlyphIcon(
                _isError
                    ? VctGlyphs.error_outline
                    : VctGlyphs.check_circle_outline,
                color: fg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _resultText!,
                  style: theme.textTheme.titleMedium?.copyWith(color: fg),
                ),
              ),
            ],
          ),
          // ---- encrypt result: where the .VCT went ----
          if (_outputPath != null) ...[
            const SizedBox(height: 8),
            Text(
              isMobileApp
                  ? strings.noteEncryptedMobile
                  : isWebPlatform
                      ? '${strings.webDownloadHint}\n${p.basename(_outputPath!)}'
                      : _outputPath!,
              style: theme.textTheme.bodySmall?.copyWith(color: fg),
            ),
            if (isWebPlatform) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _shareEncrypted,
                  icon: const GlyphIcon(VctGlyphs.download_outlined),
                  label: Text(strings.downloadBtn),
                ),
              ),
            ],
            if (isMobileApp) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _shareEncrypted,
                  icon: const GlyphIcon(VctGlyphs.share_outlined),
                  label: Text(strings.shareBtn),
                ),
              ),
            ],
          ],
          // ---- decrypt result: the note text, in memory only ----
          if (_noteText != null) ...[
            if (_noteName != null) ...[
              const SizedBox(height: 8),
              Text(
                '${strings.infoFileName}: $_noteName',
                style: theme.textTheme.bodySmall?.copyWith(color: fg),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 280),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              padding: const EdgeInsets.all(12),
              child: SingleChildScrollView(
                child: SelectableText(
                  _noteText!,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _copyNote,
                  icon: const GlyphIcon(VctGlyphs.copy_outlined),
                  label: Text(strings.genCopy),
                ),
                OutlinedButton.icon(
                  onPressed: _shareNote,
                  icon: const GlyphIcon(VctGlyphs.share_outlined),
                  label: Text(strings.shareBtn),
                ),
                if (!isMobileApp)
                  OutlinedButton.icon(
                    onPressed: _saveNoteAsFile,
                    icon: const GlyphIcon(VctGlyphs.save_outlined),
                    label: Text(strings.noteSaveAsFile),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
