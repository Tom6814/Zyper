import 'package:flutter/material.dart';
import 'package:zephyr/widgets/watch_navigation_shell.dart';

void main() {
  runApp(const ZyperWatchPreviewApp());
}

class ZyperWatchPreviewApp extends StatelessWidget {
  const ZyperWatchPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zyper Watch Preview',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffe33535)),
        useMaterial3: true,
      ),
      home: const PreviewDeviceFrame(),
    );
  }
}

class PreviewDeviceFrame extends StatefulWidget {
  const PreviewDeviceFrame({super.key});

  @override
  State<PreviewDeviceFrame> createState() => _PreviewDeviceFrameState();
}

class _PreviewDeviceFrameState extends State<PreviewDeviceFrame> {
  var _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    const logicalSize = Size(255, 313.75);
    const scale = 1.6;

    return Scaffold(
      backgroundColor: const Color(0xff17171c),
      body: Center(
        child: Container(
          width: logicalSize.width * scale + 28,
          height: logicalSize.height * scale + 28,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(42),
            border: Border.all(color: const Color(0xff3c3c46), width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 30, spreadRadius: 4),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              width: logicalSize.width * scale,
              height: logicalSize.height * scale,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: logicalSize.width,
                  height: logicalSize.height,
                  child: MediaQuery(
                    data: const MediaQueryData(
                      size: logicalSize,
                      devicePixelRatio: 1.6,
                    ),
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute(
                        builder: (_) => WatchNavigationShell(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: (index) {
                            setState(() => _selectedIndex = index);
                          },
                          children: const [
                            PreviewHomePage(),
                            PreviewRankingPage(),
                            PreviewBookshelfPage(),
                            PreviewMorePage(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PreviewHomePage extends StatelessWidget {
  const PreviewHomePage({super.key});

  static const items = [
    ('夜航星', Color(0xff364f8f)),
    ('赤色传说', Color(0xff8f3636)),
    ('青空下的猫', Color(0xff3f8f68)),
    ('明日边缘', Color(0xff7963b8)),
    ('都市猎人', Color(0xff9c6535)),
    ('幻梦图书馆', Color(0xff407a80)),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
        child: AppBar(
          toolbarHeight: 44,
          title: const Text('Zyper', style: TextStyle(fontSize: 15)),
          actions: const [
            Icon(Icons.search, size: 20),
            SizedBox(width: 12),
            Icon(Icons.more_vert, size: 20),
            SizedBox(width: 8),
          ],
        ),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 118,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.58,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      PreviewComicDetailPage(title: item.$1, color: item.$2),
                ),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MockCover(title: item.$1, color: item.$2),
                ),
                const SizedBox(height: 3),
                Text(
                  item.$1,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class MockCover extends StatelessWidget {
  final String title;
  final Color color;

  const MockCover({super.key, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
        ),
      ),
      child: Center(
        child: Text(
          title.characters.first,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class PreviewRankingPage extends StatelessWidget {
  const PreviewRankingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
        child: AppBar(
          toolbarHeight: 44,
          title: const Text('排行榜', style: TextStyle(fontSize: 14)),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(8),
        itemCount: 8,
        separatorBuilder: (_, _) => const SizedBox(height: 7),
        itemBuilder: (context, index) => Row(
          children: [
            SizedBox(
              width: 48,
              height: 64,
              child: MockCover(
                title: '${index + 1}',
                color: HSLColor.fromAHSL(
                  1,
                  (index * 42) % 360,
                  0.58,
                  0.42,
                ).toColor(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '热门漫画 ${index + 1}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '今日热度 ${9800 - index * 730}',
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.outline,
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
}

class PreviewBookshelfPage extends StatelessWidget {
  const PreviewBookshelfPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
        child: AppBar(
          toolbarHeight: 44,
          title: const Text('书架', style: TextStyle(fontSize: 14)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: const [
          PreviewShelfTile(title: '夜航星', subtitle: '看到第 12 话 · 68%'),
          PreviewShelfTile(title: '青空下的猫', subtitle: '已下载 4 话'),
          PreviewShelfTile(title: '幻梦图书馆', subtitle: '看到第 3 话 · 12%'),
        ],
      ),
    );
  }
}

class PreviewShelfTile extends StatelessWidget {
  final String title;
  final String subtitle;

  const PreviewShelfTile({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.menu_book_outlined, size: 20),
        title: Text(title, style: const TextStyle(fontSize: 12)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 10)),
        trailing: const Icon(Icons.chevron_right, size: 18),
      ),
    );
  }
}

class PreviewMorePage extends StatelessWidget {
  const PreviewMorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
        child: AppBar(
          toolbarHeight: 44,
          title: const Text('更多', style: TextStyle(fontSize: 14)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: const [
          PreviewShelfTile(title: '账号与图源', subtitle: '哔咔 / 禁漫'),
          PreviewShelfTile(title: '下载任务', subtitle: '低功耗手表模式'),
          PreviewShelfTile(title: '阅读设置', subtitle: '横向分页 · 双击缩放'),
          PreviewShelfTile(title: '关于 Zyper', subtitle: '独立产品线预览'),
        ],
      ),
    );
  }
}

class PreviewComicDetailPage extends StatelessWidget {
  final String title;
  final Color color;

  const PreviewComicDetailPage({
    super.key,
    required this.title,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(42),
        child: AppBar(
          toolbarHeight: 42,
          title: Text(title, style: const TextStyle(fontSize: 14)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                height: 96,
                child: MockCover(title: title, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$title\n\n作者：Zyper Studio\n标签：冒险 / 科幻\n更新：第 128 话',
                  style: const TextStyle(fontSize: 11, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PreviewReaderPage()),
              );
            },
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('继续阅读', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(height: 8),
          for (var i = 1; i <= 8; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 5),
              child: ListTile(
                dense: true,
                title: Text('第 $i 话', style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PreviewReaderPage(),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class PreviewReaderPage extends StatefulWidget {
  const PreviewReaderPage({super.key});

  @override
  State<PreviewReaderPage> createState() => _PreviewReaderPageState();
}

class _PreviewReaderPageState extends State<PreviewReaderPage> {
  var _showChrome = false;
  var _page = 0;

  @override
  Widget build(BuildContext context) {
    final colors = [
      Colors.blueGrey.shade800,
      Colors.deepPurple.shade700,
      Colors.teal.shade700,
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => setState(() => _showChrome = !_showChrome),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              color: colors[_page],
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  mockPanel(),
                  mockPanel(height: 72),
                  mockPanel(height: 54),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: Text(
                '${_page + 1} / ${colors.length}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 10),
              ),
            ),
            if (_showChrome) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 42,
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Expanded(
                        child: Text(
                          '第 1 话',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 86,
                  color: Colors.black54,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            onPressed: _page > 0
                                ? () => setState(() => _page--)
                                : null,
                            icon: const Icon(
                              Icons.skip_previous,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const Icon(Icons.home, color: Colors.white, size: 20),
                          const SizedBox(width: 20),
                          const Icon(Icons.tune, color: Colors.white, size: 20),
                          IconButton(
                            onPressed: _page < colors.length - 1
                                ? () => setState(() => _page++)
                                : null,
                            icon: const Icon(
                              Icons.skip_next,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _page.toDouble(),
                        max: colors.length - 1,
                        divisions: colors.length - 1,
                        onChanged: (value) =>
                            setState(() => _page = value.round()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget mockPanel({double height = 86}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white30),
      ),
    );
  }
}
