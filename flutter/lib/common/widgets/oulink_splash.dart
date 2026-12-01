import 'dart:async';

import 'package:flutter/material.dart';

import '../oulink_theme.dart';

class OuLinkLaunchSplash extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const OuLinkLaunchSplash({
    Key? key,
    required this.child,
    this.enabled = true,
  }) : super(key: key);

  @override
  State<OuLinkLaunchSplash> createState() => _OuLinkLaunchSplashState();
}

class _OuLinkLaunchSplashState extends State<OuLinkLaunchSplash>
    with SingleTickerProviderStateMixin {
  static bool _hasPlayedInProcess = false;

  late final bool _shouldPlay;
  late final AnimationController _ctrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _exitOpacity;
  Timer? _hardFallbackTimer;

  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _shouldPlay = widget.enabled && !_hasPlayedInProcess;
    if (!_shouldPlay) {
      _dismissed = true;
      _ctrl = AnimationController(vsync: this);
      return;
    }

    _hasPlayedInProcess = true;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _logoScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
      ),
    );
    _logoOpacity = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );
    _exitOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.68, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _skip();
      }
    });

    // 独立于 vsync 的硬超时兜底，防止 macOS 窗口失焦暂停帧导致开屏卡住
    _hardFallbackTimer = Timer(const Duration(milliseconds: 1100), _skip);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dismissed) {
        _ctrl.forward();
      }
    });
  }

  void _skip() {
    if (_dismissed) return;
    _hardFallbackTimer?.cancel();
    if (mounted) {
      setState(() {
        _dismissed = true;
      });
      WidgetsBinding.instance.scheduleForcedFrame();
    } else {
      _dismissed = true;
    }
  }

  @override
  void dispose() {
    _hardFallbackTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) {
      return widget.child;
    }

    final c = ouTheme.colors;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: GestureDetector(
            onTap: _skip,
            behavior: HitTestBehavior.opaque,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                return Opacity(
                  opacity: _exitOpacity.value.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [c.bg, c.bgEnd],
                      ),
                    ),
                    child: Center(
                      child: Opacity(
                        opacity: _logoOpacity.value.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: c.cardShadow,
                                ),
                                child: Image.asset(
                                  'assets/icon.png',
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'OU LINK',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 3.5,
                                  color: c.text,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
