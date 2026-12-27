import 'package:flutter/material.dart';

extension UsefulExtensions on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  double get screenHeight => MediaQuery.sizeOf(this).height;

  bool get isSmallPhone => MediaQuery.sizeOf(this).width < 370;

  bool get isIPad => MediaQuery.sizeOf(this).width > 700;

  double get topPadding =>
      MediaQuery.paddingOf(this).top > 0 ? MediaQuery.paddingOf(this).top : 15;

  double get topPaddingRaw => MediaQuery.paddingOf(this).top;

  double get bottomPaddingRaw => MediaQuery.paddingOf(this).bottom;

  double get bottomPadding => MediaQuery.paddingOf(this).bottom > 0
      ? MediaQuery.paddingOf(this).bottom
      : 18;
}

extension ResponsiveSizeExtensions on BuildContext {
  double responsiveSize(double size, {double? min, double? max}) {
    if (size == 0) return 0;
    final double screenWidth = MediaQuery.sizeOf(this).width;
    const double baseWidth = 430.0;

    final double scaled = size * (screenWidth / baseWidth);

    final double resolvedMin = min ?? (size <= 2 ? size * 0.8 : size * 0.72);
    final double resolvedMax = max ?? (size + (size <= 16 ? 4 : 8));
    if (scaled < resolvedMin) {
      return resolvedMin;
    } else if (scaled > resolvedMax) {
      return resolvedMax;
    }

    return scaled;
  }

  double responsiveFontSize(double size, {double? min, double? max}) {
    if (size == 0) return 0;
    final double screenWidth = MediaQuery.sizeOf(this).width;
    const double baseWidth = 430.0;

    final double scaled = size * (screenWidth / baseWidth);

    final double resolvedMin = min ?? (size * 0.82);
    final double resolvedMax = max ?? (size + 4);
    if (scaled < resolvedMin) {
      return resolvedMin;
    } else if (scaled > resolvedMax) {
      return resolvedMax;
    }

    return scaled;
  }
}
