import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/ridge_config.dart';
import '../infra/local_coffer.dart';
import '../infra/notif_beacon.dart';

/// Push opt-in promo shown before the portal (once, then snoozed). Uses the
/// real result of the OS dialog to decide whether to snooze.
class NotifPitch extends StatefulWidget {
  const NotifPitch({
    super.key,
    required this.coffer,
    required this.beacon,
    required this.nextBuilder,
    this.onTokenReady,
  });

  final LocalCoffer coffer;
  final NotifBeacon beacon;
  final WidgetBuilder nextBuilder;
  final Future<void> Function(String token)? onTokenReady;

  @override
  State<NotifPitch> createState() => _NotifPitchState();
}

class _NotifPitchState extends State<NotifPitch> {
  bool _working = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // The launch screen locks portrait before routing here; re-enable landscape
    // so the invite rotates with the device (matches the WebView).
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _accept() async {
    if (_working) return;
    setState(() => _working = true);
    final granted = await widget.beacon.askPermission();
    final token = widget.beacon.token;
    if (granted && token != null && token.isNotEmpty) {
      await widget.onTokenReady?.call(token);
    }
    if (!granted) await _snooze();
    _forward();
  }

  Future<void> _skip() async {
    if (_working) return;
    setState(() => _working = true);
    await _snooze();
    _forward();
  }

  Future<void> _snooze() {
    final until = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
        RidgeConfig.pushSnoozeSeconds;
    return widget.coffer.snoozePushInvite(until);
  }

  void _forward() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.nextBuilder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final landscape = media.orientation == Orientation.landscape;
    final backdrop = landscape
        ? 'assets/Horizontal_Notifications_Screen.webp'
        : 'assets/Vertical_Notifications_Screen.webp';
    // Bigger, easy-to-hit buttons. Landscape: centred horizontally with NO
    // SafeArea so the notch never shifts the horizontal centre.
    final btnWidth = landscape
        ? (media.size.width * 0.42).clamp(320.0, 560.0)
        : (media.size.width * 0.80).clamp(280.0, 440.0);
    final acceptH = landscape ? 66.0 : 74.0;
    final skipH = landscape ? 58.0 : 64.0;
    final acceptFont = landscape ? 22.0 : 25.0;
    final skipFont = landscape ? 20.0 : 22.0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(backdrop, fit: BoxFit.cover, filterQuality: FilterQuality.high),
          Align(
            alignment: Alignment(0, landscape ? 0.80 : 0.90),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _PitchButton(
                  width: btnWidth,
                  height: acceptH,
                  fontSize: acceptFont,
                  label: 'Allow',
                  primary: true,
                  busy: _working,
                  onTap: _accept,
                ),
                SizedBox(height: landscape ? 12 : 16),
                _PitchButton(
                  width: btnWidth * 0.9,
                  height: skipH,
                  fontSize: skipFont,
                  label: 'Not now',
                  primary: false,
                  busy: false,
                  onTap: _skip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PitchButton extends StatelessWidget {
  const _PitchButton({
    required this.width,
    required this.height,
    required this.fontSize,
    required this.label,
    required this.primary,
    required this.busy,
    required this.onTap,
  });

  final double width;
  final double height;
  final double fontSize;
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = height / 2;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            colors: primary
                ? const <Color>[Color(0xFFFFCB47), Color(0xFFF57A2B)]
                : const <Color>[Color(0xFFF5A03A), Color(0xFFD24628)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(color: const Color(0xFF5A2A17), width: 3),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 5)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: busy ? null : onTap,
            child: Center(
              child: busy
                  ? const SizedBox.square(
                      dimension: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: Color(0xFF43200F),
                      ),
                    )
                  : Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFF37190D),
                        fontSize: fontSize,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        height: 1.0,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
