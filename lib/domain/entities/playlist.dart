import 'package:equatable/equatable.dart';
import 'song.dart';

/// Entidad de Dominio para una Lista de Reproducción creada por el usuario.
class Playlist extends Equatable {
  final String id;
  final String name;
  final DateTime createdAt;
  final List<Song> songs;
  final String? coverPath;

  const Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    this.songs = const [],
    this.coverPath,
  });

  int get songCount => songs.length;

  int get totalDurationMs =>
      songs.fold<int>(0, (acc, song) => acc + song.durationMs);

  Playlist copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    List<Song>? songs,
    String? coverPath,
    bool clearCover = false,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      songs: songs ?? this.songs,
      coverPath: clearCover ? null : (coverPath ?? this.coverPath),
    );
  }

  @override
  List<Object?> get props => [id, name, createdAt, songs, coverPath];
}
