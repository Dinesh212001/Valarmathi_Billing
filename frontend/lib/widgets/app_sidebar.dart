import 'package:flutter/material.dart';

class AppSidebar extends StatelessWidget {
  final int selectedIndex;
  final List<String> menuItems;
  final List<IconData> menuIcons;
  final Function(int) onMenuSelected;

  /// Menu indexes to show (role based). Null shows everything.
  final List<int>? visibleIndices;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.menuItems,
    required this.menuIcons,
    required this.onMenuSelected,
    this.visibleIndices,
  });

  static const Color _navyTop = Color(0xFF082F52);
  static const Color _navyBottom = Color(0xFF052541);
  static const Color _lime = Color(0xFF7DDB22);
  static const Color _active = Color(0xFF174E50);

  @override
  Widget build(BuildContext context) {
    final indices =
        visibleIndices ?? List<int>.generate(menuItems.length, (i) => i);
    final sidebarHeight = MediaQuery.of(context).size.height;
    final compactSidebar = sidebarHeight < 850;

    // Compact footer like the reference image. It is kept separate from
    // the scrollable menu, so it cannot cover or overlap navigation items.
    final footerHeight = (sidebarHeight * 0.20).clamp(125.0, 175.0).toDouble();
    final menuItemHeight = compactSidebar ? 32.0 : 35.0;
    final menuItemGap = compactSidebar ? 2.0 : 3.0;

    return Container(
      width: 260,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navyTop, _navyBottom],
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: compactSidebar ? 16 : 20),

          // Company logo and name (kept unchanged)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/valarmathi_industries_logo.png',
                  width: 65,
                  height: 48,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Valarmathi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF2D9BE8),
                          fontFamily: 'Georgia',
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'INDUSTRIES',
                        maxLines: 1,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: compactSidebar ? 14 : 22),

          // Navigation menu scrolls independently above the furniture footer.
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              itemCount: indices.length,
              itemBuilder: (context, listIndex) {
                final index = indices[listIndex];
                final isSelected = selectedIndex == index;

                return Padding(
                  padding: EdgeInsets.only(bottom: menuItemGap),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () => onMenuSelected(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: menuItemHeight,
                        padding: EdgeInsets.symmetric(
                          horizontal: compactSidebar ? 11 : 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? _active : Colors.transparent,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isSelected
                                ? _lime.withOpacity(0.62)
                                : Colors.transparent,
                            width: 1.1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              menuIcons[index],
                              size: compactSidebar ? 18 : 20,
                              color: isSelected
                                  ? _lime
                                  : const Color(0xFFD5E2EF),
                            ),
                            SizedBox(width: compactSidebar ? 10 : 12),
                            Expanded(
                              child: Text(
                                menuItems[index],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFFD5E2EF),
                                  fontSize: compactSidebar ? 12.5 : 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Small full-width footer image, matching the reference layout.
          SizedBox(
            width: double.infinity,
            height: footerHeight,
            child: ClipRect(
              child: Image.asset(
                'assets/images/sidebar_furniture_footer.png',
                width: double.infinity,
                height: footerHeight,
                fit: BoxFit.fill,
                alignment: Alignment.bottomCenter,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.bottomCenter,
                    child: const Text(
                      'Crafting Quality.\nBuilding Comfort.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
