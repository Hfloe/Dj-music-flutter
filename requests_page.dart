import 'package:flutter/material.dart';

import '../engine.dart';
import 'theme.dart';

class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cola de pedidos'), actions: [
        IconButton(
          icon: const Icon(Icons.delete_sweep),
          tooltip: 'Vaciar',
          onPressed: engine.clearRequests,
        ),
      ]),
      body: ListenableBuilder(
        listenable: engine,
        builder: (_, __) {
          final r = engine.requests;
          if (r.isEmpty) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No hay pedidos.\nActiva "Modo pedidos" en Mi Música y toca las canciones en el orden en que te las piden.',
                textAlign: TextAlign.center,
              ),
            ));
          }
          return ListView.builder(
            itemCount: r.length,
            itemBuilder: (_, i) => ListTile(
              leading: CircleAvatar(
                  backgroundColor: kPink, child: Text('${i + 1}')),
              title: Text(r[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(engine.artistOf(r[i])),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: () => engine.moveRequest(i, i - 1)),
                IconButton(
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: () => engine.moveRequest(i, i + 1)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => engine.removeRequest(i)),
              ]),
            ),
          );
        },
      ),
    );
  }
}
