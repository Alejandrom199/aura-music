import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/application/providers.dart';
import 'package:music_player/application/state/party_session_state.dart';
import 'package:music_player/core/errors/failures.dart';
import 'package:music_player/domain/entities/party.dart';
import 'package:music_player/domain/entities/song.dart';
import 'package:music_player/domain/repositories/party_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _party = Party(
  id: 'p1',
  code: 'ABC234',
  name: 'Party de Ana',
  hostId: 'u1',
  createdAt: DateTime.utc(2026, 12, 4),
);

class _FakePartyRepository implements PartyRepository {
  final members = StreamController<List<PartyMember>>.broadcast();
  final queue = StreamController<List<PartyQueueItem>>.broadcast();
  final playback = StreamController<PartyPlayback?>.broadcast();
  final partyInfo = StreamController<Party?>.broadcast();
  final calls = <String>[];
  Object? queueError;
  String? joinedCode;
  String? leftPartyId;
  String? stoppedListeningId;
  String? savedDisplayName;
  bool signedIn = false;
  Object? joinError;

  @override
  String? get currentUserId => signedIn ? 'u1' : null;

  @override
  Future<void> ensureSignedIn() async => signedIn = true;

  @override
  Future<Party> createParty(String displayName, {String? partyName}) async =>
      _party;

  @override
  Future<Party> joinParty(String code, String displayName) async {
    if (joinError != null) throw joinError!;
    joinedCode = code;
    return _party;
  }

  @override
  Future<void> leaveParty(String partyId) async => leftPartyId = partyId;

  @override
  Future<void> stopListening(String partyId) async =>
      stoppedListeningId = partyId;

  @override
  Future<void> heartbeat(String partyId) async {}

  @override
  Future<DateTime> serverNow() async => DateTime.now().toUtc();

  @override
  Future<void> setDisplayName(String displayName) async =>
      savedDisplayName = displayName;

  @override
  Future<List<PartySummary>> myParties() async => const [];

  @override
  Stream<List<PartyMember>> watchMembers(String partyId) => members.stream;

  @override
  Stream<List<PartyQueueItem>> watchQueue(String partyId) => queue.stream;

  @override
  Stream<PartyPlayback?> watchPlayback(String partyId) => playback.stream;

  @override
  Stream<Party?> watchPartyInfo(String partyId) => partyInfo.stream;

  @override
  Future<PartyQueueItem> addToQueue(String partyId, Song song) async {
    if (queueError != null) throw queueError!;
    calls.add('add ${song.youtubeId}');
    return _item('nuevo', 4096);
  }

  @override
  Future<void> moveQueueItem(String itemId, int newIndex) async =>
      calls.add('move $itemId $newIndex');

  @override
  Future<void> removeQueueItem(String itemId) async =>
      calls.add('remove $itemId');

  @override
  Future<PartyPlayback> skip(
    String partyId, {
    required String? expectedItemId,
    bool forward = true,
  }) async {
    calls.add('skip $expectedItemId ${forward ? 'next' : 'prev'}');
    return _playback('i2');
  }

  @override
  Future<SkipVoteResult> voteSkip(
    String partyId,
    String itemId, {
    bool vote = true,
  }) async {
    calls.add('vote $itemId $vote');
    return SkipVoteResult(votes: vote ? 1 : 0, needed: 2, skipped: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

PartyQueueItem _item(String id, double position) => PartyQueueItem(
  id: id,
  partyId: 'p1',
  youtubeId: 'fJ9rUzIMcZQ',
  title: 'Canción $id',
  artist: 'Artista',
  artworkUrl: null,
  durationMs: 1000,
  position: position,
  addedBy: 'u1',
  createdAt: DateTime.utc(2026, 12, 4),
);

PartyPlayback _playback(String currentItemId) => PartyPlayback(
  partyId: 'p1',
  currentItemId: currentItemId,
  isPlaying: true,
  position: Duration.zero,
  anchoredAt: DateTime.utc(2026, 12, 4),
  version: 1,
  updatedBy: 'u1',
);

const _youtubeSong = Song(
  id: -1,
  title: 'Bohemian',
  artist: 'Queen',
  album: 'YouTube',
  uri: 'https://www.youtube.com/watch?v=fJ9rUzIMcZQ',
  durationMs: 1000,
  source: SongSource.youtube,
  youtubeId: 'fJ9rUzIMcZQ',
);

PartyMember _member(String userId, String name, {DateTime? lastSeenAt}) =>
    PartyMember(
      partyId: 'p1',
      userId: userId,
      displayName: name,
      joinedAt: DateTime.utc(2026, 12, 4),
      lastSeenAt: lastSeenAt,
    );

void main() {
  late _FakePartyRepository repository;
  late ProviderContainer container;

  setUp(() {
    // Con nombre ya guardado en la app (lo normal después de la primera vez).
    SharedPreferences.setMockInitialValues({'party_display_name': 'Ana'});
    repository = _FakePartyRepository();
    container = ProviderContainer(
      overrides: [partyRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() => container.dispose());

  PartySessionState current() => container.read(partySessionNotifierProvider);

  /// Crea el notifier y espera a que cargue el nombre guardado.
  Future<void> ready() async {
    container.read(partySessionNotifierProvider);
    await Future<void>.delayed(Duration.zero);
  }

  test(
    'crear la party inicia sesión, entra y escucha a los miembros',
    () async {
      await ready();
      final notifier = container.read(partySessionNotifierProvider.notifier);

      await notifier.createParty();
      repository.members.add([_member('u1', 'Ana'), _member('u2', 'Beto')]);
      await Future<void>.delayed(Duration.zero);

      expect(repository.signedIn, isTrue);
      expect(current().isInParty, isTrue);
      expect(current().members.map((m) => m.displayName), ['Ana', 'Beto']);
    },
  );

  test('sin nombre en la app no entra a ninguna party', () async {
    SharedPreferences.setMockInitialValues({});
    final fresh = ProviderContainer(
      overrides: [partyRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(fresh.dispose);
    fresh.read(partySessionNotifierProvider);
    await Future<void>.delayed(Duration.zero);

    await fresh.read(partySessionNotifierProvider.notifier).createParty();

    expect(fresh.read(partySessionNotifierProvider).isInParty, isFalse);
    expect(
      fresh.read(partySessionNotifierProvider).errorMessage,
      contains('nombre'),
    );
  });

  test('tu nombre se guarda y se actualiza en tus parties (R9)', () async {
    await ready();
    final notifier = container.read(partySessionNotifierProvider.notifier);
    await notifier.createParty();

    await notifier.setDisplayName('  Anita ');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('party_display_name'), 'Anita');
    expect(repository.savedDisplayName, 'Anita');
  });

  test('solo aparecen los que avisaron hace menos de 60 s (R8)', () async {
    await ready();
    await container.read(partySessionNotifierProvider.notifier).createParty();
    final now = DateTime.now().toUtc();

    repository.members.add([
      _member(
        'u1',
        'Ana',
        lastSeenAt: now.subtract(const Duration(seconds: 5)),
      ),
      _member(
        'u2',
        'Beto',
        lastSeenAt: now.subtract(const Duration(minutes: 3)),
      ),
      _member('u3', 'Caro'), // salió: sin aviso
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(current().listeners.map((m) => m.displayName), ['Ana']);
  });

  test(
    'si la estrella pasa a otro, la app lo refleja al instante (R12)',
    () async {
      await ready();
      final notifier = container.read(partySessionNotifierProvider.notifier);
      await notifier.createParty();
      expect(notifier.isHost, isTrue);

      repository.partyInfo.add(
        Party(
          id: _party.id,
          code: _party.code,
          name: _party.name,
          hostId: 'u2',
          createdAt: _party.createdAt,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(notifier.isHost, isFalse);
      expect(current().party!.hostId, 'u2');
    },
  );

  test('cambiar de party deja de escuchar pero no te saca de ella', () async {
    await ready();
    final notifier = container.read(partySessionNotifierProvider.notifier);
    await notifier.createParty();

    await notifier.switchParty();

    expect(current().isInParty, isFalse);
    expect(repository.stoppedListeningId, 'p1');
    expect(repository.leftPartyId, isNull);
  });

  test('unirse normaliza el código', () async {
    await ready();
    await container
        .read(partySessionNotifierProvider.notifier)
        .joinParty('  abc234 ');

    expect(repository.joinedCode, 'ABC234');
    expect(current().isInParty, isTrue);
  });

  test('un código con formato inválido no llama al servidor', () async {
    await ready();
    await container
        .read(partySessionNotifierProvider.notifier)
        .joinParty('AB0');

    expect(repository.joinedCode, isNull);
    expect(current().errorMessage, contains('6 letras'));
  });

  test('código inexistente muestra un mensaje claro y vuelve al hub', () async {
    await ready();
    repository.joinError = const PartyFailure(
      message: 'x',
      code: PartyFailure.partyNotFound,
    );

    await container
        .read(partySessionNotifierProvider.notifier)
        .joinParty('ZZZ234');

    expect(current().status, PartySessionStatus.idle);
    expect(current().errorMessage, contains('ese código'));
  });

  test('dejar la party avisa al servidor y vuelve al hub', () async {
    await ready();
    final notifier = container.read(partySessionNotifierProvider.notifier);
    await notifier.createParty();

    await notifier.leaveParty();

    expect(repository.leftPartyId, 'p1');
    expect(current().isInParty, isFalse);
    expect(current().members, isEmpty);
  });

  test('votos necesarios: 70 % de los que escuchan, al más cercano (R7)', () {
    const casos = {0: 1, 1: 1, 2: 1, 3: 2, 4: 3, 5: 4, 10: 7};
    casos.forEach((oyentes, necesarios) {
      expect(
        PartyPlayback.skipVotesNeeded(oyentes),
        necesarios,
        reason: '$oyentes escuchando',
      );
    });
  });

  test('sin conexión configurada la party no está disponible', () async {
    final offline = ProviderContainer(
      overrides: [partyRepositoryProvider.overrideWithValue(null)],
    );
    addTearDown(offline.dispose);

    expect(offline.read(partySessionNotifierProvider).isAvailable, isFalse);
  });

  group('cola compartida', () {
    Future<void> enterWithQueue() async {
      await ready();
      await container.read(partySessionNotifierProvider.notifier).createParty();
      repository.queue.add([
        _item('i1', 1024),
        _item('i2', 2048),
        _item('i3', 3072),
      ]);
      repository.playback.add(_playback('i1'));
      await Future<void>.delayed(Duration.zero);
    }

    test('recibe la cola y sabe qué suena', () async {
      await enterWithQueue();

      expect(current().queue.map((i) => i.id), ['i1', 'i2', 'i3']);
      expect(current().currentItem?.id, 'i1');
    });

    test('agregar manda la canción de YouTube', () async {
      await enterWithQueue();

      final added = await container
          .read(partySessionNotifierProvider.notifier)
          .addToQueue(_youtubeSong);

      expect(added, isTrue);
      expect(repository.calls, ['add fJ9rUzIMcZQ']);
    });

    test('reordenar se ve al instante y avisa al servidor', () async {
      await enterWithQueue();

      await container
          .read(partySessionNotifierProvider.notifier)
          .moveQueueItem('i3', 0);

      expect(current().queue.map((i) => i.id), ['i3', 'i1', 'i2']);
      expect(repository.calls, ['move i3 0']);
    });

    test('votar y volver a tocar retira el voto (R7)', () async {
      await enterWithQueue();
      final notifier = container.read(partySessionNotifierProvider.notifier);

      await notifier.toggleSkipVote();
      expect(current().hasMyVoteForCurrent, isTrue);
      await notifier.toggleSkipVote();

      expect(current().hasMyVoteForCurrent, isFalse);
      expect(repository.calls, ['vote i1 true', 'vote i1 false']);
    });

    test('el "siguiente" de la notificación vota una sola vez', () async {
      await enterWithQueue();
      final notifier = container.read(partySessionNotifierProvider.notifier);

      await notifier.voteSkip();
      await notifier.voteSkip();

      expect(repository.calls, ['vote i1 true']);
    });

    test(
      'al terminar la canción avanza sin votos, con la canción esperada (R4)',
      () async {
        await enterWithQueue();

        await container
            .read(partySessionNotifierProvider.notifier)
            .advanceAfterSongEnded();

        expect(repository.calls, ['skip i1 next']);
      },
    );

    test('si el servidor rechaza, queda un mensaje claro', () async {
      await enterWithQueue();
      repository.queueError = const PartyFailure(
        message: 'x',
        code: PartyFailure.notAMember,
      );

      final added = await container
          .read(partySessionNotifierProvider.notifier)
          .addToQueue(_youtubeSong);

      expect(added, isFalse);
      expect(current().errorMessage, contains('Ya no estás'));
    });
  });
}
