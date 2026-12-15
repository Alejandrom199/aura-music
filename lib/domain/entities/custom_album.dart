import 'package:equatable/equatable.dart';

/// Entidad de Dominio para un Álbum Propio / Personalizado creado por el usuario.
class CustomAlbum extends Equatable {
  final String id;
  final String title;
  final String artist;
  final String? year;
  final String? coverPath;
  final List<int> songIds;
  final DateTime createdAt;

  const CustomAlbum({
    required this.id,
    required this.title,
    required this.artist,
    this.year,
    this.coverPath,
    this.songIds = const [],
    required this.createdAt,
  });

  int get songCount => songIds.length;

  CustomAlbum copyWith({
    String? id,
    String? title,
    String? artist,
    String? year,
    String? coverPath,
    List<int>? songIds,
    DateTime? createdAt,
    bool clearCover = false,
  }) {
    return CustomAlbum(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      year: year ?? this.year,
      coverPath: clearCover ? null : (coverPath ?? this.coverPath),
      songIds: songIds ?? this.songIds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'year': year,
      'coverPath': coverPath,
      'songIds': songIds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CustomAlbum.fromJson(Map<String, dynamic> json) {
    return CustomAlbum(
      id: json['id'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String? ?? 'Varios Artistas',
      year: json['year'] as String?,
      coverPath: json['coverPath'] as String?,
      songIds:
          (json['songIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    artist,
    year,
    coverPath,
    songIds,
    createdAt,
  ];
}
