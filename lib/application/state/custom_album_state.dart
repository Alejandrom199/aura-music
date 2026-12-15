import 'package:equatable/equatable.dart';
import '../../domain/entities/custom_album.dart';

class CustomAlbumState extends Equatable {
  final List<CustomAlbum> albums;
  final Set<String> hiddenDeviceAlbums;
  final bool isLoading;

  const CustomAlbumState({
    this.albums = const [],
    this.hiddenDeviceAlbums = const {},
    this.isLoading = false,
  });

  CustomAlbumState copyWith({
    List<CustomAlbum>? albums,
    Set<String>? hiddenDeviceAlbums,
    bool? isLoading,
  }) {
    return CustomAlbumState(
      albums: albums ?? this.albums,
      hiddenDeviceAlbums: hiddenDeviceAlbums ?? this.hiddenDeviceAlbums,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => [albums, hiddenDeviceAlbums, isLoading];
}
