import 'package:flutter/material.dart';

/// Stable identifiers, independent of app colour themes and module permissions.
/// Access control is deliberately not decided by this local enum: future paid
/// styles must use verified plan entitlements from the hosting API.
enum MenuStyle {
  classic,
  premiumCurve;

  String get id => switch (this) {
    MenuStyle.classic => 'classic',
    MenuStyle.premiumCurve => 'premium_curve',
  };

  String get title => switch (this) {
    MenuStyle.classic => 'Classic',
    MenuStyle.premiumCurve => 'Premium Curve',
  };

  String get description => switch (this) {
    MenuStyle.classic => 'Simple, clean navigation',
    MenuStyle.premiumCurve => 'Signature curved premium menu',
  };

  /// Display metadata only. Never grant access based on this local value.
  String get minimumPlan => 'mini';

  static MenuStyle fromStorage(String? id) {
    for (final style in MenuStyle.values) {
      if (style.id == id) return style;
    }
    return MenuStyle.premiumCurve;
  }
}

/// Palette supplied by the existing app theme; menu styles must not hardcode
/// their own theme colours.
class MenuPalette {
  const MenuPalette({
    required this.primary,
    required this.secondary,
    required this.ink,
    required this.muted,
    required this.background,
    required this.sidebar,
    required this.selected,
    required this.card,
    required this.onPrimary,
    required this.brightness,
  });

  final Color primary;
  final Color secondary;
  final Color ink;
  final Color muted;
  final Color background;
  final Color sidebar;
  final Color selected;
  final Color? card;
  final Color onPrimary;
  final Brightness brightness;
}

/// Presentation metadata only; enabled modules remain sourced from the
/// existing AppDataProvider and never from menu-style preferences.
class MenuModule {
  const MenuModule({
    required this.id,
    required this.title,
    required this.group,
    required this.icon,
  });

  final String id;
  final String title;
  final String group;
  final IconData icon;
}
