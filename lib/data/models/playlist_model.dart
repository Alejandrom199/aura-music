import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import 'song_model.dart';

class PlaylistModel extends Playlist {
  const PlaylistModel({
    required super.id,
    required super.name,
    required super.createdAt,
    super.songs = const [],
    super.coverPath,
  });

  factory PlaylistModel.fromEntity(Playlist entity) {
    return PlaylistModel(
      id: entity.id,
      name: entity.name,
      createdAt: entity.createdAt,
      songs: entity.songs,
      coverPath: entity.coverPath,
    );
  }

  factory PlaylistModel.fromJson(Map<String, dynamic> json) {
    final rawSongs = json['songs'] as List<dynamic>? ?? [];
    final songs = rawSongs
        .map(
          (e) => LocalSongModel.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();

    return PlaylistModel(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      songs: songs,
      coverPath: json['coverPath'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toIso8601String(),
      'coverPath': coverPath,
      'songs': songs
          .map(
            (song) => song is LocalSongModel
                ? song.toJson()
                : LocalSongModel.fromEntity(song).toJson(),
          )
          .toList(),
    };
  }

  @override
  PlaylistModel copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    List<Song>? songs,
    String? coverPath,
    bool clearCover = false,
  }) {
    return PlaylistModel(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      songs: songs ?? this.songs,
      coverPath: clearCover ? null : (coverPath ?? this.coverPath),
    );
  }
}
