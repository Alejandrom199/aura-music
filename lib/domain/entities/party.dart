import 'package:equatable/equatable.dart';

/// Una party: varias personas escuchando la misma cola de YouTube a la vez.
/// La fuente de verdad es Supabase (ver supabase/migrations/*_party_schema.sql).
class Party extends Equatable {
  final String id;

  /// 6 caracteres sin 0/O/1/I, para compartir de palabra.
  final String code;

  /// Mismo formato que valida el servidor (CHECK de `parties.code`).
  static final RegExp codePattern = RegExp(r'^[A-HJ-NP-Z2-9]{6}$');

  /// Lo que la persona escribe, como lo espera el servidor.
  static String normalizeCode(String input) => input.trim().toUpperCase();

  final String name;
  final String hostId;
  final DateTime createdAt;

  const Party({
    required this.id,
    required this.code,
    required this.name,
    required this.hostId,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, code, name, hostId, createdAt];
}

/// Una de tus parties, como se ve en el hub.
class PartySummary extends Equatable {
  final String id;
  final String code;
  final String name;
  final String hostId;

  /// Cuántos están escuchando ahora (regla R8).
  final int listeners;
  final int members;
  final String? nowPlaying;

  const PartySummary({
    required this.id,
    required this.code,
    required this.name,
    required this.hostId,
    required this.listeners,
    required this.members,
    required this.nowPlaying,
  });

  @override
  List<Object?> get props => [
    id,
    code,
    name,
    hostId,
    listeners,
    members,
    nowPlaying,
  ];
}

class PartyMember extends Equatable {
  final String partyId;
  final String userId;
  final String displayName;
  final DateTime joinedAt;

  /// Último aviso de "sigo escuchando" (hora del servidor); null si salió.
  final DateTime? lastSeenAt;

  /// Regla R8: escucha si avisó hace menos de esto. Mismo valor que
  /// `private.listening_since()` en el servidor.
  static const Duration listeningWindow = Duration(seconds: 60);

  const PartyMember({
    required this.partyId,
    required this.userId,
    required this.displayName,
    required this.joinedAt,
    this.lastSeenAt,
  });

  bool isListeningAt(DateTime serverNow) {
    final seen = lastSeenAt;
    return seen != null && serverNow.difference(seen) < listeningWindow;
  }

  @override
  List<Object?> get props => [
    partyId,
    userId,
    displayName,
    joinedAt,
    lastSeenAt,
  ];
}

/// Canción en la cola compartida. Siempre es de YouTube.
class PartyQueueItem extends Equatable {
  final String id;
  final String partyId;
  final String youtubeId;
  final String title;
  final String artist;
  final String? artworkUrl;
  final int durationMs;

  /// Orden en la cola (menor = antes). Mover una canción solo cambia este
  /// valor, por eso no son enteros consecutivos.
  final double position;
  final String? addedBy;
  final DateTime createdAt;

  const PartyQueueItem({
    required this.id,
    required this.partyId,
    required this.youtubeId,
    required this.title,
    required this.artist,
    required this.artworkUrl,
    required this.durationMs,
    required this.position,
    required this.addedBy,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
    id,
    partyId,
    youtubeId,
    title,
    artist,
    artworkUrl,
    durationMs,
    position,
    addedBy,
    createdAt,
  ];
}

/// Qué suena en la party y desde cuándo.
class PartyPlayback extends Equatable {
  final String partyId;
  final String? currentItemId;
  final bool isPlaying;

  /// Posición en el instante [anchoredAt] (hora del servidor).
  final Duration position;
  final DateTime anchoredAt;

  /// Sube con cada cambio: sirve para descartar eventos viejos.
  final int version;
  final String? updatedBy;

  /// Votos para saltar la canción actual (regla R7). Se reinicia al cambiar.
  final int skipVotes;

  const PartyPlayback({
    required this.partyId,
    required this.currentItemId,
    required this.isPlaying,
    required this.position,
    required this.anchoredAt,
    required this.version,
    required this.updatedBy,
    this.skipVotes = 0,
  });

  /// Regla R7, para mostrar "Saltar 2/3". Quien decide es el servidor
  /// (`private.skip_votes_needed`); esto solo replica la cuenta en pantalla.
  /// 70 % redondeado al más cercano, mínimo 1: 2→1, 3→2, 4→3, 5→4, 10→7.
  static int skipVotesNeeded(int listeners) {
    final needed = (listeners * 0.7).round();
    return needed < 1 ? 1 : needed;
  }

  /// Regla R5: dónde debería ir la canción en [serverNow] (hora del
  /// servidor, ya corregida con la diferencia de reloj del teléfono).
  Duration expectedPositionAt(DateTime serverNow) {
    if (!isPlaying) return position;
    final elapsed = serverNow.difference(anchoredAt);
    // Un reloj mal corregido no debe dar posiciones antes del ancla.
    return elapsed.isNegative ? position : position + elapsed;
  }

  @override
  List<Object?> get props => [
    partyId,
    currentItemId,
    isPlaying,
    position,
    anchoredAt,
    version,
    updatedBy,
    skipVotes,
  ];
}
