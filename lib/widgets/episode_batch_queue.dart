// Fork addition: multiselect "add to queue" for podcast episodes, shared by
// the Episodes feed and a show's episode list sheet.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/library_provider.dart';
import 'overlay_toast.dart';

/// One selected episode: its queue key (`showId-episodeId`) and the card
/// payload the queue needs (a library-item-shaped show with the episode as
/// `recentEpisode`).
typedef QueueableEpisode = ({String key, Map<String, dynamic> item});

/// Adds [episodes] to the queue in the order given.
///
/// [next] false appends them to the end, skipping anything already queued so
/// its place isn't disturbed. [next] true puts the whole batch straight after
/// what's playing, first selected first. Returns how many were placed.
Future<int> enqueueEpisodes(
  BuildContext context,
  List<QueueableEpisode> episodes, {
  required bool next,
}) async {
  final lib = context.read<LibraryProvider>();
  var placed = 0;
  if (next) {
    // playNextInAbsorbing inserts right after the playing item, so walking
    // the batch backwards leaves it in selection order.
    for (final e in episodes.reversed) {
      await lib.playNextInAbsorbing(e.key, item: e.item);
      lib.undismissEpisode(e.key);
      placed++;
    }
  } else {
    for (final e in episodes) {
      if (lib.isOnAbsorbingList(e.key)) continue;
      await lib.addToAbsorbingQueue(e.key, item: e.item);
      // Queueing is a decision, so it also clears the Inbox flag.
      lib.undismissEpisode(e.key);
      placed++;
    }
  }
  HapticFeedback.mediumImpact();
  if (context.mounted) {
    final skipped = episodes.length - placed;
    final noun = placed == 1 ? 'episode' : 'episodes';
    showOverlayToast(
      context,
      next
          ? '$placed $noun playing next'
          : skipped > 0
              ? 'Added $placed $noun to queue ($skipped already queued)'
              : 'Added $placed $noun to queue',
      icon: next ? Icons.queue_play_next_rounded : Icons.playlist_add_rounded,
    );
  }
  return placed;
}

/// Floating pill shown while picking episodes: count, select all, play next,
/// add to queue, cancel. Same shape as the library's batch bar.
class EpisodeSelectionBar extends StatelessWidget {
  final int selectedCount;

  /// Every visible row is already selected, so the button deselects them.
  final bool allSelected;
  final bool canSelectAll;
  final bool busy;
  final VoidCallback onSelectAll;
  final VoidCallback onClose;
  final VoidCallback onAddToQueue;
  final VoidCallback onPlayNext;

  const EpisodeSelectionBar({
    super.key,
    required this.selectedCount,
    required this.allSelected,
    required this.canSelectAll,
    required this.busy,
    required this.onSelectAll,
    required this.onClose,
    required this.onAddToQueue,
    required this.onPlayNext,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasSelection = selectedCount > 0;
    return Material(
      elevation: 10,
      color: cs.surfaceContainerHigh,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Cancel',
                onPressed: busy ? null : onClose,
                icon: const Icon(Icons.close_rounded),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '$selectedCount',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              IconButton(
                tooltip: allSelected ? 'Deselect all' : 'Select all',
                onPressed: busy || !canSelectAll ? null : onSelectAll,
                icon: Icon(
                  allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
                ),
              ),
              IconButton(
                tooltip: 'Play next',
                onPressed: busy || !hasSelection ? null : onPlayNext,
                icon: const Icon(Icons.queue_play_next_rounded),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 2, right: 4),
                child: FilledButton.tonalIcon(
                  onPressed: busy || !hasSelection ? null : onAddToQueue,
                  icon: const Icon(Icons.playlist_add_rounded, size: 20),
                  label: const Text('Queue'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
