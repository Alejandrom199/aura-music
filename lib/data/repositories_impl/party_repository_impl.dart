import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/party_repository.dart';
import '../models/party_models.dart';

/// Party sobre Supabase: RPC para cambiar, Realtime (`stream`) para escuchar.
/// Las reglas (permisos, orden, saltos idempotentes) viven en el servidor.
class PartyRepositoryImpl implements PartyRepository {
  final SupabaseClient _client;

  PartyRepositoryImpl(this._client);

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<void> ensureSignedIn() async {
    if (_client.auth.currentSession != null) return;
    try {
      await _client.auth.signInAnonymously();
    } on AuthException catch (e) {
      throw PartyFailure(
        message: 'No se pudo iniciar sesión: ${e.message}',
        code: PartyFailure.notAuthenticated,
      );
    }
  }

  @override
  Future<Party> createParty(String displayName, {String? partyName}) async {
    final row = await _rpc('create_party', {
      'p_display_name': displayName,
      'p_party_name': partyName,
    });
    return PartyModels.party(row as Map<String, dynamic>);
  }

  @override
  Future<List<PartySummary>> myParties() async {
    final rows = await _rpc('my_parties', null) as List<dynamic>;
    return rows
        .map((row) => PartyModels.summary(row as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> heartbeat(String partyId) =>
      _rpc('heartbeat', {'p_party_id': partyId});

  @override
  Future<void> stopListening(String partyId) =>
      _rpc('stop_listening', {'p_party_id': partyId});

  @override
  Future<void> setDisplayName(String displayName) =>
      _rpc('set_display_name', {'p_display_name': displayName});

  @override
  Future<Party> renameParty(String partyId, String name) async {
    final row = await _rpc('rename_party', {
      'p_party_id': partyId,
      'p_name': name,
    });
    return PartyModels.party(row as Map<String, dynamic>);
  }

  @override
  Future<Party> joinParty(String code, String displayName) async {
    final row = await _rpc('join_party', {
      'p_code': code,
      'p_display_name': displayName,
    });
    return PartyModels.party(row as Map<String, dynamic>);
  }

  @override
  Future<void> leaveParty(String partyId) =>
      _rpc('leave_party', {'p_party_id': partyId});

  @override
  Stream<List<PartyMember>> watchMembers(String partyId) => _client
      .from('party_members')
      .stream(primaryKey: ['party_id', 'user_id'])
      .eq('party_id', partyId)
      .map(
        (rows) => PartyModels.lastByKey(
          rows.map(PartyModels.member),
          (member) => member.userId,
        )..sort((a, b) => a.joinedAt.compareTo(b.joinedAt)),
      );

  @override
  Stream<Party?> watchPartyInfo(String partyId) => _client
      .from('parties')
      .stream(primaryKey: ['id'])
      .eq('id', partyId)
      .map((rows) => rows.isEmpty ? null : PartyModels.party(rows.first));

  @override
  Stream<List<PartyQueueItem>> watchQueue(String partyId) => _client
      .from('queue_items')
      .stream(primaryKey: ['id'])
      .eq('party_id', partyId)
      .map(
        (rows) => PartyModels.lastByKey(
          rows.map(PartyModels.queueItem),
          (item) => item.id,
        )..sort((a, b) => a.position.compareTo(b.position)),
      );

  @override
  Stream<PartyPlayback?> watchPlayback(String partyId) => _client
      .from('playback_state')
      .stream(primaryKey: ['party_id'])
      .eq('party_id', partyId)
      .map((rows) => rows.isEmpty ? null : PartyModels.playback(rows.first));

  @override
  Future<PartyQueueItem> addToQueue(String partyId, Song song) async {
    final youtubeId = song.youtubeId;
    if (!song.isYoutube || youtubeId == null) {
      throw const PartyFailure(
        message: 'Solo se pueden agregar canciones de YouTube a la party.',
        code: PartyFailure.onlyYoutube,
      );
    }
    final row = await _rpc('add_queue_item', {
      'p_party_id': partyId,
      'p_youtube_id': youtubeId,
      'p_title': song.title,
      'p_artist': song.artist,
      'p_artwork_url': song.artworkUrl,
      'p_duration_ms': song.durationMs,
    });
    return PartyModels.queueItem(row as Map<String, dynamic>);
  }

  @override
  Future<void> moveQueueItem(String itemId, int newIndex) =>
      _rpc('move_queue_item', {'p_item_id': itemId, 'p_new_index': newIndex});

  @override
  Future<void> removeQueueItem(String itemId) =>
      _rpc('remove_queue_item', {'p_item_id': itemId});

  @override
  Future<PartyPlayback> playQueueItem(String itemId) async {
    final row = await _rpc('play_queue_item', {'p_item_id': itemId});
    return PartyModels.playback(row as Map<String, dynamic>);
  }

  @override
  Future<PartyPlayback> skip(
    String partyId, {
    required String? expectedItemId,
    bool forward = true,
  }) async {
    final row = await _rpc('skip', {
      'p_party_id': partyId,
      'p_expected_item_id': expectedItemId,
      'p_direction': forward ? 1 : -1,
    });
    return PartyModels.playback(row as Map<String, dynamic>);
  }

  @override
  Future<SkipVoteResult> voteSkip(
    String partyId,
    String itemId, {
    bool vote = true,
  }) async {
    final rows =
        await _rpc('vote_skip', {
              'p_party_id': partyId,
              'p_item_id': itemId,
              'p_vote': vote,
            })
            as List<dynamic>;
    final row = rows.first as Map<String, dynamic>;
    return SkipVoteResult(
      votes: (row['votes'] as num).toInt(),
      needed: (row['needed'] as num).toInt(),
      skipped: row['skipped'] as bool,
    );
  }

  @override
  Future<PartyPlayback> setPlayback(
    String partyId, {
    required bool isPlaying,
    required Duration position,
  }) async {
    final row = await _rpc('set_playback', {
      'p_party_id': partyId,
      'p_is_playing': isPlaying,
      'p_position_ms': position.inMilliseconds,
    });
    return PartyModels.playback(row as Map<String, dynamic>);
  }

  @override
  Future<DateTime> serverNow() async {
    final value = await _rpc('server_now', null);
    return DateTime.parse(value as String).toUtc();
  }

  Future<dynamic> _rpc(String function, Map<String, dynamic>? params) async {
    try {
      return await _client.rpc(function, params: params);
    } on PostgrestException catch (e) {
      throw failureFromPostgrest(function, e);
    }
  }

  /// Las funciones de la migración lanzan errores con el código de negocio
  /// como mensaje ('party_not_found', 'not_a_member', ...).
  static PartyFailure failureFromPostgrest(
    String function,
    PostgrestException error,
  ) {
    const knownCodes = {
      PartyFailure.partyNotFound,
      PartyFailure.notAMember,
      PartyFailure.itemNotFound,
      PartyFailure.notAuthenticated,
      PartyFailure.notHost,
      PartyFailure.skipRequiresVotes,
    };
    final code = knownCodes.contains(error.message) ? error.message : 'unknown';
    return PartyFailure(
      message: '$function falló: ${error.message}',
      code: code,
    );
  }
}
