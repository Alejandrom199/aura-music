import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

abstract class IPermissionService {
  Future<bool> hasAudioPermission();
  Future<bool> requestAudioPermission();
  Future<bool> requestNotificationPermission();
  Future<bool> openSettings();
}

class PermissionService implements IPermissionService {
  @override
  Future<bool> requestNotificationPermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.notification.request();
      return status.isGranted;
    }
    return true;
  }

  @override
  Future<bool> hasAudioPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      // En plataformas de escritorio o web no se requieren estos permisos móviles
      return true;
    }

    if (Platform.isAndroid) {
      final audioStatus = await Permission.audio.status;
      if (audioStatus.isGranted) return true;

      final storageStatus = await Permission.storage.status;
      if (storageStatus.isGranted) return true;

      return false;
    }

    if (Platform.isIOS) {
      final mediaStatus = await Permission.mediaLibrary.status;
      return mediaStatus.isGranted;
    }

    return true;
  }

  @override
  Future<bool> requestAudioPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return true;
    }

    if (Platform.isAndroid) {
      // Solicitar permiso de notificaciones para controles en barra de estado y segundo plano
      await Permission.notification.request();

      // En Android 13+ (SDK 33) se utiliza Permission.audio
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) return true;

      // Respaldo para Android 12 o inferior
      final storageStatus = await Permission.storage.request();
      return storageStatus.isGranted;
    }

    if (Platform.isIOS) {
      final mediaStatus = await Permission.mediaLibrary.request();
      return mediaStatus.isGranted;
    }

    return true;
  }

  @override
  Future<bool> openSettings() async {
    return await openAppSettings();
  }
}
