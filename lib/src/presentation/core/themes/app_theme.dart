import 'package:fluent_ui/fluent_ui.dart';

/// 화면 간격과 크기. 장갑을 끼고 누르는 것을 기준으로 한다.
class AppSizes {
  static const double GAP_XS = 4;
  static const double GAP_S = 8;
  static const double GAP_M = 12;
  static const double GAP_L = 16;
  static const double GAP_XL = 24;
  static const double SCREEN_PADDING = 16;

  /// 작은 요소, 버튼과 입력란, 카드와 대화상자, 알약 모양
  static const double RADIUS_S = 8;
  static const double RADIUS_M = 12;
  static const double RADIUS_L = 16;
  static const double RADIUS_FULL = 999;
  static const double BORDER = 1;
  static const double BORDER_STRONG = 2;
  static const double ICON = 24;
  static const double ICON_S = 20;
  static const double ICON_XS = 14;
  static const double TOUCH = 48;
  static const double LABELED_TOUCH = 62;
  static const double PRIMARY_BUTTON = 56;
  static const double PRIMARY_BUTTON_MAX_WIDTH = 440;
  static const double DIALOG_MAX_WIDTH = 560;

  /// 창의 폭에 따라 단 수를 바꾸는 기준
  static const double MEDIUM_WIDTH = 600;
  static const double EXPANDED_WIDTH = 840;

  const AppSizes._();
}

/// 역할로 부르는 색. 스틸 블루가 대표 색이고, 빨강은 녹화와 오류에만 쓴다.
class AppPalette extends ThemeExtension<AppPalette> {
  /// 화면 바탕과 그 위에 놓이는 면(카드, 상단, 하단, 대화상자)
  final Color canvas;
  final Color surface;
  final Color ink;
  final Color sub;

  /// 나눔선과 입력란 테두리
  final Color line;
  final Color lineStrong;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color recording;
  final Color onRecording;
  final Color recordingSoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color neutralSoft;

  /// 원본을 맞추고 남은 여백, 그 위의 글자와 글자 바탕
  final Color letterbox;
  final Color onMedia;
  final Color mediaScrim;

  /// 카드와 대화상자의 깊이. 어두운 화면은 면의 색으로만 구분한다.
  final List<BoxShadow> cardShadows;
  final List<BoxShadow> dialogShadows;

  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.ink,
    required this.sub,
    required this.line,
    required this.lineStrong,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.recording,
    required this.onRecording,
    required this.recordingSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.neutralSoft,
    this.letterbox = const Color(0xFF14171B),
    this.onMedia = const Color(0xFFFFFFFF),
    this.mediaScrim = const Color(0xCC14171B),
    this.cardShadows = const [],
    this.dialogShadows = const [],
  });

  static const AppPalette LIGHT = AppPalette(
    canvas: Color(0xFFF4F6F9),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF17202C),
    sub: Color(0xFF556070),
    line: Color(0xFFDDE2E9),
    lineStrong: Color(0xFF7C8797),
    primary: Color(0xFF2B5788),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0xFFE3ECF6),
    recording: Color(0xFFD3200F),
    onRecording: Color(0xFFFFFFFF),
    recordingSoft: Color(0xFFFDEAE7),
    success: Color(0xFF1E7A45),
    successSoft: Color(0xFFE2F3E9),
    warning: Color(0xFF8A5A00),
    warningSoft: Color(0xFFFCF0D9),
    neutralSoft: Color(0xFFE9EDF2),
    cardShadows: [BoxShadow(color: Color(0x0F17202C), blurRadius: 6, offset: Offset(0, 2))],
    dialogShadows: [BoxShadow(color: Color(0x3317202C), blurRadius: 32, offset: Offset(0, 8))],
  );

  static const AppPalette DARK = AppPalette(
    canvas: Color(0xFF14171B),
    surface: Color(0xFF1C1F24),
    ink: Color(0xFFE8EAED),
    sub: Color(0xFFA9B1BD),
    line: Color(0xFF33383F),
    lineStrong: Color(0xFF7A8494),
    primary: Color(0xFFA7B8D1),
    onPrimary: Color(0xFF14171B),
    primarySoft: Color(0xFF2B3646),
    recording: Color(0xFFFF6A5A),
    onRecording: Color(0xFF14171B),
    recordingSoft: Color(0xFF43231F),
    success: Color(0xFF7CCB95),
    successSoft: Color(0xFF1F3829),
    warning: Color(0xFFE0A14A),
    warningSoft: Color(0xFF3D2F1A),
    neutralSoft: Color(0xFF2A2D32),
  );

  /// 채운 버튼의 모양. 누름과 비활성 표시를 여기서만 정한다.
  ButtonStyle createButtonStyle({
    required Color fill,
    required Color foreground,
    Color? disabledFill,
    Color? borderColor,
    double borderWidth = AppSizes.BORDER,
    double radius = AppSizes.RADIUS_M,
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: AppSizes.GAP_L, vertical: AppSizes.GAP_S),
  }) =>
      ButtonStyle(
        padding: WidgetStatePropertyAll(padding),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.isDisabled) return disabledFill ?? neutralSoft;
          return states.isPressed ? Color.alphaBlend(ink.withValues(alpha: 0.12), fill) : fill;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) => states.isDisabled ? sub : foreground),
        shape: WidgetStateProperty.resolveWith(
          (states) => RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: borderColor == null || states.isDisabled
                ? BorderSide.none
                : BorderSide(color: borderColor, width: borderWidth),
          ),
        ),
      );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) => t < 0.5 || other == null ? this : other;
}

/// 글자 크기와 줄 높이. 폰은 모바일 표준 크기, 태블릿은 보는 거리가 멀어 한 단계 크게 쓴다.
enum AppTypeScale {
  phone(title: (24, 32), subtitle: (20, 28), heading: (18, 26), body: (16, 24), caption: (14, 20), label: (13, 18), nav: (14, 20)),
  tablet(title: (28, 36), subtitle: (22, 30), heading: (20, 28), body: (18, 26), caption: (16, 24), label: (14, 20), nav: (16, 24));

  /// (글자 크기, 줄 높이)
  final (double, double) title;
  final (double, double) subtitle;
  final (double, double) heading;
  final (double, double) body;
  final (double, double) caption;
  final (double, double) label;
  final (double, double) nav;

  const AppTypeScale({
    required this.title,
    required this.subtitle,
    required this.heading,
    required this.body,
    required this.caption,
    required this.label,
    required this.nav,
  });
}

class AppTextStyles {
  static const String FONT_FAMILY = 'Pretendard';

  /// 큰 한글 제목이 벌어져 보이지 않게 글자 크기에 곱하는 자간
  static const double TITLE_SPACING = -0.02;

  /// 텍스트 파일을 그리는 글자. 부위 좌표가 글자 자리에 맞춰지므로 기기 설정을 따르지 않는다.
  static const TextStyle DOCUMENT =
      TextStyle(fontFamily: FONT_FAMILY, fontSize: 20, height: 1.6, color: Color(0xFF17202C));

  /// 테마를 만들기 전에 나오는 시작 화면의 이름
  static const TextStyle SPLASH_TITLE =
      TextStyle(fontFamily: FONT_FAMILY, fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFFFFFFFF));

  const AppTextStyles._();
}

FluentThemeData createAppTheme(
  Brightness brightness, {
  bool isMotionReduced = false,
  AppTypeScale scale = AppTypeScale.phone,
}) {
  final palette = brightness == Brightness.dark ? AppPalette.DARK : AppPalette.LIGHT;
  TextStyle style((double, double) type, FontWeight weight, {double spacing = 0, Color? color}) => TextStyle(
        fontFamily: AppTextStyles.FONT_FAMILY,
        fontSize: type.$1,
        fontWeight: weight,
        height: type.$2 / type.$1,
        letterSpacing: type.$1 * spacing,
        color: color ?? palette.ink,
      );
  final title = style(scale.title, FontWeight.w700, spacing: AppTextStyles.TITLE_SPACING);
  final duration = isMotionReduced ? Duration.zero : const Duration(milliseconds: 180);
  return FluentThemeData(
    brightness: brightness,
    fontFamily: AppTextStyles.FONT_FAMILY,
    accentColor: AccentColor.swatch({'normal': palette.primary}),
    scaffoldBackgroundColor: palette.canvas,
    visualDensity: VisualDensity.standard,
    fasterAnimationDuration: duration,
    fastAnimationDuration: duration,
    extensions: [palette],
    iconTheme: IconThemeData(color: palette.ink, size: AppSizes.ICON),
    typography: Typography.raw(
      display: title,
      titleLarge: title,
      title: title,
      subtitle: style(scale.subtitle, FontWeight.w700, spacing: AppTextStyles.TITLE_SPACING),
      bodyLarge: style(scale.heading, FontWeight.w700, spacing: AppTextStyles.TITLE_SPACING),
      bodyStrong: style(scale.body, FontWeight.w600),
      body: style(scale.body, FontWeight.w400),
      caption: style(scale.caption, FontWeight.w400, color: palette.sub),
    ),
    buttonTheme: ButtonThemeData(
      defaultButtonStyle: palette.createButtonStyle(
        fill: palette.surface,
        foreground: palette.ink,
        borderColor: palette.lineStrong,
      ),
    ),
  );
}

extension AppThemeContext on BuildContext {
  AppPalette get palette => FluentTheme.of(this).extension<AppPalette>()!;

  Typography get typography => FluentTheme.of(this).typography;

  AppTypeScale get typeScale => isPhone ? AppTypeScale.phone : AppTypeScale.tablet;

  /// 배지와 아이콘 버튼에 붙는 작은 이름
  TextStyle get labelStyle => _smallStyle(typeScale.label);

  /// 단계 탭과 하단 메뉴의 이름
  TextStyle get navStyle => _smallStyle(typeScale.nav);

  TextStyle _smallStyle((double, double) type) =>
      typography.caption!.copyWith(fontSize: type.$1, height: type.$2 / type.$1, fontWeight: FontWeight.w600);

  /// 숫자가 바뀌어도 흔들리지 않는 시간 표시
  TextStyle get timeStyle => typography.caption!.copyWith(
        color: palette.ink,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  bool get isPhone => MediaQuery.sizeOf(this).shortestSide < AppSizes.MEDIUM_WIDTH;

  /// 가로로 든 화면. 앱 메뉴를 아래 대신 왼쪽에 둔다.
  bool get isLandscape {
    final size = MediaQuery.sizeOf(this);
    return size.width > size.height && size.width >= AppSizes.MEDIUM_WIDTH;
  }

  /// 폰을 가로로 든 화면. 태블릿 가로처럼 두 단으로 놓되, 높이가 낮아 위아래 줄을 줄인다.
  bool get isPhoneLandscape => isPhone && MediaQuery.sizeOf(this).width >= AppSizes.MEDIUM_WIDTH;
}
