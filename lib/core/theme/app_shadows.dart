import 'package:flutter/material.dart';

class AppShadows {
  // Diffuse soft modern shadow for pure white cards on white canvas
  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x0C000000), // ~4.7% key shadow
      blurRadius: 18,
      offset: Offset(0, 4),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x05000000), // ~2% ambient diffuse
      blurRadius: 36,
      offset: Offset(0, 10),
      spreadRadius: 0,
    ),
  ];

  // Elevated card shadow (active / hover states)
  static const List<BoxShadow> elevatedCardShadow = [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 22,
      offset: Offset(0, 6),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x08000000),
      blurRadius: 44,
      offset: Offset(0, 14),
      spreadRadius: 0,
    ),
  ];

  // Deep shadow for floating bottom capsule navigation dock
  static const List<BoxShadow> dockShadow = [
    BoxShadow(
      color: Color(0x38000000), // 22% black
      blurRadius: 24,
      offset: Offset(0, 10),
      spreadRadius: 0,
    ),
    BoxShadow(
      color: Color(0x1F000000), // 12% ambient
      blurRadius: 40,
      offset: Offset(0, 16),
      spreadRadius: 0,
    ),
  ];

  // Floating sticky bottom action pod shadow
  static const List<BoxShadow> podShadow = [
    BoxShadow(
      color: Color(0x2E000000),
      blurRadius: 20,
      offset: Offset(0, 8),
      spreadRadius: 0,
    ),
  ];

  // Soft button shadow
  static const List<BoxShadow> buttonShadow = [
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 12,
      offset: Offset(0, 4),
      spreadRadius: 0,
    ),
  ];
}
