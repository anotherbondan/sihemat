/// Runtime-checked advisory DTO. Nulls stay unknown; money remains a string.
class DraftView {
  DraftView.fromJson(Map<String, dynamic> value)
    : data = Map.unmodifiable(value) {
    if (value['id'] is! String ||
        value['draft_version'] is! int ||
        value['base_financial_revision'] is! int ||
        value['reviewed'] is! bool ||
        value['item'] is! Map<String, dynamic> ||
        value['issues'] is! List ||
        !const [
          'needs_clarification',
          'needs_confirmation',
          'stale',
          'expired',
          'confirmed',
        ].contains(value['status'])) {
      throw const FormatException('Invalid draft');
    }
    for (final key in [
      'conversation_id',
      'message_id',
      'time_source',
      'reference_at',
      'timezone',
      'expires_at',
    ]) {
      if (value[key] is! String) {
        throw const FormatException('Invalid draft metadata');
      }
    }
    if (value['occurred_at'] != null && value['occurred_at'] is! String) {
      throw const FormatException('Invalid effective time');
    }
    if (value['confirmed_transaction_id'] != null &&
        value['confirmed_transaction_id'] is! String) {
      throw const FormatException('Invalid confirmed reference');
    }
    final p = item;
    if (!const [null, 'income', 'expense'].contains(p['kind']) ||
        !const [
          null,
          'mandatory',
          'flexible',
          'unspecified',
        ].contains(p['essentiality']) ||
        p['currency'] != 'IDR' ||
        p['description'] is! String ||
        p['inferred_fields'] is! List) {
      throw const FormatException('Invalid advisory fields');
    }
    for (final key in ['amount', 'occurred_on', 'category', 'income_source']) {
      if (p[key] != null && p[key] is! String) {
        throw const FormatException('Invalid nullable string');
      }
    }
    if (p['amount'] != null &&
        !RegExp(
          r'^(0|[1-9][0-9]{0,17})\.[0-9]{2}$',
        ).hasMatch(p['amount'] as String)) {
      throw const FormatException('Invalid exact money');
    }
  }
  final Map<String, dynamic> data;
  Map<String, dynamic> get item => data['item'] as Map<String, dynamic>;
  String get id => data['id'] as String;
  String get status => data['status'] as String;
  int get version => data['draft_version'] as int;
}
