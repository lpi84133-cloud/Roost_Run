/// Mode the shell locked onto for this install.
///
/// `portal`  — a previous launch was routed to the WebView.
/// `native`  — a previous launch was routed to the game.
/// `blank`   — first launch, nothing committed yet.
enum RunMode {
  portal,
  native,
  blank;

  static RunMode fromWire(String? raw) {
    switch (raw) {
      case 'portal':
        return RunMode.portal;
      case 'native':
        return RunMode.native;
      default:
        return RunMode.blank;
    }
  }

  String toWire() => name;
}
