import 'package:flutter/material.dart';

class WatchHomeHeader extends StatelessWidget {
  final String sourceTitle;
  final Color sourceColor;
  final bool canSwitchSource;
  final VoidCallback onSearch;
  final VoidCallback onSwitchSource;
  final VoidCallback onDownloads;

  const WatchHomeHeader({
    super.key,
    required this.sourceTitle,
    required this.sourceColor,
    required this.canSwitchSource,
    required this.onSearch,
    required this.onSwitchSource,
    required this.onDownloads,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 5),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.48),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: sourceColor,
                  borderRadius: BorderRadius.circular(15),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'Z',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Zyper',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                      ),
                    ),
                    Text(
                      sourceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _WatchHeaderAction(
                key: const ValueKey('watch-home-downloads'),
                icon: Icons.download_rounded,
                tooltip: '下载任务',
                onPressed: onDownloads,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 39,
                  child: FilledButton.icon(
                    key: const ValueKey('watch-home-search'),
                    onPressed: onSearch,
                    icon: const Icon(Icons.search_rounded, size: 21),
                    label: const Text(
                      '搜索漫画',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ),
              if (canSwitchSource) ...[
                const SizedBox(width: 7),
                _WatchHeaderAction(
                  key: const ValueKey('watch-home-switch-source'),
                  icon: Icons.compare_arrows_rounded,
                  tooltip: '切换图源',
                  onPressed: onSwitchSource,
                  size: 39,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _WatchHeaderAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  const _WatchHeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: size >= 38 ? 21 : 19),
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          minimumSize: Size(size, size),
          maximumSize: Size(size, size),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}
