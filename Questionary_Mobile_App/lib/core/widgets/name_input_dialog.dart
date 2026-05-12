import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_text_field.dart';

/// Reusable "name input" dialog.
///
/// Owns its [TextEditingController] / [GlobalKey] via [State], so the
/// controller is disposed only after the dialog widget tree has fully
/// torn down. That avoids the
/// `'package:flutter/src/widgets/framework.dart': Failed assertion ...
/// dependents.isEmpty' is not true` crash that fires when callers
/// dispose a controller too early after `await showDialog`.
class NameInputDialog extends StatefulWidget {
  const NameInputDialog({
    super.key,
    required this.title,
    required this.fieldLabel,
    this.description,
    this.initialValue,
    this.hint,
    this.confirmLabel = 'Save',
    this.cancelLabel = 'Cancel',
    this.maxLength = 60,
    this.disallowSlashes = true,
    this.keyboardType,
    this.validator,
  });

  /// Convenience that wraps `showDialog<String>` and returns the trimmed
  /// name (or `null` if the user cancelled).
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String fieldLabel,
    String? description,
    String? initialValue,
    String? hint,
    String confirmLabel = 'Save',
    String cancelLabel = 'Cancel',
    int maxLength = 60,
    bool disallowSlashes = true,
    TextInputType? keyboardType,
    String? Function(String value)? validator,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialogCtx) => NameInputDialog(
        title: title,
        fieldLabel: fieldLabel,
        description: description,
        initialValue: initialValue,
        hint: hint,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        maxLength: maxLength,
        disallowSlashes: disallowSlashes,
        keyboardType: keyboardType,
        validator: validator,
      ),
    );
  }

  final String title;
  final String fieldLabel;
  final String? description;
  final String? initialValue;
  final String? hint;
  final String confirmLabel;
  final String cancelLabel;
  final int maxLength;
  final bool disallowSlashes;
  final TextInputType? keyboardType;

  /// Optional validator. Receives the trimmed text. Return `null` when
  /// valid, or a user-facing error string. When `null`, the dialog falls
  /// back to its built-in (required + length + slash) checks.
  final String? Function(String value)? validator;

  @override
  State<NameInputDialog> createState() => _NameInputDialogState();
}

class _NameInputDialogState extends State<NameInputDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  String? _validate(String? raw) {
    final s = (raw ?? '').trim();
    if (widget.validator != null) return widget.validator!(s);
    if (s.isEmpty) return '${widget.fieldLabel} is required.';
    if (widget.disallowSlashes && s.contains('/')) {
      return 'Slashes are not allowed.';
    }
    if (s.length > widget.maxLength) {
      return 'Keep it under ${widget.maxLength} characters.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: AppTypography.titleLg),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.description != null) ...[
              Text(
                widget.description!,
                style: AppTypography.bodySm
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            AppTextField(
              label: widget.fieldLabel,
              hint: widget.hint,
              controller: _controller,
              autofocus: true,
              keyboardType: widget.keyboardType,
              textInputAction: TextInputAction.done,
              validator: _validate,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(widget.cancelLabel),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
