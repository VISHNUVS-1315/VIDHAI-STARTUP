import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Plays the logo animation once, then cross-fades into [child].
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  final _video =
      VideoPlayerController.asset('assets/video/valanji_splash.mp4');
  var _done = false;

  @override
  void initState() {
    super.initState();
    _video.addListener(_check);
    _start();
  }

  Future<void> _start() async {
    try {
      await _video.initialize();
      if (!mounted) return;
      setState(() {});
      await _video.play();
    } catch (_) {
      _finish(); // never leave the farmer stuck here
    }
  }

  void _check() {
    final v = _video.value;
    if (v.hasError || (v.isInitialized && v.position >= v.duration)) _finish();
  }

  void _finish() {
    if (mounted && !_done) setState(() => _done = true);
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        child: _done
            ? KeyedSubtree(key: const ValueKey('app'), child: widget.child)
            : ColoredBox(
                key: const ValueKey('splash'),
                color: Colors.white,
                child: Center(
                  child: _video.value.isInitialized
                      ? AspectRatio(
                          aspectRatio: _video.value.aspectRatio,
                          child: VideoPlayer(_video),
                        )
                      : const SizedBox.expand(),
                ),
              ),
      );
}
