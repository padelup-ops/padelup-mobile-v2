import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Side inset that keeps full-width content at most [maxWidth] wide and
/// centered on wide screens (unfolded foldables, tablets, landscape).
///
/// Returns [min] on screens narrower than `maxWidth + 2 * min` (every phone
/// with the values used in this app), so phone layouts are unchanged.
double responsiveSideInset(
  BuildContext context, {
  required double min,
  required double maxWidth,
}) {
  final width = MediaQuery.sizeOf(context).width;
  return math.max(min, (width - maxWidth) / 2);
}

/// Padding for a full-width scrollable form or reading screen that keeps its
/// content at most [maxWidth] wide and centered on wide screens.
///
/// On phones it is exactly
/// `EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical)`. The
/// scroll view itself stays full width, so it still scrolls when dragged from
/// the side margins.
EdgeInsets responsiveFormPadding(
  BuildContext context, {
  double horizontal = 24,
  double vertical = 24,
  double maxWidth = 520,
}) {
  final side = responsiveSideInset(context, min: horizontal, maxWidth: maxWidth);
  return EdgeInsets.symmetric(horizontal: side, vertical: vertical);
}
