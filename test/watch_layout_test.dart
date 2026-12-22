import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/home/widgets/watch_home_header.dart';
import 'package:zephyr/util/device_watch.dart';
import 'package:zephyr/widgets/watch_navigation_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('detects a 408x502 Android watch form factor', (tester) async {
    tester.view.physicalSize = const Size(408, 502);
    tester.view.devicePixelRatio = 1.6;
    addTearDown(tester.view.reset);

    late bool detected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            detected = isWatch(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(detected, isTrue);
  });

  testWidgets('watch navigation fits small screen and switches tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(408, 502);
    tester.view.devicePixelRatio = 1.6;
    addTearDown(tester.view.reset);

    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: WatchNavigationShell(
          selectedIndex: selected,
          onDestinationSelected: (index) => selected = index,
          children: const [
            Text('home'),
            Text('ranking'),
            Text('bookshelf'),
            Text('more'),
          ],
        ),
      ),
    );

    expect(find.text('首页'), findsOneWidget);
    expect(find.text('排行'), findsOneWidget);
    expect(find.text('书架'), findsOneWidget);
    expect(find.text('更多'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('watch-nav-2')));
    await tester.pump();
    expect(selected, 2);
    expect(tester.takeException(), isNull);
  });
  testWidgets('watch home header fits round watch and exposes large actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(408, 502);
    tester.view.devicePixelRatio = 1.6;
    addTearDown(tester.view.reset);

    var searched = false;
    var switched = false;
    var downloadsOpened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatchHomeHeader(
            sourceTitle: '哔咔漫画',
            sourceColor: Colors.pink,
            canSwitchSource: true,
            onSearch: () => searched = true,
            onSwitchSource: () => switched = true,
            onDownloads: () => downloadsOpened = true,
          ),
        ),
      ),
    );

    expect(find.text('Zyper'), findsOneWidget);
    expect(find.text('搜索漫画'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('watch-home-search')));
    await tester.pump();
    expect(searched, isTrue);

    await tester.tap(find.byKey(const ValueKey('watch-home-switch-source')));
    await tester.pump();
    expect(switched, isTrue);

    await tester.tap(find.byKey(const ValueKey('watch-home-downloads')));
    await tester.pump();
    expect(downloadsOpened, isTrue);
    expect(tester.takeException(), isNull);
  });
}
