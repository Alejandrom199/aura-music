import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../core/utils/song_metadata_sanitizer.dart';

abstract class LyricsRemoteDataSource {
  Future<Map<String, dynamic>?> fetchLyrics({
    required String title,
    required String artist,
    int? durationSec,
  });
}

class LyricsRemoteDataSourceImpl implements LyricsRemoteDataSource {
  final HttpClient _client;

  LyricsRemoteDataSourceImpl({HttpClient? client})
    : _client =
          client ??
          (HttpClient()..connectionTimeout = const Duration(seconds: 6));

  bool _hasLyrics(Map<String, dynamic>? data) {
    if (data == null) return false;
    final synced = data['syncedLyrics'] as String?;
    final plain = data['plainLyrics'] as String?;
    return (synced != null && synced.trim().isNotEmpty) ||
        (plain != null && plain.trim().isNotEmpty);
  }

  @override
  Future<Map<String, dynamic>?> fetchLyrics({
    required String title,
    required String artist,
    int? durationSec,
  }) async {
    final clean = SongMetadataSanitizer.clean(
      rawTitle: title,
      rawArtist: artist,
    );
    final cleanTitle = clean.title;
    final cleanArtist = clean.artist;

    // TIER 1: api/get exacto sin duración primero (más tolerante a pistas con segundos de diferencia)
    if (cleanArtist.isNotEmpty && cleanTitle.isNotEmpty) {
      try {
        final uriNoDur = Uri.https('lrclib.net', '/api/get', {
          'artist_name': cleanArtist,
          'track_name': cleanTitle,
        });
        final exactResult = await _getJson(uriNoDur);
        if (_hasLyrics(exactResult)) return exactResult;
      } catch (_) {}

      // TIER 1.5: api/get con duración si está disponible
      if (durationSec != null && durationSec > 0) {
        try {
          final uriWithDur = Uri.https('lrclib.net', '/api/get', {
            'artist_name': cleanArtist,
            'track_name': cleanTitle,
            'duration': durationSec.toString(),
          });
          final resultWithDur = await _getJson(uriWithDur);
          if (_hasLyrics(resultWithDur)) return resultWithDur;
        } catch (_) {}
      }

      // TIER 2: api/search estructurado con track_name y artist_name explícitos
      try {
        final uriParams = <String, String>{
          'track_name': cleanTitle,
          'artist_name': cleanArtist,
        };
        final uriStructured = Uri.https('lrclib.net', '/api/search', uriParams);
        final searchList = await _getJsonList(uriStructured);
        if (searchList != null && searchList.isNotEmpty) {
          final best = _findBestMatch(
            searchList,
            cleanTitle,
            cleanArtist,
            durationSec,
          );
          if (best != null && _hasLyrics(best)) return best;
        }
      } catch (_) {}
    }

    // TIER 3: Búsqueda flexible api/search con múltiples variantes y sistema de puntuación
    final searchQueries = <String>[];
    if (cleanArtist.isNotEmpty && cleanTitle.isNotEmpty) {
      searchQueries.add('$cleanArtist $cleanTitle');
    }
    if (cleanTitle.isNotEmpty) {
      // Quitar posibles "feat." o "ft."
      final noFeat = cleanTitle
          .replaceAll(
            RegExp(r'(?:feat\.?|ft\.?|featuring).*$', caseSensitive: false),
            '',
          )
          .trim();
      if (cleanArtist.isNotEmpty && noFeat.isNotEmpty && noFeat != cleanTitle) {
        searchQueries.add('$cleanArtist $noFeat');
      }

      searchQueries.add(cleanTitle);
      if (noFeat.isNotEmpty && noFeat != cleanTitle) {
        searchQueries.add(noFeat);
      }
    }

    for (final query in searchQueries) {
      try {
        final uri = Uri.https('lrclib.net', '/api/search', {'q': query});
        final searchResult = await _getJsonList(uri);

        if (searchResult != null && searchResult.isNotEmpty) {
          final best = _findBestMatch(
            searchResult,
            cleanTitle,
            cleanArtist,
            durationSec,
          );
          if (best != null && _hasLyrics(best)) {
            return best;
          }
        }
      } catch (_) {}
    }

    return null;
  }

  Map<String, dynamic>? _findBestMatch(
    List<dynamic> items,
    String cleanTitle,
    String cleanArtist,
    int? durationSec,
  ) {
    final validItems = items
        .whereType<Map<String, dynamic>>()
        .where(_hasLyrics)
        .toList();
    if (validItems.isEmpty) return null;

    validItems.sort((a, b) {
      final scoreB = _scoreMatch(b, cleanTitle, cleanArtist, durationSec);
      final scoreA = _scoreMatch(a, cleanTitle, cleanArtist, durationSec);
      return scoreB.compareTo(scoreA);
    });

    final best = validItems.first;
    final bestScore = _scoreMatch(best, cleanTitle, cleanArtist, durationSec);

    // Si el usuario especificó un artista, descartar coincidencias espurias de otros artistas
    if (cleanArtist.isNotEmpty && bestScore < 40) {
      return null;
    }

    return best;
  }

  int _scoreMatch(
    Map<String, dynamic> item,
    String cleanTitle,
    String cleanArtist,
    int? durationSec,
  ) {
    int score = 0;
    final t = (item['trackName'] as String? ?? '').toLowerCase().trim();
    final a = (item['artistName'] as String? ?? '').toLowerCase().trim();
    final ct = cleanTitle.toLowerCase().trim();
    final ca = cleanArtist.toLowerCase().trim();

    final hasSynced =
        (item['syncedLyrics'] as String?)?.trim().isNotEmpty == true;
    final hasPlain =
        (item['plainLyrics'] as String?)?.trim().isNotEmpty == true;

    if (hasSynced) {
      score += 50;
    } else if (hasPlain) {
      score += 20;
    }

    if (ca.isNotEmpty) {
      if (a == ca) {
        score += 100;
      } else if (a.contains(ca) || ca.contains(a)) {
        score += 75;
      } else {
        // Penalización estricta si el artista devuelto no coincide para nada con el artista solicitado
        score -= 100;
      }
    }

    if (ct.isNotEmpty) {
      if (t == ct) {
        score += 80;
      } else if (t.contains(ct) || ct.contains(t)) {
        score += 40;
      }
    }

    final dur = item['duration'];
    if (dur is num && durationSec != null && durationSec > 0) {
      final diff = (dur.toDouble() - durationSec).abs();
      if (diff <= 3) {
        score += 35;
      } else if (diff <= 8) {
        score += 20;
      } else if (diff <= 15) {
        score += 10;
      }
    }

    return score;
  }

  Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    try {
      final request = await _client.getUrl(uri);
      request.headers.set(
        'User-Agent',
        'Aura/1.0 (https://github.com/app/aura)',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 6),
      );

      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final dynamic data = jsonDecode(body);
        if (data is Map<String, dynamic>) {
          return data;
        }
      } else {
        debugPrint('[LRCLIB] HTTP ${response.statusCode} for $uri');
      }
    } catch (e) {
      debugPrint('[LRCLIB] Network error requesting $uri: $e');
    }
    return null;
  }

  Future<List<dynamic>?> _getJsonList(Uri uri) async {
    try {
      final request = await _client.getUrl(uri);
      request.headers.set(
        'User-Agent',
        'Aura/1.0 (https://github.com/app/aura)',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 6),
      );

      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final dynamic data = jsonDecode(body);
        if (data is List<dynamic>) {
          return data;
        }
      } else {
        debugPrint('[LRCLIB] HTTP ${response.statusCode} for $uri');
      }
    } catch (e) {
      debugPrint('[LRCLIB] Network error requesting $uri: $e');
    }
    return null;
  }
}
