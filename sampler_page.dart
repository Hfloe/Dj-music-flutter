import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../engine.dart';
import 'widgets.dart';

class SamplerPage extends StatelessWidget {
  const SamplerPage({super.key});

  Future<void> _import(int i) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.audio);
    final path = r?.files.single.path;
    if (path != null) await engine.importPad(i, path);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (_, __) {
        return Column(children: [
          sectionTitle('Samplers DJ'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Toca para sonar. Mantén pulsado para cambiar el sonido.',
                style: TextStyle(color: Colors.white60)),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (var i = 0; i < DjEngine.padNames.length; i++)
                  _Pad(
                    name: DjEngine.padNames[i],
                    color: DjEngine.padColors[i],
                    custom: engine.customPads.containsKey(i),
                    onTap: () => engine.firePad(i),
                    onLong: () => _options(context, i),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              const Icon(Icons.volume_up),
              Expanded(child: Slider(value: engine.padVol, onChanged: engine.setPadVol)),
              TextButton(onPressed: engine.stopPads, child: const Text('Parar')),
            ]),
          ),
        ]);
      },
    );
  }

  void _options(BuildContext context, int i) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.file_open),
            title: Text('Poner otro sonido en ${DjEngine.padNames[i]}'),
            onTap: () {
              Navigator.pop(ctx);
              _import(i);
            },
          ),
          if (engine.customPads.containsKey(i))
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Volver al sonido original'),
              onTap: () {
                Navigator.pop(ctx);
                engine.restorePad(i);
              },
            ),
        ]),
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  final String name;
  final Color color;
  final bool custom;
  final VoidCallback onTap;
  final VoidCallback onLong;
  const _Pad({
    required this.name,
    required this.color,
    required this.custom,
    required this.onTap,
    required this.onLong,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => onTap(),
      onLongPress: onLong,
      child: Container(
        decoration: BoxDecoration(
          color: color.withOpacity(0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 2.5),
          boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 10)],
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(name,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          if (custom) const Icon(Icons.edit, size: 14, color: Colors.white54),
        ]),
      ),
    );
  }
}
