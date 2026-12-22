import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    final colorScheme = theme.colorScheme;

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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 7),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: List.generate(
                      WatchNavigationShell.destinations.length,
                      (index) => Expanded(
                        child: _WatchNavigationItem(
                          index: index,
                          selected: widget.selectedIndex == index,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onDestinationSelected(index);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WatchNavigationItem extends StatelessWidget {
  final int index;
  final bool selected;
  final VoidCallback onTap;

  const _WatchNavigationItem({
    required this.index,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final item = WatchNavigationShell.destinations[index];
    final foreground = selected
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: selected ? colorScheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('watch-nav-$index'),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? item.$2 : item.$1, size: 21, color: foreground),
              const SizedBox(height: 2),
              Text(
                item.$3,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 9,
                  height: 1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
