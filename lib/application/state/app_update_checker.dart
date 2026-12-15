import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/datasources/app_update_remote_datasource.dart';
import '../../domain/entities/app_release.dart';

/// Decide si hay que ofrecer una versión nueva al abrir la app.
class AppUpdateChecker {
  final AppUpdateRemoteDataSource _remote;

  AppUpdateChecker(this._remote);

  /// La release a ofrecer, o null si no corresponde.
  ///
  /// Solo en Android (el APK es para Android) y no en depuración: ahí la
  /// versión es siempre la de pubspec y avisaría siempre.
  Future<AppRelease?> availableUpdate() async {
    if (kDebugMode || !Platform.isAndroid) return null;
    final latest = await _remote.latestRelease();
    if (latest == null) return null;
    final installed = await PackageInfo.fromPlatform();
    return latest.isNewerThan(installed.version) ? latest : null;
  }
}
