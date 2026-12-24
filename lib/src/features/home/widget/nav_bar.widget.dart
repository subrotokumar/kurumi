import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kurumi/src/core/utils/utils.functions.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kurumi/src/features/home/homepage.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

class NavBar extends ConsumerStatefulWidget {
  const NavBar({required this.pageController, super.key});
  final PageController pageController;

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _NavBarState();
}

class _NavBarState extends ConsumerState<NavBar> {
  late SharedPreferences pref;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    pref = await SharedPreferences.getInstance();
  }

  @override
  Widget build(BuildContext context) {
    void changePage(int n) async {
      final current = ref.read(currentIndex);
      if (current != n) {
        ref.read(currentIndex.notifier).update((state) => n);
        if (pref.getBool('allowAnimation') ?? false) {
          widget.pageController.animateToPage(
            n,
            duration: Duration(
              milliseconds: (current - n).abs() > 2 ? 500 : 200,
            ),
            curve: Curves.fastOutSlowIn,
          );
        } else {
          widget.pageController.jumpToPage(n);
        }
        HapticFeedback.lightImpact();
      }
    }

    final current = ref.watch(currentIndex);
    final isNavVisible = ref.watch(navBarVisibilityProvider);
    double width = MediaQuery.of(context).size.width;
    final icons = [
      PhosphorIcons.house,
      PhosphorIcons.cat,
      PhosphorIcons.notebook,
      PhosphorIcons.bell,
      PhosphorIcons.user,
    ];
    final iconsFill = [
      PhosphorIconsFill.house,
      PhosphorIconsFill.cat,
      PhosphorIconsFill.notebook,
      PhosphorIconsFill.bell,
      PhosphorIconsFill.user,
    ];
    return AnimatedSlide(
      duration: const Duration(milliseconds: 300),
      offset: isNavVisible ? Offset.zero : const Offset(0, 2),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: isNavVisible ? 1 : 0,
        child: SizedBox(
          width: isTablet ? 350 : width - 60,
          child: LiquidGlassLayer(
            settings: LiquidGlassSettings.ios27RegularDark(frost: 1),
            child: LiquidGlass(
              shape: LiquidRoundedSuperellipse(borderRadius: 30),
              child: Container(
                color: Colors.black54,
                padding: EdgeInsets.all(2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // IconButton(
                    //   icon: Icon(Icons.catching_pokemon),
                    //   onPressed: () {
                    //     NotificationService.fetch(checkLast: false);
                    //   },
                    // ),
                    for (int i = 0; i < 5; i++)
                      Builder(
                        builder: (context) {
                          final isActive = current == i;
                          final iconBackgroud = isActive
                              ? Colors.white.withValues(alpha: 0.3)
                              : Colors.transparent;
                          return IconButton(
                            splashRadius: 24,
                            onPressed: () {
                              changePage(i);
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: iconBackgroud,
                              fixedSize: Size(60, 25),
                            ),
                            iconSize: 24,
                            isSelected: isActive,
                            selectedIcon: Icon(iconsFill.elementAt(i)),
                            color: Colors.white,
                            icon: Icon(icons.elementAt(i)),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
