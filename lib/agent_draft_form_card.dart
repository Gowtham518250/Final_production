import 'package:flutter/material.dart';

/// Generic editable form for any assistant action that could not be finished
/// (Khata entry, stock update, attendance, online order, invoice payment).
///
/// The backend describes the form (`fields`, with the values the owner already
/// gave). Missing required fields are highlighted. Saving only asks the server
/// to prepare the normal preview; nothing changes until the owner confirms it.
class AgentDraftFormCard extends StatefulWidget {
  final Map<String, dynamic> draft;
  final Future<void> Function(String draftType, Map<String, dynamic> values)
      onSave;
  final VoidCallback onDismiss;

  const AgentDraftFormCard({
    super.key,
    required this.draft,
    required this.onSave,
    required this.onDismiss,
  });

  @override
  State<AgentDraftFormCard> createState() => _AgentDraftFormCardState();
}

class _FieldSpec {
  final String key;
  final String label;
  final String type;
  final bool required;
  final String? hint;
  final List<Map<String, String>> options;

  _FieldSpec({
    required this.key,
    required this.label,
    required this.type,
    required this.required,
    required this.hint,
    required this.options,
  });

  factory _FieldSpec.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    return _FieldSpec(
      key: json['key']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      type: json['type']?.toString() ?? 'text',
      required: json['required'] == true,
      hint: json['hint']?.toString(),
      options: rawOptions is List
          ? [
              for (final o in rawOptions.whereType<Map>())
                {
                  'value': o['value']?.toString() ?? '',
                  'label': o['label']?.toString() ?? '',
                },
            ]
          : const [],
    );
  }
}

class _AgentDraftFormCardState extends State<AgentDraftFormCard> {
  static final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');

  final List<_FieldSpec> _specs = [];
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _selected = {};
  late final String _draftType;
  bool _showErrors = false;
  bool _saving = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _draftType = widget.draft['draft_type']?.toString() ?? '';
    final fields = widget.draft['fields'];
    if (fields is List) {
      for (final raw in fields.whereType<Map>()) {
        final spec = _FieldSpec.fromJson(Map<String, dynamic>.from(raw));
        if (spec.key.isEmpty) continue;
        _specs.add(spec);
        final value = raw['value']?.toString();
        if (spec.type == 'select') {
          _selected[spec.key] = (value == null || value.isEmpty) ? null : value;
        } else {
          _controllers[spec.key] = TextEditingController(text: value ?? '');
        }
      }
    }
    // Highlight what is still needed right away.
    final missing = widget.draft['missing_fields'];
    _showErrors = missing is List && missing.isNotEmpty;
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _value(_FieldSpec spec) => spec.type == 'select'
      ? (_selected[spec.key] ?? '')
      : (_controllers[spec.key]?.text.trim() ?? '');

  /// A name-or-phone style rule: required fields that the backend marked
  /// optional-when-the-other-is-present arrive with `required: true` only for
  /// the field that is currently needed, so the flag is trusted as sent.
  bool _isNameOrPhone(_FieldSpec spec) =>
      spec.key == 'customer_name' || spec.key == 'customer_phone';

  bool get _nameAndPhoneBothEmpty {
    final pair = _specs.where(_isNameOrPhone).toList();
    return pair.length == 2 && pair.every((s) => _value(s).isEmpty);
  }

  /// Required-ness of a field. Name and phone are an "either one" pair.
  bool _isRequired(_FieldSpec spec) {
    if (_isNameOrPhone(spec) &&
        _specs.where(_isNameOrPhone).length == 2) {
      return _nameAndPhoneBothEmpty;
    }
    return spec.required;
  }

  String? _errorFor(_FieldSpec spec) {
    final value = _value(spec);
    if (value.isEmpty) {
      return (_isRequired(spec) && _showErrors) ? 'Required' : null;
    }
    switch (spec.type) {
      case 'phone':
        return _phonePattern.hasMatch(value)
            ? null
            : 'Enter a valid 10-digit number';
      case 'number':
      case 'money':
        final n = double.tryParse(value.replaceAll(',', ''));
        return (n == null || n <= 0) ? 'Enter a number above 0' : null;
    }
    return null;
  }

  bool get _isValid {
    for (final spec in _specs) {
      final value = _value(spec);
      if (_isRequired(spec) && value.isEmpty) return false;
      if (value.isNotEmpty && _errorFor(spec) != null) return false;
    }
    return true;
  }

  Future<void> _save() async {
    setState(() {
      _showErrors = true;
      _serverError = null;
    });
    if (!_isValid) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_draftType, {
        for (final spec in _specs) spec.key: _value(spec),
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _serverError = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate(_FieldSpec spec) async {
    final current = DateTime.tryParse(_value(spec)) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    final iso = '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    setState(() => _controllers[spec.key]?.text = iso);
  }

  Widget _buildField(_FieldSpec spec) {
    final error = _errorFor(spec);
    final label = spec.label;
    switch (spec.type) {
      case 'select':
        return DropdownMenu<String>(
          key: ValueKey('draft-select-${spec.key}'),
          expandedInsets: EdgeInsets.zero,
          label: Text(label),
          enableFilter: true,
          requestFocusOnTap: true,
          initialSelection: _selected[spec.key],
          errorText: error,
          helperText: spec.hint,
          dropdownMenuEntries: [
            for (final o in spec.options)
              DropdownMenuEntry<String>(value: o['value']!, label: o['label']!),
          ],
          onSelected: (v) => setState(() => _selected[spec.key] = v),
        );
      case 'date':
        return TextField(
          controller: _controllers[spec.key],
          readOnly: true,
          onTap: _saving ? null : () => _pickDate(spec),
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            suffixIcon: const Icon(Icons.calendar_today, size: 18),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        );
      default:
        final numeric = spec.type == 'number' || spec.type == 'money';
        return TextField(
          controller: _controllers[spec.key],
          onChanged: (_) => setState(() {}),
          keyboardType: spec.type == 'phone'
              ? TextInputType.phone
              : numeric
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
          maxLength: spec.type == 'phone' ? 10 : null,
          minLines: spec.type == 'multiline' ? 2 : 1,
          maxLines: spec.type == 'multiline' ? 4 : 1,
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            helperText: spec.hint,
            prefixText: spec.type == 'money' ? '₹ ' : null,
            counterText: '',
            border: const OutlineInputBorder(),
            isDense: true,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = widget.draft['title']?.toString() ?? 'Complete the details';
    final note = widget.draft['note']?.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.edit_note),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Dismiss',
                    icon: const Icon(Icons.close),
                    onPressed: _saving ? null : widget.onDismiss,
                  ),
                ],
              ),
              const Text(
                'Fill the highlighted fields. Nothing is saved until you '
                'confirm the preview.',
              ),
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(note, style: TextStyle(color: scheme.error)),
              ],
              for (final spec in _specs) ...[
                const SizedBox(height: 12),
                _buildField(spec),
              ],
              if (_serverError != null) ...[
                const SizedBox(height: 10),
                Text(_serverError!, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save & preview'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
