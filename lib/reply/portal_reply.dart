/// Parsed shape of the gate response.
///
/// The wire payload is `{ok, url, expires, message}`; the fields are
/// renamed on the Dart side but the JSON keys are consumed as-is. Any
/// non-success branch (HTTP error, `ok:false`, socket failure) collapses
/// into a [PortalReply.miss] with a diagnostic tag in [note].
class PortalReply {
  const PortalReply({
    required this.pass,
    this.destination,
    this.note,
    this.expiresAt,
  });

  final bool pass;
  final String? destination;
  final String? note;
  final int? expiresAt;

  bool get hasDestination =>
      destination != null && destination!.isNotEmpty;

  factory PortalReply.fromMap(Map<String, dynamic> map) {
    return PortalReply(
      pass: map['ok'] as bool? ?? false,
      destination: map['url'] as String?,
      note: map['message'] as String?,
      expiresAt: map['expires'] as int?,
    );
  }

  factory PortalReply.miss(String reason) =>
      PortalReply(pass: false, note: reason);
}
