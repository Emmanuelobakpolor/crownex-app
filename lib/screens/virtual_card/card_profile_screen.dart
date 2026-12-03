import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_exception.dart';
import '../../services/card_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/auth_widgets.dart';
import 'card_creation_screens.dart';
import 'virtual_card_controller.dart';

/// Collects the extra details Bitnob's card KYC requires (employment,
/// occupation, income, expected usage) before the PIN step. Answers are
/// stored on [VirtualCardController.kycProfile] and sent with the card request.
class CardProfileScreen extends StatefulWidget {
  const CardProfileScreen({
    super.key,
    required this.controller,
    required this.hasExistingPin,
  });

  final VirtualCardController controller;
  final bool hasExistingPin;

  @override
  State<CardProfileScreen> createState() => _CardProfileScreenState();
}

class _CardProfileScreenState extends State<CardProfileScreen> {
  static const _employment = <String, String>{
    'employed': 'Employed',
    'self_employed': 'Self-employed',
    'unemployed': 'Unemployed',
    'retired': 'Retired',
    'student': 'Student',
  };

  final _purpose = TextEditingController();
  final _salary = TextEditingController();
  final _volume = TextEditingController();

  String? _employmentStatus;
  String? _occupation;
  List<({String code, String name})> _occupations = const [];
  bool _loadingOccupations = true;
  String? _loadError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final saved = widget.controller.kycProfile;
    if (saved != null) {
      _employmentStatus = saved['employment_status'];
      _occupation = saved['occupation'];
      _purpose.text = saved['account_purpose'] ?? '';
      _salary.text = saved['annual_salary'] ?? '';
      _volume.text = saved['expected_monthly_volume'] ?? '';
    }
    _loadOccupations();
  }

  @override
  void dispose() {
    _purpose.dispose();
    _salary.dispose();
    _volume.dispose();
    super.dispose();
  }

  Future<void> _loadOccupations() async {
    setState(() {
      _loadingOccupations = true;
      _loadError = null;
    });
    try {
      final list = await CardService.instance.getOccupations();
      if (!mounted) return;
      setState(() {
        _occupations = list;
        _loadingOccupations = false;
        if (_occupation != null && !list.any((o) => o.code == _occupation)) {
          _occupation = null;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingOccupations = false;
        _loadError = e.message;
      });
    }
  }

  void _continue() {
    final salary = double.tryParse(_salary.text.trim());
    final volume = double.tryParse(_volume.text.trim());
    if (_employmentStatus == null ||
        _occupation == null ||
        _purpose.text.trim().isEmpty ||
        salary == null ||
        volume == null) {
      setState(() => _error = 'Please fill in every field.');
      return;
    }
    if (salary < volume) {
      setState(
        () => _error = 'Annual income cannot be lower than monthly spending.',
      );
      return;
    }
    widget.controller.kycProfile = {
      'employment_status': _employmentStatus!,
      'occupation': _occupation!,
      'account_purpose': _purpose.text.trim(),
      'annual_salary': salary.toStringAsFixed(2),
      'expected_monthly_volume': volume.toStringAsFixed(2),
    };
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CardPinScreen(
          controller: widget.controller,
          hasExistingPin: widget.hasExistingPin,
        ),
      ),
    );
  }

  Widget _dropdown({
    required String? value,
    required Map<String, String> options,
    required String hint,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      hint: Text(hint),
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) => setState(() {
        onChanged(v);
        _error = null;
      }),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.fieldFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SizedBox(
                height: 40,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Text(
                      'Cards',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: AuthBackButton(),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                children: [
                  const Text(
                    'A few more details',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Our card partner requires this to verify you before issuing a card.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const AuthFieldLabel('Employment status'),
                  _dropdown(
                    value: _employmentStatus,
                    options: _employment,
                    hint: 'Select status',
                    onChanged: (v) => _employmentStatus = v,
                  ),
                  const SizedBox(height: 16),
                  const AuthFieldLabel('Occupation'),
                  if (_loadingOccupations)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_loadError != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _loadError!,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ),
                        TextButton(
                          onPressed: _loadOccupations,
                          child: const Text('Retry'),
                        ),
                      ],
                    )
                  else
                    _dropdown(
                      value: _occupation,
                      options: {for (final o in _occupations) o.code: o.name},
                      hint: 'Select occupation',
                      onChanged: (v) => _occupation = v,
                    ),
                  const SizedBox(height: 16),
                  const AuthFieldLabel('Purpose of the card'),
                  AuthTextField(
                    controller: _purpose,
                    hintText: 'e.g. Online shopping and subscriptions',
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() => _error = null),
                  ),
                  const SizedBox(height: 16),
                  const AuthFieldLabel('Annual income (USD)'),
                  AuthTextField(
                    controller: _salary,
                    hintText: 'e.g. 6000',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: money,
                    onChanged: (_) => setState(() => _error = null),
                  ),
                  const SizedBox(height: 16),
                  const AuthFieldLabel('Expected monthly spending (USD)'),
                  AuthTextField(
                    controller: _volume,
                    hintText: 'e.g. 200',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: money,
                    onChanged: (_) => setState(() => _error = null),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 12 + bottom),
              child: AuthPrimaryButton(label: 'Continue', onPressed: _continue),
            ),
          ],
        ),
      ),
    );
  }
}
