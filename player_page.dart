import 'dart:math';

import 'package:flutter/material.dart';

import '../engine.dart';
import 'theme.dart';
import 'widgets.dart';

class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (_, __) {
        final t = engine.current;
        final w = MediaQuery.of(context).size.width;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const Spacer(),
              CoverView(track: t, size: min(w - 60, 320), radius: 24),
              const SizedBox(height: 24),
              Text(t?.title ?? 'Elige una canción',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(t == null ? 'Ve a Mi Música' : engine.artistOf(t),
                  style: const TextStyle(color: Colors.white60, fontSize: 15)),
              const SizedBox(height: 12),
              const SeekBar(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: Icon(Icons.shuffle, color: engine.shuffle ? kNeon : Colors.white54),
                    onPressed: engine.toggleShuffle,
                  ),
                  IconButton(
                    iconSize: 40,
                    icon: const Icon(Icons.skip_previous),
                    onPressed: engine.prev,
                  ),
                  Container(
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: kPink),
                    child: IconButton(
                      iconSize: 48,
                      color: Colors.white,
                      icon: Icon(engine.playing ? Icons.pause : Icons.play_arrow),
                      onPressed: engine.togglePlay,
                    ),
                  ),
                  IconButton(
                    iconSize: 40,
                    icon: const Icon(Icons.skip_next),
                    onPressed: engine.next,
                  ),
                  IconButton(
                    icon: Icon(
                      engine.repeat == 2 ? Icons.repeat_one : Icons.repeat,
                      color: engine.repeat == 0 ? Colors.white54 : kNeon,
                    ),
                    onPressed: engine.cycleRepeat,
                  ),
                ],
              ),
              if (t != null)
                IconButton(
                  icon: Icon(engine.isFav(t.path) ? Icons.favorite : Icons.favorite_border,
                      color: kPink),
                  onPressed: () => engine.toggleFav(t),
                ),
              const Spacer(),
            ],
          ),
        );
      },
    );
  }
}

class SeekBar extends StatefulWidget {
  const SeekBar({super.key});
  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([engine.pos, engine.dur]),
      builder: (_, __) {
        final total = max(engine.dur.value.inMilliseconds.toDouble(), 1.0);
        final cur = (_drag ?? engine.pos.value.inMilliseconds.toDouble()).clamp(0.0, total);
        return Column(children: [
          Slider(
            value: cur,
            max: total,
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              engine.seek(Duration(milliseconds: v.round()));
              setState(() => _drag = null);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(fmt(Duration(milliseconds: cur.round()))),
                Text(fmt(engine.dur.value)),
              ],
            ),
          ),
        ]);
      },
    );
  }
}
