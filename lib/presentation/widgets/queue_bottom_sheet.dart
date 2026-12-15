import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'barcelona_watermark.dart';
import 'juicy_pressable.dart';
import 'repeat_count_dialog.dart';
import 'song_list_tile.dart';

class QueueBottomSheet extends ConsumerStatefulWidget {
  const QueueBottomSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const QueueBottomSheet(),
    );
  }

  @override
  ConsumerState<QueueBottomSheet> createState() => _QueueBottomSheetState();
}

class _QueueBottomSheetState extends ConsumerState<QueueBottomSheet> {
  late final ScrollController _scrollController;
  bool _hasScrolledToCurrent = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Esperar a que la hoja modal complete su animación de despliegue para conocer dimensiones reales
    final animation = ModalRoute.of(context)?.animation;
    if (animation != null) {
      if (animation.isCompleted) {
        _scrollToCurrentSong();
      } else {
        animation.addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            _scrollToCurrentSong();
          }
        });
      }
    }
    // Respaldo de seguridad en caso de que la animación no notifique
    Future.delayed(const Duration(milliseconds: 320), () {
      if (mounted && !_hasScrolledToCurrent) {
        _scrollToCurrentSong();
      }
    });
  }

  void _scrollToCurrentSong({bool force = false}) {
    if (!mounted) return;
    if (!force && _hasScrolledToCurrent) return;
    if (!_scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToCurrentSong(force: force);
      });
      return;
    }
    final playerState = ref.read(playerNotifierProvider);
    final currentSong = playerState.currentSong;
    final queue = playerState.queue;
    final currentIndex = currentSong != null
        ? queue.indexWhere((s) => s.id == currentSong.id)
        : -1;

    if (currentIndex >= 0) {
      if (_scrollController.position.maxScrollExtent <= 0.0 &&
          queue.length > 3) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToCurrentSong(force: force);
        });
        return;
      }
      _hasScrolledToCurrent = true;
      const itemHeight = 68.0;
      final target = (currentIndex * itemHeight).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final currentSong = playerState.currentSong;
    final queue = playerState.queue;
    final scheduledRepeats = playerState.scheduledQueueRepeats;
    final remainingRepeats = playerState.currentSongRemainingRepeats;
    final tokens = ref.watch(themeTokensProvider);

    final currentIndex = currentSong != null
        ? queue.indexWhere((s) => s.id == currentSong.id)
        : -1;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: tokens.border, width: tokens.borderWidth),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            offset: const Offset(0, -3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          // Barra de agarre
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: tokens.textSecondary.withAlpha(100),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Cabecera
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Icon(
                  Icons.queue_music_rounded,
                  color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A CONTINUACIÓN',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      '${queue.length} canciones en la cola',
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (currentIndex >= 0)
                  IconButton(
                    icon: Icon(
                      Icons.my_location_rounded,
                      color: tokens.isDark
                          ? tokens.primary
                          : tokens.textPrimary,
                      size: 20,
                    ),
                    tooltip: 'Ver canción actual',
                    onPressed: () => _scrollToCurrentSong(force: true),
                  ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: tokens.textSecondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: tokens.surfaceLight),

          // Lista Reordenable de canciones en la cola (drag handle con 3 rayas horizontales)
          Expanded(
            child: Stack(
              children: [
                const BarcelonaWatermark(size: 260, opacity: 0.12),
                queue.isEmpty
                    ? Center(
                        child: Text(
                          'No hay canciones en la cola',
                          style: TextStyle(color: tokens.textSecondary),
                        ),
                      )
                    : ReorderableListView.builder(
                        scrollController: _scrollController,
                        itemExtent: 68.0,
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: queue.length,
                        onReorderItem: (oldIndex, newIndex) {
                          playerNotifier.reorderQueue(oldIndex, newIndex);
                        },
                        itemBuilder: (context, index) {
                          final song = queue[index];
                          final isCurrent = index == currentIndex;
                          final scheduledCount = scheduledRepeats[song.id] ?? 0;

                          return SongListTile(
                            key: ValueKey('queue_song_${song.id}_$index'),
                            song: song,
                            isSelected: isCurrent,
                            isPlaying: playerState.isPlaying,
                            showDuration: false,
                            showMoreOptions: false,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            leadingTrailing: _buildRepeatButton(
                              context,
                              playerNotifier,
                              song,
                              isCurrent,
                              remainingRepeats,
                              scheduledCount,
                              tokens,
                            ),
                            trailingHandle: ReorderableDragStartListener(
                              index: index,
                              child: JuicyPressable(
                                enableHaptic: true,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.drag_handle_rounded,
                                    color: tokens.textSecondary,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                            onTap: () {
                              playerNotifier.playPlaylist(
                                queue,
                                initialIndex: index,
                              );
                            },
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRepeatButton(
    BuildContext context,
    dynamic playerNotifier,
    Song song,
    bool isCurrent,
    int remainingRepeats,
    int scheduledCount,
    ComicThemeTokens tokens,
  ) {
    if (isCurrent && remainingRepeats > 0) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => RepeatCountBottomSheet.show(
          context: context,
          song: song,
          initialCount: remainingRepeats,
          onConfirm: (count) => playerNotifier.setSongRemainingRepeats(count),
        ),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: tokens.primary.withAlpha(50),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: tokens.primary, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.repeat_one_rounded, color: tokens.primary, size: 13),
              const SizedBox(width: 3),
              Text(
                '${remainingRepeats}x',
                style: TextStyle(
                  color: tokens.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    } else if (!isCurrent && scheduledCount > 0) {
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => RepeatCountBottomSheet.show(
          context: context,
          song: song,
          initialCount: scheduledCount,
          onConfirm: (count) =>
              playerNotifier.scheduleQueueRepeat(song.id, count),
        ),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: tokens.primary.withAlpha(40),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: tokens.primary, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.repeat_rounded, color: tokens.primary, size: 13),
              const SizedBox(width: 3),
              Text(
                '${scheduledCount}x',
                style: TextStyle(
                  color: tokens.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      return IconButton(
        icon: Icon(Icons.repeat_rounded, color: tokens.textSecondary, size: 18),
        tooltip: 'Programar repetición N veces',
        onPressed: () {
          if (isCurrent) {
            RepeatCountBottomSheet.show(
              context: context,
              song: song,
              initialCount: remainingRepeats,
              onConfirm: (count) =>
                  playerNotifier.setSongRemainingRepeats(count),
            );
          } else {
            RepeatCountBottomSheet.show(
              context: context,
              song: song,
              initialCount: scheduledCount,
              onConfirm: (count) =>
                  playerNotifier.scheduleQueueRepeat(song.id, count),
            );
          }
        },
      );
    }
  }
}
