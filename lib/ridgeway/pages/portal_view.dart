import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../infra/local_coffer.dart';
import '../infra/net_pulse.dart';
import '../infra/notif_beacon.dart';
import '../infra/wire_agent.dart';
import 'offline_pane.dart';

/// Full-screen WebView shell for the gray offer. Owns safe-area insets, zoom
/// lock, tap polish, keyboard lift, inline media, rotation reflow, cold-start
/// viewport settling, offline detection and back navigation.
class PortalView extends StatefulWidget {
  const PortalView({
    super.key,
    required this.url,
    required this.coffer,
    required this.pulse,
    required this.beacon,
    required this.agent,
    this.coldLaunch = false,
  });

  final String url;
  final LocalCoffer coffer;
  final NetPulse pulse;
  final NotifBeacon beacon;
  final WireAgent agent;
  final bool coldLaunch;

  @override
  State<PortalView> createState() => _PortalViewState();
}

class _PortalViewState extends State<PortalView> with WidgetsBindingObserver {
  late final WebViewController _controller;
  StreamSubscription<List<ConnectivityResult>>? _linkSub;
  bool _viewportReady = false;
  bool _coldReloadIssued = false;
  bool _offlineShown = false;
  int _redirectAttempts = 0;
  String? _lastMainUrl;
  Timer? _metricsDebounce;
  Size? _lastMetricsSize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterImmersive();
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    final creationParams = Platform.isIOS
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(
      creationParams,
      onPermissionRequest: (request) => request.grant(),
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent(widget.agent.userAgent)
      ..enableZoom(false)
      ..setNavigationDelegate(_makeDelegate());
    final platform = _controller.platform;
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(true);
    }

    widget.beacon.onDestination = (url) {
      final uri = Uri.tryParse(url);
      if (mounted && uri != null && uri.hasScheme) {
        _controller.loadRequest(uri);
      }
    };
    _linkSub = widget.pulse.changes.listen((states) {
      var offline = true;
      for (final s in states) {
        if (s != ConnectivityResult.none) {
          offline = false;
          break;
        }
      }
      // Definitely offline — show it immediately, no DNS probe (a probe hangs
      // for seconds and lets the WebView render its own error page).
      if (offline) _goOffline();
    });

    if (widget.coldLaunch) {
      _settleColdViewport();
    } else {
      _viewportReady = true;
      _controller.loadRequest(Uri.parse(widget.url));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePending());
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _settleColdViewport() async {
    _enterImmersive();
    // Let immersive mode settle in the phone's ACTUAL orientation before the
    // WebView mounts, so WKWebView measures the correct viewport. We do NOT
    // force a landscape nudge (that made cold-start links open sideways then
    // flip). Any residual stretch is corrected post-load by the resize + one
    // reload, in the current orientation.
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    setState(() => _viewportReady = true);
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    setState(() {});
    final view = View.of(context);
    final size = view.physicalSize;
    final wasPortrait = _lastMetricsSize == null
        ? null
        : _lastMetricsSize!.width < _lastMetricsSize!.height;
    final isPortrait = size.width < size.height;
    _lastMetricsSize = size;
    if (wasPortrait == null || wasPortrait == isPortrait) return;
    _enterImmersive();
    _metricsDebounce?.cancel();
    // WKWebView keeps the pre-rotation viewport width for a few hundred ms,
    // so poke resize/orientationchange several times as the frame settles.
    _pokeReflow(const <int>[40, 160, 320, 560, 850]);
  }

  void _pokeReflow(List<int> delaysMs) {
    for (final ms in delaysMs) {
      Timer(Duration(milliseconds: ms), () {
        if (!mounted) return;
        _controller
            .runJavaScript(
              'window.dispatchEvent(new Event("orientationchange"));'
              'window.dispatchEvent(new Event("resize"));'
              'if(window.visualViewport)'
              '  window.visualViewport.dispatchEvent(new Event("resize"));',
            )
            .catchError((_) {});
      });
    }
    _metricsDebounce = Timer(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      _applyInsetGuard();
      _applyZoomLock();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _enterImmersive();
      _consumePending();
    }
  }

  Future<void> _consumePending() async {
    final value = await widget.coffer.consumePushUrl();
    final uri = value == null ? null : Uri.tryParse(value);
    if (mounted && uri != null && uri.hasScheme) {
      await _controller.loadRequest(uri);
    }
  }

  NavigationDelegate _makeDelegate() {
    return NavigationDelegate(
      onPageStarted: (url) {
        _lastMainUrl = url;
      },
      onPageFinished: (_) {
        _redirectAttempts = 0;
        _applyInsetGuard();
        _applyZoomLock();
        _applyTapPolish();
        _applyKeyboardLift();
        _applyFocusScaleGuard();
        _applyInlinePlayback();
        Future<void>.delayed(const Duration(milliseconds: 800), () async {
          if (!mounted) return;
          setState(() {});
          await _controller.runJavaScript(
            'window.dispatchEvent(new Event("resize"));'
            'window.visualViewport?.dispatchEvent(new Event("resize"));',
          );
          _applyInsetGuard();
          if (widget.coldLaunch && !_coldReloadIssued) {
            _coldReloadIssued = true;
            await _controller.reload();
          }
        });
      },
      onWebResourceError: (error) {
        // -999 = cancelled (a newer navigation superseded this one).
        if (error.errorCode == -999) return;
        // WKWebView sometimes reports isForMainFrame as null for the main
        // navigation — treat null as main-frame so a real load failure is
        // never silently swallowed.
        final mainFrame = error.isForMainFrame ?? true;
        final lower = error.description.toLowerCase();
        final redirectLoop = error.errorCode == -1007 ||
            lower.contains('too_many_redirects') ||
            lower.contains('too many redirects');
        if (redirectLoop && _lastMainUrl != null && _redirectAttempts < 3) {
          _redirectAttempts++;
          _controller.loadRequest(Uri.parse(_lastMainUrl!));
          return;
        }
        if (!mainFrame) return;
        _showOfflineAfterProbe();
      },
      onNavigationRequest: (request) {
        final uri = Uri.tryParse(request.url);
        if (uri == null) return NavigationDecision.prevent;
        const supported = <String>{'http', 'https', 'about', 'data', 'blob'};
        if (supported.contains(uri.scheme)) {
          if (request.isMainFrame) _lastMainUrl = request.url;
          return NavigationDecision.navigate;
        }
        launchUrl(uri, mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      },
    );
  }

  /// Confirms an outage with a reachability probe (used for WebView load
  /// errors, which can be transient) before routing to the offline screen.
  Future<void> _showOfflineAfterProbe() async {
    if (_offlineShown) return;
    var online = true;
    try {
      online = await widget.pulse.canReachNetwork();
    } catch (_) {
      online = false;
    }
    if (online) return;
    _goOffline();
  }

  /// Routes to the offline screen immediately (no probe). Guarded so multiple
  /// triggers cannot stack screens.
  Future<void> _goOffline() async {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    String current;
    try {
      current = await _controller.currentUrl() ?? widget.url;
    } catch (_) {
      current = widget.url;
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OfflinePane(
          pulse: widget.pulse,
          retryBuilder: (_) => PortalView(
            url: current,
            coffer: widget.coffer,
            pulse: widget.pulse,
            beacon: widget.beacon,
            agent: widget.agent,
          ),
        ),
      ),
    );
  }

  // ── JS injections (each guarded by its own sentinel, fingerprint-unique) ──

  void _applyInsetGuard() {
    _controller.runJavaScript(r'''
(function(){
  var w = window;
  if (w.__crunViewGuard) return;
  w.__crunViewGuard = true;
  var sheetId = 'crun-view-sheet';
  var cssParts = [
    ':root{',
      '--safe-area-inset-top:0px!important;',
      '--safe-area-inset-right:0px!important;',
      '--safe-area-inset-bottom:0px!important;',
      '--safe-area-inset-left:0px!important;',
      '--sat:0px!important;--sar:0px!important;',
      '--sab:0px!important;--sal:0px!important;',
      '--safe-top:0px!important;--safe-right:0px!important;',
      '--safe-bottom:0px!important;--safe-left:0px!important;',
    '}',
    // Lock document edges: no rubber-band overscroll revealing the black
    // scaffold. Never touches the site's own horizontal padding.
    'html,body{overscroll-behavior:none!important;',
    'overscroll-behavior-y:none!important;}'
  ];
  var cssBody = cssParts.join('');
  function kbOpen(){
    var vv = w.visualViewport;
    return !!vv && vv.height < w.innerHeight * 0.75;
  }
  function apply(){
    if (kbOpen()) return;
    var host = document.head || document.documentElement;
    if (!host) return;
    var meta = document.querySelector('meta[name="viewport"]');
    if (!meta) {
      meta = document.createElement('meta');
      meta.name = 'viewport';
      meta.content = 'width=device-width, initial-scale=1, viewport-fit=contain';
      host.appendChild(meta);
    } else {
      var stripped = (meta.content || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      meta.content = stripped + (stripped ? ', ' : '') + 'viewport-fit=contain';
    }
    var sheet = document.getElementById(sheetId);
    if (!sheet) {
      sheet = document.createElement('style');
      sheet.id = sheetId;
      host.appendChild(sheet);
    }
    sheet.textContent = cssBody;
  }
  function later(){
    w.setTimeout(apply, 170);
    w.setTimeout(apply, 640);
  }
  var histMethods = ['pushState', 'replaceState'];
  for (var i = 0; i < histMethods.length; i++) {
    (function(name){
      var orig = history[name];
      history[name] = function(){
        var out = orig.apply(this, arguments);
        later();
        return out;
      };
    })(histMethods[i]);
  }
  w.addEventListener('popstate', later);
  apply();
  w.setInterval(apply, 2900);
})();
''');
  }

  void _applyZoomLock() {
    _controller.runJavaScript(r'''
(function(){
  if (window.__crunPinchStop) return;
  window.__crunPinchStop = true;
  function setViewport(){
    var host = document.head || document.documentElement;
    if (!host) return;
    var vp = document.querySelector('meta[name="viewport"]');
    if (!vp) {
      vp = document.createElement('meta');
      vp.setAttribute('name', 'viewport');
      host.appendChild(vp);
    }
    vp.setAttribute('content',
      'width=device-width, initial-scale=1.0, maximum-scale=1.0, '
      + 'minimum-scale=1.0, user-scalable=no, viewport-fit=contain');
  }
  setViewport();
  function block(e){ e.preventDefault(); }
  var gestureTypes = ['gesturestart', 'gesturechange', 'gestureend'];
  for (var i = 0; i < gestureTypes.length; i++) {
    document.addEventListener(gestureTypes[i], block, {passive: false});
  }
  document.addEventListener('touchmove', function(e){
    if (e.scale !== undefined && e.scale !== 1) e.preventDefault();
  }, {passive: false});
  var prevTap = 0;
  document.addEventListener('touchend', function(e){
    var now = Date.now();
    if (now - prevTap <= 300) e.preventDefault();
    prevTap = now;
  }, {passive: false});
  var histMethods = ['pushState', 'replaceState'];
  for (var j = 0; j < histMethods.length; j++) {
    (function(name){
      var orig = history[name];
      history[name] = function(){
        var out = orig.apply(this, arguments);
        setTimeout(setViewport, 150);
        return out;
      };
    })(histMethods[j]);
  }
  window.addEventListener('popstate', function(){
    setTimeout(setViewport, 150);
  });
})();
''');
  }

  void _applyTapPolish() {
    _controller.runJavaScript(r'''
(function(){
  if (window.__crunTapWipe) return;
  window.__crunTapWipe = true;
  var st = document.createElement('style');
  st.id = 'crun-tap-wipe';
  st.textContent =
    '*{-webkit-tap-highlight-color:transparent!important;}'
    + '*:not(input):not(textarea):not([contenteditable="true"]){'
    +   '-webkit-touch-callout:none!important;}';
  (document.head || document.documentElement).appendChild(st);
})();
''');
  }

  void _applyKeyboardLift() {
    _controller.runJavaScript(r'''
(function(){
  if (window.__crunFieldRise) return;
  window.__crunFieldRise = true;
  function isField(node){
    if (!node) return false;
    var m = node.matches;
    if (typeof m !== 'function') return false;
    return m.call(node, 'input, textarea, select, [contenteditable="true"]');
  }
  function bring(){
    var a = document.activeElement;
    if (!isField(a)) return;
    a.scrollIntoView({behavior: 'auto', block: 'nearest'});
  }
  document.addEventListener('focusin', function(ev){
    if (isField(ev.target)) window.setTimeout(bring, 350);
  }, true);
})();
''');
  }

  void _applyFocusScaleGuard() {
    if (!Platform.isIOS) return;
    _controller.runJavaScript(r'''
(function(){
  if (window.__crunFontFloor) return;
  window.__crunFontFloor = true;
  var st = document.createElement('style');
  st.textContent =
    'input,textarea,select,[contenteditable="true"]{'
    + 'font-size:max(16px,1em)!important;}';
  (document.head || document.documentElement).appendChild(st);
})();
''');
  }

  void _applyInlinePlayback() {
    _controller.runJavaScript(r'''
(function(){
  if (window.__crunVideoWake) return;
  window.__crunVideoWake = true;
  function wake(v){
    if (!(v instanceof HTMLVideoElement)) return;
    v.setAttribute('playsinline', '');
    v.setAttribute('webkit-playsinline', '');
    v.playsInline = true;
    v.autoplay = true;
    try {
      var p = v.play();
      if (p && p.catch) p.catch(function(){});
    } catch(e){}
  }
  function walk(n){
    if (n instanceof HTMLVideoElement) wake(n);
    if (n && n.querySelectorAll) {
      var vids = n.querySelectorAll('video');
      for (var i = 0; i < vids.length; i++) wake(vids[i]);
    }
  }
  walk(document);
  new MutationObserver(function(recs){
    for (var i = 0; i < recs.length; i++) {
      var added = recs[i].addedNodes;
      for (var j = 0; j < added.length; j++) walk(added[j]);
    }
  }).observe(document.documentElement, {childList: true, subtree: true});
})();
''');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _metricsDebounce?.cancel();
    _linkSub?.cancel();
    widget.beacon.onDestination = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.of(context).viewPadding;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await _controller.canGoBack()) {
          await _controller.goBack();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: _viewportReady
            ? Padding(
                // Respect notch/Dynamic Island (top + sides) AND the home
                // indicator (bottom) in BOTH orientations. Cold-start uses
                // viewPadding (never EdgeInsets.zero).
                padding: EdgeInsets.only(
                  top: safe.top,
                  bottom: safe.bottom,
                  left: safe.left,
                  right: safe.right,
                ),
                child: WebViewWidget(controller: _controller),
              )
            : const ColoredBox(color: Colors.black),
      ),
    );
  }
}
