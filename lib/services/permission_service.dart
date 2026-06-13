import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import '../core/logger.dart';

class PermissionService {
  static final PermissionService _instance = PermissionService._();
  factory PermissionService() => _instance;
  PermissionService._();

  Future<bool> requestStoragePermission() async {
    if (!Platform.isAndroid) return true;

    final status = await Permission.storage.request();
    if (status.isGranted) return true;

    if (status.isPermanentlyDenied) {
      Logger.w('PermissionService', 'Storage permission permanently denied');
      await openAppSettings();
      return false;
    }

    Logger.e('PermissionService', 'Storage permission denied');
    return false;
  }

  Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) return true;

    final status = await Permission.notification.request();
    if (status.isGranted) return true;

    if (status.isPermanentlyDenied) {
      Logger.w('PermissionService', 'Notification permission permanently denied');
      return false;
    }

    return false;
  }

  Future<bool> requestAllPermissions() async {
    final storage = await requestStoragePermission();
    final notification = await requestNotificationPermission();
    return storage && notification;
  }
}
