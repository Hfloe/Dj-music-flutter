import 'package:flutter/material.dart';

import '../engine.dart';
import 'theme.dart';
import 'widgets.dart';

class MixPage extends StatelessWidget {
  const MixPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (_, __) {
        return ListView(padding: const EdgeInsets.all(16), children: [
          sectionTitle('Mezcla automática'),
          SwitchListTile(
            title: const Text('Mezclar al final de cada canción'),
            subtitle: const Text('La canción baja mientras entra la siguiente, sin silencio.'),
            value: engine.autoMix,
            onChanged: engine.setAutoMix,
          ),
          const SizedBox(height: 8),
          Text('Segundos de fundido: ${engine.fadeSecs.round()}'),
          Slider(
            value: engine.fadeSecs.clamp(3, 20),
            min: 3,
            max: 20,
            divisions: 17,
            label: '${engine.fadeSecs.round()} s',
            onChanged: engine.setFade,
          ),
          const SizedBox(height: 8),
          const Text('Sonido del sampler al empezar la mezcla'),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            value: engine.mixPad,
            decoration: const InputDecoration(filled: true, fillColor: kPanel, border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem(value: -1, child: Text('Ninguno')),
              for (var i = 0; i < DjEngine.padNames.length; i++)
                DropdownMenuItem(value: i, child: Text(DjEngine.padNames[i])),
            ],
            onChanged: (v) => engine.setMixPad(v ?? -1),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: engine.mixNow,
            icon: const Icon(Icons.shuffle_on_outlined),
            label: const Text('Mezclar ahora'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: engine.mixing ? engine.cancelMix : null,
            icon: const Icon(Icons.stop),
            label: const Text('Detener mezcla'),
          ),
          const SizedBox(height: 10),
          Text(
            engine.mixing ? 'Mezclando...' : 'Sin mezcla en curso',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54),
          ),
        ]);
      },
    );
  }
}
