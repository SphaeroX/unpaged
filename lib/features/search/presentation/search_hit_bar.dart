import 'package:material_ui/material_ui.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Bar under a view while a search hit is shown: the position among the
/// hits (tap to see the list again), previous, next and close.
class SearchHitBar extends StatelessWidget {
  const new({
    required this.index,
    required this.count,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenList,
    required this.onClose,
    super.key,
  });

  /// 0-based position of the shown hit.
  final int index;
  final int count;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenList;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BottomAppBar(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.searchClose,
            icon: const Icon(Icons.close),
            onPressed: onClose,
          ),
          Expanded(
            child: TextButton(
              onPressed: onOpenList,
              child: Text(l10n.searchPosition(index + 1, count)),
            ),
          ),
          IconButton(
            tooltip: l10n.searchPrevious,
            icon: const Icon(Icons.keyboard_arrow_up),
            onPressed: onPrevious,
          ),
          IconButton(
            tooltip: l10n.searchNext,
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
