/// VCTCrypt - Password Generator (v1.2.0)
/// Cryptographically secure password generation with entropy estimation.
///
/// Uses Random.secure() (OS CSPRNG), guarantees at least one character
/// from every selected class, and estimates entropy as
/// length * log2(pool size).

import 'dart:math' show Random, log;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../main.dart';
import '../ui/vct_ui.dart';

const _kUpper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _kLower = 'abcdefghijklmnopqrstuvwxyz';
const _kDigits = '0123456789';
const _kSymbols = '!@#\$%^&*()-_=+[]{};:,.<>?/~';

/// Characters that are easy to confuse when read/typed by humans.
const _kAmbiguous = '0O1lI|`\'';

class PasswordGenerator {
  final Random _rng = Random.secure();

  /// Generate a password. Returns '' if no character class is selected.
  String generate({
    required int length,
    bool upper = true,
    bool lower = true,
    bool digits = true,
    bool symbols = true,
    bool excludeAmbiguous = false,
  }) {
    var pools = <String>[
      if (upper) _kUpper,
      if (lower) _kLower,
      if (digits) _kDigits,
      if (symbols) _kSymbols,
    ];
    if (pools.isEmpty) return '';

    if (excludeAmbiguous) {
      pools = pools
          .map((s) => s
              .split('')
              .where((c) => !_kAmbiguous.contains(c))
              .join())
          .where((s) => s.isNotEmpty)
          .toList();
      if (pools.isEmpty) return '';
    }

    // v2.7.5 (audit X-09): a length shorter than the number of selected
    // classes cannot hold one of each; return empty instead of a longer
    // password that silently exceeds the requested length.
    if (length < pools.length) return '';

    final combined = pools.join();

    // Guarantee at least one character from each selected class.
    final chars = <String>[
      for (final pool in pools) pool[_rng.nextInt(pool.length)],
    ];
    while (chars.length < length) {
      chars.add(combined[_rng.nextInt(combined.length)]);
    }

    // Fisher-Yates shuffle (unbiased).
    for (var i = chars.length - 1; i > 0; i--) {
      final j = _rng.nextInt(i + 1);
      final tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }
    return chars.join();
  }

  /// Entropy in bits for [password] generated from a pool of [poolSize]
  /// characters.
  static double entropyBits(int length, int poolSize) {
    if (length <= 0 || poolSize <= 1) return 0;
    return length * (log(poolSize) / log(2));
  }

  /// Combined pool size for the given options (0 if no class selected).
  static int poolSize({
    bool upper = true,
    bool lower = true,
    bool digits = true,
    bool symbols = true,
    bool excludeAmbiguous = false,
  }) {
    var pools = <String>[
      if (upper) _kUpper,
      if (lower) _kLower,
      if (digits) _kDigits,
      if (symbols) _kSymbols,
    ];
    if (excludeAmbiguous) {
      pools = pools
          .map((s) => s
              .split('')
              .where((c) => !_kAmbiguous.contains(c))
              .join())
          .toList();
    }
    return pools.fold<int>(0, (acc, s) => acc + s.length);
  }
}

/// Entropy quality buckets for the strength meter.
enum PwQuality { empty, weak, fair, strong, excellent }

PwQuality qualityFor(double bits) {
  if (bits <= 0) return PwQuality.empty;
  if (bits < 36) return PwQuality.weak;
  if (bits < 60) return PwQuality.fair;
  if (bits < 90) return PwQuality.strong;
  return PwQuality.excellent;
}

/// Show the password generator as a prism_ui sheet.
///
/// Returns the generated password when the user taps "Use", or null when
/// dismissed.
Future<String?> showPasswordGeneratorSheet(BuildContext context) async {
  return showSheet<String>(
    context: context,
    builder: (_) => const _GeneratorSheet(),
  );
}

class _GeneratorSheet extends StatefulWidget {
  const _GeneratorSheet();

  @override
  State<_GeneratorSheet> createState() => _GeneratorSheetState();
}

class _GeneratorSheetState extends State<_GeneratorSheet> {
  final _generator = PasswordGenerator();
  final _controller = TextEditingController();

  double _length = 20;
  bool _upper = true;
  bool _lower = true;
  bool _digits = true;
  bool _symbols = true;
  bool _excludeAmbiguous = false;

  @override
  void initState() {
    super.initState();
    _regenerate();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _regenerate() {
    final pw = _generator.generate(
      length: _length.round(),
      upper: _upper,
      lower: _lower,
      digits: _digits,
      symbols: _symbols,
      excludeAmbiguous: _excludeAmbiguous,
    );
    _controller.text = pw;
    _controller.selection = TextSelection.collapsed(offset: pw.length);
  }

  bool get _anyClass => _upper || _lower || _digits || _symbols;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = VCTCryptApp.of(context).strings;

    final pool = PasswordGenerator.poolSize(
      upper: _upper,
      lower: _lower,
      digits: _digits,
      symbols: _symbols,
      excludeAmbiguous: _excludeAmbiguous,
    );
    final bits = PasswordGenerator.entropyBits(_length.round(), pool);
    final quality = qualityFor(bits);

    final qualityLabel = switch (quality) {
      PwQuality.empty => strings.genNoClassError,
      PwQuality.weak => strings.passwordStrengthWeak,
      PwQuality.fair => strings.passwordStrengthMedium,
      PwQuality.strong => strings.passwordStrengthStrong,
      PwQuality.excellent => strings.genQualityExcellent,
    };
    final qualityColor = switch (quality) {
      PwQuality.empty => theme.colorScheme.error,
      PwQuality.weak => const Color(0xFFE53935),
      PwQuality.fair => const Color(0xFFFB8C00),
      PwQuality.strong => const Color(0xFF43A047),
      PwQuality.excellent => const Color(0xFF00BFA5),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GlyphIcon(VctGlyphs.casino, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.generatorTitle,
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ---- Preview + copy ----
          TextField(
            controller: _controller,
            readOnly: true,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: 'monospace',
              letterSpacing: 1,
            ),
            decoration: InputDecoration(
              suffixIcon: IconButton(
                tooltip: strings.genCopy,
                icon: const GlyphIcon(VctGlyphs.copy),
                onPressed: () {
                  Clipboard.setData(
                      ClipboardData(text: _controller.text));
                  // v1.3.0: arm the clipboard auto-clear timer.
                  final app = VCTCryptApp.of(context);
                  app.armClipboardClear();
                  final secs = app.clipboardClearSeconds;
                  showVctBanner(
                    context,
                    secs > 0
                        ? strings.genCopiedAuto(secs)
                        : strings.genCopied,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ---- Entropy meter ----
          Row(
            children: [
              Expanded(
                child: ProportionBar(
                  segments: [
                    (
                      value: ((bits / 128).clamp(0.0, 1.0) * 100).round(),
                      color: qualityColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.genEntropy(bits.round()),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                qualityLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: qualityColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ---- Length slider ----
          Row(
            children: [
              Text(strings.genLength, style: theme.textTheme.titleSmall),
              const Spacer(),
              Text(
                '${_length.round()}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: _length,
            min: 8,
            max: 64,
            divisions: 56,
            label: '${_length.round()}',
            onChanged: (v) {
              setState(() => _length = v);
              _regenerate();
            },
          ),
          const SizedBox(height: 8),

          // ---- Character class chips ----
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                label: 'A-Z',
                selected: _upper,
                onPressed: () {
                  setState(() => _upper = !_upper);
                  _regenerate();
                },
              ),
              Chip(
                label: 'a-z',
                selected: _lower,
                onPressed: () {
                  setState(() => _lower = !_lower);
                  _regenerate();
                },
              ),
              Chip(
                label: '0-9',
                selected: _digits,
                onPressed: () {
                  setState(() => _digits = !_digits);
                  _regenerate();
                },
              ),
              Chip(
                label: '!@#',
                selected: _symbols,
                onPressed: () {
                  setState(() => _symbols = !_symbols);
                  _regenerate();
                },
              ),
              Chip(
                label: strings.genExcludeAmbiguous,
                selected: _excludeAmbiguous,
                onPressed: () {
                  setState(() => _excludeAmbiguous = !_excludeAmbiguous);
                  _regenerate();
                },
              ),
            ],
          ),
          if (!_anyClass) ...[
            const SizedBox(height: 8),
            Text(
              strings.genNoClassError,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),

          // ---- Actions ----
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _anyClass ? _regenerate : null,
                icon: const GlyphIcon(VctGlyphs.refresh),
                label: Text(strings.genRegenerate),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _anyClass && _controller.text.isNotEmpty
                      ? () => Navigator.of(context).pop(_controller.text)
                      : null,
                  icon: const GlyphIcon(VctGlyphs.check),
                  label: Text(strings.genUse),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
