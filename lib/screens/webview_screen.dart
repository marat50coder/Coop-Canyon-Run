import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../ui/theme.dart';
import '../ui/widgets.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({
    super.key,
    required this.title,
    required this.url,
    this.whiteBackground = false,
  });

  final String title;
  final String url;
  final bool whiteBackground;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(
          widget.whiteBackground ? Colors.white : AppColors.sky)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _error = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _loading = false);
            }
          },
          onWebResourceError: (error) {
            // Only surface top-level failures (e.g. no internet).
            if (error.isForMainFrame ?? true) {
              if (mounted) {
                setState(() {
                  _loading = false;
                  _error = true;
                });
              }
            }
          },
        ),
      );
    _load();
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = false;
    });
    _controller.loadRequest(Uri.parse(widget.url));
  }

  Future<bool> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final shouldPop = await _handleBack();
        if (shouldPop) navigator.pop();
      },
      child: Scaffold(
        backgroundColor: widget.whiteBackground ? Colors.white : AppColors.sky,
        appBar: AppBar(
          backgroundColor: AppColors.grass,
          foregroundColor: Colors.white,
          title: Text(widget.title,
              style: AppText.body(20, color: Colors.white, weight: FontWeight.w900)),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              if (!_error) WebViewWidget(controller: _controller),
              if (_loading && !_error)
                const Center(
                  child: CircularProgressIndicator(color: AppColors.grass),
                ),
              if (_error) _errorView(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 64, color: AppColors.rock),
            const SizedBox(height: 16),
            Text('Unable to load the page',
                textAlign: TextAlign.center,
                style: AppText.body(20,
                    color: AppColors.ink, weight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text('Please check your internet connection and try again.',
                textAlign: TextAlign.center, style: AppText.body(15)),
            const SizedBox(height: 20),
            CartoonButton(
                label: 'Retry', width: 180, icon: Icons.refresh, onTap: _load),
          ],
        ),
      ),
    );
  }
}
