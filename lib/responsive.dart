import 'package:flutter/material.dart';

/// Responsive design helper class for adaptive UI scaling
class Responsive {
  static late double screenWidth;
  static late double screenHeight;
  static late double blockSizeHorizontal;
  static late double blockSizeVertical;
  static late TextScaler _textScaler;

  /// Legacy compatibility scale factor derived from [MediaQuery.textScalerOf].
  static double get textScaleFactor => _textScaler.scale(1.0);

  /// Initialize responsive values - call this in main.dart MaterialApp
  static void init(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    screenWidth = size.width;
    screenHeight = size.height;
    blockSizeHorizontal = screenWidth / 100;
    blockSizeVertical = screenHeight / 100;
    _textScaler = MediaQuery.textScalerOf(context);
  }

  /// Get responsive height (percentage of screen height)
  static double getHeight(double percentage) {
    return blockSizeVertical * percentage;
  }

  /// Get responsive width (percentage of screen width)
  static double getWidth(double percentage) {
    return blockSizeHorizontal * percentage;
  }

  /// Get responsive font size using nonlinear [TextScaler]
  static double getFontSize(double size) {
    return _textScaler.scale(size);
  }

  /// Determine if device is in portrait mode
  static bool isPortrait(BuildContext context) {
    return MediaQuery.sizeOf(context).height >= MediaQuery.sizeOf(context).width;
  }

  /// Determine if device is in landscape mode
  static bool isLandscape(BuildContext context) {
    return MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;
  }

  /// Check if device is mobile (width < 600)
  static bool isMobile(BuildContext context) {
    return MediaQuery.sizeOf(context).width < 600;
  }

  /// Check if device is tablet (width >= 600 and < 840..1200)
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= 600 && width < 1200;
  }

  /// Check if device is desktop (width >= 1200)
  static bool isDesktop(BuildContext context) {
    return MediaQuery.sizeOf(context).width >= 1200;
  }

  /// Get padding based on device size
  static EdgeInsets getDefaultPadding(BuildContext context) {
    if (isMobile(context)) {
      return EdgeInsets.all(Responsive.getWidth(4));
    } else if (isTablet(context)) {
      return EdgeInsets.all(Responsive.getWidth(3));
    } else {
      return EdgeInsets.all(Responsive.getWidth(2));
    }
  }

  /// Get button height based on device size
  static double getButtonHeight(BuildContext context) {
    if (isMobile(context)) {
      return Responsive.getHeight(6);
    } else {
      return Responsive.getHeight(5);
    }
  }
}

/// Extension for easier responsive calls
extension ResponsiveExtension on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  bool get isMobile => Responsive.isMobile(this);
  bool get isTablet => Responsive.isTablet(this);
  bool get isDesktop => Responsive.isDesktop(this);

  double h(double percentage) => Responsive.getHeight(percentage);
  double w(double percentage) => Responsive.getWidth(percentage);
  double fontSize(double size) => Responsive.getFontSize(size);
}
