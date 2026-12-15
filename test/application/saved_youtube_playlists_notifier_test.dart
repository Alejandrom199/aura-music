import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/application/providers.dart';
import 'package:music_player/domain/entities/youtube_playlist.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _salsa = YoutubePlaylist(
  id: 'PL_salsa_0001',
  title: 'Salsa',
  videoCount: 20,
  thumbnailUrl: 'https://i.ytimg.com/salsa.jpg',
);
const _trap = YoutubePlaylist(
  id: 'PL_trap_00002',
  title: 'Trap',
  videoCount: 30,
  thumbnailUrl: null,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guardar pone la más reciente primero y quitar la saca', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(savedYoutubePlaylistsProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    expect(await notifier.toggle(_salsa), isTrue);
    expect(await notifier.toggle(_trap), isTrue);
    expect(container.read(savedYoutubePlaylistsProvider), [_trap, _salsa]);

    expect(await notifier.toggle(_salsa), isFalse);
    expect(container.read(savedYoutubePlaylistsProvider), [_trap]);
  });

  test('las guardadas siguen ahí al volver a abrir la app', () async {
    final first = ProviderContainer();
    first.read(savedYoutubePlaylistsProvider);
    await Future<void>.delayed(Duration.zero);
    await first.read(savedYoutubePlaylistsProvider.notifier).toggle(_salsa);
    first.dispose();

    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    reopened.read(savedYoutubePlaylistsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(reopened.read(savedYoutubePlaylistsProvider), [_salsa]);
  });
}
