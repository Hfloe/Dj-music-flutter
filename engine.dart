import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'id3.dart';
import 'library_service.dart';
import 'models.dart';
import 'toast.dart';

/// Motor único de la app (equivale a main.gd).
final DjEngine engine = DjEngine();

/// Conecta la notificación / botones del sistema con el motor.
class DjHandler extends BaseAudioHandler with SeekHandler {
  final DjEngine e;
  DjHandler(this.e);

  @override
  Future<void> play() => e.resume();
  @override
  Future<void> pause() => e.pauseAll();
  @override
  Future<void> skipToNext() => e.next();
  @override
  Future<void> skipToPrevious() => e.prev();
  @override
  Future<void> seek(Duration position) => e.seek(position);
  @override
  Future<void> stop() => e.pauseAll();
}

class DjEngine extends ChangeNotifier {
  // ------------------------------------------------------------ constantes
  static const sfxAssets = [
    'assets/sfx/00_sirena.mp3', 'assets/sfx/01_bocina.mp3',
    'assets/sfx/02_redoble.wav', 'assets/sfx/03_explosion.wav',
    'assets/sfx/04_multitud.mp3', 'assets/sfx/05_feliz_navidad.mp3',
    'assets/sfx/06_latidos.mp3', 'assets/sfx/07_santa1.mp3',
    'assets/sfx/08_scratch.mp3', 'assets/sfx/09_santa2.mp3',
    'assets/sfx/10_merry_christmas.mp3', 'assets/sfx/11_we_wish_you.mp3',
  ];
  static const padNames = [
    'SIRENA', 'BOCINA', 'REDOBLE', 'EXPLOSIÓN', 'MULTITUD', 'FELIZ NAVIDAD',
    'LATIDOS', 'SANTA 1', 'SCRATCH DJ', 'SANTA 2', 'MERRY CHRISTMAS', 'WE WISH YOU',
  ];
  static const padColors = [
    Color(0xFFFF3333), Color(0xFFFFB300), Color(0xFF33FF66), Color(0xFFFF6600),
    Color(0xFF33CCFF), Color(0xFFFF4DE6), Color(0xFF994DFF), Color(0xFFFF1A66),
    Color(0xFF1AFFE6), Color(0xFFE6FF1A), Color(0xFFFF33B3), Color(0xFF6699FF),
  ];
  static const shakeCooldown = 1.2;

  // ------------------------------------------------------------ audio
  static AudioPlayer _mk() =>
      AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);

  final AudioPlayer _a = _mk();
  final AudioPlayer _b = _mk();
  final AudioPlayer _prev = _mk();
  final List<AudioPlayer> _pads = List.generate(4, (_) => _mk());
  int _padI = 0;
  late AudioPlayer _main = _a;
  late AudioPlayer _spare = _b;
  AudioPlayer? _mixOld;
  String _mixOldPath = '';
  Timer? _mixTimer;
  Timer? _tickTimer;
  late SharedPreferences prefs;
  late AudioSession _session;
  DjHandler? handler;
  bool _resumeAfterInterrupt = false;
  int _startGen = 0;
  final _rnd = Random();

  // ------------------------------------------------------------ estado
  List<Track> tracks = [];
  Map<String, Track> byPath = {};
  List<Track> queue = [];
  int idx = -1;
  Track? current;
  bool playing = false;
  bool shuffle = false;
  int repeat = 0; // 0 no, 1 todas, 2 una
  final ValueNotifier<Duration> pos = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> dur = ValueNotifier(Duration.zero);

  Set<String> favorites = {};
  Map<String, List<String>> playlists = {};
  List<Track> requests = [];
  bool reqMode = false;
  final List<String> _hist = [];
  bool _histLock = false;

  // biblioteca
  bool scanning = false;
  bool permDenied = false;
  int scanFound = 0;
  String libMode = 'songs';
  String libGroup = '';
  String search = '';
  String prevSearch = '';

  // mezcla
  bool autoMix = true;
  double fadeSecs = 10;
  int mixPad = -1;
  bool mixing = false;
  bool _mixSkip = false;

  // preescucha
  Track? prevTrack;
  double prevVol = 0.35;
  bool prevPlaying = false;
  bool prevBig = false;

  // sampler
  double padVol = 1.0;
  Map<int, String> customPads = {};

  // sacudir
  bool shakeOn = true;
  bool shakeInvert = false;
  double shakeThr = 9.0;
  final ValueNotifier<String> sensorText = ValueNotifier('Esperando sensor...');
  final ValueNotifier<String> lastShakeText = ValueNotifier('Aún no se detecta ninguna');
  StreamSubscription<AccelerometerEvent>? _accSub;

  // estadísticas
  final List<Map<String, dynamic>> _stats = [];
  Track? _sessTrack;
  double _sessSecs = 0;
  int _sessStart = 0;

  // carátulas
  final Map<String, Uint8List?> _covers = {};

  // ------------------------------------------------------------ inicio
  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    _loadPrefs();

    _session = await AudioSession.instance;
    await _session.configure(const AudioSessionConfiguration.music());
    _session.interruptionEventStream.listen((e) {
      if (e.begin) {
        if (e.type == AudioInterruptionType.duck) {
          _main.setVolume(0.3);
        } else {
          _resumeAfterInterrupt = _main.playing;
          pauseAll();
        }
      } else {
        if (e.type == AudioInterruptionType.duck) {
          _main.setVolume(1.0);
        } else if (_resumeAfterInterrupt) {
          _resumeAfterInterrupt = false;
          resume();
        }
      }
    });
    _session.becomingNoisyEventStream.listen((_) => pauseAll());

    for (final p in [_a, _b]) {
      p.playerStateStream.listen((s) {
        if (!identical(p, _main)) return;
        if (playing != s.playing) {
          playing = s.playing;
          notifyListeners();
        }
        if (s.processingState == ProcessingState.completed) _onFinished();
        _pushState();
      });
      p.playbackEventStream.listen((_) => _pushState(), onError: (Object e, StackTrace st) {});
      p.durationStream.listen((d) {
        if (!identical(p, _main) || d == null) return;
        dur.value = d;
        final c = current;
        if (c != null) _publishItem(c, duration: d);
      });
    }
    _prev.playerStateStream.listen((s) {
      final on = s.playing && s.processingState != ProcessingState.completed;
      if (on != prevPlaying) {
        prevPlaying = on;
        notifyListeners();
      }
    });

    _tickTimer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    _startShake();
  }

  void attach(DjHandler h) {
    handler = h;
    _pushState();
  }

  Future<void> loadLibrary() async {
    await _loadCache();
    notifyListeners();
    await rescan();
  }

  // ------------------------------------------------------------ ajustes guardados
  void _loadPrefs() {
    favorites = (prefs.getStringList('favs') ?? []).toSet();
    final pl = prefs.getString('playlists');
    if (pl != null) {
      try {
        final m = jsonDecode(pl) as Map<String, dynamic>;
        playlists = m.map((k, v) => MapEntry(k, List<String>.from(v as List)));
      } catch (_) {}
    }
    final st = prefs.getString('stats');
    if (st != null) {
      try {
        _stats
          ..clear()
          ..addAll((jsonDecode(st) as List).map((e) => Map<String, dynamic>.from(e as Map)));
      } catch (_) {}
    }
    autoMix = prefs.getBool('autoMix') ?? true;
    fadeSecs = prefs.getDouble('fadeSecs') ?? 10;
    mixPad = prefs.getInt('mixPad') ?? -1;
    prevVol = prefs.getDouble('prevVol') ?? 0.35;
    padVol = prefs.getDouble('padVol') ?? 1.0;
    shakeOn = prefs.getBool('shakeOn') ?? true;
    shakeInvert = prefs.getBool('shakeInvert') ?? false;
    shakeThr = prefs.getDouble('shakeThr') ?? 9.0;
    shuffle = prefs.getBool('shuffle') ?? false;
    repeat = prefs.getInt('repeat') ?? 0;
    for (var i = 0; i < 12; i++) {
      final p = prefs.getString('pad_$i');
      if (p != null && File(p).existsSync()) customPads[i] = p;
    }
  }

  void _savePlaylists() => prefs.setString('playlists', jsonEncode(playlists));

  void _saveReq() =>
      prefs.setStringList('requests', requests.map((t) => t.path).toList());

  void _loadReq() {
    final l = prefs.getStringList('requests') ?? [];
    requests = l.map((p) => byPath[p]).whereType<Track>().toList();
  }

  // ------------------------------------------------------------ biblioteca
  Future<File> _cacheFile() async {
    final d = await getApplicationDocumentsDirectory();
    return File('${d.path}/library.json');
  }

  Future<void> _loadCache() async {
    try {
      final f = await _cacheFile();
      if (await f.exists()) {
        final l = jsonDecode(await f.readAsString()) as List;
        _setTracks(l.map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map))).toList());
        _loadReq();
      }
    } catch (_) {}
  }

  Future<void> _saveCache() async {
    try {
      final f = await _cacheFile();
      await f.writeAsString(jsonEncode(tracks.map((t) => t.toJson()).toList()));
    } catch (_) {}
  }

  void _setTracks(List<Track> list) {
    list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    tracks = list;
    byPath = {for (final t in list) t.path: t};
    notifyListeners();
  }

  Future<bool> _ensurePerms() async {
    final r = await [Permission.audio, Permission.storage, Permission.notification].request();
    return (r[Permission.audio]?.isGranted ?? false) ||
        (r[Permission.storage]?.isGranted ?? false);
  }

  Future<void> rescan() async {
    if (scanning) return;
    scanning = true;
    permDenied = false;
    scanFound = 0;
    notifyListeners();
    try {
      if (!await _ensurePerms()) {
        permDenied = true;
        return;
      }
      final known = {for (final t in tracks) t.path: t};
      final found = <Track>[];
      await LibraryService.scan(onFile: (p) {
        found.add(known[p] ?? Track(path: p, title: Track.titleFromPath(p)));
        scanFound = found.length;
        if (found.length % 150 == 0) _setTracks(List.of(found));
      });
      if (found.isNotEmpty) _setTracks(found);
      _loadReq();
      await _readTags();
      await _saveCache();
    } finally {
      scanning = false;
      notifyListeners();
    }
  }

  Future<void> _readTags() async {
    final todo = tracks.where((t) => !t.tagged).map((t) => t.path).toList();
    for (var i = 0; i < todo.length; i += 150) {
      final batch = todo.sublist(i, min(i + 150, todo.length));
      final res = await compute(readTagsBatch, batch);
      for (final r in res) {
        final t = byPath[r[0]];
        if (t == null) continue;
        if (r[1].isNotEmpty) t.title = r[1];
        t.artist = r[2];
        t.album = r[3];
        t.genre = r[4];
        t.tagged = true;
      }
      notifyListeners();
    }
    tracks.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  }

  Future<Uint8List?> coverOf(Track t) async {
    if (_covers.containsKey(t.path)) return _covers[t.path];
    final b = await compute(readCoverOf, t.path);
    if (_covers.length > 150) _covers.remove(_covers.keys.first);
    _covers[t.path] = b;
    return b;
  }

  String artistOf(Track t) => t.artist.isEmpty ? 'Artista desconocido' : t.artist;
  String albumOf(Track t) => t.album.isEmpty ? 'Álbum desconocido' : t.album;

  bool matches(Track t, String q) =>
      t.title.toLowerCase().contains(q) ||
      t.artist.toLowerCase().contains(q) ||
      t.album.toLowerCase().contains(q);

  void setMode(String m) {
    libMode = m;
    libGroup = '';
    notifyListeners();
  }

  void setGroup(String g) {
    libGroup = g;
    notifyListeners();
  }

  void setSearch(String s) {
    search = s;
    notifyListeners();
  }

  bool get showingGroups =>
      (libMode == 'artists' || libMode == 'albums' || libMode == 'lists') && libGroup.isEmpty;

  List<MapEntry<String, int>> get groupEntries {
    final m = <String, int>{};
    if (libMode == 'lists') {
      for (final e in playlists.entries) {
        m[e.key] = e.value.length;
      }
    } else {
      for (final t in tracks) {
        final k = libMode == 'artists' ? artistOf(t) : albumOf(t);
        m[k] = (m[k] ?? 0) + 1;
      }
    }
    final l = m.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    final q = search.trim().toLowerCase();
    return q.isEmpty ? l : l.where((e) => e.key.toLowerCase().contains(q)).toList();
  }

  List<Track> get viewTracks {
    List<Track> base;
    switch (libMode) {
      case 'fav':
        base = tracks.where((t) => favorites.contains(t.path)).toList();
        break;
      case 'top':
        base = topTracks();
        break;
      case 'artists':
        base = tracks.where((t) => artistOf(t) == libGroup).toList();
        break;
      case 'albums':
        base = tracks.where((t) => albumOf(t) == libGroup).toList();
        break;
      case 'lists':
        base = (playlists[libGroup] ?? []).map((p) => byPath[p]).whereType<Track>().toList();
        break;
      default:
        base = tracks;
    }
    final q = search.trim().toLowerCase();
    if (q.isEmpty) return base;
    return base.where((t) => matches(t, q)).toList();
  }

  List<Track> get prevTracks {
    final q = prevSearch.trim().toLowerCase();
    final l = q.isEmpty ? tracks : tracks.where((t) => matches(t, q));
    return l.take(500).toList();
  }

  void setPrevSearch(String s) {
    prevSearch = s;
    notifyListeners();
  }

  // ------------------------------------------------------------ más escuchadas
  List<Track> topTracks() {
    final score = <String, double>{};
    for (final e in _stats) {
      final p = e['p'] as String;
      if (byPath.containsKey(p)) score[p] = (score[p] ?? 0) + (e['s'] as num).toDouble();
    }
    for (final f in favorites) {
      if (byPath.containsKey(f)) score[f] = (score[f] ?? 0) + 600.0;
    }
    final paths = score.keys.toList()..sort((a, b) => score[b]!.compareTo(score[a]!));
    return paths.take(60).map((p) => byPath[p]!).toList();
  }

  void playTop() {
    final l = viewTracks;
    if (l.isEmpty) {
      toast('Aún no hay canciones en esta lista');
      return;
    }
    playList(l, 0);
  }

  void _flushSession() {
    final t = _sessTrack;
    if (t != null && _sessSecs >= 5) {
      _stats.add({'p': t.path, 's': _sessSecs.round(), 't': _sessStart});
      if (_stats.length > 5000) _stats.removeRange(0, _stats.length - 5000);
      prefs.setString('stats', jsonEncode(_stats));
    }
    _sessTrack = null;
    _sessSecs = 0;
  }

  void _beginSession(Track t) {
    _sessTrack = t;
    _sessSecs = 0;
    _sessStart = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  }

  void clearStats() {
    _stats.clear();
    prefs.remove('stats');
    notifyListeners();
  }

  // ------------------------------------------------------------ favoritos y listas
  bool isFav(String path) => favorites.contains(path);

  void toggleFav(Track t) {
    if (!favorites.remove(t.path)) favorites.add(t.path);
    prefs.setStringList('favs', favorites.toList());
    notifyListeners();
  }

  void createList(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    playlists.putIfAbsent(n, () => []);
    _savePlaylists();
    notifyListeners();
  }

  void addToList(String name, Track t) {
    final l = playlists.putIfAbsent(name, () => []);
    if (!l.contains(t.path)) l.add(t.path);
    _savePlaylists();
    notifyListeners();
    toast('Agregada a "$name"');
  }

  void removeFromList(String name, Track t) {
    playlists[name]?.remove(t.path);
    _savePlaylists();
    notifyListeners();
  }

  void deleteList(String name) {
    playlists.remove(name);
    if (libGroup == name) libGroup = '';
    _savePlaylists();
    notifyListeners();
  }

  // ------------------------------------------------------------ pedidos
  void setReqMode(bool on) {
    reqMode = on;
    toast(on ? 'Modo pedidos: toca las canciones en el orden que te las piden' : 'Modo pedidos apagado');
    notifyListeners();
  }

  void addRequest(Track t) {
    requests.add(t);
    _saveReq();
    toast('Pedido ${requests.length}: ${t.title}');
    notifyListeners();
  }

  void removeRequest(int i) {
    if (i < 0 || i >= requests.length) return;
    requests.removeAt(i);
    _saveReq();
    notifyListeners();
  }

  void moveRequest(int i, int to) {
    if (i < 0 || i >= requests.length || to < 0 || to >= requests.length) return;
    final t = requests.removeAt(i);
    requests.insert(to, t);
    _saveReq();
    notifyListeners();
  }

  void clearRequests() {
    requests.clear();
    _saveReq();
    notifyListeners();
  }

  // ------------------------------------------------------------ reproducción
  Future<void> playList(List<Track> list, int i) async {
    queue = List.of(list);
    await playIndex(i);
  }

  Future<void> playIndex(int i, {double xfade = 0, bool pad = false}) async {
    if (i < 0 || i >= queue.length) return;
    idx = i;
    await _playTrack(queue[i], xfade: xfade, pad: pad);
  }

  int _findIdx(List<Track> l, String path) => l.indexWhere((t) => t.path == path);

  Future<void> _playTrack(Track t,
      {double from = 0, double xfade = 0, bool pad = false}) async {
    final gen = ++_startGen;
    _endMix();
    final incoming = _spare;
    final outgoing = _main;
    final wasPlaying = outgoing.playing && outgoing.processingState == ProcessingState.ready;
    try {
      await incoming.setFilePath(t.path);
      if (from > 0) await incoming.seek(Duration(milliseconds: (from * 1000).round()));
    } catch (_) {
      toast('No se pudo abrir esa canción');
      return;
    }
    if (gen != _startGen) return;

    _flushSession();
    if (!_histLock && current != null && current!.path != t.path) {
      _hist.add(current!.path);
      if (_hist.length > 300) _hist.removeAt(0);
    }
    current = t;
    _beginSession(t);
    _mixSkip = false;
    dur.value = incoming.duration ?? Duration.zero;
    pos.value = Duration(milliseconds: (from * 1000).round());

    _main = incoming;
    _spare = outgoing;
    await _session.setActive(true);

    if (xfade > 0 && wasPlaying) {
      _mixOld = outgoing;
      _mixOldPath = _hist.isNotEmpty ? _hist.last : '';
      mixing = true;
      await incoming.setVolume(0);
      unawaited(incoming.play());
      if (pad && mixPad >= 0) firePad(mixPad);
      _fade(outgoing, incoming, xfade);
    } else {
      await outgoing.stop();
      await outgoing.setVolume(1);
      if (xfade > 0) {
        await incoming.setVolume(0);
        unawaited(incoming.play());
        _fadeIn(incoming, 1.5);
      } else {
        await incoming.setVolume(1);
        unawaited(incoming.play());
      }
    }
    playing = true;
    _publishItem(t);
    _pushState();
    notifyListeners();
  }

  Timer? _inTimer;
  void _fadeIn(AudioPlayer p, double secs) {
    _inTimer?.cancel();
    final sw = Stopwatch()..start();
    _inTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      final k = (sw.elapsedMilliseconds / (secs * 1000)).clamp(0.0, 1.0);
      p.setVolume(k);
      if (k >= 1) t.cancel();
    });
  }

  void _fade(AudioPlayer old, AudioPlayer neu, double secs) {
    _mixTimer?.cancel();
    final sw = Stopwatch()..start();
    _mixTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      final k = (sw.elapsedMilliseconds / (secs * 1000)).clamp(0.0, 1.0);
      old.setVolume(cos(k * pi / 2));
      neu.setVolume(sin(k * pi / 2));
      if (k >= 1) _endMix();
    });
    notifyListeners();
  }

  /// Termina la mezcla dejando sonar la canción nueva.
  void _endMix() {
    _mixTimer?.cancel();
    _mixTimer = null;
    _inTimer?.cancel();
    if (_mixOld != null) {
      _mixOld!.stop();
      _mixOld!.setVolume(1);
      _mixOld = null;
    }
    _main.setVolume(1);
    if (mixing) {
      mixing = false;
      notifyListeners();
    }
  }

  /// DETENER MEZCLA: cancela el fundido y vuelve a la canción que sonaba.
  Future<void> cancelMix() async {
    final old = _mixOld;
    if (!mixing || old == null) return;
    _mixTimer?.cancel();
    _mixTimer = null;
    final incoming = _main;
    await incoming.stop();
    await incoming.setVolume(1);
    _main = old;
    _spare = incoming;
    _mixOld = null;
    mixing = false;
    await _main.setVolume(1);
    _mixSkip = true; // no volver a mezclar esta canción
    _flushSession();
    final back = byPath[_mixOldPath];
    if (back != null) {
      current = back;
      final j = _findIdx(queue, back.path);
      if (j >= 0) idx = j;
      _beginSession(back);
      _publishItem(back, duration: _main.duration);
    }
    stopPads();
    _pushState();
    toast('Mezcla detenida');
    notifyListeners();
  }

  bool get hasNext =>
      requests.isNotEmpty || repeat == 1 || shuffle || idx + 1 < queue.length;

  Future<void> next({double xfade = 0, bool pad = false}) async {
    if (requests.isNotEmpty) {
      final t = requests.removeAt(0);
      _saveReq();
      await _playTrack(t, xfade: xfade, pad: pad);
      return;
    }
    if (queue.isEmpty) {
      if (tracks.isEmpty) return;
      queue = List.of(tracks);
    }
    var n = idx + 1;
    if (shuffle && queue.length > 1) {
      do {
        n = _rnd.nextInt(queue.length);
      } while (n == idx);
    }
    await playIndex(n % queue.length, xfade: xfade, pad: pad);
  }

  Future<void> prev() async {
    if (_main.processingState != ProcessingState.idle &&
        _main.position > const Duration(seconds: 3)) {
      await _main.seek(Duration.zero);
      return;
    }
    if (queue.isEmpty && tracks.isNotEmpty) queue = List.of(tracks);
    if (queue.isEmpty) return;
    while (_hist.isNotEmpty) {
      final p = _hist.removeLast();
      final t = byPath[p];
      if (t != null && t.path != current?.path) {
        _histLock = true;
        final j = _findIdx(queue, p);
        if (j >= 0) idx = j;
        await _playTrack(t);
        _histLock = false;
        return;
      }
    }
    await playIndex((idx - 1 + queue.length) % queue.length);
  }

  void _onFinished() {
    if (requests.isNotEmpty) {
      next();
    } else if (repeat == 2) {
      _main.seek(Duration.zero);
      unawaited(_main.play());
    } else if (hasNext) {
      next();
    }
  }

  Future<void> togglePlay() async {
    if (_main.processingState == ProcessingState.idle) {
      if (queue.isEmpty) queue = List.of(tracks);
      if (queue.isEmpty) {
        toast('Aún no hay canciones');
        return;
      }
      await playIndex(idx < 0 ? 0 : idx);
    } else if (_main.processingState == ProcessingState.completed) {
      await playIndex(idx < 0 ? 0 : idx);
    } else if (_main.playing) {
      await pauseAll();
    } else {
      await resume();
    }
  }

  Future<void> resume() async {
    await _session.setActive(true);
    unawaited(_main.play());
    if (_mixOld != null) unawaited(_mixOld!.play());
  }

  Future<void> pauseAll() async {
    await _main.pause();
    await _mixOld?.pause();
    _pushState();
  }

  Future<void> seek(Duration d) async {
    await _main.seek(d);
    pos.value = d;
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    prefs.setBool('shuffle', shuffle);
    notifyListeners();
  }

  void cycleRepeat() {
    repeat = (repeat + 1) % 3;
    prefs.setInt('repeat', repeat);
    notifyListeners();
  }

  // ------------------------------------------------------------ mezcla automática
  void _tick() {
    final p = _main;
    if (!p.playing) return;
    final position = p.position;
    pos.value = position;
    _sessSecs += 0.25;
    _checkAutoMix(position);
  }

  void _checkAutoMix(Duration position) {
    if (!autoMix || mixing || _mixSkip) return;
    if (repeat == 2 || !hasNext || current == null) return;
    final d = _main.duration;
    if (d == null) return;
    final length = d.inMilliseconds / 1000.0;
    if (length <= 2) return;
    final f = min(fadeSecs, length * 0.4);
    final remaining = length - position.inMilliseconds / 1000.0;
    if (remaining > f) return;
    _mixSkip = true;
    next(xfade: f, pad: true);
  }

  void mixNow() {
    if (!_main.playing) {
      toast('Pon una canción primero');
      return;
    }
    next(xfade: fadeSecs, pad: true);
  }

  void setAutoMix(bool v) {
    autoMix = v;
    prefs.setBool('autoMix', v);
    notifyListeners();
  }

  void setFade(double v) {
    fadeSecs = v.roundToDouble();
    prefs.setDouble('fadeSecs', fadeSecs);
    notifyListeners();
  }

  void setMixPad(int i) {
    mixPad = i;
    prefs.setInt('mixPad', i);
    notifyListeners();
  }

  // ------------------------------------------------------------ preescucha
  Future<void> startPreview(Track t) async {
    try {
      await _prev.setFilePath(t.path);
    } catch (_) {
      toast('No se pudo abrir esa canción');
      return;
    }
    prevTrack = t;
    await _prev.setVolume(prevVol);
    unawaited(_prev.play());
    notifyListeners();
  }

  Future<void> stopPreview() async {
    await _prev.stop();
    prevTrack = null;
    notifyListeners();
  }

  void togglePrevBig() {
    prevBig = !prevBig;
    notifyListeners();
  }

  void setPrevVol(double v) {
    prevVol = v;
    _prev.setVolume(v);
    prefs.setDouble('prevVol', v);
    notifyListeners();
  }

  /// La canción de la preescucha pasa a ser la principal, directo.
  Future<void> previewToMain({bool fade = false}) async {
    final t = prevTrack;
    if (t == null) return;
    final from = _prev.position.inMilliseconds / 1000.0;
    await _prev.stop();
    prevTrack = null;
    queue = List.of(tracks);
    idx = _findIdx(queue, t.path);
    await _playTrack(t, from: from, xfade: fade ? min(fadeSecs, 6) : 0);
  }

  Future<void> changeMain() => previewToMain(fade: true);

  // ------------------------------------------------------------ sampler
  Future<void> firePad(int i) async {
    if (i < 0 || i >= sfxAssets.length) return;
    final p = _pads[_padI++ % _pads.length];
    try {
      final custom = customPads[i];
      if (custom != null && File(custom).existsSync()) {
        await p.setAudioSource(ClippingAudioSource(
          child: AudioSource.uri(Uri.file(custom)),
          end: const Duration(seconds: 45),
        ));
      } else {
        await p.setAsset(sfxAssets[i]);
      }
      await p.setVolume(padVol);
      unawaited(p.play());
    } catch (_) {}
  }

  void stopPads() {
    for (final p in _pads) {
      p.stop();
    }
  }

  void setPadVol(double v) {
    padVol = v;
    prefs.setDouble('padVol', v);
    notifyListeners();
  }

  Future<void> importPad(int i, String sourcePath) async {
    final d = await getApplicationDocumentsDirectory();
    final dir = Directory('${d.path}/pads');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = sourcePath.contains('.') ? sourcePath.substring(sourcePath.lastIndexOf('.')) : '.mp3';
    final dest = '${dir.path}/pad_$i$ext';
    await File(sourcePath).copy(dest);
    customPads[i] = dest;
    prefs.setString('pad_$i', dest);
    toast('Sonido guardado en ${padNames[i]}');
    notifyListeners();
  }

  void restorePad(int i) {
    customPads.remove(i);
    prefs.remove('pad_$i');
    toast('${padNames[i]} vuelve a su sonido original');
    notifyListeners();
  }

  // ------------------------------------------------------------ sacudir
  double _gx = 0, _gy = 0, _gz = 0;
  bool _gInit = false;
  bool _armed = true;
  int _peaks = 0;
  double _firstPeakT = 0;
  double _firstDir = 1;
  double _lastShake = -10;
  int _lastAccMs = 0;

  void _startShake() {
    _accSub?.cancel();
    _accSub = null;
    _gInit = false;
    if (!shakeOn) return;
    _accSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .listen(_onAcc, onError: (Object e) {
      sensorText.value = 'Este teléfono no entrega el sensor';
    });
  }

  void _onAcc(AccelerometerEvent e) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final dt = _lastAccMs == 0 ? 0.02 : (nowMs - _lastAccMs) / 1000.0;
    _lastAccMs = nowMs;
    if (!_gInit) {
      _gx = e.x;
      _gy = e.y;
      _gz = e.z;
      _gInit = true;
    }
    final k = 1.0 - exp(-dt / 0.2);
    _gx += (e.x - _gx) * k;
    _gy += (e.y - _gy) * k;
    _gz += (e.z - _gz) * k;
    final lx = e.x - _gx, ly = e.y - _gy, lz = e.z - _gz;
    final mag = sqrt(lx * lx + ly * ly + lz * lz);
    if (nowMs % 5 == 0) {
      sensorText.value = 'Sensor: fuerza ${mag.toStringAsFixed(1)}  (umbral ${shakeThr.toStringAsFixed(1)})';
    }
    final now = nowMs / 1000.0;
    if (now - _lastShake < shakeCooldown) return;
    if (_peaks > 0 && now - _firstPeakT > 0.7) _peaks = 0;
    if (mag < shakeThr * 0.5) {
      _armed = true;
    } else if (mag >= shakeThr && _armed) {
      _armed = false;
      _peaks++;
      if (_peaks == 1) {
        _firstPeakT = now;
        _firstDir = lx >= 0 ? 1.0 : -1.0;
      } else {
        _peaks = 0;
        _lastShake = now;
        _onShake(_firstDir);
      }
    }
  }

  void _onShake(double dir) {
    final d = dir * (shakeInvert ? -1.0 : 1.0);
    if (queue.isEmpty) queue = List.of(tracks);
    if (queue.isEmpty) return;
    if (d > 0) {
      next();
    } else {
      prev();
    }
    final msg = d > 0 ? 'siguiente canción' : 'canción anterior';
    toast('Sacudida: $msg');
    lastShakeText.value = 'Última sacudida: ${d > 0 ? "derecha / siguiente" : "izquierda / anterior"}';
  }

  void setShakeOn(bool v) {
    shakeOn = v;
    prefs.setBool('shakeOn', v);
    _startShake();
    notifyListeners();
  }

  void setShakeInvert(bool v) {
    shakeInvert = v;
    prefs.setBool('shakeInvert', v);
    notifyListeners();
  }

  void setShakeThr(double v) {
    shakeThr = v;
    prefs.setDouble('shakeThr', v);
    notifyListeners();
  }

  // ------------------------------------------------------------ notificación
  MediaItem? _item;

  void _publishItem(Track t, {Duration? duration}) {
    final h = handler;
    if (h == null) return;
    final base = MediaItem(
      id: t.path,
      title: t.title,
      artist: artistOf(t),
      duration: duration ?? _item?.duration,
      artUri: _item != null && _item!.id == t.path ? _item!.artUri : null,
    );
    _item = base;
    h.mediaItem.add(base);
    if (base.artUri == null) _loadArt(t);
  }

  Future<void> _loadArt(Track t) async {
    try {
      final bytes = await coverOf(t);
      if (bytes == null || _item == null || _item!.id != t.path) return;
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/art_${t.path.hashCode}.img');
      if (!await f.exists()) await f.writeAsBytes(bytes);
      if (_item == null || _item!.id != t.path) return;
      _item = _item!.copyWith(artUri: Uri.file(f.path));
      handler?.mediaItem.add(_item!);
    } catch (_) {}
  }

  void _pushState() {
    final h = handler;
    if (h == null) return;
    final p = _main;
    const map = {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    };
    h.playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        p.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: map[p.processingState] ?? AudioProcessingState.idle,
      playing: p.playing,
      updatePosition: p.position,
      bufferedPosition: p.bufferedPosition,
      speed: p.speed,
    ));
  }
}
