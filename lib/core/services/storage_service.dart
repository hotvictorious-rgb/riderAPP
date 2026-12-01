// lib/core/services/storage_service.dart
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

class StorageService {
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;
  String? _cachedToken;

  StorageService(this._prefs, this._secureStorage, [this._cachedToken]);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    const secureStorage = FlutterSecureStorage(
      aOptions: AndroidOptions(
        encryptedSharedPreferences: true,
      ),
    );

    String? token;
    try {
      token = await secureStorage.read(key: AppConstants.tokenKey);
      // Seamless one-time migration from legacy plain SharedPreferences
      if (token == null || token.isEmpty) {
        final legacy = prefs.getString(AppConstants.tokenKey);
        if (legacy != null && legacy.isNotEmpty) {
          token = legacy;
          await secureStorage.write(key: AppConstants.tokenKey, value: legacy);
          await prefs.remove(AppConstants.tokenKey);
        }
      }
    } catch (_) {
      token = prefs.getString(AppConstants.tokenKey);
    }

    return StorageService(prefs, secureStorage, token);
  }

  // Token Management (Hardware-Backed Encrypted Keystore/Keychain)
  Future<bool> setToken(String token) async {
    _cachedToken = token;
    try {
      await _secureStorage.write(key: AppConstants.tokenKey, value: token);
      await _prefs.remove(AppConstants.tokenKey);
      return true;
    } catch (_) {
      return await _prefs.setString(AppConstants.tokenKey, token);
    }
  }

  String? getToken() {
    return _cachedToken;
  }

  Future<bool> clearToken() async {
    _cachedToken = null;
    try {
      await _secureStorage.delete(key: AppConstants.tokenKey);
    } catch (_) {}
    return await _prefs.remove(AppConstants.tokenKey);
  }

  // Duty Status Management
  Future<bool> setDutyOnline(bool isOnline) async {
    return await _prefs.setBool(AppConstants.isOnlineKey, isOnline);
  }

  bool isDutyOnline() {
    return _prefs.getBool(AppConstants.isOnlineKey) ?? true;
  }

  // Dynamic API Base URL
  Future<bool> setApiBaseUrl(String url) async {
    return await _prefs.setString(AppConstants.apiBaseUrlKey, url);
  }

  String? getApiBaseUrl() {
    return _prefs.getString(AppConstants.apiBaseUrlKey);
  }

  // User Profile Caching
  Future<bool> setUserData(Map<String, dynamic> user) async {
    return await _prefs.setString(AppConstants.userKey, jsonEncode(user));
  }

  Map<String, dynamic>? getUserData() {
    final raw = _prefs.getString(AppConstants.userKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Device Push Notification Token Caching
  Future<bool> setDeviceToken(String token) async {
    return await _prefs.setString('courier_fcm_device_token', token);
  }

  String? getDeviceToken() {
    return _prefs.getString('courier_fcm_device_token');
  }

  Future<bool> clearDeviceToken() async {
    return await _prefs.remove('courier_fcm_device_token');
  }

  // Active Missions Offline Cache (Zero Dead-Zone Blackout)
  Future<bool> setCachedActiveDeliveries(List<dynamic> rawList) async {
    return await _prefs.setString('courier_cached_active_deliveries', jsonEncode(rawList));
  }

  List<dynamic>? getCachedActiveDeliveries() {
    final raw = _prefs.getString('courier_cached_active_deliveries');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as List<dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAll() async {
    _cachedToken = null;
    try {
      await _secureStorage.deleteAll();
    } catch (_) {}
    await _prefs.clear();
  }
}
