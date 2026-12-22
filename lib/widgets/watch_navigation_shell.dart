import 'package:flutter/material.dart';

class WatchNavigationShell extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<Widget> children;

  const WatchNavigationShell({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.children,
  });

  static const destinations = [
    (Icons.home_outlined, Icons.home, '首页'),
    (Icons.leaderboard_outlined, Icons.leaderboard, '排行'),
    (Icons.menu_book_outlined, Icons.menu_book_sharp, '书架'),
    (Icons.more_horiz_outlined, Icons.more_horiz, '更多'),
  ];

  @override
  State<WatchNavigationShell> createState() => _WatchNavigationShellState();
}

class _WatchNavigationShellState extends State<WatchNavigationShell> {
  late final Set<int> _loadedIndices = {widget.selectedIndex};

  @override
  void didUpdateWidget(WatchNavigationShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadedIndices.add(widget.selectedIndex);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            // 手表内存有限：首次切换到某个 tab 时才构建它，避免启动时
            // 同时初始化首页、排行、书架和更多四棵业务树。
            child: IndexedStack(
              index: widget.selectedIndex,
              children: List.generate(widget.children.length, (index) {
                if (!_loadedIndices.contains(index)) {
                  return const SizedBox.shrink();
                }
                return widget.children[index];
              }),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                border: Border(
                  top: BorderSide(color: theme.dividerColor, width: 0.5),
                ),
              ),
              child: Row(
                children: List.generate(
                  WatchNavigationShell.destinations.length,
                  (index) {
                    final selected = widget.selectedIndex == index;
                    final item = WatchNavigationShell.destinations[index];
                    final color = selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.72);

                    return Expanded(
                      child: InkWell(
                        key: ValueKey('watch-nav-$index'),
                        onTap: () => widget.onDestinationSelected(index),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              selected ? item.$2 : item.$1,
                              size: 20,
                              color: color,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              item.$3,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 8.5,
                                height: 1,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
