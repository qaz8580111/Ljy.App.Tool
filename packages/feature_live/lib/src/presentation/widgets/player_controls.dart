import 'package:material_ui/material_ui.dart';

/// 播放器底部控制条：播放/暂停、静音、线路切换、全屏；网页兜底时只保留线路切换。
class PlayerControls extends StatelessWidget {
  const PlayerControls({
    super.key,
    required this.isPlaying,
    required this.busy,
    required this.fullscreen,
    required this.onTogglePlay,
    required this.onOpenStreams,
    required this.onToggleFullscreen,
    this.embedded = false,
    this.muted = false,
    this.onToggleMute,
  });

  final bool isPlaying;
  final bool busy;
  final bool fullscreen;
  final VoidCallback onTogglePlay;
  final VoidCallback onOpenStreams;
  final VoidCallback onToggleFullscreen;

  /// 网页兜底由内嵌页面自己控制播放，只保留线路切换。
  final bool embedded;
  final bool muted;
  final VoidCallback? onToggleMute;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Colors.black.withValues(alpha: 0.72),
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(8, 28, 8, 10),
      child: Row(
        children: <Widget>[
          if (!embedded)
            IconButton(
              onPressed: busy ? null : onTogglePlay,
              tooltip: isPlaying ? '暂停' : '播放',
              icon: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          const Spacer(),
          if (!embedded && onToggleMute != null)
            IconButton(
              onPressed: onToggleMute,
              tooltip: muted ? '取消静音' : '静音',
              icon: Icon(
                muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          TextButton.icon(
            onPressed: onOpenStreams,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.playlist_play_rounded, size: 22),
            label: const Text('线路', style: TextStyle(fontSize: 13)),
          ),
          if (!embedded)
            IconButton(
              onPressed: onToggleFullscreen,
              tooltip: fullscreen ? '退出全屏' : '全屏',
              icon: Icon(
                fullscreen
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
        ],
      ),
    );
  }
}
