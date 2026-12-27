/// VCTCrypt - Flutter GUI Version
/// Author: Tommy
/// Interface built on prism_ui (iOS 27 style) + adaptive layout

import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n/strings.dart';
import 'screens/home_screen.dart';
import 'ui/vct_ui.dart';
import 'utils/usage_stats.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // v2.1.0: platform crypto acceleration - native PBKDF2 + AES-GCM on
  // Android, native AES-GCM on iOS/macOS, background isolates on
  // desktop. Same algorithms, same outputs (the test suite proves it),
  // but key derivation and bulk encryption no longer run on the UI
  // thread. The browser build has no such plugin, so it keeps the
  // pure-Dart implementations.
  if (!kIsWeb) {
    Cryptography.instance = FlutterCryptography.defaultInstance;
  }

  final prefs = await SharedPreferences.getInstance();
  // Drop deniability counters written by 2.5.0 - 2.7.0 (see UsageStats).
  await UsageStats.scrubLegacyDeniability(prefs);

  final langCode = prefs.getString('lang') ?? 'en';
  final themeIndex = prefs.getInt('theme') ?? 2; // 0=light, 1=dark, 2=system
  // Auto-lock: minutes of inactivity before clearing entered passwords.
  // -1 = off. Default: 5 minutes.
  final autoLockMinutes = prefs.getInt('autolock') ?? 5;
  // v1.3.0 personalization.
  final seedColorValue = prefs.getInt('seedColor');
  var startTab = prefs.getInt('startTab') ?? 0;
  // v1.5.0 migration: a Notes tab was inserted at index 2, Settings
  // moved to 3. Remap old stored "2 = Settings" to 3.
  if (startTab == 2 && !prefs.containsKey('startTab.v15')) {
    startTab = 3;
    await prefs.setInt('startTab', 3);
  }
  await prefs.setBool('startTab.v15', true);
  // v1.6.0 migration: the Keys tab was inserted at index 2 - Notes
  // moved to 3 and Settings to 4. Remap the stored v1.5 values.
  if (!prefs.containsKey('startTab.v16')) {
    if (startTab == 2) startTab = 3; // was Notes
    if (startTab == 3) startTab = 4; // was Settings
    await prefs.setInt('startTab', startTab);
    await prefs.setBool('startTab.v16', true);
  }
  final clipboardClearSeconds = prefs.getInt('clipClear') ?? 30;
  final onboarded = prefs.getBool('onboarded') ?? false;
  // Liquid-glass strength: 0 = off, 1 = frosted (fast), 2 = liquid (full).
  final glassIndex = prefs.getInt('glass') ?? 1;

  runApp(VCTCryptApp(
    initialLang: _langFromCode(langCode),
    initialThemeIndex: themeIndex,
    initialAutoLockMinutes: autoLockMinutes,
    initialSeedColor:
        seedColorValue == null ? null : Color(seedColorValue),
    initialStartTab: startTab,
    initialClipboardClearSeconds: clipboardClearSeconds,
    initialOnboarded: onboarded,
    initialGlassIndex: glassIndex,
  ));
}

/// v2.2.1: stored language code -> AppLanguage. Unknown / legacy codes
/// fall back to English.
AppLanguage _langFromCode(String code) {
  switch (code) {
    case 'zh':
      return AppLanguage.chinese;
    case 'fr':
      return AppLanguage.french;
    case 'de':
      return AppLanguage.german;
    case 'vi':
    case 'vi-Hani': // legacy Chữ Nôm preference -> Tiếng Việt
      return AppLanguage.vietnamese;
    default:
      return AppLanguage.english;
  }
}

class VCTCryptApp extends StatefulWidget {
  final AppLanguage initialLang;
  final int initialThemeIndex;
  final int initialAutoLockMinutes;
  final Color? initialSeedColor;
  final int initialStartTab;
  final int initialClipboardClearSeconds;
  final bool initialOnboarded;
  final int initialGlassIndex;

  const VCTCryptApp({
    super.key,
    required this.initialLang,
    required this.initialThemeIndex,
    required this.initialAutoLockMinutes,
    this.initialSeedColor,
    this.initialStartTab = 0,
    this.initialClipboardClearSeconds = 30,
    this.initialOnboarded = false,
    this.initialGlassIndex = 1,
  });

  @override
  State<VCTCryptApp> createState() => _VCTCryptAppState();

  static _VCTCryptAppState of(BuildContext context) {
    return context.findAncestorStateOfType<_VCTCryptAppState>()!;
  }
}

class _VCTCryptAppState extends State<VCTCryptApp> {
  static const Color _defaultSeedColor = Color(0xFF4A148C);

  late AppLanguage _lang;
  late int _themeIndex;
  late int _autoLockMinutes;
  Color? _seedColor;
  late int _startTab;
  late int _clipboardClearSeconds;
  late bool _onboarded;
  late int _glassIndex;
  late SharedPreferences _prefs;
  Timer? _idleTimer;
  Timer? _clipboardTimer;

  /// Pulses whenever the auto-lock fires. Screens listen to this and
  /// clear any password fields they hold.
  final ValueNotifier<int> lockPulse = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _lang = widget.initialLang;
    _themeIndex = widget.initialThemeIndex;
    _autoLockMinutes = widget.initialAutoLockMinutes;
    _seedColor = widget.initialSeedColor;
    _startTab = widget.initialStartTab;
    _clipboardClearSeconds = widget.initialClipboardClearSeconds;
    _onboarded = widget.initialOnboarded;
    _glassIndex = widget.initialGlassIndex;
    _loadPrefs();
    _resetIdleTimer();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _clipboardTimer?.cancel();
    lockPulse.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    _prefs = await SharedPreferences.getInstance();
  }

  AppLanguage get lang => _lang;
  int get themeIndex => _themeIndex;
  int get autoLockMinutes => _autoLockMinutes;
  Color? get seedColor => _seedColor;
  int get startTab => _startTab;
  int get clipboardClearSeconds => _clipboardClearSeconds;
  bool get onboarded => _onboarded;
  int get glassIndex => _glassIndex;
  AppStrings get strings => AppStrings.of(_lang);

  /// Liquid-glass strength: off / frosted (standard) / liquid (ultra).
  LiquidGlassQuality? get glassQuality => switch (_glassIndex) {
        0 => null,
        1 => LiquidGlassQuality.standard,
        _ => LiquidGlassQuality.ultra,
      };

  Future<void> changeLanguage(AppLanguage lang) async {
    setState(() => _lang = lang);
    await _prefs.setString('lang', lang.code);
  }

  Future<void> changeTheme(int index) async {
    setState(() => _themeIndex = index);
    await _prefs.setInt('theme', index);
  }

  Future<void> setGlassIndex(int index) async {
    setState(() => _glassIndex = index.clamp(0, 2));
    await _prefs.setInt('glass', _glassIndex);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    setState(() => _autoLockMinutes = minutes);
    await _prefs.setInt('autolock', minutes);
    _resetIdleTimer();
  }

  /// v1.3.0: change the accent (seed) color; null resets to default.
  Future<void> setSeedColor(Color? color) async {
    setState(() => _seedColor = color);
    final prefs = await SharedPreferences.getInstance();
    if (color == null) {
      await prefs.remove('seedColor');
    } else {
      await prefs.setInt('seedColor', color.value);
    }
  }

  /// v1.3.0: which tab the app opens on (0=encrypt, 1=decrypt, 2=settings).
  Future<void> setStartTab(int index) async {
    setState(() => _startTab = index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('startTab', index);
  }

  /// v1.3.0: clipboard auto-clear delay in seconds; -1 = off.
  Future<void> setClipboardClearSeconds(int seconds) async {
    setState(() => _clipboardClearSeconds = seconds);
    if (seconds <= 0) _clipboardTimer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('clipClear', seconds);
  }

  /// v1.3.0: mark the onboarding as seen (stored locally).
  Future<void> markOnboarded() async {
    if (_onboarded) return;
    _onboarded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
  }

  /// v1.3.0: KeePass-style clipboard protection - after copying a
  /// generated password, wipe the clipboard once the delay elapses.
  void armClipboardClear() {
    _clipboardTimer?.cancel();
    if (_clipboardClearSeconds <= 0) return;
    _clipboardTimer = Timer(Duration(seconds: _clipboardClearSeconds), () {
      Clipboard.setData(const ClipboardData(text: ''));
    });
  }

  int _lastActivityAt = 0;

  /// Call on any user activity (pointer events) to postpone auto-lock.
  ///
  /// Pointer hover fires at monitor refresh rate, so resetting the timer on
  /// every event used to cancel and recreate it hundreds of times a second.
  /// Coalesce resets to at most one per second - still never autolocks
  /// while the user is active, without the pointer-event overhead.
  void registerActivity() {
    if (_autoLockMinutes <= 0) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastActivityAt < 1000) return;
    _lastActivityAt = now;
    _resetIdleTimer();
  }

  /// v1.2.0 panic lock: immediately clear every password field in the
  /// app (same pulse the auto-lock uses, fired on demand).
  void panicLock() {
    _resetIdleTimer();
    lockPulse.value++;
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    if (_autoLockMinutes <= 0) return;
    _idleTimer = Timer(Duration(minutes: _autoLockMinutes), () {
      lockPulse.value++;
    });
  }

  ThemeMode get themeMode {
    switch (_themeIndex) {
      case 0:
        return ThemeMode.light;
      case 1:
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    // prism_ui color scheme from the user-selectable seed (deep indigo
    // default). The vivid style keeps the eight accent choices distinct.
    final seed = _seedColor ?? _defaultSeedColor;
    ThemeData prismTheme(Brightness brightness) => ThemeData(
      colorScheme: seededColorScheme(
        seedColor: seed,
        brightness: brightness,
        style: ColorStyle.soft,
      ),
      // v2.7.6 typography: Noto Sans SC is the base font (covers Latin for
      // English / Français / Deutsch / Tiếng Việt plus common Hanzi).
      fontFamily: 'Noto Sans SC',
    );

    return PrismApp(
      title: strings.appName,
      debugShowCheckedModeBanner: false,
      theme: prismTheme(Brightness.light),
      darkTheme: prismTheme(Brightness.dark),
      themeMode: switch (_themeIndex) {
        0 => ThemeMode.light,
        1 => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      locale: Locale(_lang.code),
      supportedLocales: const [
        Locale('en'),
        Locale('zh'),
        Locale('fr'),
        Locale('de'),
        Locale('vi'),
      ],
      localizationsDelegates: const [VctLocalizationsDelegate()],
      liquidGlass: glassQuality,
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(
          size: size,
          isMobile: size.width < 720,
          child: child ?? const SizedBox.shrink(),
        );
      },
      // Pointer activity anywhere in the app postpones the auto-lock.
      home: Listener(
        onPointerDown: (_) => registerActivity(),
        onPointerHover: (_) => registerActivity(),
        // Not const so app-state changes (language, accent color)
        // propagate down to the screens immediately.
        child: const HomeScreen(),
      ),
    );
  }
}
