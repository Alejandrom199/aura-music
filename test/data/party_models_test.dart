import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/core/errors/failures.dart';
import 'package:music_player/data/models/party_models.dart';
import 'package:music_player/data/repositories_impl/party_repository_impl.dart';
import 'package:music_player/domain/entities/party.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('PartyModels', () {
    test(
      'si el stream repite a alguien, queda una sola vez y la más nueva',
      () {
        final rows = [
          {'user_id': 'ana', 'name': 'Ana (vieja)'},
          {'user_id': 'beto', 'name': 'Beto'},
          {'user_id': 'ana', 'name': 'Ana (volvió)'},
        ];
        final result = PartyModels.lastByKey(rows, (r) => r['user_id']!);
        expect(result.map((r) => r['name']), ['Beto', 'Ana (volvió)']);
      },
    );

    test('lee una canción de la cola con position numérico o de texto', () {
      final json = {
        'id': 'i1',
        'party_id': 'p1',
        'youtube_id': 'fJ9rUzIMcZQ',
        'title': 'Bohemian Rhapsody',
        'artist': 'Queen',
        'artwork_url': null,
        'duration_ms': 359000,
        'position': 1536,
        'added_by': 'u1',
        'created_at': '2026-12-04T05:00:00.123+00:00',
      };

      expect(PartyModels.queueItem(json).position, 1536.0);
      expect(
        PartyModels.queueItem({...json, 'position': '1536.5'}).position,
        1536.5,
      );
      expect(PartyModels.queueItem(json).createdAt.isUtc, isTrue);
    });

    test('lee el estado de reproducción', () {
      final playback = PartyModels.playback({
        'party_id': 'p1',
        'current_item_id': null,
        'is_playing': false,
        'position_ms': 5000,
        'anchored_at': '2026-12-04T05:00:00Z',
        'version': 7,
        'updated_by': null,
        'updated_at': '2026-12-04T05:00:00Z',
      });

      expect(playback.position, const Duration(seconds: 5));
      expect(playback.version, 7);
      expect(playback.currentItemId, isNull);
    });
  });

  group('PartyPlayback.expectedPositionAt (regla R5)', () {
    final anchor = DateTime.utc(2026, 12, 4, 5);

    PartyPlayback playbackAt({required bool isPlaying}) => PartyPlayback(
      partyId: 'p1',
      currentItemId: 'i1',
      isPlaying: isPlaying,
      position: const Duration(seconds: 10),
      anchoredAt: anchor,
      version: 1,
      updatedBy: null,
    );

    test('sonando: avanza con el tiempo del servidor', () {
      expect(
        playbackAt(
          isPlaying: true,
        ).expectedPositionAt(anchor.add(const Duration(seconds: 3))),
        const Duration(seconds: 13),
      );
    });

    test('en pausa: se queda donde quedó', () {
      expect(
        playbackAt(
          isPlaying: false,
        ).expectedPositionAt(anchor.add(const Duration(minutes: 5))),
        const Duration(seconds: 10),
      );
    });

    test('con el reloj atrasado no retrocede antes del ancla', () {
      expect(
        playbackAt(
          isPlaying: true,
        ).expectedPositionAt(anchor.subtract(const Duration(seconds: 2))),
        const Duration(seconds: 10),
      );
    });
  });

  group('PartyRepositoryImpl.failureFromPostgrest', () {
    test('reconoce los códigos de negocio de las funciones', () {
      final failure = PartyRepositoryImpl.failureFromPostgrest(
        'join_party',
        const PostgrestException(message: 'party_not_found', code: 'P0002'),
      );

      expect(failure.code, PartyFailure.partyNotFound);
    });

    test('errores desconocidos quedan como unknown con el detalle', () {
      final failure = PartyRepositoryImpl.failureFromPostgrest(
        'skip',
        const PostgrestException(message: 'connection reset'),
      );

      expect(failure.code, 'unknown');
      expect(failure.message, contains('connection reset'));
    });
  });
}
