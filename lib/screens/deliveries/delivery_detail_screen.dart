import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/courier_contact_helper.dart';
import '../../models/delivery_assignment_model.dart';
import '../../providers/rider_delivery_provider.dart';
import '../../widgets/doorstep_handover_manifest_dialog.dart';
import '../../widgets/live_camera_proof_card.dart';
import '../../widgets/shop_pickup_otp_dialog.dart';
import '../../widgets/delivery_attempt_failed_dialog.dart';

class DeliveryDetailScreen extends StatefulWidget {
  final DeliveryAssignmentModel assignment;

  const DeliveryDetailScreen({super.key, required this.assignment});

  @override
  State<DeliveryDetailScreen> createState() => _DeliveryDetailScreenState();
}

class _DeliveryDetailScreenState extends State<DeliveryDetailScreen> {
  late DeliveryAssignmentModel _current;

  @override
  void initState() {
    super.initState();
    _current = widget.assignment;
  }

  void _showWaybillDispatchDialog(RiderDeliveryProvider deliv) {
    final carrierCtrl = TextEditingController();
    final slipCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final parkCtrl = TextEditingController(text: _current.destinationLga);
    File? waybillPhoto;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Log Interstate Waybill', style: TextStyle(color: AppColors.primaryGold, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: carrierCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Transport Carrier (e.g. AKTC, GIGM) *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: slipCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Waybill Slip / Receipt No *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Driver / Park Phone *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: parkCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Destination Park / City'),
                ),
                const SizedBox(height: 12),
                LiveCameraProofCard(
                  title: 'Waybill Slip Photo (Optional)',
                  hint: 'Snap waybill receipt for customer tracking',
                  photo: waybillPhoto,
                  onPhotoChanged: (file) => setDlgState(() => waybillPhoto = file),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryGold, foregroundColor: Colors.black),
              onPressed: () async {
                if (carrierCtrl.text.trim().isEmpty || slipCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                  _showSnack('Carrier, Slip No, and Driver Phone are required.', isSuccess: false);
                  return;
                }
                Navigator.pop(ctx);
                final ok = await deliv.logWaybillDispatch(
                  orderId: _current.id,
                  carrierName: carrierCtrl.text,
                  slipNumber: slipCtrl.text,
                  driverPhone: phoneCtrl.text,
                  destinationPark: parkCtrl.text,
                  slipPhoto: waybillPhoto,
                );
                if (!mounted) return;
                _showSnack(
                  ok ? 'Waybill dispatch logged & customer notified!' : (deliv.errorMessage ?? 'Failed to log waybill.'),
                  isSuccess: ok,
                );
                if (ok) Navigator.pop(context);
              },
              child: const Text('Submit Waybill'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSnack(String msg, {bool isSuccess = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isSuccess ? AppColors.dispatchEmerald : AppColors.urgentRed,
        content: Text(msg),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deliv = Provider.of<RiderDeliveryProvider>(context);

    // Keep _current in sync if found in activeDeliveries
    final match = deliv.activeDeliveries.where((d) => d.id == _current.id);
    if (match.isNotEmpty) {
      _current = match.first;
    }

    final isPickup = _current.isReadyForPickup;
    final isEnRoute = _current.isOutForDelivery;
    final isDelivered = _current.isDelivered;
    final hasArrived = _current.hasRiderArrived;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('MISSION ${_current.orderNumber}'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.support_agent, color: AppColors.primaryGold),
            tooltip: 'Call Central Dispatch Hotline',
            onPressed: () => CourierContactHelper.callDispatchHotline(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status HUD Header
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _current.orderNumber,
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 12, color: AppColors.primaryGold),
                          const SizedBox(width: 4),
                          Text(
                            'Corridor: ${_current.destinationLga}',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isPickup
                          ? AppColors.primaryGold.withOpacity(0.12)
                          : (isDelivered ? AppColors.dispatchEmerald.withOpacity(0.12) : AppColors.radarBlue.withOpacity(0.12)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isPickup
                            ? AppColors.primaryGold.withOpacity(0.3)
                            : (isDelivered ? AppColors.dispatchEmerald.withOpacity(0.3) : AppColors.radarBlue.withOpacity(0.3)),
                        width: 1.0,
                      ),
                    ),
                    child: Text(
                      isPickup ? 'READY FOR PICKUP' : (isDelivered ? 'DELIVERED' : (hasArrived ? 'AT DOORSTEP' : 'EN ROUTE')),
                      style: TextStyle(
                        color: isPickup
                            ? AppColors.primaryGold
                            : (isDelivered ? AppColors.dispatchEmerald : AppColors.radarBlue),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Milestone Tracker
            _buildMilestoneStepper(isPickup, isEnRoute, hasArrived, isDelivered),
            const SizedBox(height: 14),

            // Origin: Agent / Hub Pickup Card
            _buildContactCard(
              title: 'STEP 1: AGENT / HUB PICKUP',
              name: _current.shopName,
              address: _current.shopAddress,
              phone: _current.shopPhone,
              icon: Icons.store,
              accentColor: AppColors.primaryGold,
              pinLabel: isPickup ? 'Handover OTP: ${_current.pickupPin ?? "Ask Agent"}' : 'Handover Certified ✓',
            ),
            const SizedBox(height: 14),

            // Destination: Customer Recipient Card
            _buildContactCard(
              title: 'STEP 2: CUSTOMER DOORSTEP',
              name: _current.customerName,
              address: '${_current.deliveryAddress} (${_current.destinationLga})',
              phone: _current.customerPhone,
              icon: Icons.location_on,
              accentColor: AppColors.dispatchEmerald,
              pinLabel: isDelivered ? 'Delivery PIN Verified ✓' : (hasArrived ? 'Doorstep Alert Sent' : 'Pending Arrival'),
            ),
            const SizedBox(height: 14),

            // Manifest Items Breakdown
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'PACKAGE CONTENTS & MANIFEST',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${_current.itemsCount} Items',
                          style: const TextStyle(color: AppColors.primaryGold, fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_current.manifestItems.isNotEmpty)
                    ..._current.manifestItems.map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.productName,
                                style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${item.orderedQuantity}x',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Text(
                      _current.itemsSummary,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 12, height: 1.4),
                    ),
                ],
              ),
            ),
            if (_current.hasAuditProofs) ...[
              const SizedBox(height: 14),
              _buildAuditTrailCard(),
            ],
            const SizedBox(height: 20),

            // Primary Action Buttons
            if (isPickup) ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final nextItem = _current.manifestItems.isNotEmpty ? _current.manifestItems.first : null;
                    final success = await showDialog<bool>(
                      context: context,
                      builder: (_) => ShopPickupOtpDialog(
                        orderNumber: _current.orderNumber,
                        shopName: _current.shopName,
                        manifestItems: _current.manifestItems,
                        onVerify: (otp, livePhoto) => deliv.verifyPickupOtp(
                          _current.id,
                          otp,
                          itemId: nextItem?.orderItemId,
                          livePhoto: livePhoto,
                        ),
                      ),
                    );
                    if (success == true) {
                      _showSnack('Agent Handover Verified! Order is now En Route.');
                      if (mounted) setState(() {});
                    }
                  },
                  icon: const Icon(Icons.store, size: 18),
                  label: const Text('Enter Agent Handover OTP & Start Route'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGold,
                    foregroundColor: Colors.black,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ] else if (isEnRoute) ...[
              if (!hasArrived) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final success = await deliv.markArrived(_current.id);
                      _showSnack(
                        success ? '📍 Doorstep Arrival Logged! Customer notified.' : (deliv.errorMessage ?? 'Failed to log arrival.'),
                        isSuccess: success,
                      );
                      if (success && mounted) setState(() {});
                    },
                    icon: const Icon(Icons.location_on, size: 18),
                    label: const Text("📍 I'm Here • Notify Doorstep Arrival"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.radarBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final result = await showDialog<bool>(
                      context: context,
                      builder: (_) => DoorstepHandoverManifestDialog(
                        assignment: _current,
                        onSubmit: (otp, manifest, overallPhoto, itemDefectPhotos) => deliv.submitDoorstepHandover(
                          orderId: _current.id,
                          otp: otp,
                          manifestItems: manifest,
                          overallPhoto: overallPhoto,
                          itemDefectPhotos: itemDefectPhotos,
                        ),
                      ),
                    );
                    if (result == true) {
                      _showSnack('Doorstep Handover Certified! Logged to Fleet Dispatch.');
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.verified_user, size: 18),
                  label: const Text('Complete Doorstep Handover (PIN & Manifest)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.dispatchEmerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showWaybillDispatchDialog(deliv),
                  icon: const Icon(Icons.directions_bus_outlined, size: 18),
                  label: const Text('Log Interstate Waybill Dispatch'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGold,
                    side: const BorderSide(color: AppColors.primaryGold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final res = await showDialog<Map<String, dynamic>>(
                      context: context,
                      builder: (_) => DeliveryAttemptFailedDialog(
                        orderNumber: _current.orderNumber,
                        customerName: _current.customerName,
                        onSubmit: (reason, notes, livePhoto) => deliv.recordDeliveryAttemptFailed(
                          orderId: _current.id,
                          reason: reason,
                          notes: notes,
                          livePhoto: livePhoto,
                        ),
                      ),
                    );
                    if (res != null && res['success'] == true) {
                      final maxReached = res['max_attempts_reached'] == true;
                      _showSnack(
                        maxReached
                            ? 'Max attempts reached! Parcel moved to Returns tab for Agent/Hub return.'
                            : 'Delivery attempt failure logged. Customer alerted.',
                        isSuccess: !maxReached,
                      );
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.report_problem_outlined, size: 16, color: AppColors.urgentRed),
                  label: const Text(
                    'Customer Unreachable? Report Failed Attempt',
                    style: TextStyle(color: AppColors.urgentRed, fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.urgentRed.withOpacity(0.35)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ] else if (isDelivered) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.dispatchEmerald.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.dispatchEmerald.withOpacity(0.3), width: 1.0),
                ),
                alignment: Alignment.center,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: AppColors.dispatchEmerald, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Mission Successfully Fulfilled',
                      style: TextStyle(color: AppColors.dispatchEmerald, fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMilestoneStepper(bool isPickup, bool isEnRoute, bool hasArrived, bool isDelivered) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildMilestoneNode('1. Pickup', isPickup, !isPickup),
          _buildMilestoneLine(!isPickup),
          _buildMilestoneNode('2. En Route', isEnRoute && !hasArrived, hasArrived || isDelivered),
          _buildMilestoneLine(hasArrived || isDelivered),
          _buildMilestoneNode('3. Doorstep', hasArrived && !isDelivered, isDelivered),
          _buildMilestoneLine(isDelivered),
          _buildMilestoneNode('4. Done', false, isDelivered),
        ],
      ),
    );
  }

  Widget _buildMilestoneNode(String label, bool isCurrent, bool isCompleted) {
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted
                ? AppColors.dispatchEmerald
                : (isCurrent ? AppColors.primaryGold : AppColors.surfaceElevated),
            border: Border.all(
              color: isCurrent
                  ? AppColors.primaryGold
                  : (isCompleted ? AppColors.dispatchEmerald : AppColors.surfaceBorder),
              width: 1.0,
            ),
          ),
          child: Icon(
            isCompleted ? Icons.check : (isCurrent ? Icons.circle : Icons.circle_outlined),
            size: isCompleted ? 16 : 9,
            color: isCurrent ? Colors.black : Colors.white,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: isCompleted || isCurrent ? AppColors.textPrimary : AppColors.textMuted,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildMilestoneLine(bool isPassed) {
    return Expanded(
      child: Container(
        height: 2,
        color: isPassed ? AppColors.dispatchEmerald : AppColors.surfaceBorder,
        margin: const EdgeInsets.only(bottom: 14),
      ),
    );
  }

  Widget _buildContactCard({
    required String title,
    required String name,
    required String address,
    required String phone,
    required IconData icon,
    required Color accentColor,
    required String pinLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(color: accentColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  pinLabel,
                  style: TextStyle(color: accentColor, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentColor.withOpacity(0.25), width: 1.0),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      address,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5, height: 1.3),
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          InkWell(
                            onTap: () => CourierContactHelper.callPhone(phone),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.phone, size: 13, color: accentColor),
                                  const SizedBox(width: 5),
                                  Text(
                                    phone,
                                    style: TextStyle(color: accentColor, fontSize: 11.5, fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => CourierContactHelper.openWhatsApp(
                              phone,
                              orderNumber: _current.orderNumber,
                              recipientName: name,
                              isShop: icon == Icons.store,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.dispatchEmerald.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.dispatchEmerald.withOpacity(0.3), width: 1.0),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.chat_bubble_outline, size: 13, color: AppColors.dispatchEmerald),
                                  SizedBox(width: 5),
                                  Text(
                                    'WhatsApp',
                                    style: TextStyle(color: AppColors.dispatchEmerald, fontSize: 11.5, fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAuditTrailCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.dispatchEmerald, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'IMMUTABLE AUDIT PROOFS',
                    style: TextStyle(color: AppColors.dispatchEmerald, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.dispatchEmerald.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('SEALED', style: TextStyle(color: AppColors.dispatchEmerald, fontSize: 9, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (_current.pickupProofImage != null)
                _buildAuditThumbnail('Leg 0: Shop Pickup', _current.pickupProofImage!),
              if (_current.deliveryProofImage != null)
                _buildAuditThumbnail('Leg 1: Doorstep Proof', _current.deliveryProofImage!),
              if (_current.deliveryAttemptPhoto != null)
                _buildAuditThumbnail('Attempt Failure', _current.deliveryAttemptPhoto!, isWarning: true),
              ..._current.rejectionPhotos.map((p) => _buildAuditThumbnail('Rejection Defect', p, isDanger: true)),
              ..._current.manifestItems.where((m) => m.defectPhotoUrl != null).map((m) => _buildAuditThumbnail('Defect: ${m.productName}', m.defectPhotoUrl!, isDanger: true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAuditThumbnail(String label, String url, {bool isWarning = false, bool isDanger = false}) {
    final borderColor = isDanger ? AppColors.urgentRed : (isWarning ? AppColors.primaryGold : AppColors.dispatchEmerald);
    return InkWell(
      onTap: () => _openImageDialog(url, label),
      child: Container(
        width: 100,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor.withOpacity(0.4), width: 1.0),
          color: AppColors.surfaceElevated,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
              child: Image.network(
                url,
                height: 70,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 70,
                  color: AppColors.surfaceElevated,
                  child: const Icon(Icons.broken_image, color: AppColors.textMuted, size: 24),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: borderColor, fontSize: 9, fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openImageDialog(String url, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.surfaceBorder, width: 1.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.5,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('Unable to load photo', style: TextStyle(color: AppColors.textMuted))),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
