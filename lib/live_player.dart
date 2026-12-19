import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'ui.dart';

/// Plays a live class inside the app itself. The admin puts the stream link on
/// the Live Classes screen; the student taps Watch and the video opens here,
/// never leaving the app and never opening a browser.
class LivePlayerScreen extends StatefulWidget {
  final String title;
  final String url;
  const LivePlayerScreen({super.key, required this.title, required this.url});

  @override
  State<LivePlayerScreen> createState() => _LivePlayerScreenState();
}

class _LivePlayerScreenState extends State<LivePlayerScreen> {
  VideoPlayerController? _c;
  String? _err;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    if (widget.url.trim().isEmpty) {
      setState(() => _err = 'No stream link was given for this class.');
      return;
    }
    try {
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url.trim()));
      await c.initialize();
      await c.play();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _c = c);
    } catch (e) {
      if (mounted) {
        setState(() => _err =
            'Could not open the stream. The link may have ended or is not a video link.');
      }
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: U.header(context, widget.title),
        backgroundColor: Colors.black,
        body: Center(
          child: _err != null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_err!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.6)),
                )
              : _c == null
                  ? const CircularProgressIndicator(color: Colors.white)
                  : AspectRatio(
                      aspectRatio: _c!.value.aspectRatio,
                      child: VideoPlayer(_c!),
                    ),
        ),
        floatingActionButton: _c == null
            ? null
            : FloatingActionButton(
                onPressed: () => setState(() {
                  _c!.value.isPlaying ? _c!.pause() : _c!.play();
                }),
                backgroundColor: Colors.white24,
                child: Icon(
                    _c!.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white),
              ),
      );
}
