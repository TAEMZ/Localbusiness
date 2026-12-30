import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';

/// Lightweight in-app table/appointment inquiry sheet writing to `inquiries`.
class BookingRequestSheet extends StatefulWidget {
  final String businessId;
  final String businessName;
  final String creatorId;

  const BookingRequestSheet({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.creatorId,
  });

  static Future<void> show(
    BuildContext context, {
    required String businessId,
    required String businessName,
    required String creatorId,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => BookingRequestSheet(
        businessId: businessId,
        businessName: businessName,
        creatorId: creatorId,
      ),
    );
  }

  @override
  State<BookingRequestSheet> createState() => _BookingRequestSheetState();
}

class _BookingRequestSheetState extends State<BookingRequestSheet> {
  final _serviceCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 18, minute: 0);
  int _partySize = 2;
  bool _submitting = false;

  @override
  void dispose() {
    _serviceCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 120)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _submit() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Sonner.warning(context, 'Please sign in to send a request.');
      return;
    }
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty) {
      Sonner.warning(context, 'Please add a callback phone number.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final dateStr = DateFormat('EEE, MMM d').format(_selectedDate);
      final timeStr = _selectedTime.format(context);
      await FirebaseFirestore.instance.collection('inquiries').add({
        'businessId': widget.businessId,
        'businessName': widget.businessName,
        'creatorId': widget.creatorId,
        'userId': user.uid,
        'userEmail': user.email ?? '',
        'userName': user.displayName ?? user.email?.split('@').first ?? 'Guest',
        'phone': phone,
        'service': _serviceCtrl.text.trim(),
        'note': _noteCtrl.text.trim(),
        'partySize': _partySize,
        'requestedDate': '$dateStr at $timeStr',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (widget.creatorId.isNotEmpty) {
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.creatorId)
              .collection('notifications')
              .add({
            'type': 'booking_request',
            'title': 'New request for ${widget.businessName}',
            'body': '$dateStr at $timeStr ($_partySize guests).',
            'businessId': widget.businessId,
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }

      if (!mounted) return;
      Navigator.pop(context);
      Sonner.success(
        context,
        'Request sent',
        description: 'The owner will confirm or respond shortly.',
      );
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Unable to send request', description: '$e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppColors.accentOf(context);
    final l = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        22 + (bottomInset > sysBottom ? bottomInset : sysBottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 3.5,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            l.request_booking,
            style: AppTypography.display(context, size: 22),
          ),
          const SizedBox(height: 4),
          Text(
            widget.businessName,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: Icon(Icons.calendar_today_outlined, size: 16, color: accent),
                  label: Text(DateFormat('MMM d').format(_selectedDate)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: Icon(Icons.schedule_rounded, size: 17, color: accent),
                  label: Text(_selectedTime.format(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Party size / Guests',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const Spacer(),
              IconButton(
                onPressed: _partySize > 1
                    ? () => setState(() => _partySize--)
                    : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Text(
                '$_partySize',
                style: AppTypography.numeric(context, size: 16),
              ),
              IconButton(
                onPressed: _partySize < 40
                    ? () => setState(() => _partySize++)
                    : null,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Callback Phone',
              hintText: '0912345678',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _serviceCtrl,
            decoration: const InputDecoration(
              labelText: 'Service or Table Preference (optional)',
              hintText: 'e.g. Window table, Haircut, Spa package',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Sending...' : l.submit),
            ),
          ),
        ],
      ),
    );
  }
}
