import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../application/state/party_session_notifier.dart';
import '../../application/state/party_session_state.dart';
import '../../domain/entities/party.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/barcelona_watermark.dart';
import 'youtube_search_screen.dart';

/// Hub de parties: tu nombre, crear, unirte con código y volver a tus
/// parties. Si estás escuchando una, muestra esa party.
class PartyScreen extends ConsumerStatefulWidget {
  const PartyScreen({super.key});

  @override
  ConsumerState<PartyScreen> createState() => _PartyScreenState();
}

class _PartyScreenState extends ConsumerState<PartyScreen> {
  @override
  void initState() {
    super.initState();
    // Al abrir, refrescar tus parties (quién escucha, qué suena).
    Future.microtask(
      () => ref.read(partySessionNotifierProvider.notifier).refreshHub(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final session = ref.watch(partySessionNotifierProvider);

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        title: Text(
          'Party',
          style: TextStyle(
            color: tokens.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
      ),
      body: Stack(
        children: [
          const BarcelonaWatermark(),
          SafeArea(
            top: false,
            child: !session.isAvailable
                ? _UnavailableMessage(tokens: tokens)
                : session.isInParty
                ? _PartyLobby(session: session, tokens: tokens)
                : _PartyHub(session: session, tokens: tokens),
          ),
        ],
      ),
    );
  }
}

class _UnavailableMessage extends StatelessWidget {
  final ComicThemeTokens tokens;

  const _UnavailableMessage({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'La party no está disponible: falta la conexión con el servidor.',
          textAlign: TextAlign.center,
          style: TextStyle(color: tokens.textSecondary, fontSize: 15),
        ),
      ),
    );
  }
}

/// Pide un texto en un diálogo (tu nombre, nombre de la party).
Future<String?> _askText(
  BuildContext context, {
  required String title,
  required String initial,
  required int maxLength,
  required String hint,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: maxLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(controller.text),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}

class _PartyHub extends ConsumerStatefulWidget {
  final PartySessionState session;
  final ComicThemeTokens tokens;

  const _PartyHub({required this.session, required this.tokens});

  @override
  ConsumerState<_PartyHub> createState() => _PartyHubState();
}

class _PartyHubState extends ConsumerState<_PartyHub> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  PartySessionNotifier get _notifier =>
      ref.read(partySessionNotifierProvider.notifier);

  Future<void> _editDisplayName() async {
    final name = await _askText(
      context,
      title: 'Tu nombre',
      initial: widget.session.displayName,
      maxLength: PartySessionNotifier.maxDisplayNameLength,
      hint: 'Cómo te verán en las parties',
    );
    if (name != null) await _notifier.setDisplayName(name);
  }

  Future<void> _confirmLeave(PartySummary party) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('¿Dejar "${party.name}"?'),
        content: const Text(
          'Desaparece de tus parties. Para volver necesitarás el código.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Dejar'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await _notifier.leaveParty(party.id);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final session = widget.session;
    final isConnecting = session.status == PartySessionStatus.connecting;
    final myUserId = _notifier.currentUserId;

    return RefreshIndicator(
      onRefresh: _notifier.refreshHub,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (!session.hasDisplayName) ...[
            // Primera vez: tu nombre en la app, para todas tus parties (R9).
            Text(
              'Escuchen lo mismo al mismo tiempo, cada uno en su teléfono.',
              style: TextStyle(color: tokens.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 16),
            _Label('¿CÓMO TE LLAMAS?', tokens: tokens),
            _ComicTextField(
              controller: _nameController,
              hint: 'Tu nombre en las parties',
              tokens: tokens,
              maxLength: PartySessionNotifier.maxDisplayNameLength,
              enabled: true,
            ),
            const SizedBox(height: 8),
            _PrimaryButton(
              label: 'GUARDAR',
              icon: Icons.check_rounded,
              tokens: tokens,
              onPressed: () => _notifier.setDisplayName(_nameController.text),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Hola, ${session.displayName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.edit_rounded, color: tokens.textSecondary),
                  tooltip: 'Cambiar tu nombre',
                  onPressed: _editDisplayName,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _PrimaryButton(
              label: 'CREAR PARTY',
              icon: Icons.celebration_rounded,
              tokens: tokens,
              onPressed: isConnecting ? null : () => _notifier.createParty(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ComicTextField(
                    controller: _codeController,
                    hint: 'CÓDIGO',
                    tokens: tokens,
                    maxLength: 6,
                    enabled: !isConnecting,
                    isCode: true,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: _PrimaryButton(
                    label: 'UNIRME',
                    icon: Icons.login_rounded,
                    tokens: tokens,
                    outlined: true,
                    onPressed: isConnecting
                        ? null
                        : () => _notifier.joinParty(_codeController.text),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (isConnecting)
            Center(child: CircularProgressIndicator(color: tokens.primary)),
          if (session.errorMessage != null)
            Text(
              session.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: ComicThemeTokens.comicHeartRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (session.hasDisplayName) ...[
            const SizedBox(height: 20),
            _Label('TUS PARTIES (${session.myParties.length})', tokens: tokens),
            if (session.myParties.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  session.isLoadingHub
                      ? 'Cargando…'
                      : 'Aún no estás en ninguna. Crea una o únete con un código.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                ),
              ),
            ...session.myParties.map(
              (party) => _PartySummaryCard(
                party: party,
                tokens: tokens,
                isHost: party.hostId == myUserId,
                onEnter: isConnecting
                    ? null
                    : () => _notifier.enterParty(party),
                onLeave: () => _confirmLeave(party),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PartySummaryCard extends StatelessWidget {
  final PartySummary party;
  final ComicThemeTokens tokens;
  final bool isHost;
  final VoidCallback? onEnter;
  final VoidCallback onLeave;

  const _PartySummaryCard({
    required this.party,
    required this.tokens,
    required this.isHost,
    required this.onEnter,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final listening = switch (party.listeners) {
      0 => 'nadie escuchando',
      1 => '1 escuchando',
      final n => '$n escuchando',
    };
    final accent = tokens.highlight;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      decoration: tokens.comicDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        customBorderWidth: 1.8,
        customShadowOffset: const Offset(1.8, 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isHost)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.star_rounded, size: 18, color: accent),
                ),
              Expanded(
                child: Text(
                  party.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              Text(
                party.code,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            party.nowPlaying == null
                ? listening
                : '$listening · ♪ ${party.nowPlaying}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onLeave,
                child: Text(
                  'Dejar',
                  style: TextStyle(color: tokens.textSecondary),
                ),
              ),
              const SizedBox(width: 4),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.playButtonColor,
                  foregroundColor: tokens.playButtonForeground,
                ),
                onPressed: onEnter,
                child: const Text('Entrar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PartyLobby extends ConsumerWidget {
  final PartySessionState session;
  final ComicThemeTokens tokens;

  const _PartyLobby({required this.session, required this.tokens});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final party = session.party!;
    final notifier = ref.read(partySessionNotifierProvider.notifier);
    final myUserId = notifier.currentUserId;
    final current = session.currentItem;
    final listeners = session.listeners;

    // Cabecera y pie van dentro de la lista reordenable para que todo
    // haga scroll junto.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PartyCodeCard(
          name: party.name,
          code: party.code,
          tokens: tokens,
          onRename: party.hostId == myUserId
              ? () async {
                  final name = await _askText(
                    context,
                    title: 'Nombre de la party',
                    initial: party.name,
                    maxLength: PartySessionNotifier.maxPartyNameLength,
                    hint: 'Ej: Viernes en casa',
                  );
                  if (name != null) await notifier.renameParty(name);
                }
              : null,
        ),
        const SizedBox(height: 24),
        // Solo los que están escuchando ahora (regla R8).
        _Label('ESCUCHANDO (${listeners.length})', tokens: tokens),
        const SizedBox(height: 4),
        ...listeners.map(
          (member) => _MemberTile(
            member: member,
            isHost: member.userId == party.hostId,
            isMe: member.userId == myUserId,
            tokens: tokens,
          ),
        ),
        const SizedBox(height: 24),
        _Label('AHORA SUENA', tokens: tokens),
        _NowPlayingCard(
          item: current,
          addedBy: session.memberName(current?.addedBy),
          tokens: tokens,
          votes: session.playback?.skipVotes ?? 0,
          votesNeeded: session.skipVotesNeeded,
          hasMyVote: session.hasMyVoteForCurrent,
          onToggleVote: notifier.toggleSkipVote,
          // Solo quien creó la party (regla R11).
          onPrevious: notifier.isHost ? notifier.previous : null,
          onForceSkip: notifier.isHost ? notifier.forceSkip : null,
        ),
        const SizedBox(height: 16),
        _PrimaryButton(
          label: 'AGREGAR CANCIONES',
          icon: Icons.playlist_add_rounded,
          tokens: tokens,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const YoutubeSearchScreen()),
          ),
        ),
        const SizedBox(height: 24),
        _Label('COLA (${session.queue.length})', tokens: tokens),
        if (session.queue.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'La cola está vacía. Cualquiera puede agregar canciones.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 13),
            ),
          ),
      ],
    );

    final footer = Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Vuelve al hub: sigues siendo miembro y vuelves sin código.
          _PrimaryButton(
            label: 'CAMBIAR DE PARTY',
            icon: Icons.swap_horiz_rounded,
            tokens: tokens,
            outlined: true,
            onPressed: notifier.switchParty,
          ),
          const SizedBox(height: 12),
          _PrimaryButton(
            label: 'DEJAR LA PARTY',
            icon: Icons.logout_rounded,
            tokens: tokens,
            outlined: true,
            onPressed: () => notifier.leaveParty(),
          ),
        ],
      ),
    );

    final currentPosition = current?.position;
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      header: header,
      footer: footer,
      buildDefaultDragHandles: false,
      itemCount: session.queue.length,
      // newIndex ya viene ajustado (posición final tras quitar el elemento).
      onReorderItem: (oldIndex, newIndex) =>
          notifier.moveQueueItem(session.queue[oldIndex].id, newIndex),
      itemBuilder: (context, index) {
        final item = session.queue[index];
        return _QueueItemTile(
          key: ValueKey(item.id),
          index: index,
          item: item,
          addedBy: session.memberName(item.addedBy),
          isCurrent: item.id == current?.id,
          alreadyPlayed:
              currentPosition != null && item.position < currentPosition,
          tokens: tokens,
          onTap: () => notifier.playQueueItem(item.id),
          onRemove: () => notifier.removeQueueItem(item.id),
        );
      },
    );
  }
}

class _NowPlayingCard extends StatelessWidget {
  final PartyQueueItem? item;
  final String? addedBy;
  final ComicThemeTokens tokens;
  final int votes;
  final int votesNeeded;
  final bool hasMyVote;
  final VoidCallback onToggleVote;

  /// Null si no creaste la party (regla R11).
  final VoidCallback? onPrevious;
  final VoidCallback? onForceSkip;

  const _NowPlayingCard({
    required this.item,
    required this.addedBy,
    required this.tokens,
    required this.votes,
    required this.votesNeeded,
    required this.hasMyVote,
    required this.onToggleVote,
    required this.onPrevious,
    required this.onForceSkip,
  });

  @override
  Widget build(BuildContext context) {
    final current = item;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: tokens.comicDecoration(color: tokens.surfaceLight),
      child: current == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Nada sonando todavía',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textSecondary),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Artwork(url: current.artworkUrl, size: 56, tokens: tokens),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TitleAndSubtitle(
                        title: current.title,
                        subtitle: _subtitle(current.artist, addedBy),
                        tokens: tokens,
                        bold: true,
                      ),
                    ),
                    if (onPrevious != null)
                      IconButton(
                        icon: Icon(
                          Icons.skip_previous_rounded,
                          color: tokens.textPrimary,
                        ),
                        tooltip: 'Anterior',
                        onPressed: onPrevious,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                _SkipVoteButton(
                  votes: votes,
                  needed: votesNeeded,
                  hasMyVote: hasMyVote,
                  tokens: tokens,
                  onTap: onToggleVote,
                  onLongPress: onForceSkip,
                ),
              ],
            ),
    );
  }
}

/// "Saltar 2/3": tocar vota o retira el voto (R7). Quien creó la party
/// puede mantener presionado para saltar sin votación (R11).
class _SkipVoteButton extends StatelessWidget {
  final int votes;
  final int needed;
  final bool hasMyVote;
  final ComicThemeTokens tokens;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _SkipVoteButton({
    required this.votes,
    required this.needed,
    required this.hasMyVote,
    required this.tokens,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final accent = tokens.highlight;
    final label = hasMyVote
        ? 'VOTASTE SALTAR $votes/$needed'
        : 'VOTAR PARA SALTAR $votes/$needed';
    return Tooltip(
      message: onLongPress == null
          ? 'Se salta cuando vota el 70 % de los que escuchan'
          : 'Mantén presionado para saltar sin votación',
      child: Material(
        color: hasMyVote ? accent.withAlpha(40) : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: hasMyVote ? accent : tokens.border, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.skip_next_rounded,
                  color: hasMyVote ? accent : tokens.textPrimary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: hasMyVote ? accent : tokens.textPrimary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueItemTile extends StatelessWidget {
  final int index;
  final PartyQueueItem item;
  final String? addedBy;
  final bool isCurrent;
  final bool alreadyPlayed;
  final ComicThemeTokens tokens;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _QueueItemTile({
    super.key,
    required this.index,
    required this.item,
    required this.addedBy,
    required this.isCurrent,
    required this.alreadyPlayed,
    required this.tokens,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final accent = tokens.highlight;
    return Opacity(
      // Las que ya sonaron quedan atenuadas pero se pueden volver a poner.
      opacity: alreadyPlayed ? 0.5 : 1,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: tokens.comicDecoration(
          color: isCurrent ? accent.withAlpha(30) : tokens.surface,
          borderColor: isCurrent ? accent : tokens.border,
          borderRadius: BorderRadius.circular(14),
          customBorderWidth: isCurrent ? 2 : 1.8,
          customShadowOffset: const Offset(1.8, 1.8),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
              child: Row(
                children: [
                  _Artwork(url: item.artworkUrl, size: 44, tokens: tokens),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TitleAndSubtitle(
                      title: item.title,
                      subtitle: _subtitle(item.artist, addedBy),
                      tokens: tokens,
                      bold: isCurrent,
                    ),
                  ),
                  if (isCurrent) Icon(Icons.graphic_eq_rounded, color: accent),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: tokens.textSecondary,
                      size: 20,
                    ),
                    tooltip: 'Quitar de la cola',
                    onPressed: onRemove,
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _subtitle(String artist, String? addedBy) =>
    addedBy == null ? artist : '$artist · agregó $addedBy';

class _TitleAndSubtitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final ComicThemeTokens tokens;
  final bool bold;

  const _TitleAndSubtitle({
    required this.title,
    required this.subtitle,
    required this.tokens,
    required this.bold,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens.textPrimary,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
            fontSize: 14,
          ),
        ),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: tokens.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _Artwork extends StatelessWidget {
  final String? url;
  final double size;
  final ComicThemeTokens tokens;

  const _Artwork({required this.url, required this.size, required this.tokens});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: tokens.surfaceLight,
      child: Icon(Icons.music_note_rounded, color: tokens.textSecondary),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: url == null
          ? placeholder
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class _PartyCodeCard extends StatelessWidget {
  final String name;
  final String code;
  final ComicThemeTokens tokens;

  /// Solo para quien creó la party (regla R10).
  final VoidCallback? onRename;

  const _PartyCodeCard({
    required this.name,
    required this.code,
    required this.tokens,
    required this.onRename,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: tokens.comicDecoration(color: tokens.surfaceLight),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (onRename != null)
                IconButton(
                  icon: Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                  tooltip: 'Cambiar nombre de la party',
                  onPressed: onRename,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'CÓDIGO DE LA PARTY',
            style: TextStyle(
              color: tokens.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(
            code,
            style: TextStyle(
              color: tokens.highlight,
              fontSize: 40,
              fontWeight: FontWeight.w900,
              letterSpacing: 8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Compártelo para que se unan',
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: tokens.textPrimary,
              side: BorderSide(color: tokens.border, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar código'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Código $code copiado')));
            },
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final PartyMember member;
  final bool isHost;
  final bool isMe;
  final ComicThemeTokens tokens;

  const _MemberTile({
    required this.member,
    required this.isHost,
    required this.isMe,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    final initial = member.displayName.characters.first.toUpperCase();
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: tokens.comicDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        customBorderWidth: 1.8,
        customShadowOffset: const Offset(1.8, 1.8),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: tokens.highlight.withAlpha(50),
            child: Text(
              initial,
              style: TextStyle(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '${member.displayName} (tú)' : member.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          if (isHost)
            Tooltip(
              message: 'Creó la party',
              child: Icon(Icons.star_rounded, color: tokens.highlight),
            ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  final ComicThemeTokens tokens;

  const _Label(this.text, {required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: tokens.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _ComicTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ComicThemeTokens tokens;
  final int maxLength;
  final bool enabled;
  final bool isCode;

  const _ComicTextField({
    required this.controller,
    required this.hint,
    required this.tokens,
    required this.maxLength,
    required this.enabled,
    this.isCode = false,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: tokens.border, width: 2),
    );
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLength: maxLength,
      textAlign: isCode ? TextAlign.center : TextAlign.start,
      textCapitalization: isCode
          ? TextCapitalization.characters
          : TextCapitalization.words,
      autocorrect: !isCode,
      style: TextStyle(
        color: tokens.textPrimary,
        fontSize: isCode ? 22 : 16,
        fontWeight: isCode ? FontWeight.w900 : FontWeight.w600,
        letterSpacing: isCode ? 4 : 0,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: tokens.textSecondary.withAlpha(140)),
        counterText: '',
        filled: true,
        fillColor: tokens.surface,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: tokens.highlight, width: 2.5),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final ComicThemeTokens tokens;
  final VoidCallback? onPressed;
  final bool outlined;

  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.tokens,
    required this.onPressed,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: tokens.border, width: 2),
    );
    const padding = EdgeInsets.symmetric(vertical: 14);
    final text = Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w900),
    );

    if (outlined) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          backgroundColor: tokens.surface,
          shape: shape,
          side: BorderSide(color: tokens.border, width: 2),
          padding: padding,
        ),
        icon: Icon(icon),
        label: text,
        onPressed: onPressed,
      );
    }
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        foregroundColor: tokens.playButtonForeground,
        backgroundColor: tokens.playButtonColor,
        shape: shape,
        padding: padding,
        elevation: 0,
      ),
      icon: Icon(icon),
      label: text,
      onPressed: onPressed,
    );
  }
}
