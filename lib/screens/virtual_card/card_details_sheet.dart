import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/card.dart';
import '../../services/api_exception.dart';
import '../../services/card_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/auth_widgets.dart';

/// Asks for the transaction PIN, then shows the full card number, expiry and
/// CVV for a short time. Details live only in this widget's state — they are
/// dropped when the sheet closes or the countdown ends.
Future<void> showCardDetailsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _CardDetailsSheet(),
  );
}

class _CardDetailsSheet extends StatefulWidget {
  const _CardDetailsSheet();

  @override
  State<_CardDetailsSheet> createState() => _CardDetailsSheetState();
}

class _CardDetailsSheetState extends State<_CardDetailsSheet> {
  static const _visibleSeconds = 60;

  String _pin = '';
  String? _error;
  bool _loading = false;
  CardSecureDetails? _details;
  int _secondsLeft = _visibleSeconds;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _digit(String d) {
    if (_pin.length >= 4 || _loading) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == 4) _submit();
  }

  void _backspace() {
    if (_pin.isEmpty || _loading) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final details = await CardService.instance.getCardDetails(pin: _pin);
      if (!mounted) return;
      setState(() {
        _details = details;
        _loading = false;
        _secondsLeft = _visibleSeconds;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_secondsLeft <= 1) {
          t.cancel();
          Navigator.of(context).pop();
        } else {
          setState(() => _secondsLeft--);
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _pin = '';
        _error = e.message;
      });
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied'), duration: const Duration(seconds: 1)),
    );
  }

  Widget _row(String label, String value, {bool copyable = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          if (copyable)
            IconButton(
              onPressed: () => _copy(label, value.replaceAll(' ', '')),
              icon: const Icon(Icons.copy_rounded, size: 20),
            ),
        ],
      ),
    );
  }

  String _groupNumber(String n) {
    final digits = n.replaceAll(RegExp(r'\s'), '');
    return [
      for (var i = 0; i < digits.length; i += 4)
        digits.substring(i, i + 4 > digits.length ? digits.length : i + 4),
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final details = _details;

    if (details != null) {
      final mm = details.expiryMonth.padLeft(2, '0');
      final yy = details.expiryYear.length > 2
          ? details.expiryYear.substring(details.expiryYear.length - 2)
          : details.expiryYear;
      return Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Card details',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Hides automatically in ${_secondsLeft}s. Never share these details.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            _row('Name on card', details.name, copyable: false),
            _row('Card number', _groupNumber(details.cardNumber)),
            Row(
              children: [
                Expanded(child: _row('Expiry', '$mm/$yy')),
                Expanded(child: _row('CVV', details.cvv)),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Enter your PIN',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Confirm your transaction PIN to view card details',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          if (_loading)
            const SizedBox(
              height: 64,
              child: Center(child: CircularProgressIndicator()),
            )
          else
            PinDotBoxes(length: 4, filledCount: _pin.length),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          NumericKeypad(
            onDigit: _digit,
            onBackspace: _backspace,
            bottomInset: bottom,
          ),
        ],
      ),
    );
  }
}
