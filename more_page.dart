import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine.dart';
import 'requests_page.dart';
import 'widgets.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Más opciones DJ')),
      body: ListenableBuilder(
        listenable: engine,
        builder: (_, __) => ListView(children: [
          sectionTitle('Cambiar canción sacudiendo'),
          SwitchListTile(
            title: const Text('Sacudir para cambiar'),
            subtitle: const Text('Derecha = siguiente, izquierda = anterior'),
            value: engine.shakeOn,
            onChanged: engine.setShakeOn,
          ),
          SwitchListTile(
            title: const Text('Invertir dirección'),
            value: engine.shakeInvert,
            onChanged: engine.setShakeInvert,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Sensibilidad (umbral ${engine.shakeThr.toStringAsFixed(1)}). Más bajo = más sensible'),
          ),
          Slider(value: engine.shakeThr, min: 3, max: 20, onChanged: engine.setShakeThr),
          ValueListenableBuilder<String>(
            valueListenable: engine.sensorText,
            builder: (_, v, __) => ListTile(dense: true, title: Text(v)),
          ),
          ValueListenableBuilder<String>(
            valueListenable: engine.lastShakeText,
            builder: (_, v, __) => ListTile(dense: true, title: Text(v)),
          ),
          const Divider(),
          sectionTitle('Pedidos y datos'),
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text('Cola de pedidos (${engine.requests.length})'),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const RequestsPage())),
          ),
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Volver a buscar música'),
            onTap: engine.rescan,
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Borrar historial de "Más escuchadas"'),
            onTap: () {
              engine.clearStats();
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.telegram),
            title: const Text('Canal de Telegram HARDFMO'),
            onTap: () => launchUrl(Uri.parse('https://t.me/HARDFMO'),
                mode: LaunchMode.externalApplication),
          ),
        ]),
      ),
    );
  }
}
