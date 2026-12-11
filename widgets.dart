import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../engine.dart';
import '../models.dart';
import 'theme.dart';

/// Carátula del MP3 (si no tiene, muestra un icono con degradado).
class CoverView extends StatefulWidget {
  final Track? track;
  final double size;
  final double radius;
  const CoverView({super.key, required this.track, required this.size, this.radius = 16});

  @override
  State<CoverView> createState() => _CoverViewState();
}

class _CoverViewState extends State<CoverView> {
  Future<Uint8List?>? _f;
  String? _path;

  @override
  Widget build(BuildContext context) {
    final t = widget.track;
    if (t?.path != _path) {
      _path = t?.path;
      _f = t == null ? null : engine.coverOf(t);
    }
    final ph = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        gradient: const LinearGradient(colors: [Color(0xFF2B1B5E), Color(0xFF6A1B9A)]),
      ),
      child: Icon(Icons.music_note, color: Colors.white70, size: widget.size * 0.5),
    );
    if (_f == null) return ph;
    return FutureBuilder<Uint8List?>(
      future: _f,
      builder: (_, snap) {
        final b = snap.data;
        if (b == null) return ph;
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Image.memory(
            b,
            width: widget.size,
            height: widget.size,
            fit: BoxFit.cover,
            cacheWidth: (widget.size * 2).round(),
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => ph,
          ),
        );
      },
    );
  }
}

/// Fila de canción con menú.
class SongTile extends StatelessWidget {
  final Track t;
  final VoidCallback onTap;
  final String? listName; // si estamos dentro de una lista
  final bool previewMode;
  const SongTile({
    super.key,
    required this.t,
    required this.onTap,
    this.listName,
    this.previewMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isCur = engine.current?.path == t.path;
    final fav = engine.isFav(t.path);
    return ListTile(
      dense: true,
      leading: CoverView(track: t, size: 44, radius: 8),
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: isCur ? kNeon : null, fontWeight: isCur ? FontWeight.bold : null)),
      subtitle: Text(engine.artistOf(t), maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: onTap,
      trailing: previewMode
          ? null
          : PopupMenuButton<String>(
              icon: Icon(fav ? Icons.favorite : Icons.more_vert, color: fav ? kPink : null),
              onSelected: (v) => _menu(context, v),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'fav', child: Text(fav ? 'Quitar de favoritas' : 'Agregar a favoritas')),
                const PopupMenuItem(value: 'list', child: Text('Agregar a una lista')),
                const PopupMenuItem(value: 'req', child: Text('Agregar a pedidos')),
                const PopupMenuItem(value: 'prev', child: Text('Preescuchar')),
                if (listName != null)
                  const PopupMenuItem(value: 'rm', child: Text('Quitar de esta lista')),
              ],
            ),
    );
  }

  void _menu(BuildContext context, String v) {
    switch (v) {
      case 'fav':
        engine.toggleFav(t);
        break;
      case 'req':
        engine.addRequest(t);
        break;
      case 'prev':
        engine.startPreview(t);
        toast2(context, 'Preescucha: ${t.title}');
        break;
      case 'rm':
        engine.removeFromList(listName!, t);
        break;
      case 'list':
        _pickList(context);
        break;
    }
  }

  void toast2(BuildContext c, String m) =>
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

  void _pickList(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agregar a una lista'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final n in engine.playlists.keys)
              ListTile(
                title: Text(n),
                onTap: () {
                  engine.addToList(n, t);
                  Navigator.pop(ctx);
                },
              ),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'Nueva lista...'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          TextButton(
            onPressed: () {
              final n = ctrl.text.trim();
              if (n.isNotEmpty) {
                engine.createList(n);
                engine.addToList(n, t);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Crear y agregar'),
          ),
        ],
      ),
    );
  }
}

Widget sectionTitle(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kNeon)),
    );
