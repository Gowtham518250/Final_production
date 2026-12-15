import 'package:flutter/material.dart';

/// Project-owned design tokens for Retail Mind, mounted as a single immutable
/// [ThemeExtension] on `ThemeData.extensions` (Light, Dark, High-Contrast).
///
/// Widgets read colors, spacing, radii, and motion from `context.tokens` rather
/// than hardcoding hex values or reinventing tokens per screen.
@immutable
class RetailTokens extends ThemeExtension<RetailTokens> {
  const RetailTokens({
    required this.surfaceCanvas,
    required this.surfaceCard,
    required this.surfaceCardElevated,
    required this.surfaceSubtle,
    required this.surfaceField,
    required this.heroNavyStart,
    required this.heroNavyMid,
    required this.heroNavyEnd,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textInverse,
    required this.brandPrimary,
    required this.brandPrimaryDark,
    required this.brandTint,
    required this.brandNavyCta,
    required this.brandAccentTeal,
    required this.statusSuccess,
    required this.statusSuccessBg,
    required this.statusWarning,
    required this.statusWarningBg,
    required this.statusDanger,
    required this.statusDangerBg,
    required this.statusInfo,
    required this.disabledOpacity,
  });

  // Surfaces
  final Color surfaceCanvas;
  final Color surfaceCard;
  final Color surfaceCardElevated;
  final Color surfaceSubtle;
  final Color surfaceField;
  final Color heroNavyStart;
  final Color heroNavyMid;
  final Color heroNavyEnd;

  // Borders & Ink
  final Color borderSubtle;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textInverse;

  // Brand & Status
  final Color brandPrimary;
  final Color brandPrimaryDark;
  final Color brandTint;
  final Color brandNavyCta;
  final Color brandAccentTeal;
  final Color statusSuccess;
  final Color statusSuccessBg;
  final Color statusWarning;
  final Color statusWarningBg;
  final Color statusDanger;
  final Color statusDangerBg;
  final Color statusInfo;
  final double disabledOpacity;

  // Shared spacing, radius & motion tokens (non-color design scale)
  static const double spaceXxs = 4.0;
  static const double spaceXs = 8.0;
  static const double spaceSm = 12.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 32.0;

  static const double radiusControl = 12.0;
  static const double radiusField = 14.0;
  static const double radiusCard = 16.0;
  static const double radiusSheet = 20.0;
  static const double radiusHero = 28.0;

  static const Duration durationPress = Duration(milliseconds: 90);
  static const Duration durationStandard = Duration(milliseconds: 220);

  static const double compactBreakpoint = 600.0;
  static const double expandedBreakpoint = 840.0;

  static const RetailTokens light = RetailTokens(
    surfaceCanvas: Color(0xFFF4F6FB),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceCardElevated: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF1F5F9),
    surfaceField: Color(0xFFF7F9FE),
    heroNavyStart: Color(0xFF0F2447),
    heroNavyMid: Color(0xFF1B3A6B),
    heroNavyEnd: Color(0xFF0A1628),
    borderSubtle: Color(0xFFE2E8F0),
    borderStrong: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    textInverse: Color(0xFFFFFFFF),
    brandPrimary: Color(0xFF4F46E5),
    brandPrimaryDark: Color(0xFF4338CA),
    brandTint: Color(0xFFEEF2FF),
    brandNavyCta: Color(0xFF1E3A6E),
    brandAccentTeal: Color(0xFF0D9488),
    statusSuccess: Color(0xFF059669),
    statusSuccessBg: Color(0xFFECFDF5),
    statusWarning: Color(0xFFB45309),
    statusWarningBg: Color(0xFFFFFBEB),
    statusDanger: Color(0xFFDC2626),
    statusDangerBg: Color(0xFFFEF2F2),
    statusInfo: Color(0xFF2563EB),
    disabledOpacity: 0.45,
  );

  static const RetailTokens dark = RetailTokens(
    surfaceCanvas: Color(0xFF0B1120),
    surfaceCard: Color(0xFF111827),
    surfaceCardElevated: Color(0xFF162032),
    surfaceSubtle: Color(0xFF1E293B),
    surfaceField: Color(0xFF162032),
    heroNavyStart: Color(0xFF0F2447),
    heroNavyMid: Color(0xFF162E54),
    heroNavyEnd: Color(0xFF070D19),
    borderSubtle: Color(0xFF24324A),
    borderStrong: Color(0xFF334155),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    textInverse: Color(0xFFFFFFFF),
    brandPrimary: Color(0xFF818CF8),
    brandPrimaryDark: Color(0xFF6366F1),
    brandTint: Color(0xFF1E1B4B),
    brandNavyCta: Color(0xFF4F46E5),
    brandAccentTeal: Color(0xFF2DD4BF),
    statusSuccess: Color(0xFF10B981),
    statusSuccessBg: Color(0xFF064E3B),
    statusWarning: Color(0xFFFBBF24),
    statusWarningBg: Color(0xFF451A03),
    statusDanger: Color(0xFFF87171),
    statusDangerBg: Color(0xFF450A0A),
    statusInfo: Color(0xFF60A5FA),
    disabledOpacity: 0.45,
  );

  static const RetailTokens highContrastLight = RetailTokens(
    surfaceCanvas: Color(0xFFFFFFFF),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceCardElevated: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFE2E8F0),
    surfaceField: Color(0xFFFFFFFF),
    heroNavyStart: Color(0xFF09162D),
    heroNavyMid: Color(0xFF0F2447),
    heroNavyEnd: Color(0xFF050B16),
    borderSubtle: Color(0xFF0F172A),
    borderStrong: Color(0xFF000000),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF0F172A),
    textMuted: Color(0xFF334155),
    textInverse: Color(0xFFFFFFFF),
    brandPrimary: Color(0xFF312E81),
    brandPrimaryDark: Color(0xFF1E1B4B),
    brandTint: Color(0xFFE0E7FF),
    brandNavyCta: Color(0xFF0F2447),
    brandAccentTeal: Color(0xFF0F766E),
    statusSuccess: Color(0xFF065F46),
    statusSuccessBg: Color(0xFFD1FAE5),
    statusWarning: Color(0xFF92400E),
    statusWarningBg: Color(0xFFFEF3C7),
    statusDanger: Color(0xFF991B1B),
    statusDangerBg: Color(0xFFFEE2E2),
    statusInfo: Color(0xFF1D4ED8),
    disabledOpacity: 0.55,
  );

  static const RetailTokens highContrastDark = RetailTokens(
    surfaceCanvas: Color(0xFF000000),
    surfaceCard: Color(0xFF0A0F1A),
    surfaceCardElevated: Color(0xFF111827),
    surfaceSubtle: Color(0xFF1E293B),
    surfaceField: Color(0xFF0A0F1A),
    heroNavyStart: Color(0xFF09162D),
    heroNavyMid: Color(0xFF0F2447),
    heroNavyEnd: Color(0xFF000000),
    borderSubtle: Color(0xFFCBD5E1),
    borderStrong: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFF1F5F9),
    textMuted: Color(0xFFCBD5E1),
    textInverse: Color(0xFF000000),
    brandPrimary: Color(0xFFA5B4FC),
    brandPrimaryDark: Color(0xFF818CF8),
    brandTint: Color(0xFF1E1B4B),
    brandNavyCta: Color(0xFFA5B4FC),
    brandAccentTeal: Color(0xFF5EEAD4),
    statusSuccess: Color(0xFF34D399),
    statusSuccessBg: Color(0xFF064E3B),
    statusWarning: Color(0xFFFCD34D),
    statusWarningBg: Color(0xFF451A03),
    statusDanger: Color(0xFFFCA5A5),
    statusDangerBg: Color(0xFF450A0A),
    statusInfo: Color(0xFF93C5FD),
    disabledOpacity: 0.55,
  );

  static RetailTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<RetailTokens>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  RetailTokens copyWith({
    Color? surfaceCanvas,
    Color? surfaceCard,
    Color? surfaceCardElevated,
    Color? surfaceSubtle,
    Color? surfaceField,
    Color? heroNavyStart,
    Color? heroNavyMid,
    Color? heroNavyEnd,
    Color? borderSubtle,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textInverse,
    Color? brandPrimary,
    Color? brandPrimaryDark,
    Color? brandTint,
    Color? brandNavyCta,
    Color? brandAccentTeal,
    Color? statusSuccess,
    Color? statusSuccessBg,
    Color? statusWarning,
    Color? statusWarningBg,
    Color? statusDanger,
    Color? statusDangerBg,
    Color? statusInfo,
    double? disabledOpacity,
  }) {
    return RetailTokens(
      surfaceCanvas: surfaceCanvas ?? this.surfaceCanvas,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceCardElevated: surfaceCardElevated ?? this.surfaceCardElevated,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      surfaceField: surfaceField ?? this.surfaceField,
      heroNavyStart: heroNavyStart ?? this.heroNavyStart,
      heroNavyMid: heroNavyMid ?? this.heroNavyMid,
      heroNavyEnd: heroNavyEnd ?? this.heroNavyEnd,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textInverse: textInverse ?? this.textInverse,
      brandPrimary: brandPrimary ?? this.brandPrimary,
      brandPrimaryDark: brandPrimaryDark ?? this.brandPrimaryDark,
      brandTint: brandTint ?? this.brandTint,
      brandNavyCta: brandNavyCta ?? this.brandNavyCta,
      brandAccentTeal: brandAccentTeal ?? this.brandAccentTeal,
      statusSuccess: statusSuccess ?? this.statusSuccess,
      statusSuccessBg: statusSuccessBg ?? this.statusSuccessBg,
      statusWarning: statusWarning ?? this.statusWarning,
      statusWarningBg: statusWarningBg ?? this.statusWarningBg,
      statusDanger: statusDanger ?? this.statusDanger,
      statusDangerBg: statusDangerBg ?? this.statusDangerBg,
      statusInfo: statusInfo ?? this.statusInfo,
      disabledOpacity: disabledOpacity ?? this.disabledOpacity,
    );
  }

  @override
  RetailTokens lerp(ThemeExtension<RetailTokens>? other, double t) {
    if (other is! RetailTokens) return this;
    return RetailTokens(
      surfaceCanvas: Color.lerp(surfaceCanvas, other.surfaceCanvas, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceCardElevated:
          Color.lerp(surfaceCardElevated, other.surfaceCardElevated, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      surfaceField: Color.lerp(surfaceField, other.surfaceField, t)!,
      heroNavyStart: Color.lerp(heroNavyStart, other.heroNavyStart, t)!,
      heroNavyMid: Color.lerp(heroNavyMid, other.heroNavyMid, t)!,
      heroNavyEnd: Color.lerp(heroNavyEnd, other.heroNavyEnd, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textInverse: Color.lerp(textInverse, other.textInverse, t)!,
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      brandPrimaryDark: Color.lerp(brandPrimaryDark, other.brandPrimaryDark, t)!,
      brandTint: Color.lerp(brandTint, other.brandTint, t)!,
      brandNavyCta: Color.lerp(brandNavyCta, other.brandNavyCta, t)!,
      brandAccentTeal: Color.lerp(brandAccentTeal, other.brandAccentTeal, t)!,
      statusSuccess: Color.lerp(statusSuccess, other.statusSuccess, t)!,
      statusSuccessBg: Color.lerp(statusSuccessBg, other.statusSuccessBg, t)!,
      statusWarning: Color.lerp(statusWarning, other.statusWarning, t)!,
      statusWarningBg: Color.lerp(statusWarningBg, other.statusWarningBg, t)!,
      statusDanger: Color.lerp(statusDanger, other.statusDanger, t)!,
      statusDangerBg: Color.lerp(statusDangerBg, other.statusDangerBg, t)!,
      statusInfo: Color.lerp(statusInfo, other.statusInfo, t)!,
      disabledOpacity:
          disabledOpacity + (other.disabledOpacity - disabledOpacity) * t,
    );
  }
}

extension RetailTokensX on BuildContext {
  RetailTokens get tokens => RetailTokens.of(this);
}
