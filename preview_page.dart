import 'package:flutter/material.dart';

import '../engine.dart';
import 'theme.dart';
import 'widgets.dart';

class PreviewPage extends StatefulWidget {
  const PreviewPage({super.key});
  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (_, __) {
        final big = engine.prevBig;
        final list = engine.prevTracks;
        final listWidget = ListView.builder(
          itemCount: list.length,
          itemExtent: 60,
          itemBuilder: (_, i) => SongTile(
            t: list[i],
            previewMode: true,
            onTap: () => engine.startPreview(list[i]),
          ),
        );
        return Column(children: [
          if (!big) ...[
            sectionTitle('Preescucha'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                engine.prevTrack == null
                    ? 'Toca una canción para escucharla bajito mientras suena la principal.'
                    : 'Preescucha: ${engine.prevTrack!.title}',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                const Icon(Icons.volume_down),
                Expanded(
                  child: Slider(value: engine.prevVol, onChanged: engine.setPrevVol),
                ),
                const Icon(Icons.volume_up),
              ]),
            ),
            Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
              FilledButton.icon(
                onPressed: engine.prevTrack == null ? null : engine.changeMain,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Cambiar canción principal'),
              ),
              OutlinedButton(
                onPressed: engine.prevTrack == null ? null : () => engine.previewToMain(),
                child: const Text('Pasar directo'),
              ),
              OutlinedButton(
                onPressed: engine.prevTrack == null ? null : engine.stopPreview,
                child: const Text('Detener'),
              ),
            ]),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  onChanged: engine.setPrevSearch,
                  decoration: InputDecoration(
                    hintText: 'Buscar para preescuchar',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: kPanel,
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: engine.togglePrevBig,
                icon: Icon(big ? Icons.expand_more : Icons.expand_less),
                label: Text(big ? 'Reducir' : 'Ampliar lista'),
              ),
            ]),
          ),
          Expanded(child: listWidget),
        ]);
      },
    );
  }
}
