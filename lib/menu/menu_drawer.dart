import 'package:flutter/material.dart';

import 'menu_style.dart';
import 'styles/classic_menu.dart';
import 'styles/premium_curve_menu.dart';

/// Shared drawer controller. Modules and all actions come from app.dart.
/// Choosing a visual style never changes navigation or module permissions.
class MenuDrawer extends StatelessWidget {
  const MenuDrawer({
    super.key,
    required this.style,
    required this.palette,
    required this.groups,
    required this.modules,
    required this.selectedId,
    required this.businessName,
    required this.appVersion,
    required this.logoAsset,
    required this.topInset,
    required this.onNavigate,
    required this.onLayout,
    required this.onExit,
    required this.onClose,
    required this.onSecretTap,
  });

  final KallahMenuStyle style;
  final MenuPalette palette;
  final List<String> groups;
  final List<MenuModule> modules;
  final String selectedId;
  final String businessName;
  final String appVersion;
  final String logoAsset;
  final double topInset;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLayout;
  final VoidCallback onExit;
  final VoidCallback onClose;
  final VoidCallback onSecretTap;

  bool get _premium => style == KallahMenuStyle.premiumCurve;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _premium ? null : p.sidebar,
        gradient: _premium
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(p.sidebar, p.background, 0.65)!,
                  p.sidebar,
                  Color.lerp(p.sidebar, p.selected, 0.35)!,
                ],
              )
            : null,
      ),
      // Do not add a top SafeArea: wave starts at Android's top inset.
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 142 + topInset,
              child: _premium
                  ? PremiumCurveMenuHeader(
                      palette: p,
                      child: _brandRow(),
                    )
                  : ClassicMenuHeader(
                      palette: p,
                      child: _brandRow(),
                    ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                children: [
                  for (final group in groups)
                    if (modules.any((m) => m.group == group)) ...[
                      _groupHeader(group),
                      for (final module in modules.where((m) => m.group == group))
                        Padding(
                          padding: EdgeInsets.only(bottom: _premium ? 8 : 5),
                          child: _premium
                              ? PremiumCurveMenuTile(
                                  module: module,
                                  palette: p,
                                  selected: selectedId == module.id,
                                  onTap: () => onNavigate(module.id),
                                )
                              : ClassicMenuTile(
                                  module: module,
                                  palette: p,
                                  selected: selectedId == module.id,
                                  onTap: () => onNavigate(module.id),
                                ),
                        ),
                    ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 5),
              child: Column(
                children: [
                  Container(
                    height: 1,
                    color: p.primary.withValues(alpha: 0.21),
                  ),
                  const SizedBox(height: 12),
                  _action(
                    keyName: 'menu-layout',
                    icon: Icons.palette_outlined,
                    title: 'Layout',
                    onTap: onLayout,
                  ),
                  _action(
                    keyName: 'menu-exit',
                    icon: Icons.exit_to_app_outlined,
                    title: 'Exit',
                    onTap: onExit,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 16, 16),
                    child: Text(
                      'KALLAH POS · Version $appVersion',
                      key: const ValueKey('kallah-app-version'),
                      style: TextStyle(fontSize: 11, color: p.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _brandRow() {
    final p = palette;
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: Colors.white,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(39 / 4),
            child: Image.asset(
              logoAsset,
              width: 39,
              height: 39,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Icon(
                Icons.currency_rupee,
                size: 39,
                color: p.primary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Container(
          width: 2,
          height: 42,
          color: p.primary.withValues(alpha: 0.23),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  key: const ValueKey('drawer-secret-access-trigger'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onSecretTap,
                  child: Row(
                    key: const ValueKey('drawer-brand-lockup'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'KALLAH',
                        maxLines: 1,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'POS',
                        maxLines: 1,
                        style: TextStyle(
                          color: p.primary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                businessName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.muted,
                  fontSize: 11,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 3),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: p.selected,
            shape: BoxShape.circle,
          ),
          child: IconButton(
            tooltip: 'Close menu',
            padding: EdgeInsets.zero,
            iconSize: 23,
            icon: Icon(Icons.close_rounded, color: p.primary),
            onPressed: onClose,
          ),
        ),
      ],
    );
  }

  Widget _groupHeader(String group) {
    final p = palette;
    if (!_premium) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 15, 7, 7),
        child: Text(
          group,
          style: TextStyle(
            color: p.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 13, 7, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            group,
            style: TextStyle(
              color: p.primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 41,
                height: 3,
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  color: p.primary.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action({
    required String keyName,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final p = palette;
    if (!_premium) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            key: ValueKey(keyName),
            borderRadius: BorderRadius.circular(9),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: p.primary),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: p.muted),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: (p.card ?? Colors.white).withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          key: ValueKey(keyName),
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: p.primary),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.primary, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
