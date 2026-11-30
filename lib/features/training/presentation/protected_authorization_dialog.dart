import 'package:flutter/material.dart';

import '../../../core/theme.dart';

enum AuthorizationPromptKind { administrative, clinical }

enum AuthorizationPromptState { unavailable, denied, locked, expired }

/// Read-only training preview. The live verifier and its dismissal/expiry
/// coordination belong to the approved PIN implementation.
class ProtectedAuthorizationDialog extends StatelessWidget {
  const ProtectedAuthorizationDialog({
    required this.kind,
    required this.status,
    required this.operationLabel,
    required this.scopeLabel,
    super.key,
  });

  final AuthorizationPromptKind kind;
  final AuthorizationPromptState status;
  final String operationLabel;
  final String scopeLabel;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    String text(String ar, String en) => arabic ? ar : en;
    final admin = kind == AuthorizationPromptKind.administrative;
    final message = switch (status) {
      AuthorizationPromptState.unavailable => text(
        'التحقق المحمي غير متاح في المعاينة التدريبية.',
        'Protected verification is unavailable in this training preview.',
      ),
      AuthorizationPromptState.denied => text(
        'تم رفض التفويض.',
        'Authorization denied.',
      ),
      AuthorizationPromptState.locked => text(
        'التحقق مقفول مؤقتًا.',
        'Verification temporarily locked.',
      ),
      AuthorizationPromptState.expired => text(
        'انتهت صلاحية التفويض.',
        'Authorization expired.',
      ),
    };

    return AlertDialog(
      scrollable: true,
      icon: Icon(
        admin
            ? Icons.admin_panel_settings_outlined
            : Icons.medical_services_outlined,
      ),
      title: Text(
        admin
            ? text('تفويض إداري', 'Administrative authorization')
            : text('تفويض طبي', 'Clinical authorization'),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SnowyUi.spaceMedium,
        children: [
          Text(operationLabel, style: Theme.of(context).textTheme.titleMedium),
          Text(scopeLabel),
          TextField(
            enabled: false,
            obscureText: true,
            decoration: InputDecoration(
              labelText: admin
                  ? text('الرمز الإداري', 'Admin PIN')
                  : text('الرمز الطبي', 'Clinical PIN'),
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
          Semantics(liveRegion: true, child: Text(message)),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(text('إغلاق', 'Close')),
        ),
        FilledButton(onPressed: null, child: Text(text('تحقق', 'Verify'))),
      ],
    );
  }
}
