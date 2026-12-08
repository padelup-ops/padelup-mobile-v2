import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../utils/responsive.dart';

class FloatingDockNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  const FloatingDockNavBar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final navItems = [
      _DockItem(icon: Symbols.home_rounded, label: 'Accueil'),
      _DockItem(icon: Symbols.sports_tennis_rounded, label: 'Terrains'),
      _DockItem(icon: Symbols.search_rounded, label: 'Explorer'),
      _DockItem(icon: Symbols.calendar_month_rounded, label: 'Matchs'),
      _DockItem(icon: Symbols.person_rounded, label: 'Profil'),
    ];

    // Same as before on phones; capped at 440 and centered on wide screens
    // (unfolded foldables, tablets) so the five icons don't spread out.
    final side = responsiveSideInset(context, min: 20, maxWidth: 440);

    return Container(
      margin: EdgeInsets.fromLTRB(side, 0, side, 16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.darkDock,
        borderRadius: BorderRadius.circular(36),
        border: Border.all(
          color: const Color(0xFF262626),
          width: 1.0,
        ),
        boxShadow: AppShadows.dockShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(navItems.length, (index) {
          final isSelected = selectedIndex == index;
          final item = navItems[index];

          return GestureDetector(
            onTap: () => onItemSelected(index),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOutCubic,
              width: isSelected ? 48 : 42,
              height: isSelected ? 48 : 42,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primaryLime : const Color(0xFF262626),
                shape: BoxShape.circle,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.primaryLime.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Icon(
                  item.icon,
                  size: isSelected ? 24 : 20,
                  color: isSelected ? AppColors.textOnPrimary : Colors.white,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _DockItem {
  final IconData icon;
  final String label;

  const _DockItem({
    required this.icon,
    required this.label,
  });
}


