import 'package:anilist/anilist.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:kurumi/src/core/core.dart';
import 'package:kurumi/src/features/anime/section_widget/media_list_builder.widget.dart';
import 'package:kurumi/src/features/anime/section_widget/sorting_dialog.widget.dart';
import 'package:kurumi/src/features/home/homepage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

class AnimeScreen extends ConsumerStatefulWidget {
  const AnimeScreen({super.key});

  @override
  ConsumerState<AnimeScreen> createState() => _AnimeScreenState();
}

class _AnimeScreenState extends ConsumerState<AnimeScreen> {
  PageController controller = PageController(keepPage: true);

  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SizedBox(
        height: size.height,
        width: size.width,
        child: SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                width: 40,
                color: AppTheme.secondaryColor,
                alignment: Alignment.topCenter,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 60,
                        child: Center(
                          child: IconButton(
                            onPressed: () {
                              context.pushNamed(
                                AppRouteConstant.SearchScreen.name,
                                extra: {'mediaType': GMediaType.ANIME},
                              );
                            },
                            icon: const Icon(Icons.search_rounded),
                          ),
                        ),
                      ),
                      Gap(5),
                      VerticleNavigationBar(controller: controller),
                    ],
                  ),
                ),
              ),
              Container(
                height: size.height,
                width: size.width - 40,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    Flexible(
                      child: Consumer(
                        builder: (context, ref, child) => PageView(
                          scrollDirection: Axis.horizontal,
                          controller: controller,
                          onPageChanged: (value) => ref
                              .read(animeTabProvider.notifier)
                              .update((state) => value),
                          children: const [
                            MediaListBuilderWidget(
                              status: GMediaListStatus.CURRENT,
                              type: GMediaType.ANIME,
                            ),
                            MediaListBuilderWidget(
                              status: GMediaListStatus.PLANNING,
                              type: GMediaType.ANIME,
                            ),
                            MediaListBuilderWidget(
                              status: GMediaListStatus.COMPLETED,
                              type: GMediaType.ANIME,
                            ),
                            MediaListBuilderWidget(
                              status: GMediaListStatus.PAUSED,
                              type: GMediaType.ANIME,
                            ),
                            MediaListBuilderWidget(
                              status: GMediaListStatus.DROPPED,
                              type: GMediaType.ANIME,
                            ),
                            MediaListBuilderWidget(
                              status: GMediaListStatus.REPEATING,
                              type: GMediaType.ANIME,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VerticleNavigationBar extends StatelessWidget {
  const VerticleNavigationBar({super.key, required this.controller});

  final PageController controller;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        ref.watch(animeTabProvider);
        return Column(
          children: [
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'Ongoing',
              pageNum: 0,
              ref: ref,
            ),
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'Planning',
              pageNum: 1,
              ref: ref,
            ),
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'Completed',
              pageNum: 2,
              ref: ref,
            ),
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'On Hold',
              pageNum: 3,
              ref: ref,
            ),
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'Dropped',
              pageNum: 4,
              ref: ref,
            ),
            MediaCollectionTypeWidget(
              controller: controller,
              title: 'Repeating',
              pageNum: 5,
              ref: ref,
            ),
            Consumer(
              builder: (context, ref, child) {
                return IconButton(
                  onPressed: () {
                    sortingDialog(
                      context: context,
                      ref: ref,
                      type: GMediaType.ANIME,
                    );
                  },
                  icon: Icon(PhosphorIcons.slidersHorizontal),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class MediaCollectionTypeWidget extends StatelessWidget {
  const MediaCollectionTypeWidget({
    super.key,
    required this.controller,
    required this.title,
    required this.pageNum,
    required this.ref,
  });
  final PageController controller;
  final String title;
  final int pageNum;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    int pageIndex = ref.read(animeTabProvider);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: isSmartwatch ? 0 : 5),
      child: RotatedBox(
        quarterTurns: 3,
        child: TextButton(
          style: TextButton.styleFrom(
            shape: const RoundedRectangleBorder(),
            backgroundColor: pageIndex == pageNum ? Colors.white10 : null,
          ),
          onPressed: () async {
            if (controller.page == pageNum) return;
            HapticFeedback.mediumImpact();
            final pref = await SharedPreferences.getInstance();
            if (pref.getBool('allowAnimation') ?? false) {
              controller.animateToPage(
                pageNum,
                curve: Curves.linear,
                duration: const Duration(milliseconds: 400),
              );
            } else {
              controller.jumpToPage(pageNum);
            }
            ref.read(animeTabProvider.notifier).update((state) => pageNum);
          },
          child: Text(title, style: Poppins(fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
