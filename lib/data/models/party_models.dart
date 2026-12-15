import '../../domain/entities/party.dart';

/// Traducción de las filas de Supabase (JSON) a las entidades de la party.
class PartyModels {
  /// Una sola entrada por clave, la última que llegó.
  ///
  /// El stream de Supabase puede repetir filas: no recibe los DELETE con
  /// filtro, así que si alguien sale y vuelve a entrar queda su fila vieja más
  /// la nueva; y un INSERT que llega justo después de la carga inicial se
  /// agrega aunque ya estaba. Los eventos nuevos van al final de la lista.
  static List<T> lastByKey<T>(Iterable<T> items, Object Function(T) keyOf) {
    final byKey = <Object, T>{};
    for (final item in items) {
      final key = keyOf(item);
      byKey.remove(key); // para que quede en la posición de la última
      byKey[key] = item;
    }
    return byKey.values.toList();
  }

  PartyModels._();

  static Party party(Map<String, dynamic> json) => Party(
    id: json['id'] as String,
    code: json['code'] as String,
    name: json['name'] as String? ?? 'Party',
    hostId: json['host_id'] as String,
    createdAt: _date(json['created_at']),
  );

  static PartySummary summary(Map<String, dynamic> json) => PartySummary(
    id: json['id'] as String,
    code: json['code'] as String,
    name: json['name'] as String,
    hostId: json['host_id'] as String,
    listeners: (json['listeners'] as num?)?.toInt() ?? 0,
    members: (json['members'] as num?)?.toInt() ?? 0,
    nowPlaying: json['now_playing'] as String?,
  );

  static PartyMember member(Map<String, dynamic> json) => PartyMember(
    partyId: json['party_id'] as String,
    userId: json['user_id'] as String,
    displayName: json['display_name'] as String,
    joinedAt: _date(json['joined_at']),
    lastSeenAt: json['last_seen_at'] == null
        ? null
        : _date(json['last_seen_at']),
  );

  static PartyQueueItem queueItem(Map<String, dynamic> json) => PartyQueueItem(
    id: json['id'] as String,
    partyId: json['party_id'] as String,
    youtubeId: json['youtube_id'] as String,
    title: json['title'] as String,
    artist: json['artist'] as String,
    artworkUrl: json['artwork_url'] as String?,
    durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
    // `numeric` puede llegar como número o como texto según la API.
    position: _number(json['position']),
    addedBy: json['added_by'] as String?,
    createdAt: _date(json['created_at']),
  );

  static PartyPlayback playback(Map<String, dynamic> json) => PartyPlayback(
    partyId: json['party_id'] as String,
    currentItemId: json['current_item_id'] as String?,
    isPlaying: json['is_playing'] as bool,
    position: Duration(milliseconds: (json['position_ms'] as num).toInt()),
    anchoredAt: _date(json['anchored_at']),
    version: (json['version'] as num).toInt(),
    updatedBy: json['updated_by'] as String?,
    skipVotes: (json['skip_votes'] as num?)?.toInt() ?? 0,
  );

  /// Siempre en UTC: se compara con la hora del servidor.
  static DateTime _date(Object? value) =>
      DateTime.parse(value as String).toUtc();

  static double _number(Object? value) => switch (value) {
    num n => n.toDouble(),
    String s => double.parse(s),
    _ => throw FormatException('Número inválido: $value'),
  };
}
