import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import 'juicy_pressable.dart';

/// En una party reemplaza a "siguiente": tocar vota para saltar (o retira
/// el voto) y muestra cuántos votos hay de cuántos hacen falta (regla R7).
/// Quien creó la party puede mantener presionado para saltar sin votación.
class PartySkipVoteButton extends ConsumerWidget {
  final double iconSize;
  final Color? color;

  const PartySkipVoteButton({super.key, this.iconSize = 28, this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final session = ref.watch(partySessionNotifierProvider);
    final notifier = ref.read(partySessionNotifierProvider.notifier);
    final accent = tokens.highlight;
    final voted = session.hasMyVoteForCurrent;
    final votes = session.playback?.skipVotes ?? 0;
    final needed = session.skipVotesNeeded;

    return Tooltip(
      message: notifier.isHost
          ? 'Votar para saltar ($votes/$needed). Mantén presionado para saltar ya'
          : 'Votar para saltar ($votes/$needed)',
      child: JuicyPressable(
        onTap: notifier.toggleSkipVote,
        onLongPress: notifier.isHost ? notifier.forceSkip : null,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.skip_next_rounded,
                size: iconSize,
                color: voted ? accent : (color ?? tokens.textSecondary),
              ),
              Text(
                '$votes/$needed',
                style: TextStyle(
                  fontSize: 10,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  color: voted ? accent : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
