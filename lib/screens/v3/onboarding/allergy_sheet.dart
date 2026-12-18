import 'package:calorai/screens/v3/core/v3_theme.dart';
import 'package:calorai/screens/v3/onboarding/cta_button.dart';
import 'package:flutter/material.dart';

/// Title-cases a user-entered allergy: trims and capitalises each word.
String formatAllergyEntry(String raw) {
  return raw
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

/// Opens a bottom sheet to add a custom allergy. Resolves to the formatted
/// entry, or null when dismissed.
Future<String?> showAddAllergySheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: v3White,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _AddAllergySheet(),
  );
}

class _AddAllergySheet extends StatefulWidget {
  const _AddAllergySheet();

  @override
  State<_AddAllergySheet> createState() => _AddAllergySheetState();
}

class _AddAllergySheetState extends State<_AddAllergySheet> {
  final _ctrl = TextEditingController();

  bool get _valid => _ctrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_valid) return;
    Navigator.of(context).pop(formatAllergyEntry(_ctrl.text));
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom +
        MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Add an allergy or restriction',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: v3Ink,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            autofocus: true,
            cursorColor: v3Green,
            maxLength: 20,
            buildCounter: (_,
                    {required currentLength,
                    required isFocused,
                    maxLength}) =>
                null,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: v3Ink,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. Kiwi',
              filled: true,
              fillColor: v3Bg,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE3E8DC)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE3E8DC)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: v3Green, width: 1.6),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OnboardingCta(
            label: 'Add',
            enabled: _valid,
            showArrow: false,
            onPressed: _valid ? _submit : null,
          ),
        ],
      ),
    );
  }
}
