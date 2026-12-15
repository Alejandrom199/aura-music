import '../entities/party.dart';
import '../entities/song.dart';

/// Acceso a la party compartida. Todas las operaciones que cambian la cola
/// o la reproducción son atómicas en el servidor (ver la migración).
/// Los errores llegan como `PartyFailure`.
/// Cómo quedó la votación después de votar.
class SkipVoteResult {
  final int votes;
  final int needed;
  final bool skipped;

  const SkipVoteResult({
    required this.votes,
    required this.needed,
    required this.skipped,
  });
}

abstract class PartyRepository {
  /// Usuario actual (anónimo), o null si todavía no inició sesión.
  String? get currentUserId;

  /// Inicia sesión anónima si no hay sesión. Los invitados no necesitan cuenta.
  Future<void> ensureSignedIn();

  /// Sin [partyName], el servidor usa "Party de {displayName}".
  Future<Party> createParty(String displayName, {String? partyName});

  /// Tus parties (eres miembro y no terminaron), para el hub.
  Future<List<PartySummary>> myParties();

  /// Aviso periódico de "sigo escuchando" (regla R8).
  Future<void> heartbeat(String partyId);

  /// Deja de escuchar sin salir (cambiar de party, volver al hub).
  Future<void> stopListening(String partyId);

  /// Cambia tu nombre en todas tus parties (regla R9).
  Future<void> setDisplayName(String displayName);

  /// Solo quien creó la party (regla R10).
  Future<Party> renameParty(String partyId, String name);

  /// [code] admite minúsculas y espacios alrededor.
  Future<Party> joinParty(String code, String displayName);
  Future<void> leaveParty(String partyId);

  /// Cada stream emite el estado completo al suscribirse y en cada cambio.
  Stream<List<PartyMember>> watchMembers(String partyId);

  /// Ordenada por posición en la cola.
  Stream<List<PartyQueueItem>> watchQueue(String partyId);
  Stream<PartyPlayback?> watchPlayback(String partyId);

  /// Nombre y anfitrión de la party: cambian al renombrarla o cuando el
  /// anfitrión se va y la estrella pasa a otro (R12). Null si ya no existe.
  Stream<Party?> watchPartyInfo(String partyId);

  /// Solo canciones de YouTube (las locales no existen en otros teléfonos).
  Future<PartyQueueItem> addToQueue(String partyId, Song song);

  /// [newIndex] es la posición final en la cola (0 = primera).
  Future<void> moveQueueItem(String itemId, int newIndex);
  Future<void> removeQueueItem(String itemId);
  Future<PartyPlayback> playQueueItem(String itemId);

  /// Avanza solo si todavía suena [expectedItemId] (si otro teléfono ya
  /// avanzó, devuelve el estado actual sin cambiar nada).
  Future<PartyPlayback> skip(
    String partyId, {
    required String? expectedItemId,
    bool forward = true,
  });

  /// Vota (o retira el voto) para saltar [itemId] (regla R7). Si con este
  /// voto se llega al 70 %, el servidor salta la canción.
  Future<SkipVoteResult> voteSkip(
    String partyId,
    String itemId, {
    bool vote = true,
  });

  /// Pausa, reanuda o adelanta. [position] es la del reproductor local.
  Future<PartyPlayback> setPlayback(
    String partyId, {
    required bool isPlaying,
    required Duration position,
  });

  /// Hora del servidor, para corregir la diferencia de reloj del teléfono.
  Future<DateTime> serverNow();
}
