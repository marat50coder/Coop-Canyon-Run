import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../infra/device_agent.dart';
import '../infra/link_probe.dart';
import '../infra/push_relay.dart';
import '../infra/run_vault.dart';
import 'no_link_page.dart';

/// Full-screen WebView shell for the gray offer. Handles safe-area insets,
/// zoom lock, tap polish, keyboard lift, inline media, rotation reflow,
/// cold-start viewport settling, offline detection and back navigation.
class WebShell extends StatefulWidget {
  const WebShell({
    super.key,
    required this.url,
    required this.vault,
    required this.probe,
    required this.push,
    required this.agent,
    this.coldLaunch = false,
  });

  final String url;
  final RunVault vault;
  final LinkProbe probe;
  final PushRelay push;
  final DeviceAgent agent;
  final bool coldLaunch;

  @override
  State<WebShell> createState() => _WebShellState();
}

class _WebShellState extends State<WebShell> with WidgetsBindingObserver {
  late final WebViewController _controller;
  StreamSubscription<List<ConnectivityResult>>? _networkSubscription;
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

    final params = Platform.isIOS
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller =
        WebViewController.fromPlatformCreationParams(
            params,
            onPermissionRequest: (request) => request.grant(),
          )
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(Colors.black)
          ..setUserAgent(widget.agent.userAgent)
          ..enableZoom(false)
          ..setNavigationDelegate(_navigation());
    if (_controller.platform is WebKitWebViewController) {
      (_controller.platform as WebKitWebViewController)
          .setAllowsBackForwardNavigationGestures(true);
    }

    widget.push.onDestination = (url) {
      final uri = Uri.tryParse(url);
      if (mounted && uri != null && uri.hasScheme) {
        _controller.loadRequest(uri);
      }
    };
    _networkSubscription = widget.probe.changes.listen((states) {
      if (states.every((state) => state == ConnectivityResult.none)) {
        // Definitely offline — show it immediately, no DNS probe (a probe
        // hangs for seconds and lets the WebView render its own error page).
        _goOffline();
      }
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
    // force a landscape nudge (that made a cold-start link open sideways then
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
    final rotated = _lastMetricsSize != null &&
        ((_lastMetricsSize!.width < _lastMetricsSize!.height) !=
            (size.width < size.height));
    _lastMetricsSize = size;
    if (!rotated) return;
    _enterImmersive();
    // WKWebView keeps the pre-rotation viewport width for a few hundred ms,
    // so poke resize/orientationchange several times as the frame settles.
    _metricsDebounce?.cancel();
    _pokeReflow(const <int>[40, 160, 320, 560, 850]);
  }

  void _pokeReflow(List<int> delaysMs) {
    for (final ms in delaysMs) {
      Timer(Duration(milliseconds: ms), () {
        if (!mounted) return;
        _controller.runJavaScript(
          'window.dispatchEvent(new Event("orientationchange"));'
          'window.dispatchEvent(new Event("resize"));'
          'if(window.visualViewport)'
          '  window.visualViewport.dispatchEvent(new Event("resize"));',
        ).catchError((_) {});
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
    final value = await widget.vault.consumePushUrl();
    final uri = value == null ? null : Uri.tryParse(value);
    if (mounted && uri != null && uri.hasScheme) {
      await _controller.loadRequest(uri);
    }
  }

  NavigationDelegate _navigation() {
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
        // -999 = cancelled (a new navigation superseded this one).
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
        if (<String>{'http', 'https', 'about', 'data', 'blob'}
            .contains(uri.scheme)) {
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
    bool online = true;
    try {
      online = await widget.probe.canReachNetwork();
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
        builder: (_) => NoLinkPage(
          probe: widget.probe,
          retryBuilder: (_) => WebShell(
            url: current,
            vault: widget.vault,
            probe: widget.probe,
            push: widget.push,
            agent: widget.agent,
          ),
        ),
      ),
    );
  }

  // ── JS injections (each guarded by its own sentinel, fingerprint-unique) ──

  void _applyInsetGuard() {
    _controller.runJavaScript(r'''
(() => {
  const win = window;
  if (win.__ccrInsetKeeper) return;
  win.__ccrInsetKeeper = true;
  const tag = 'ccr-inset-sheet';
  const css = [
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
  ].join('');
  const kbOpen = () => {
    const vv = win.visualViewport;
    return !!vv && vv.height < win.innerHeight * 0.75;
  };
  const apply = () => {
    if (kbOpen()) return;
    const host = document.head || document.documentElement;
    if (!host) return;
    let meta = document.querySelector('meta[name="viewport"]');
    if (!meta) {
      meta = document.createElement('meta');
      meta.name = 'viewport';
      meta.content = 'width=device-width, initial-scale=1, viewport-fit=contain';
      host.appendChild(meta);
    } else {
      const clean = (meta.content || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      meta.content = `${clean}${clean ? ', ' : ''}viewport-fit=contain`;
    }
    let sheet = document.getElementById(tag);
    if (!sheet) {
      sheet = document.createElement('style');
      sheet.id = tag;
      host.appendChild(sheet);
    }
    sheet.textContent = css;
  };
  const later = () => { win.setTimeout(apply, 170); win.setTimeout(apply, 640); };
  ['pushState', 'replaceState'].forEach((name) => {
    const orig = history[name];
    history[name] = function(...args) {
      const out = orig.apply(this, args);
      later();
      return out;
    };
  });
  win.addEventListener('popstate', later);
  apply();
  win.setInterval(apply, 2900);
})();
''');
  }

  void _applyZoomLock() {
    _controller.runJavaScript(r'''
(() => {
  if (window.__ccrZoomLock) return;
  window.__ccrZoomLock = true;
  const setMeta = () => {
    const host = document.head || document.documentElement;
    if (!host) return;
    let vp = document.querySelector('meta[name="viewport"]');
    if (!vp) {
      vp = document.createElement('meta');
      vp.setAttribute('name', 'viewport');
      host.appendChild(vp);
    }
    vp.setAttribute('content',
      'width=device-width, initial-scale=1.0, maximum-scale=1.0, ' +
      'minimum-scale=1.0, user-scalable=no, viewport-fit=contain');
  };
  setMeta();
  const block = (e) => { e.preventDefault(); };
  ['gesturestart', 'gesturechange', 'gestureend'].forEach((t) =>
    document.addEventListener(t, block, {passive: false}));
  document.addEventListener('touchmove', (e) => {
    if (e.scale !== undefined && e.scale !== 1) e.preventDefault();
  }, {passive: false});
  let prevTap = 0;
  document.addEventListener('touchend', (e) => {
    const now = Date.now();
    if (now - prevTap <= 300) e.preventDefault();
    prevTap = now;
  }, {passive: false});
  ['pushState', 'replaceState'].forEach((name) => {
    const orig = history[name];
    history[name] = function(...args) {
      const out = orig.apply(this, args);
      setTimeout(setMeta, 150);
      return out;
    };
  });
  window.addEventListener('popstate', () => setTimeout(setMeta, 150));
})();
''');
  }

  void _applyTapPolish() {
    _controller.runJavaScript(r'''
(() => {
  if (window.__ccrTapPolish) return;
  window.__ccrTapPolish = true;
  const st = document.createElement('style');
  st.id = 'ccr-tap-polish';
  st.textContent =
    '*{-webkit-tap-highlight-color:transparent!important;}' +
    '*:not(input):not(textarea):not([contenteditable="true"]){' +
      '-webkit-touch-callout:none!important;}';
  (document.head || document.documentElement).appendChild(st);
})();
''');
  }

  void _applyKeyboardLift() {
    _controller.runJavaScript(r'''
(() => {
  if (window.__ccrInputLift) return;
  window.__ccrInputLift = true;
  const isField = (n) => !!n && (
    n.matches?.('input, textarea, select, [contenteditable="true"]')
  );
  const bring = () => {
    const a = document.activeElement;
    if (!isField(a)) return;
    a.scrollIntoView({behavior: 'auto', block: 'nearest'});
  };
  document.addEventListener('focusin', (ev) => {
    if (isField(ev.target)) window.setTimeout(bring, 350);
  }, true);
})();
''');
  }

  void _applyFocusScaleGuard() {
    if (!Platform.isIOS) return;
    _controller.runJavaScript(r'''
(() => {
  if (window.__ccrFocusScale) return;
  window.__ccrFocusScale = true;
  const st = document.createElement('style');
  st.textContent =
    'input,textarea,select,[contenteditable="true"]{' +
    'font-size:max(16px,1em)!important;}';
  (document.head || document.documentElement).appendChild(st);
})();
''');
  }

  void _applyInlinePlayback() {
    _controller.runJavaScript(r'''
(() => {
  if (window.__ccrInlineMedia) return;
  window.__ccrInlineMedia = true;
  const wake = (v) => {
    if (!(v instanceof HTMLVideoElement)) return;
    v.setAttribute('playsinline', '');
    v.setAttribute('webkit-playsinline', '');
    v.playsInline = true;
    v.autoplay = true;
    const p = v.play();
    if (p?.catch) p.catch(() => {});
  };
  const walk = (n) => {
    if (n instanceof HTMLVideoElement) wake(n);
    n.querySelectorAll?.('video').forEach(wake);
  };
  walk(document);
  new MutationObserver((recs) => {
    recs.forEach((r) => r.addedNodes.forEach(walk));
  }).observe(document.documentElement, {childList: true, subtree: true});
})();
''');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _metricsDebounce?.cancel();
    _networkSubscription?.cancel();
    widget.push.onDestination = null;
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
