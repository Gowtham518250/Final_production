/// Central text redaction for logs and crash reporting.
abstract final class LogRedactor {
  static String redact(Object? value) {
    var text = value?.toString() ?? '';

    text = text.replaceAll(
      RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b'),
      '[REDACTED_EMAIL]',
    );
    text = text.replaceAll(
      RegExp(r'\b(?:\+?91[-\s]?)?[6-9]\d{9}\b'),
      '[REDACTED_PHONE]',
    );
    text = text.replaceAll(
      RegExp(
        r'\b(?:[Oo][Tt][Pp]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Tt][Oo][Kk][Ee][Nn]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]|[Bb][Ee][Aa][Rr][Ee][Rr])\b\s*[:=]\s*\S+',
      ),
      '[REDACTED_CREDENTIAL]',
    );
    text = text.replaceAll(
      RegExp(r'\b(?:[Uu][Pp][Ii][_ -]?[Ii][Dd]|[Vv][Pp][Aa])\b\s*[:=]\s*\S+'),
      '[REDACTED_UPI_ID]',
    );
    text = text.replaceAll(
      RegExp(
        r'\b(?:[Uu][Tt][Rr]|[Pp][Aa][Yy][Mm][Ee][Nn][Tt][_ -]?[Ii][Dd]|[Tt][Rr][Aa][Nn][Ss][Aa][Cc][Tt][Ii][Oo][Nn][_ -]?[Ii][Dd])\b\s*[:=]?\s*[A-Za-z0-9_-]{8,}',
      ),
      '[REDACTED_PAYMENT_ID]',
    );

    return text;
  }
}
