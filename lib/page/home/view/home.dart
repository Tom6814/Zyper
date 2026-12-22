import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/page/bookshelf/models/events.dart';
import 'package:zephyr/page/home/category.dart';
import 'package:zephyr/page/home/widgets/watch_home_header.dart';
import 'package:zephyr/page/jm/jm_promote/view/jm_promote.dart';
import 'package:zephyr/page/search/cubit/search_cubit.dart';
import 'package:zephyr/type/enum.dart';

import '../../../config/global/global.dart';
import '../../../util/device_watch.dart';
import '../../../util/router/router.gr.dart';

@RoutePage()
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final globalSettingState = context.watch<GlobalSettingCubit>().state;
    final watchMode = isWatch(context);

    return Scaffold(
      appBar: watchMode
          ? null
          : AppBar(
              title: Text(
                globalSettingState.comicChoice == 1 ? "哔咔漫画" : "禁漫首页",
              ),
              actions: [
                IconButton(icon: const Icon(Icons.search), onPressed: search),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) {
                    if (value == 'switch_source') {
                      _switchComic();
                    } else if (value == 'downloads') {
                      context.pushRoute(DownloadTaskRoute());
                    }
                  },
                  itemBuilder: (context) => [
                    if (!globalSettingState.disableBika)
                      const PopupMenuItem<String>(
                        value: 'switch_source',
                        child: Row(
                          children: [
                            Icon(Icons.compare_arrows),
                            SizedBox(width: 8),
                            Text("切换图源"),
                          ],
                        ),
                      ),
                    const PopupMenuItem<String>(
                      value: 'downloads',
                      child: Row(
                        children: [
                          Icon(Icons.download),
                          SizedBox(width: 8),
                          Text("下载任务"),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (watchMode)
              WatchHomeHeader(
                sourceTitle: globalSettingState.comicChoice == 1
                    ? '哔咔漫画'
                    : '禁漫天堂',
                sourceColor: globalSettingState.comicChoice == 1
                    ? Colors.pink
                    : Colors.orange,
                canSwitchSource: !globalSettingState.disableBika,
                onSearch: search,
                onSwitchSource: _switchComic,
                onDownloads: () => context.pushRoute(DownloadTaskRoute()),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async => eventBus.fire(RefreshCategories()),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: globalSettingState.disableBika || watchMode
          ? null
          : FloatingActionButton(
              heroTag: const ValueKey('switch_comic'),
              onPressed: _switchComic,
              child: const Icon(Icons.compare_arrows),
            ),
    );
  }

  Widget _buildBody() {
    final globalSettingState = context.watch<GlobalSettingCubit>().state;

    // 使用 Key 确保完全重建
    if (globalSettingState.comicChoice == 1) {
      return ListView(
        key: const ValueKey('bika_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        controller: scrollControllers['category']!,
        children: const [KeywordPage(), CategoryWidget()],
      );
    } else {
      return const JmPromotePage(key: ValueKey('jm_promote'));
    }
  }

  void _switchComic() {
    final globalSettingCubit = context.read<GlobalSettingCubit>();

    if (globalSettingCubit.state.comicChoice == 1) {
      globalSettingCubit.updateState(
        (current) => current.copyWith(comicChoice: 2),
      );
    } else {
      globalSettingCubit.updateState(
        (current) => current.copyWith(comicChoice: 1),
      );
    }

    eventBus.fire(BookShelfEvent());
  }

  void search() {
    final globalSettingState = context.read<GlobalSettingCubit>().state;

    if (isWatch(context)) {
      final from =
          globalSettingState.disableBika || globalSettingState.comicChoice != 1
          ? From.jm
          : From.bika;
      context.pushRoute(
        SearchRoute(
          searchState: SearchStates.initial(context).copyWith(from: from),
        ),
      );
      return;
    }

    if (globalSettingState.disableBika) {
      context.pushRoute(
        SearchRoute(
          searchState: SearchStates.initial(context).copyWith(from: From.jm),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          children: [
            SimpleDialogOption(
              onPressed: () {
                context.pop();
                context.pushRoute(
                  SearchRoute(
                    searchState: SearchStates.initial(
                      context,
                    ).copyWith(from: From.bika),
                  ),
                );
              },
              child: const Chip(
                label: Text("哔咔漫画"),
                backgroundColor: Colors.pink,
                labelStyle: TextStyle(color: Colors.white),
              ),
            ),
            SimpleDialogOption(
              onPressed: () {
                context.pop();
                context.pushRoute(
                  SearchRoute(
                    searchState: SearchStates.initial(
                      context,
                    ).copyWith(from: From.jm),
                  ),
                );
              },
              child: const Chip(
                label: Text("禁漫天堂"),
                backgroundColor: Colors.orange,
                labelStyle: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }
}
