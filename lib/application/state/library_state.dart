import 'package:equatable/equatable.dart';
import '../../domain/entities/song.dart';

class LibraryState extends Equatable {
  final bool isLoading;
  final bool hasPermission;
  final List<Song> allSongs;
  final List<Song> filteredSongs;
  final String searchQuery;
  final String? errorMessage;
  final bool ignoreShortAudios;

  const LibraryState({
    this.isLoading = false,
    this.hasPermission = false,
    this.allSongs = const [],
    this.filteredSongs = const [],
    this.searchQuery = '',
    this.errorMessage,
    this.ignoreShortAudios = true,
  });

  LibraryState copyWith({
    bool? isLoading,
    bool? hasPermission,
    List<Song>? allSongs,
    List<Song>? filteredSongs,
    String? searchQuery,
    String? errorMessage,
    bool? ignoreShortAudios,
  }) {
    return LibraryState(
      isLoading: isLoading ?? this.isLoading,
      hasPermission: hasPermission ?? this.hasPermission,
      allSongs: allSongs ?? this.allSongs,
      filteredSongs: filteredSongs ?? this.filteredSongs,
      searchQuery: searchQuery ?? this.searchQuery,
      errorMessage: errorMessage,
      ignoreShortAudios: ignoreShortAudios ?? this.ignoreShortAudios,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    hasPermission,
    allSongs,
    filteredSongs,
    searchQuery,
    errorMessage,
    ignoreShortAudios,
  ];
}
