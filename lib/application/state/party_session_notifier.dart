import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/party_repository.dart';
import '../providers.dart';
import 'party_session_state.dart';

/// Hub de parties (tus parties, tu nombre), entrar/cambiar/dejar una party
/// y operar su cola. El audio lo sincroniza PartySyncController.
///
/// Ser miembro ≠ escuchar (regla R8): cambiar de party o cerrar la app deja
/// de escuchar pero sigues siendo miembro y vuelves desde el hub sin código.
class PartySessionNotifier extends Notifier<PartySessionState> {
  static const String _displayNameKey = 'party_display_name';
  static const int maxDisplayNameLength = 40;
  static const int maxPartyNameLength = 60;

  /// Menor que PartyMember.listeningWindow para que nunca te vean "fuera"
  /// mientras sigues escuchando.
  static const Duration _heartbeatInterval = Duration(seconds: 20);
  static const int _clockSamples = 3;

  PartyRepository? _repository;
  final List<StreamSubscription<Object?>> _partySubscriptions = [];
  Timer? _heartbeatTimer;

  @override
  PartySessionState build() {
    _repository = ref.watch(partyRepositoryProvider);
    ref.onDispose(_stopListeningLocally);
    _loadDisplayName();
    return PartySessionState(isAvailable: _repository != null);
  }

  /// Id del usuario en la party, para marcar "tú" en la lista de miembros.
  String? get currentUserId => _repository?.currentUserId;

  // ---------------------------------------------------------------------------
  // Tu nombre (regla R9)
  // ---------------------------------------------------------------------------

  Future<void> _loadDisplayName() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_displayNameKey);
    if (saved != null && state.displayName.isEmpty) {
      state = state.copyWith(displayName: saved);
    }
  }

  /// Guarda tu nombre en la app y lo actualiza en todas tus parties.
  Future<bool> setDisplayName(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty || name.length > maxDisplayNameLength) {
      state = state.copyWith(
        errorMessage:
            'Tu nombre debe tener entre 1 y $maxDisplayNameLength caracteres.',
      );
      return false;
    }
    state = state.copyWith(displayName: name, clearError: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_displayNameKey, name);

    // Sin sesión todavía no hay parties que actualizar.
    if (_repository?.currentUserId == null) return true;
    try {
      await _repository!.setDisplayName(name);
    } catch (error) {
      debugPrint(
        '[Party] No se pudo actualizar el nombre en el servidor: $error',
      );
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // Hub
  // ---------------------------------------------------------------------------

  /// Tus parties. Sin sesión (nunca entraste a una) la lista queda vacía:
  /// no se crea un usuario solo para mirar.
  Future<void> refreshHub() async {
    final repository = _repository;
    if (repository == null || repository.currentUserId == null) return;
    state = state.copyWith(isLoadingHub: true);
    try {
      final parties = await repository.myParties();
      if (!ref.mounted) return;
      state = state.copyWith(myParties: parties, isLoadingHub: false);
    } catch (error) {
      debugPrint('[Party] No se pudo cargar el hub: $error');
      state = state.copyWith(isLoadingHub: false);
    }
  }

  Future<void> createParty({String? partyName}) => _enterParty(
    (repository, name) => repository.createParty(
      name,
      partyName: (partyName?.trim().isEmpty ?? true) ? null : partyName!.trim(),
    ),
  );

  Future<void> joinParty(String code) async {
    final normalizedCode = Party.normalizeCode(code);
    if (!Party.codePattern.hasMatch(normalizedCode)) {
      state = state.copyWith(
        errorMessage: 'El código tiene 6 letras y números (sin 0, O, 1 ni I).',
      );
      return;
    }
    await _enterParty(
      (repository, name) => repository.joinParty(normalizedCode, name),
    );
  }

  /// Volver a una de tus parties desde el hub (sin escribir el código).
  Future<void> enterParty(PartySummary summary) => joinParty(summary.code);

  Future<void> _enterParty(
    Future<Party> Function(PartyRepository repository, String name) enter,
  ) async {
    final repository = _repository;
    if (repository == null) {
      state = state.copyWith(
        errorMessage: 'La party no está disponible en esta versión.',
      );
      return;
    }
    if (!state.hasDisplayName) {
      state = state.copyWith(errorMessage: 'Primero escribe tu nombre.');
      return;
    }
    if (state.status == PartySessionStatus.connecting) return;

    // Solo una party a la vez: la actual deja de sonar pero sigues en ella.
    await _stopListeningToCurrentParty();
    state = state.copyWith(
      status: PartySessionStatus.connecting,
      clearError: true,
    );
    try {
      await repository.ensureSignedIn();
      final party = await enter(repository, state.displayName);
      if (!ref.mounted) return;
      state = state.copyWith(
        status: PartySessionStatus.inParty,
        party: party,
        members: const [],
        queue: const [],
        clearPlayback: true,
      );
      _watchParty(repository, party.id);
      _startHeartbeat(repository, party.id);
      unawaited(_measureClockOffset(repository));
    } catch (error) {
      debugPrint('[Party] No se pudo entrar: $error');
      state = state.copyWith(
        status: PartySessionStatus.idle,
        errorMessage: _describe(error),
      );
    }
  }

  /// Volver al hub sin salir de la party (sigues siendo miembro).
  Future<void> switchParty() async {
    await _stopListeningToCurrentParty();
    await refreshHub();
  }

  /// Salir de verdad: dejas de ser miembro y desaparece de tu hub.
  Future<void> leaveParty([String? partyId]) async {
    final id = partyId ?? state.party?.id;
    if (id == null) return;
    if (state.party?.id == id) {
      _stopListeningLocally();
      _resetToHub();
    }
    state = state.copyWith(
      myParties: state.myParties.where((p) => p.id != id).toList(),
    );
    try {
      await _repository?.leaveParty(id);
    } catch (error) {
      debugPrint('[Party] No se pudo avisar la salida: $error');
    }
  }

  /// Solo quien creó la party (regla R10).
  Future<bool> renameParty(String rawName) async {
    final name = rawName.trim();
    if (name.isEmpty || name.length > maxPartyNameLength) {
      state = state.copyWith(
        errorMessage:
            'El nombre de la party debe tener entre 1 y $maxPartyNameLength caracteres.',
      );
      return false;
    }
    final repository = _repository;
    final party = state.party;
    if (repository == null || party == null) return false;
    try {
      final renamed = await repository.renameParty(party.id, name);
      state = state.copyWith(party: renamed);
      return true;
    } catch (error) {
      state = state.copyWith(errorMessage: _describe(error));
      return false;
    }
  }

  Future<void> _stopListeningToCurrentParty() async {
    final party = state.party;
    if (party == null) return;
    _stopListeningLocally();
    _resetToHub();
    try {
      await _repository?.stopListening(party.id);
    } catch (error) {
      // Si falla, el servidor igual lo deja de contar a los 60 s (R8).
      debugPrint('[Party] No se pudo avisar que dejaste de escuchar: $error');
    }
  }

  void _resetToHub() {
    state = state.copyWith(
      status: PartySessionStatus.idle,
      clearParty: true,
      members: const [],
      queue: const [],
      clearPlayback: true,
      clearError: true,
    );
  }

  void _stopListeningLocally() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    for (final subscription in _partySubscriptions) {
      subscription.cancel();
    }
    _partySubscriptions.clear();
  }

  void _watchParty(PartyRepository repository, String partyId) {
    void logError(Object error) =>
        debugPrint('[Party] Error escuchando la party: $error');
    _partySubscriptions.addAll([
      repository.watchPartyInfo(partyId).listen((party) {
        if (party != null) state = state.copyWith(party: party);
      }, onError: logError),
      repository
          .watchMembers(partyId)
          .listen(
            (members) => state = state.copyWith(members: members),
            onError: logError,
          ),
      repository
          .watchQueue(partyId)
          .listen(
            (queue) => state = state.copyWith(queue: queue),
            onError: logError,
          ),
      repository
          .watchPlayback(partyId)
          .listen(
            (playback) => state = playback == null
                ? state.copyWith(clearPlayback: true)
                : state.copyWith(playback: playback),
            onError: logError,
          ),
    ]);
  }

  void _startHeartbeat(PartyRepository repository, String partyId) {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      try {
        await repository.heartbeat(partyId);
      } catch (error) {
        debugPrint('[Party] Aviso de "sigo escuchando" falló: $error');
      }
    });
  }

  /// Toma la muestra con menor ida y vuelta: es la más precisa.
  Future<void> _measureClockOffset(PartyRepository repository) async {
    Duration? bestRoundTrip;
    for (var i = 0; i < _clockSamples; i++) {
      try {
        final sent = DateTime.now().toUtc();
        final server = await repository.serverNow();
        if (!ref.mounted) return;
        final received = DateTime.now().toUtc();
        final roundTrip = received.difference(sent);
        if (bestRoundTrip == null || roundTrip < bestRoundTrip) {
          bestRoundTrip = roundTrip;
          state = state.copyWith(
            clockOffset: server.difference(sent.add(roundTrip ~/ 2)),
          );
        }
      } catch (error) {
        debugPrint('[Party] No se pudo medir el reloj: $error');
      }
    }
    debugPrint(
      '[Party] Diferencia con el servidor: ${state.clockOffset.inMilliseconds} ms',
    );
  }

  // ---------------------------------------------------------------------------
  // Cola compartida (R1: cualquier miembro puede hacer todo)
  // ---------------------------------------------------------------------------

  /// Devuelve false si no se pudo (el motivo queda en errorMessage).
  Future<bool> addToQueue(Song song) =>
      _runInParty((repository, party) => repository.addToQueue(party.id, song));

  /// Reordena al instante en pantalla; el servidor confirma por tiempo real.
  Future<void> moveQueueItem(String itemId, int newIndex) async {
    final queue = [...state.queue];
    final oldIndex = queue.indexWhere((item) => item.id == itemId);
    if (oldIndex < 0 || newIndex < 0 || newIndex >= queue.length) return;
    queue.insert(newIndex, queue.removeAt(oldIndex));
    state = state.copyWith(queue: queue);
    await _runInParty(
      (repository, _) => repository.moveQueueItem(itemId, newIndex),
    );
  }

  Future<void> removeQueueItem(String itemId) async {
    state = state.copyWith(
      queue: state.queue.where((item) => item.id != itemId).toList(),
    );
    await _runInParty((repository, _) => repository.removeQueueItem(itemId));
  }

  Future<void> playQueueItem(String itemId) =>
      _runInParty((repository, _) => repository.playQueueItem(itemId));

  bool get isHost =>
      state.party != null && state.party!.hostId == _repository?.currentUserId;

  /// Botón "Saltar": vota, o retira tu voto si ya habías votado (regla R7).
  Future<void> toggleSkipVote() async {
    final item = state.currentItem;
    if (item == null) return;
    final vote = !state.hasMyVoteForCurrent;
    // Al instante en pantalla; el servidor confirma el conteo.
    state = state.copyWith(
      votedItemId: vote ? item.id : null,
      clearVotedItem: !vote,
    );
    await _runInParty((repository, party) async {
      final result = await repository.voteSkip(party.id, item.id, vote: vote);
      if (result.skipped) state = state.copyWith(clearVotedItem: true);
      return result;
    });
  }

  /// Votar sin retirar (botón "siguiente" del mini reproductor o la
  /// notificación: tocarlo dos veces no debe deshacer el voto).
  Future<void> voteSkip() async {
    if (state.hasMyVoteForCurrent) return;
    await toggleSkipVote();
  }

  /// Saltar sin votación: solo quien creó la party (regla R11).
  Future<void> forceSkip() => _skip(forward: true);

  /// Volver a la anterior: solo quien creó la party (regla R11).
  Future<void> previous() async {
    if (!isHost) {
      state = state.copyWith(
        errorMessage: 'Solo quien creó la party puede volver a la anterior.',
      );
      return;
    }
    await _skip(forward: false);
  }

  /// La canción terminó: pasar a la siguiente (no necesita votos; el
  /// servidor lo verifica con la duración).
  Future<void> advanceAfterSongEnded() => _skip(forward: true);

  Future<void> _skip({required bool forward}) => _runInParty(
    (repository, party) => repository.skip(
      party.id,
      expectedItemId: state.playback?.currentItemId,
      forward: forward,
    ),
  );

  /// Pausa, reanuda o adelanta para todos.
  Future<void> setPlayback({
    required bool isPlaying,
    required Duration position,
  }) => _runInParty(
    (repository, party) => repository.setPlayback(
      party.id,
      isPlaying: isPlaying,
      position: position.isNegative ? Duration.zero : position,
    ),
  );

  Future<bool> _runInParty(
    Future<Object?> Function(PartyRepository repository, Party party) action,
  ) async {
    final repository = _repository;
    final party = state.party;
    if (repository == null || party == null) return false;
    try {
      await action(repository, party);
      return true;
    } catch (error) {
      debugPrint('[Party] Operación falló: $error');
      state = state.copyWith(errorMessage: _describe(error));
      return false;
    }
  }

  void clearError() => state = state.copyWith(clearError: true);

  static String _describe(Object error) {
    if (error is PartyFailure) {
      switch (error.code) {
        case PartyFailure.partyNotFound:
          return 'No hay ninguna party con ese código (o ya terminó).';
        case PartyFailure.notAuthenticated:
          return 'No se pudo iniciar sesión. Revisa tu conexión.';
        case PartyFailure.notAMember:
          return 'Ya no estás en esta party.';
        case PartyFailure.notHost:
          return 'Eso solo lo puede hacer quien creó la party.';
        case PartyFailure.skipRequiresVotes:
          return 'Para saltar hace falta que vote el 70 % de los que escuchan.';
        case PartyFailure.onlyYoutube:
          return 'A la party solo se pueden agregar canciones de YouTube.';
        case PartyFailure.itemNotFound:
          return 'Esa canción ya no está en la cola.';
      }
    }
    return 'No se pudo conectar con la party. Revisa tu conexión e inténtalo de nuevo.';
  }
}
