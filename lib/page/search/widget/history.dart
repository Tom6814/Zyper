import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/page/search/method/on_search.dart';
import 'package:zephyr/util/device_watch.dart';

class HistoryWidget extends StatefulWidget {
  const HistoryWidget({super.key});

  @override
  State<HistoryWidget> createState() => _HistoryWidgetState();
}

class _HistoryWidgetState extends State<HistoryWidget> {
  bool _isNewestFirst = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final globalSettingState = context.watch<GlobalSettingCubit>().state;
    final watchMode = isWatch(context);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            watchMode ? 8 : 16,
            watchMode ? 6 : 12,
            4,
            0,
          ),
          child: Row(
            children: [
              Text(
                '搜索历史',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: watchMode ? 13 : null,
                ),
              ),
              const Spacer(),

              // 排序按钮
              if (globalSettingState.searchHistory.isNotEmpty) ...[
                _buildSortButton(),

                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: '清空历史',
                  color: colorScheme.outline,
                  onPressed: _resetHistory,
                ),
              ],
            ],
          ),
        ),

        // --- 3. 历史记录内容区域 ---
        Expanded(
          child: globalSettingState.searchHistory.isEmpty
              ? _buildEmpty()
              : _buildHistoryList(globalSettingState.searchHistory),
        ),
      ],
    );
  }

  Widget _buildSortButton() {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: _isNewestFirst ? "当前：最近搜索在前" : "当前：最早搜索在前",
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 36),
        ),
        icon: Icon(
          _isNewestFirst ? Icons.history : Icons.history_toggle_off, // 图标随状态变
          size: 18,
          color: colorScheme.primary,
        ),
        label: Text(
          _isNewestFirst ? "时间倒序" : "时间正序",
          style: TextStyle(fontSize: 12, color: colorScheme.primary),
        ),
        onPressed: () {
          setState(() {
            _isNewestFirst = !_isNewestFirst;
          });
        },
      ),
    );
  }

  Widget _buildEmpty() {
    final watchMode = isWatch(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.manage_search,
            size: watchMode ? 42 : 64,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          const SizedBox(height: 16),
          Text(
            "暂无搜索记录",
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(List<String> historyList) {
    final watchMode = isWatch(context);
    final sortedHistory = _isNewestFirst
        ? historyList
        : historyList.reversed.toList();
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: watchMode ? 8 : 16,
        vertical: watchMode ? 5 : 8,
      ),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: watchMode ? 7.0 : 12.0,
          runSpacing: watchMode ? 7.0 : 12.0,
          alignment: WrapAlignment.start,
          children: sortedHistory.map((historyItem) {
            final splitItem = historyItem.split("&&");
            final keyword = splitItem.first;
            final url = splitItem.last;

            return GestureDetector(
              onLongPress: () => _deleteSingle(historyItem),
              child: InputChip(
                label: Text(keyword),
                labelStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: watchMode ? 11 : 14,
                ),
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerLow,
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  width: 1.0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
                onPressed: () => onSearch(context, keyword, url: url),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  void _deleteSingle(String historyItem) {
    final globalSettingCubit = context.read<GlobalSettingCubit>();
    final List<String> newHistory = List.from(
      globalSettingCubit.state.searchHistory,
    );
    newHistory.remove(historyItem);
    globalSettingCubit.updateState(
      (current) => current.copyWith(searchHistory: newHistory),
    );
  }

  void _resetHistory() {
    final globalSettingCubit = context.read<GlobalSettingCubit>();
    globalSettingCubit.resetState(
      (current, defaults) =>
          current.copyWith(searchHistory: defaults.searchHistory),
    );
  }
}
