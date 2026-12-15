import 'package:equatable/equatable.dart';
import '../../domain/entities/party.dart';

enum PartySessionStatus {
  /// En el hub: no estás escuchando ninguna party.
  idle,

  /// Creando, uniéndose o volviendo a entrar.
  connecting,

  /// Escuchando una party (solo una a la vez).
  inParty,
}

class PartySessionState extends Equatable {
  /// False si la app no tiene conexión configurada con Supabase.
  final bool isAvailable;
  final PartySessionStatus status;
  final Party? party;

  /// Todos los miembros, incluso los que no están escuchando.
  final List<PartyMember> members;

  /// Cola completa ordenada (incluye las que ya sonaron).
  final List<PartyQueueItem> queue;
  final PartyPlayback? playback;

  /// Tus parties, para el hub.
  final List<PartySummary> myParties;
  final bool isLoadingHub;

  /// Tu nombre en la app; se usa en todas tus parties (regla R9).
  final String displayName;

  /// Hora del servidor − hora del teléfono. Se usa para la sincronización
  /// y para saber quién está escuchando.
  final Duration clockOffset;

  /// Canción por la que votaste saltar (solo vale si sigue sonando).
  final String? votedItemId;
  final String? errorMessage;

  const PartySessionState({
    this.isAvailable = true,
    this.status = PartySessionStatus.idle,
    this.party,
    this.members = const [],
    this.queue = const [],
    this.playback,
    this.myParties = const [],
    this.isLoadingHub = false,
    this.displayName = '',
    this.clockOffset = Duration.zero,
    this.votedItemId,
    this.errorMessage,
  });

  bool get hasMyVoteForCurrent =>
      votedItemId != null && votedItemId == playback?.currentItemId;

  /// Votos que hacen falta para saltar, según cuántos escuchan (R7).
  int get skipVotesNeeded => PartyPlayback.skipVotesNeeded(listeners.length);

  bool get isInParty => status == PartySessionStatus.inParty && party != null;
  bool get hasDisplayName => displayName.trim().isNotEmpty;

  DateTime get serverNow => DateTime.now().toUtc().add(clockOffset);

  /// Solo los que están escuchando ahora (regla R8).
  List<PartyMember> get listeners {
    final now = serverNow;
    return members.where((member) => member.isListeningAt(now)).toList();
  }

  PartyQueueItem? get currentItem {
    final currentId = playback?.currentItemId;
    if (currentId == null) return null;
    for (final item in queue) {
      if (item.id == currentId) return item;
    }
    return null;
  }

  /// Nombre de quien agregó la canción, si sigue en la party.
  String? memberName(String? userId) {
    for (final member in members) {
      if (member.userId == userId) return member.displayName;
    }
    return null;
  }

  PartySessionState copyWith({
    bool? isAvailable,
    PartySessionStatus? status,
    Party? party,
    bool clearParty = false,
    List<PartyMember>? members,
    List<PartyQueueItem>? queue,
    PartyPlayback? playback,
    bool clearPlayback = false,
    List<PartySummary>? myParties,
    bool? isLoadingHub,
    String? displayName,
    Duration? clockOffset,
    String? votedItemId,
    bool clearVotedItem = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartySessionState(
      isAvailable: isAvailable ?? this.isAvailable,
      status: status ?? this.status,
      party: clearParty ? null : (party ?? this.party),
      members: members ?? this.members,
      queue: queue ?? this.queue,
      playback: clearPlayback ? null : (playback ?? this.playback),
      myParties: myParties ?? this.myParties,
      isLoadingHub: isLoadingHub ?? this.isLoadingHub,
      displayName: displayName ?? this.displayName,
      clockOffset: clockOffset ?? this.clockOffset,
      votedItemId: clearVotedItem ? null : (votedItemId ?? this.votedItemId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    isAvailable,
    status,
    party,
    members,
    queue,
    playback,
    myParties,
    isLoadingHub,
    displayName,
    clockOffset,
    votedItemId,
    errorMessage,
  ];
}
