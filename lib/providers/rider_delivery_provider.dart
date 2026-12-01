import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../core/services/storage_service.dart';
import '../models/delivery_assignment_model.dart';
import '../models/return_case_model.dart';

class RiderDeliveryProvider with ChangeNotifier {
  final ApiClient _apiClient;
  final StorageService? _storageService;

  bool _isLoading = false;
  String? _errorMessage;
  List<DeliveryAssignmentModel> _activeDeliveries = [];
  List<DeliveryAssignmentModel> _history = [];
  List<ReturnCaseModel> _activeReturns = [];
  DeliveryAssignmentModel? _selectedDelivery;

  RiderDeliveryProvider(this._apiClient, [this._storageService]);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<DeliveryAssignmentModel> get activeDeliveries => _activeDeliveries;
  List<DeliveryAssignmentModel> get history => _history;
  List<ReturnCaseModel> get activeReturns => _activeReturns;
  DeliveryAssignmentModel? get selectedDelivery => _selectedDelivery;

  void selectDelivery(DeliveryAssignmentModel item) {
    _selectedDelivery = item;
    notifyListeners();
  }

  bool _isSuccess(dynamic data) {
    if (data == null || data is! Map) return false;
    return data['status'] == true || data['status'] == 'success' || data['success'] == true;
  }

  Future<void> fetchActiveDeliveries() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.get(ApiEndpoints.riderActiveOrders);
      if (response.statusCode == 200 && response.data['data'] != null) {
        final list = response.data['data'] as List;
        _activeDeliveries = list.map((e) => DeliveryAssignmentModel.fromJson(e as Map<String, dynamic>)).toList();
        // Persist offline cache
        _storageService?.setCachedActiveDeliveries(list);
      }
    } catch (e) {
      // Graceful offline fallback to avoid blank screen in dead zones
      final cached = _storageService?.getCachedActiveDeliveries();
      if (cached != null && cached.isNotEmpty) {
        _activeDeliveries = cached.map((e) => DeliveryAssignmentModel.fromJson(e as Map<String, dynamic>)).toList();
        _errorMessage = null;
      } else {
        _errorMessage = 'Unable to refresh active assignments from dispatch.';
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchHistory() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiClient.get(ApiEndpoints.riderHistory);
      if (response.statusCode == 200 && response.data['data'] != null) {
        final list = response.data['data'] as List;
        _history = list.map((e) => DeliveryAssignmentModel.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (e) {
      _errorMessage = 'Unable to refresh trip logs from dispatch.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> markArrived(int orderId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiEndpoints.riderMarkArrived,
        data: {'order_id': orderId},
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        _updateLocalArrivedStatus(orderId);
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = response.data['message'] ?? 'Unable to mark doorstep arrival.';
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Failed to mark doorstep arrival.';
      } else {
        _errorMessage = 'Network connection failed. Could not mark doorstep arrival.';
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> verifyPickupOtp(int orderId, String otp, {int? itemId, File? livePhoto}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (livePhoto != null) {
        payload = FormData.fromMap({
          'order_id': orderId,
          if (itemId != null) 'item_id': itemId,
          'otp': otp.trim(),
          'photo': await MultipartFile.fromFile(
            livePhoto.path,
            filename: 'pickup_${orderId}.jpg',
          ),
        });
      } else {
        payload = {
          'order_id': orderId,
          if (itemId != null) 'item_id': itemId,
          'otp': otp.trim(),
        };
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderVerifyPickupOtp,
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        _updateLocalOrderStatus(orderId, 'out_for_delivery');
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = response.data['message'] ?? 'Pickup verification failed.';
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Pickup verification failed.';
      } else {
        _errorMessage = 'Network connection failed. Could not verify pickup.';
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> verifyCustomerDeliveryOtp(int orderId, String otp, {File? livePhoto}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (livePhoto != null) {
        payload = FormData.fromMap({
          'order_id': orderId,
          'otp': otp.trim(),
          'photo': await MultipartFile.fromFile(
            livePhoto.path,
            filename: 'delivery_${orderId}.jpg',
          ),
        });
      } else {
        payload = {'order_id': orderId, 'otp': otp.trim()};
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderVerifyDeliveryOtp,
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        _updateLocalOrderStatus(orderId, 'delivered');
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = response.data['message'] ?? 'Customer delivery code invalid.';
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Customer delivery code invalid.';
      } else {
        _errorMessage = 'Network connection failed. Could not verify delivery OTP.';
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> fetchActiveReturns() async {
    try {
      final response = await _apiClient.get(ApiEndpoints.riderActiveReturns);
      if (response.statusCode == 200 && response.data['data'] != null) {
        final list = response.data['data'] as List;
        _activeReturns = list.map((e) => ReturnCaseModel.fromJson(e as Map<String, dynamic>)).toList();
        notifyListeners();
      }
    } catch (_) {
      // Graceful offline or empty returns
    }
  }

  Future<Map<String, dynamic>> submitDoorstepHandover({
    required int orderId,
    required String otp,
    required List<Map<String, dynamic>> manifestItems,
    File? overallPhoto,
    Map<int, File>? itemDefectPhotos,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (overallPhoto != null || (itemDefectPhotos != null && itemDefectPhotos.isNotEmpty)) {
        final map = <String, dynamic>{
          'order_id': orderId,
          'otp': otp.trim(),
          'manifest_items': jsonEncode(manifestItems),
        };
        if (overallPhoto != null) {
          map['photo'] = await MultipartFile.fromFile(
            overallPhoto.path,
            filename: 'doorstep_${orderId}.jpg',
          );
        }
        if (itemDefectPhotos != null) {
          for (final entry in itemDefectPhotos.entries) {
            map['item_photo_${entry.key}'] = await MultipartFile.fromFile(
              entry.value.path,
              filename: 'defect_${entry.key}.jpg',
            );
          }
        }
        payload = FormData.fromMap(map);
      } else {
        payload = {
          'order_id': orderId,
          'otp': otp.trim(),
          'manifest_items': manifestItems,
        };
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderDoorstepHandover,
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        _updateLocalOrderStatus(orderId, 'delivered');
        await fetchActiveReturns();
        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'message': response.data['message'] ?? 'Doorstep handover verified successfully.',
          'data': response.data['data'],
        };
      }
      _errorMessage = response.data['message'] ?? 'Doorstep handover failed.';
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'message': _errorMessage!};
    } catch (e) {
      bool isLocked = false;
      if (e is DioException && e.response != null) {
        final resData = e.response?.data;
        isLocked = e.response?.statusCode == 423 || (resData is Map && (resData['locked'] == true || resData['is_locked'] == true));
        _errorMessage = (resData is Map ? resData['message'] as String? : null) ?? 'Doorstep handover failed.';
      } else {
        _errorMessage = 'Network connection failed. Could not verify doorstep handover.';
      }
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'locked': isLocked, 'message': _errorMessage!};
    }
  }

  Future<bool> verifyVendorReturnOtp({
    required int returnCaseId,
    required String otp,
    File? livePhoto,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (livePhoto != null) {
        payload = FormData.fromMap({
          'otp': otp.trim(),
          'photo': await MultipartFile.fromFile(
            livePhoto.path,
            filename: 'agent_return_${returnCaseId}.jpg',
          ),
        });
      } else {
        payload = {
          'otp': otp.trim(),
        };
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderConfirmReturn(returnCaseId),
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        _activeReturns.removeWhere((c) => c.id == returnCaseId);
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = response.data['message'] ?? 'Vendor return verification failed.';
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Vendor return verification failed.';
      } else {
        _errorMessage = 'Network connection failed. Could not verify vendor return OTP.';
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<Map<String, dynamic>> recordDeliveryAttemptFailed({
    required int orderId,
    required String reason,
    String? notes,
    File? livePhoto,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (livePhoto != null) {
        final map = <String, dynamic>{
          'order_id': orderId,
          'reason': reason,
          if (notes != null && notes.isNotEmpty) 'notes': notes.trim(),
          'photo': await MultipartFile.fromFile(
            livePhoto.path,
            filename: 'attempt_${orderId}.jpg',
          ),
        };
        payload = FormData.fromMap(map);
      } else {
        payload = {
          'order_id': orderId,
          'reason': reason,
          if (notes != null && notes.isNotEmpty) 'notes': notes.trim(),
        };
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderDeliveryAttemptFailed,
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        final data = response.data['data'] as Map<String, dynamic>?;
        final maxAttemptsReached = data?['max_attempts_reached'] == true;

        if (maxAttemptsReached) {
          _activeDeliveries.removeWhere((o) => o.id == orderId);
          await fetchActiveReturns();
        } else {
          await fetchActiveDeliveries();
        }

        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'message': response.data['message'] ?? 'Delivery attempt logged.',
          'max_attempts_reached': maxAttemptsReached,
        };
      }
      _errorMessage = response.data['message'] ?? 'Unable to record delivery attempt failure.';
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'message': _errorMessage!};
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Failed to log delivery attempt failure.';
      } else {
        _errorMessage = 'Network connection failed. Could not log delivery attempt.';
      }
      _isLoading = false;
      notifyListeners();
      return {'success': false, 'message': _errorMessage!};
    }
  }

  /// Log Interstate Waybill Dispatch (carrier, slip number, driver phone, destination park, optional slip photo)
  Future<bool> logWaybillDispatch({
    required int orderId,
    required String carrierName,
    required String slipNumber,
    required String driverPhone,
    String? destinationPark,
    File? slipPhoto,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      dynamic payload;
      if (slipPhoto != null) {
        payload = FormData.fromMap({
          'carrier_name': carrierName.trim(),
          'slip_number': slipNumber.trim(),
          'driver_phone': driverPhone.trim(),
          if (destinationPark != null && destinationPark.trim().isNotEmpty) 'destination_park': destinationPark.trim(),
          'photo': await MultipartFile.fromFile(
            slipPhoto.path,
            filename: 'waybill_${orderId}.jpg',
          ),
        });
      } else {
        payload = {
          'carrier_name': carrierName.trim(),
          'slip_number': slipNumber.trim(),
          'driver_phone': driverPhone.trim(),
          if (destinationPark != null && destinationPark.trim().isNotEmpty) 'destination_park': destinationPark.trim(),
        };
      }

      final response = await _apiClient.post(
        ApiEndpoints.riderLogWaybill(orderId),
        data: payload,
      );

      if (response.statusCode == 200 && _isSuccess(response.data)) {
        await fetchActiveDeliveries();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = response.data['message'] ?? 'Unable to log waybill dispatch.';
    } catch (e) {
      if (e is DioException && e.response != null) {
        _errorMessage = e.response?.data['message'] ?? 'Failed to log waybill dispatch.';
      } else {
        _errorMessage = 'Network connection failed. Could not log waybill.';
      }
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  void _updateLocalArrivedStatus(int orderId) {
    final idx = _activeDeliveries.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      _activeDeliveries[idx] = _activeDeliveries[idx].copyWith(hasRiderArrived: true);
    }
  }

  void _updateLocalOrderStatus(int orderId, String newStatus) {
    final idx = _activeDeliveries.indexWhere((o) => o.id == orderId);
    if (idx != -1) {
      final current = _activeDeliveries[idx];
      final updated = current.copyWith(
        orderStatus: newStatus,
        hasRiderArrived: newStatus == 'delivered' ? true : current.hasRiderArrived,
      );

      if (newStatus == 'delivered') {
        _activeDeliveries.removeAt(idx);
        _history.insert(0, updated);
      } else {
        _activeDeliveries[idx] = updated;
      }
    }
  }
}
