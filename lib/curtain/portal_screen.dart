import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../relay/alert_beacon.dart';
import '../relay/plume_agent.dart';
import '../relay/roost_safe.dart';
import '../relay/wire_gauge.dart';
import 'offline_notice.dart';

/// Immersive full-screen WebView (gray content).
///
/// Wired for: forged device UA, both orientations, immersive system UI,
/// external-scheme hand-off, redirect-loop recovery, live connectivity
/// guard, warm push link loading, file uploads (via MethodChannel),
/// third-party cookies, media autoplay and safe-area / keyboard CSS
/// fixes.
class PortalScreen extends StatefulWidget {
  const PortalScreen({
    super.key,
    required this.destinationLink,
    required this.safe,
    required this.beacon,
    required this.wire,
  });

  final String destinationLink;
  final RoostSafe safe;
  final AlertBeacon beacon;
  final WireGauge wire;

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _shieldVisible = true;
  bool _offlineOpened = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  StreamSubscription<List<ConnectivityResult>>? _networkSub;
  Timer? _networkDebounce;

  static const MethodChannel _uploadBridge =
      MethodChannel('roost_run/upload');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _hideSystemBars();
    _createController();

    widget.beacon.onLiveLink = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    // Debounced connectivity guard — a 700ms grace absorbs VPN flicker
    // and captive-portal handoffs without flashing the offline screen.
    _networkSub = widget.wire.updates.listen((List<ConnectivityResult> r) {
      final bool none = r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none);
      if (!none) {
        _networkDebounce?.cancel();
        return;
      }
      _networkDebounce?.cancel();
      _networkDebounce = Timer(
        const Duration(milliseconds: 700),
        _openOffline,
      );
    });
  }

  void _hideSystemBars() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _hideSystemBars();
  }

  void _createController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(plumeAgent.agent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _shieldVisible = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _shieldVisible = false);
          _redirectRetries = 0;
          _injectSafeAreaFix();
          _injectKeyboardFix();
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          final String desc = err.description.toLowerCase();

          // Redirect-loop retry — up to three attempts before showing
          // the offline screen.
          final bool loop = desc.contains('too_many_redirects') ||
              desc.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          // Immediately hide the WebView's native error page. Then, if
          // this is a DNS/disconnect code, jump straight to the offline
          // screen (skip the redundant DNS probe that would leave the
          // black robot page visible for several seconds).
          if (mounted) setState(() => _shieldVisible = true);
          final bool netFail = desc.contains('name_not_resolved') ||
              desc.contains('internet_disconnected') ||
              desc.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21;

          if (netFail) {
            _openOffline();
          } else {
            _openOfflineIfReallyDown();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> internal = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (internal.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          _launchExternal(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroidClient();
    _web.loadRequest(Uri.parse(widget.destinationLink));
  }

  void _tuneAndroidClient() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    a.setMediaPlaybackRequiresUserGesture(false);
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );
    a.setOnShowFileSelector(_pickFiles);

    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadBridge
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openOfflineIfReallyDown() async {
    if (_offlineOpened) return;
    final bool up = await widget.wire.isReachable();
    if (up) return;
    _openOffline();
  }

  void _openOffline() {
    if (_offlineOpened || !mounted) return;
    _offlineOpened = true;
    final String resume = _lastMainFrame ?? widget.destinationLink;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflineNotice(
          onRetryBuild: (_) => PortalScreen(
            destinationLink: resume,
            safe: widget.safe,
            beacon: widget.beacon,
            wire: widget.wire,
          ),
        ),
      ),
    );
  }

  // Scroll the focused input above the keyboard once, using non-smooth
  // scroll so it doesn't fight the keyboard animation.
  void _injectKeyboardFix() {
    _web.runJavaScript(r'''
(function(){
  if (window.__rrKb) return; window.__rrKb = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function focusUp(){
    var el = document.activeElement; if(!isField(el)) return;
    var vp = window.visualViewport;
    if(vp){
      var r = el.getBoundingClientRect(); var bottom = vp.offsetTop + vp.height;
      if(r.bottom > bottom - 20 || r.top < vp.offsetTop){
        el.scrollIntoView({behavior:'auto',block:'nearest'});
      }
    } else {
      el.scrollIntoView({behavior:'auto',block:'nearest'});
    }
  }
  document.addEventListener('focusin', function(e){
    if (isField(e.target)) setTimeout(focusUp, 350);
  });
  if (window.visualViewport){
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function(){
      var h = window.visualViewport.height;
      if (h < prev) setTimeout(focusUp, 120);
      prev = h;
    });
  }
})();
''');
  }

  // Neutralise site-defined safe-area insets so notched Android devices
  // don't render a white gutter above / below the content. Never touches
  // html/body/#app/#root horizontal padding — that would collapse the
  // partner site's own gutters (see .cursor/rules/webview_safe_area_injection).
  void _injectSafeAreaFix() {
    _web.runJavaScript(r'''
(function(){
  if(window.__rrSa) return; window.__rrSa = true;
  var CID = '__rr_sa';
  var CSS = ':root{--safe-area-inset-top:0px!important;'
    +'--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;'
    +'--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{'
    +'padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if (kbOpen()) return;
    var head = document.head || document.documentElement; if(!head) return;
    var m = document.querySelector('meta[name="viewport"]');
    if (m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c = (m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c + (c ? ', ' : '') + 'viewport-fit=contain');
    }
    var s = document.getElementById(CID);
    if(!s){ s = document.createElement('style'); s.id = CID; head.appendChild(s); }
    if(s.textContent !== CSS) s.textContent = CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o = history[fn];
    history[fn] = function(){
      var r = o.apply(this, arguments);
      setTimeout(apply, 80); setTimeout(apply, 400);
      return r;
    };
  });
  window.addEventListener('popstate', function(){ setTimeout(apply, 80); });
  setInterval(apply, 2500);
})();
''');
  }

  Future<void> _stepBack() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _networkSub?.cancel();
    _networkDebounce?.cancel();
    widget.beacon.onLiveLink = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _stepBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // SafeArea (top + sides) keeps the WebView clear of the
            // camera cutout in BOTH orientations. Bottom stays 0 — the
            // keyboard is handled via the JS scroll fix.
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _web),
            ),
            if (_shieldVisible && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFFB347)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
