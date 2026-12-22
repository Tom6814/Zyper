import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:zephyr/page/ranking_list/widgets/comic_picture.dart';
import 'package:zephyr/type/pipe.dart';
import 'package:zephyr/util/context/context_extensions.dart';
import 'package:zephyr/util/device_watch.dart';
import 'package:zephyr/util/router/router.gr.dart';
import 'package:zephyr/util/sundry.dart';

import '../../../type/enum.dart';
import '../json/leaderboard.dart';

class ComicEntryWidget extends StatefulWidget {
  final String type;
  final Comic comic;

  const ComicEntryWidget({super.key, required this.type, required this.comic});

  @override
  State<ComicEntryWidget> createState() => _ComicEntryWidgetState();
}

class _ComicEntryWidgetState extends State<ComicEntryWidget> {
  String get type => widget.type;

  late String _type;

  Comic get comic => widget.comic;

  @override
  initState() {
    if (type == "H24") {
      _type = "24小时观看量";
    } else if (type == "D7") {
      _type = "一周观看量";
    } else if (type == "D30") {
      _type = "一月观看量";
    } else {
      _type = "总观看量"; // 防止未匹配的情况
    }
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final materialColorScheme = context.theme.colorScheme;

    final watchMode = isWatch(context);
    final double coverWidth = watchMode ? 72.0 : 100.0;
    final double coverHeight = watchMode ? 96.0 : 133.0;

    return GestureDetector(
      onTap: () {
        context.pushRoute(
          ComicInfoRoute(
            comicId: comic.id,
            type: ComicEntryType.normal,
            from: From.bika,
          ),
        );
      },
      child: Container(
        width: ((context.screenWidth / 10) * 9.5),
        margin: EdgeInsets.symmetric(
          horizontal: (context.screenWidth / 10) * 0.25,
          vertical: watchMode ? 4.0 : 6.0,
        ),
        decoration: BoxDecoration(
          color: context.backgroundColor,
          borderRadius: BorderRadius.circular(10.0),
          boxShadow: [
            BoxShadow(
              color: materialColorScheme.secondaryFixedDim,
              spreadRadius: 0,
              blurRadius: 2,
              offset: const Offset(0, 0),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: coverWidth,
              height: coverHeight,
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(10.0),
                  bottomLeft: Radius.circular(10.0),
                ),
                child: ComicPictureWidget(
                  fileServer: comic.thumb.fileServer,
                  path: comic.thumb.path,
                  id: comic.id,
                  pictureType: PictureType.cover,
                  targetWidth: coverWidth,
                  targetHeight: coverHeight,
                ),
              ),
            ),

            Expanded(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: coverHeight),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(watchMode ? 7 : 12, 6, 6, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            comic.title,
                            maxLines: watchMode ? 2 : null,
                            overflow: watchMode ? TextOverflow.ellipsis : null,
                            style: TextStyle(
                              color: context.textColor,
                              fontSize: watchMode ? 13 : 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (comic.author.toString() != '') ...[
                            Text(
                              comic.author.toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: materialColorScheme.primary,
                                fontSize: watchMode ? 11 : 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            _getCategories(comic.categories),
                            maxLines: watchMode ? 2 : null,
                            overflow: watchMode ? TextOverflow.ellipsis : null,
                            style: TextStyle(
                              color: context.textColor.withValues(alpha: 0.8),
                              fontSize: watchMode ? 10 : 12,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8.0,
                        runSpacing: 4.0,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.favorite,
                                color: Colors.red,
                                size: watchMode ? 15.0 : 20.0,
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                "$_type：${comic.leaderboardCount}",
                                style: TextStyle(fontSize: watchMode ? 10 : 12),
                              ),
                            ],
                          ),

                          if (comic.finished)
                            Text(
                              "完结",
                              style: TextStyle(
                                color: materialColorScheme.tertiary,
                                fontSize: watchMode ? 10 : 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getCategories(List<String>? categories) {
    if (categories == null || categories.isEmpty) {
      return "";
    }
    String temp = "";
    for (var category in categories) {
      temp += "$category ";
    }
    return "分类: ${temp.let(t2s)}";
  }
}
