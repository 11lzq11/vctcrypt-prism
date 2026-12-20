/// VCTCrypt - Home Screen with Adaptive Layout
/// Mobile: prism_ui NavigationDock | Desktop: prism_ui NavigationSidebar
///
/// v1.5.0: fourth tab (Secure Notes) inserted at index 2; desktop
/// keyboard shortcuts Ctrl+1..4 (switch tab) and Ctrl+L (panic lock).
/// v1.6.0: fifth tab (Keys) inserted at index 2; shortcuts Ctrl+1..5.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../main.dart';
import '../platform/vfs.dart';
import '../ui/vct_ui.dart';
import '../widgets/onboarding.dart';
import 'decrypt_screen.dart';
import 'encrypt_screen.dart';
import 'keys_screen.dart';
import 'notes_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  bool _sidebarExpanded = true;

  @override
  void initState() {
    super.initState();
    final app = VCTCryptApp.of(context);
    // v1.3.0: user-selected start page. v1.6.0: 0..4 (Keys added).
    _currentIndex = app.startTab.clamp(0, 4);
    // v1.3.0: show the onboarding guide once, on first launch.
    if (!app.onboarded) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showOnboarding(context, firstLaunch: true);
        await VCTCryptApp.of(context).markOnboarded();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = VCTCryptApp.of(context);
    final strings = appState.strings;
    final scheme = context.colorScheme;

    // Not const: rebuilds when the app state (language, accent color)
    // changes so the screens pick up fresh strings.
    final screens = <Widget>[
      EncryptScreen(),
      DecryptScreen(),
      const KeysScreen(),
      const NotesScreen(),
      SettingsScreen(strings: strings),
    ];
    final titles = <String>[
      strings.navEncrypt,
      strings.navDecrypt,
      strings.navKeys,
      strings.navNotes,
      strings.settingsTitle,
    ];
    // Panic lock lives in the Encrypt, Decrypt and Notes toolbars.
    final showPanic = _currentIndex == 0 || _currentIndex == 1 || _currentIndex == 3;
    final actions = <Widget>[
      if (showPanic)
        IconButton(
          tooltip: strings.panicLock,
          onPressed: () {
            VCTCryptApp.of(context).panicLock();
            showVctBanner(context, strings.panicLocked);
          },
          icon: const GlyphIcon(VctGlyphs.shield_moon_outlined),
        ),
    ];

    final destinations = <NavigationDockDestination>[
      NavigationDockDestination(
        glyph: VctGlyphs.lock_outline,
        label: strings.navEncrypt,
      ),
      NavigationDockDestination(
        glyph: VctGlyphs.lock_open_outlined,
        label: strings.navDecrypt,
      ),
      NavigationDockDestination(
        glyph: VctGlyphs.vpn_key_outlined,
        label: strings.navKeys,
      ),
      NavigationDockDestination(
        glyph: VctGlyphs.sticky_note_2_outlined,
        label: strings.navNotes,
      ),
      NavigationDockDestination(
        glyph: VctGlyphs.settings_outlined,
        label: strings.navSettings,
      ),
    ];
    final sideDestinations = <SidebarDestination>[
      for (final d in destinations)
        SidebarDestination(glyph: d.glyph, label: d.label),
    ];

    // v1.5.0: desktop keyboard shortcuts. CallbackShortcuts takes
    // plain void callbacks (not Intents). `control` maps to Cmd on
    // macOS automatically. Bare digits are NOT bound so typing in
    // password fields can never switch tabs.
    Widget withShortcuts(Widget child) {
      if (isMobileApp) return child;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.digit1, control: true):
              () => _switchTab(0),
          const SingleActivator(LogicalKeyboardKey.digit2, control: true):
              () => _switchTab(1),
          const SingleActivator(LogicalKeyboardKey.digit3, control: true):
              () => _switchTab(2),
          const SingleActivator(LogicalKeyboardKey.digit4, control: true):
              () => _switchTab(3),
          const SingleActivator(LogicalKeyboardKey.digit5, control: true):
              () => _switchTab(4),
          const SingleActivator(LogicalKeyboardKey.keyL, control: true): () {
            VCTCryptApp.of(context).panicLock();
            if (mounted) showVctBanner(context, strings.panicLocked);
          },
        },
        child: Focus(autofocus: true, child: child),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 720;

        if (isDesktop) {
          final canExpand = constraints.maxWidth >= 1100;
          return withShortcuts(
            Row(
              children: [
                NavigationSidebar(
                  destinations: sideDestinations,
                  selectedIndex: _currentIndex,
                  expanded: canExpand && _sidebarExpanded,
                  onSelected: (i) => setState(() => _currentIndex = i),
                  onToggle: canExpand
                      ? () => setState(() => _sidebarExpanded = !_sidebarExpanded)
                      : null,
                ),
                Expanded(
                  child: VctScaffold(
                    title: titles[_currentIndex],
                    actions: actions,
                    backgroundColor: scheme.surface,
                    body: screens[_currentIndex],
                  ),
                ),
              ],
            ),
          );
        }

        // Mobile layout: prism_ui's floating dock at the foot.
        return withShortcuts(
          VctScaffold(
            title: titles[_currentIndex],
            actions: actions,
            body: screens[_currentIndex],
            foot: NavigationDock(
              destinations: destinations,
              selectedIndex: _currentIndex,
              onSelected: (i) => setState(() => _currentIndex = i),
            ),
            footInset: 0,
          ),
        );
      },
    );
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index.clamp(0, 4));
  }
}
