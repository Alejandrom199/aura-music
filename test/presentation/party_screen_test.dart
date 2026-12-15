import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/application/providers.dart';
import 'package:music_player/application/state/party_session_notifier.dart';
import 'package:music_player/application/state/party_session_state.dart';
import 'package:music_player/domain/entities/party.dart';
import 'package:music_player/domain/repositories/party_repository.dart';
import 'package:music_player/presentation/screens/party_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InPartySession extends PartySessionNotifier {
  @override
  PartySessionState build() => PartySessionState(
    status: PartySessionStatus.inParty,
    displayName: 'Beto',
    party: Party(
      id: 'p1',
      code: 'ABC234',
      name: 'Party de Ana',
      hostId: 'u1',
      createdAt: DateTime.utc(2026, 12, 4),
    ),
    members: [
      PartyMember(
        partyId: 'p1',
        userId: 'u1',
        displayName: 'Ana',
        joinedAt: DateTime.utc(2026, 12, 4),
        lastSeenAt: DateTime.now().toUtc(),
      ),
      PartyMember(
        partyId: 'p1',
        userId: 'u2',
        displayName: 'Beto',
        joinedAt: DateTime.utc(2026, 12, 4, 0, 1),
        lastSeenAt: DateTime.now().toUtc(),
      ),
    ],
    queue: [
      PartyQueueItem(
        id: 'i1',
        partyId: 'p1',
        youtubeId: 'fJ9rUzIMcZQ',
        title: 'Bohemian Rhapsody',
        artist: 'Queen',
        artworkUrl: null,
        durationMs: 359000,
        position: 1024,
        addedBy: 'u1',
        createdAt: DateTime.utc(2026, 12, 4),
      ),
      PartyQueueItem(
        id: 'i2',
        partyId: 'p1',
        youtubeId: 'dQw4w9WgXcQ',
        title: 'Never Gonna Give You Up',
        artist: 'Rick Astley',
        artworkUrl: null,
        durationMs: 213000,
        position: 2048,
        addedBy: 'u2',
        createdAt: DateTime.utc(2026, 12, 4),
      ),
    ],
    playback: PartyPlayback(
      partyId: 'p1',
      currentItemId: 'i1',
      isPlaying: true,
      position: Duration.zero,
      anchoredAt: DateTime.utc(2026, 12, 4),
      version: 1,
      updatedBy: 'u1',
    ),
  );

  @override
  String? get currentUserId => 'u2';
}

class _NoServerRepository implements PartyRepository {
  int calls = 0;

  /// Sin sesión: el hub no carga parties (y no crea un usuario para mirar).
  @override
  String? get currentUserId => null;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    throw UnimplementedError();
  }
}

void main() {
  testWidgets('el formulario valida el código antes de llamar al servidor', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'party_display_name': 'Beto'});
    final repository = _NoServerRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [partyRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: PartyScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Con nombre guardado, el hub saluda (ya no lo pide).
    expect(find.text('Hola, Beto'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'AB0');
    await tester.ensureVisible(find.text('UNIRME'));
    await tester.tap(find.text('UNIRME'));
    await tester.pumpAndSettle();

    expect(find.textContaining('6 letras'), findsOneWidget);
    expect(repository.calls, 0);
  });

  testWidgets(
    'dentro de la party muestra el código, los miembros y quién eres',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partySessionNotifierProvider.overrideWith(_InPartySession.new),
          ],
          child: const MaterialApp(home: PartyScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('ABC234'), findsOneWidget);
      expect(find.text('ESCUCHANDO (2)'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Beto (tú)'), findsOneWidget);
      // Solo quien creó la party lleva la estrella.
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);

      // Lo que suena y la cola, con quién agregó cada canción.
      expect(
        find.text('Queen · agregó Ana'),
        findsWidgets,
      ); // tarjeta "ahora suena"
      // El código (SelectableText) tiene su propio scroll: usar el de la lista.
      final list = find
          .descendant(
            of: find.byType(ReorderableListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Rick Astley · agregó Beto'),
        200,
        scrollable: list,
      );
      expect(find.text('COLA (2)'), findsOneWidget);
      expect(find.text('Rick Astley · agregó Beto'), findsOneWidget);
      // Solo la que suena lleva el ícono de ecualizador.
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('DEJAR LA PARTY'),
        200,
        scrollable: list,
      );
      expect(find.text('DEJAR LA PARTY'), findsOneWidget);
    },
  );
}
