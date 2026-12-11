import 'package:flutter/material.dart';

import '../engine.dart';
import 'requests_page.dart';
import 'theme.dart';
import 'widgets.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _ctrl = TextEditingController();

  static const modes = [
    ['songs', 'Canciones'],
    ['fav', 'Favoritas'],
    ['top', 'Más escuchadas'],
    ['artists', 'Artistas'],
    ['albums', 'Álbumes'],
    ['lists', 'Listas'],
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (_, __) {
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: TextField(
              controller: _ctrl,
              onChanged: engine.setSearch,
              decoration: InputDecoration(
                hintText: 'Buscar canción, artista o álbum',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _ctrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _ctrl.clear();
                          engine.setSearch('');
                        },
                      ),
                filled: true,
                fillColor: kPanel,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final m in modes)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: ChoiceChip(
                      label: Text(m[1]),
                      selected: engine.libMode == m[0],
                      onSelected: (_) => engine.setMode(m[0]),
                    ),
                  ),
              ],
            ),
          ),
          _toolbar(context),
          if (engine.scanning)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text('Buscando música... ${engine.scanFound} encontradas',
                  style: const TextStyle(color: Colors.white54)),
            ),
          if (engine.permDenied)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                const Text('Necesito permiso para leer tu música.', textAlign: TextAlign.center),
                TextButton(onPressed: engine.rescan, child: const Text('Dar permiso y buscar')),
              ]),
            ),
          Expanded(child: _body(context)),
        ]);
      },
    );
  }

  Widget _toolbar(BuildContext context) {
    final children = <Widget>[];
    if (engine.libGroup.isNotEmpty) {
      children.add(TextButton.icon(
        onPressed: () => engine.setGroup(''),
        icon: const Icon(Icons.arrow_back),
        label: Text(engine.libGroup, overflow: TextOverflow.ellipsis),
      ));
    }
    final canPlayAll = engine.libMode == 'top' ||
        engine.libMode == 'fav' ||
        (engine.libMode == 'lists' && engine.libGroup.isNotEmpty) ||
        ((engine.libMode == 'artists' || engine.libMode == 'albums') && engine.libGroup.isNotEmpty) ||
        engine.libMode == 'songs';
    if (canPlayAll && !engine.showingGroups) {
      children.add(FilledButton.icon(
        onPressed: engine.playTop,
        icon: const Icon(Icons.play_arrow),
        label: const Text('Reproducir'),
      ));
    }
    if (engine.libMode == 'lists' && engine.libGroup.isEmpty) {
      children.add(FilledButton.icon(
        onPressed: () => _newList(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva lista'),
      ));
    }
    children.add(FilterChip(
      label: const Text('Modo pedidos'),
      selected: engine.reqMode,
      onSelected: engine.setReqMode,
    ));
    children.add(OutlinedButton(
      onPressed: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const RequestsPage())),
      child: Text('Cola (${engine.requests.length})'),
    ));
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Center(child: children[i]),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (engine.showingGroups) {
      final g = engine.groupEntries;
      if (g.isEmpty) return const Center(child: Text('Nada por aquí todavía'));
      return ListView.builder(
        itemCount: g.length,
        itemBuilder: (_, i) => ListTile(
          leading: Icon(engine.libMode == 'lists' ? Icons.queue_music : Icons.folder_open, color: kNeon),
          title: Text(g[i].key),
          subtitle: Text('${g[i].value} canciones'),
          trailing: engine.libMode == 'lists'
              ? IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => engine.deleteList(g[i].key),
                )
              : null,
          onTap: () => engine.setGroup(g[i].key),
        ),
      );
    }
    final list = engine.viewTracks;
    if (list.isEmpty) {
      return Center(
        child: Text(engine.scanning ? '' : 'No hay canciones en esta lista',
            style: const TextStyle(color: Colors.white54)),
      );
    }
    return ListView.builder(
      itemCount: list.length,
      itemExtent: 64,
      itemBuilder: (_, i) {
        final t = list[i];
        return SongTile(
          t: t,
          listName: engine.libMode == 'lists' ? engine.libGroup : null,
          onTap: () {
            if (engine.reqMode) {
              engine.addRequest(t);
            } else {
              engine.playList(list, i);
            }
          },
        );
      },
    );
  }

  void _newList(BuildContext context) {
    final c = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva lista'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          TextButton(
            onPressed: () {
              engine.createList(c.text);
              Navigator.pop(ctx);
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }
}
