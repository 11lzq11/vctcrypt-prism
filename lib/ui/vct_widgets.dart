/// VCTCrypt's prism_ui glue: the page frame, typography bridge, banners,
/// dialogs and prism_ui's own localized labels (copy / paste / cut ...).
///
/// Everything drawn here comes from prism_ui. This file only adapts the
/// app's existing layout code to prism_ui's API so the encryption logic
/// stays untouched.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/glyph_icon.dart';
import 'package:prism_ui/prism_ui.dart';

import '../i18n/strings.dart';
import 'vct_glyphs.dart';

export 'package:prism_ui/prism_ui.dart';
export 'package:prism_ui/icons/glyph.dart';
export 'package:prism_ui/icons/glyph_icon.dart';
export 'vct_glyphs.dart';

/// Maps the Material-style text roles the screens used onto prism_ui's
/// iOS Dynamic Type scale, so their existing `theme.textTheme.*` calls
/// keep working without Material.
class VctTextTheme {
  const VctTextTheme(this._theme);

  final ThemeData _theme;

  TextStyle _style(AppTextStyle s, {FontWeight? weight}) {
    final base = s.size < AppTextStyle.title3.size
        ? _theme.bodyTextStyle
        : _theme.displayTextStyle;
    return base.copyWith(
      fontSize: s.size,
      height: s.leading / s.size,
      fontWeight: weight ?? s.weight,
      letterSpacing: 0,
    );
  }

  TextStyle? get displayLarge => _style(AppTextStyle.display, weight: FontWeight.w700);
  TextStyle? get displayMedium => _style(AppTextStyle.largeTitle, weight: FontWeight.w700);
  TextStyle? get displaySmall => _style(AppTextStyle.title1, weight: FontWeight.w700);
  TextStyle? get headlineLarge => _style(AppTextStyle.title1, weight: FontWeight.w700);
  TextStyle? get headlineMedium => _style(AppTextStyle.title1, weight: FontWeight.w700);
  TextStyle? get headlineSmall => _style(AppTextStyle.title2, weight: FontWeight.w700);

  TextStyle? get titleLarge => _style(AppTextStyle.title2, weight: FontWeight.w600);
  TextStyle? get titleMedium => _style(AppTextStyle.headline, weight: FontWeight.w600);
  TextStyle? get titleSmall => _style(AppTextStyle.subheadline, weight: FontWeight.w600);

  TextStyle? get bodyLarge => _style(AppTextStyle.body);
  TextStyle? get bodyMedium => _style(AppTextStyle.subheadline);
  TextStyle? get bodySmall => _style(AppTextStyle.footnote);

  TextStyle? get labelLarge => _style(AppTextStyle.subheadline, weight: FontWeight.w600);
  TextStyle? get labelMedium => _style(AppTextStyle.caption1, weight: FontWeight.w600);
  TextStyle? get labelSmall => _style(AppTextStyle.caption2, weight: FontWeight.w500);
}

extension VctThemeX on ThemeData {
  VctTextTheme get textTheme => VctTextTheme(this);
}

/// A page frame built on [PrismScaffold] and [ScaffoldBar].
///
/// The bar puts the page title and actions in prism_ui's iOS 27 toolbar;
/// the body sits on a [Surface] (which supplies prism's default text
/// style) and respects the safe area and top bar inset. [foot] hosts the
/// floating [NavigationDock] on phones.
class VctScaffold extends StatefulWidget {
  const VctScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.leading,
    this.foot,
    this.footHidden = false,
    this.footInset = 0,
    this.centerTitle = false,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? leading;
  final Widget? foot;
  final bool footHidden;
  final double footInset;
  final bool centerTitle;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;

  @override
  State<VctScaffold> createState() => _VctScaffoldState();
}

class _VctScaffoldState extends State<VctScaffold> {
  final _bar = ChangeNotifier();
  final _loading = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _bar.dispose();
    _loading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final compact = isCompactBar(
      context,
      ViewScope.isMobileOf(context, listen: false),
    );
    final foot = widget.foot;
    // The floating dock sits over the scrolling body, so the body is NOT
    // padded at the scaffold level: screens add `context.bottomInset` to
    // their scroll padding and content stays visible through the glass.
    final mediaBottom = MediaQuery.paddingOf(context).bottom;
    final dockInset = foot == null
        ? 0.0
        : math.max(0.0, NavigationDock.insetOf(context) - mediaBottom);
    final effectiveFootInset = widget.footInset > 0
        ? widget.footInset
        : dockInset;
    return PrismScaffold(
      backgroundColor: widget.backgroundColor ?? scheme.surface,
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      bar: ScaffoldBar(
        isCompact: compact,
        listenable: _bar,
        loading: _loading,
        backgroundColor: widget.backgroundColor ?? SurfaceLevel.page.colorOf(scheme),
        builder: (_) => AppBar(
          leading: widget.leading,
          title: Text(widget.title),
          actions: widget.actions,
          centerTitle: widget.centerTitle,
        ),
      ),
      foot: foot,
      footHidden: widget.footHidden,
      footInset: effectiveFootInset,
      body: Surface(
        color: SurfaceLevel.page.colorOf(scheme),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const VctBackdrop(),
            SafeArea(
              bottom: foot == null,
              child: widget.body,
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft coloured ambient light behind every page.
///
/// Liquid glass bends whatever lies behind it; over a flat surface the
/// refraction has nothing to show and cards vanish into the page. These
/// low-cost gradients give the glass colour and contrast to refract while
/// staying light enough to sit behind scrolling content.
class VctBackdrop extends StatelessWidget {
  const VctBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = SurfaceLevel.page.colorOf(scheme);
    Color mix(Color c, double a) =>
        Color.alphaBlend(c.withValues(alpha: a), base);
    Widget blob(Color color, double alpha) => DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.55),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
    );
    return IgnorePointer(
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                mix(scheme.primary, dark ? 0.24 : 0.16),
                base,
                mix(scheme.tertiary, dark ? 0.20 : 0.14),
              ],
              stops: const [0, 0.5, 1],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final s = math.max(w, h);
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    left: -w * 0.22,
                    top: -h * 0.12,
                    width: w * 0.85,
                    height: w * 0.85,
                    child: blob(scheme.primary, dark ? 0.40 : 0.30),
                  ),
                  Positioned(
                    right: -w * 0.28,
                    top: h * 0.12,
                    width: w * 0.80,
                    height: w * 0.80,
                    child: blob(scheme.secondary, dark ? 0.34 : 0.26),
                  ),
                  Positioned(
                    left: w * 0.05,
                    bottom: -h * 0.16,
                    width: w * 0.72,
                    height: w * 0.72,
                    child: blob(scheme.tertiary, dark ? 0.34 : 0.24),
                  ),
                  Positioned(
                    left: w * 0.30,
                    top: h * 0.30,
                    width: s * 0.38,
                    height: s * 0.38,
                    child: blob(scheme.primary, dark ? 0.22 : 0.14),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A prism_ui dialog with a builder, so callers can pop with a result.
Future<T?> showVctDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showFloatingDialog<T>(
    context: context,
    dismissible: dismissible,
    child: Builder(builder: builder),
  );
}

/// prism_ui's iOS notification banner, the replacement for SnackBar.
void showVctBanner(
  BuildContext context,
  String message, {
  bool isError = false,
  BannerLevel? level,
  VoidCallback? onTap,
}) {
  BannerHost.maybeOf(context)?.show(
    message,
    level: level ?? (isError ? BannerLevel.error : BannerLevel.info),
    onTap: onTap,
  );
}

/// A collapsible card built from prism_ui's [Card], [PressRegion] and
/// [GlyphIcon] - the replacement for Material's ExpansionTile.
class VctExpansion extends StatefulWidget {
  const VctExpansion({
    super.key,
    required this.title,
    this.subtitle,
    required this.leading,
    required this.children,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget? subtitle;
  final Widget leading;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  State<VctExpansion> createState() => _VctExpansionState();
}

class _VctExpansionState extends State<VctExpansion> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return VctGlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PressRegion(
            onTap: () => setState(() => _open = !_open),
            shape: AppShape.all(AppCorner.lg),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: [
                  widget.leading,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: theme.textTheme.titleSmall,
                        ),
                        if (widget.subtitle != null) ...[
                          const SizedBox(height: 2),
                          widget.subtitle!,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: _open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: GlyphIcon(
                      VctGlyphs.chevron_right,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Pushes a page with prism_ui's page transition.
Future<T?> pushVctPage<T>(BuildContext context, Widget page) =>
    BaseNavigator.push<T>(context, page);

/// The liquid-glass style used by the app's own panes.
///
/// Compared with prism's [LiquidGlassStyle.regular] it keeps the refraction
/// that makes the glass read as glass, adds a little chromatic dispersion for
/// the Liquid tier, and drops contrast baking so scrolling stays cheap.
LiquidGlassStyle vctGlassStyle(ColorScheme scheme, {Color? tint}) {
  final dark = scheme.brightness == Brightness.dark;
  if (tint != null) {
    return LiquidGlassStyle.tinted(scheme, tint).copyWith(
      tint: tint.withValues(alpha: dark ? 0.58 : 0.64),
      saturation: 1.4,
      contrast: 0,
      refraction: 42,
      bevel: 18,
      dispersion: 2.4,
      rim: dark ? 0.34 : 0.42,
      rimWidth: 1.3,
    );
  }
  return LiquidGlassStyle.regular(scheme).copyWith(
    contrast: 0,
    refraction: 48,
    bevel: 18,
    dispersion: 2.6,
    rim: dark ? 0.36 : 0.44,
    rimWidth: 1.3,
    hairline: dark ? 0.20 : 0.30,
  );
}

/// A prominent panel drawn as prism_ui [LiquidGlass] or a lightweight
/// frosted surface, depending on the user's glass strength:
///
/// * Liquid (`ultra`): every card is real [LiquidGlass] with refraction and
///   chromatic dispersion.
/// * Frosted (`standard`): only [liquid] primary cards use [LiquidGlass];
///   the rest are cheap translucent gradients so scrolling stays smooth.
/// * Off: opaque surfaces.
class VctGlassCard extends StatelessWidget {
  const VctGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.tint,
    this.borderRadius,
    this.onTap,
    this.liquid = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  /// Whether this card stays real [LiquidGlass] in the Frosted tier.
  final bool liquid;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final enabled = LiquidGlassScope.of(context);
    final quality = LiquidGlassScope.qualityOf(context);
    final useGlass = enabled && (liquid || quality == LiquidGlassQuality.ultra);
    final radius = borderRadius ?? AppRadius.xl;
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = PressRegion(
        onTap: onTap,
        shape: AppShape.all(AppCorner.xl),
        child: content,
      );
    }
    final shadows = [
      BoxShadow(
        color: scheme.shadow.withValues(alpha: dark ? 0.28 : 0.12),
        blurRadius: 22,
        offset: const Offset(0, 8),
      ),
    ];
    if (useGlass) {
      return LiquidGlass(
        style: vctGlassStyle(scheme, tint: tint),
        borderRadius: radius,
        shadows: shadows,
        child: content,
      );
    }
    if (!enabled) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: tint == null ? scheme.surfaceContainerLow : tint,
          borderRadius: radius,
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
          boxShadow: shadows,
        ),
        child: content,
      );
    }
    // Frosted tier: a translucent gradient and rim highlight that still reads
    // as glass over the ambient backdrop, without the per-frame capture cost.
    final top = tint == null
        ? (dark ? scheme.surfaceContainerHigh : scheme.surfaceBright)
        : Color.alphaBlend(
            tint!.withValues(alpha: dark ? 0.34 : 0.28),
            dark ? scheme.surfaceContainerHigh : scheme.surfaceBright,
          );
    final bottom = tint == null
        ? (dark ? scheme.surfaceContainer : scheme.surfaceContainerLow)
        : Color.alphaBlend(
            tint!.withValues(alpha: dark ? 0.44 : 0.38),
            dark ? scheme.surfaceContainer : scheme.surfaceContainerLow,
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            top.withValues(alpha: dark ? 0.82 : 0.78),
            bottom.withValues(alpha: dark ? 0.76 : 0.70),
          ],
        ),
        border: Border.all(
          color: const Color(0xFFFFFFFF)
              .withValues(alpha: dark ? 0.16 : 0.55),
          width: 1.1,
        ),
        boxShadow: shadows,
      ),
      child: content,
    );
  }
}

// ---- UiLocalizations -------------------------------------------------------

const Map<String, List<String>> _uiStrings = {
  // key: [en, zh, fr, de, vi]
  'back': ['Back', '返回', 'Retour', 'Zurück', 'Quay lại'],
  'cancel': ['Cancel', '取消', 'Annuler', 'Abbrechen', 'Hủy'],
  'clearSearch': ['Clear search', '清除搜索', 'Effacer la recherche', 'Suche löschen', 'Xóa tìm kiếm'],
  'close': ['Close', '关闭', 'Fermer', 'Schließen', 'Đóng'],
  'copy': ['Copy', '复制', 'Copier', 'Kopieren', 'Sao chép'],
  'cut': ['Cut', '剪切', 'Couper', 'Ausschneiden', 'Cắt'],
  'dialog': ['Dialog', '对话框', 'Boîte de dialogue', 'Dialog', 'Hộp thoại'],
  'hidePassword': ['Hide password', '隐藏密码', 'Masquer le mot de passe', 'Passwort ausblenden', 'Ẩn mật khẩu'],
  'more': ['More', '更多', 'Plus', 'Mehr', 'Thêm'],
  'noSearchResults': ['No matching results', '无匹配结果', 'Aucun résultat', 'Keine Treffer', 'Không có kết quả'],
  'paste': ['Paste', '粘贴', 'Coller', 'Einfügen', 'Dán'],
  'reset': ['Reset', '重置', 'Réinitialiser', 'Zurücksetzen', 'Đặt lại'],
  'select': ['Select', '选择', 'Sélectionner', 'Auswählen', 'Chọn'],
  'search': ['Search', '搜索', 'Rechercher', 'Suchen', 'Tìm kiếm'],
  'selectAll': ['Select all', '全选', 'Tout sélectionner', 'Alles auswählen', 'Chọn tất cả'],
  'showLess': ['Collapse', '收起', 'Réduire', 'Einklappen', 'Thu gọn'],
  'showMore': ['Expand', '展开', 'Développer', 'Ausklappen', 'Mở rộng'],
  'showPassword': ['Show password', '显示密码', 'Afficher le mot de passe', 'Passwort anzeigen', 'Hiện mật khẩu'],
  'sort': ['Sort', '排序', 'Trier', 'Sortieren', 'Sắp xếp'],
  'submit': ['Submit', '提交', 'Valider', 'Absenden', 'Gửi'],
};

class VctUiLocalizations extends UiLocalizations {
  VctUiLocalizations(this.lang);

  final AppLanguage lang;

  String _t(String key) {
    final values = _uiStrings[key]!;
    return switch (lang) {
      AppLanguage.english => values[0],
      AppLanguage.chinese => values[1],
      AppLanguage.french => values[2],
      AppLanguage.german => values[3],
      AppLanguage.vietnamese => values[4],
    };
  }

  @override
  String get back => _t('back');
  @override
  String get cancel => _t('cancel');
  @override
  String get clearSearch => _t('clearSearch');
  @override
  String get close => _t('close');
  @override
  String get copy => _t('copy');
  @override
  String get cut => _t('cut');
  @override
  String get dialog => _t('dialog');
  @override
  String get hidePassword => _t('hidePassword');
  @override
  String get more => _t('more');
  @override
  String get noSearchResults => _t('noSearchResults');
  @override
  String get paste => _t('paste');
  @override
  String get reset => _t('reset');
  @override
  String get select => _t('select');
  @override
  String get search => _t('search');
  @override
  String get selectAll => _t('selectAll');
  @override
  String get showLess => _t('showLess');
  @override
  String get showMore => _t('showMore');
  @override
  String get showPassword => _t('showPassword');
  @override
  String get sort => _t('sort');
  @override
  String get submit => _t('submit');
}

class VctLocalizationsDelegate extends LocalizationsDelegate<UiLocalizations> {
  const VctLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<UiLocalizations> load(Locale locale) {
    final lang = switch (locale.languageCode) {
      'zh' => AppLanguage.chinese,
      'fr' => AppLanguage.french,
      'de' => AppLanguage.german,
      'vi' => AppLanguage.vietnamese,
      _ => AppLanguage.english,
    };
    return SynchronousFuture<UiLocalizations>(VctUiLocalizations(lang));
  }

  @override
  bool shouldReload(VctLocalizationsDelegate old) => false;
}
