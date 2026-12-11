import 'package:flutter/material.dart';

import '../engine.dart';
import 'library_page.dart';
import 'mix_page.dart';
import 'more_page.dart';
import 'player_page.dart';
import 'preview_page.dart';
import 'sampler_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _i = 0;

  static const titles = ['DJ Music Pro', 'Mi Música', 'Preescucha', 'Mezcla', 'Sampler'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => engine.loadLibrary());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_i]),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Más opciones DJ',
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const MorePage())),
          ),
        ],
      ),
      body: Stack(children: [
        IndexedStack(index: _i, children: const [
          PlayerPage(),
          LibraryPage(),
          PreviewPage(),
          MixPage(),
          SamplerPage(),
        ]),
        // Botón rojo flotante mientras se mezcla
        ListenableBuilder(
          listenable: engine,
          builder: (_, __) => engine.mixing
              ? Positioned(
                  right: 16,
                  bottom: 16,
                  child: FloatingActionButton.extended(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    onPressed: engine.cancelMix,
                    icon: const Icon(Icons.stop),
                    label: const Text('Detener mezcla'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.album), label: 'Reproductor'),
          NavigationDestination(icon: Icon(Icons.library_music), label: 'Mi Música'),
          NavigationDestination(icon: Icon(Icons.headphones), label: 'Preescucha'),
          NavigationDestination(icon: Icon(Icons.compare_arrows), label: 'Mezcla'),
          NavigationDestination(icon: Icon(Icons.grid_view), label: 'Sampler'),
        ],
      ),
    );
  }
}
