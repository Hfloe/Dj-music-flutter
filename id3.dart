import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

class Id3Tags {
  String title = '';
  String artist = '';
  String album = '';
  String genre = '';
  Uint8List? cover;
}

String _utf16(Uint8List b, int enc) {
  var be = enc == 2;
  var i = 0;
  if (enc == 1 && b.length >= 2) {
    if (b[0] == 0xFE && b[1] == 0xFF) {
      be = true;
      i = 2;
    } else if (b[0] == 0xFF && b[1] == 0xFE) {
      be = false;
      i = 2;
    }
  }
  final units = <int>[];
  for (; i + 1 < b.length; i += 2) {
    units.add(be ? (b[i] << 8) | b[i + 1] : (b[i + 1] << 8) | b[i]);
  }
  return String.fromCharCodes(units);
}

String _text(Uint8List d) {
  if (d.length < 2) return '';
  final enc = d[0];
  final body = Uint8List.sublistView(d, 1);
  String r;
  if (enc == 0) {
    r = latin1.decode(body, allowInvalid: true);
  } else if (enc == 1 || enc == 2) {
    r = _utf16(body, enc);
  } else {
    r = utf8.decode(body, allowMalformed: true);
  }
  return r.replaceAll('\u0000', '').trim();
}

Uint8List? _coverBytes(Uint8List d) {
  if (d.length < 12) return null;
  final enc = d[0];
  var i = 1;
  while (i < d.length && d[i] != 0) {
    i++;
  }
  i += 2; // fin del MIME + tipo de imagen
  if (enc == 1 || enc == 2) {
    while (i + 1 < d.length && !(d[i] == 0 && d[i + 1] == 0)) {
      i += 2;
    }
    i += 2;
  } else {
    while (i < d.length && d[i] != 0) {
      i++;
    }
    i += 1;
  }
  if (i >= d.length - 4) return null;
  final img = Uint8List.sublistView(d, i);
  final jpg = img[0] == 0xFF && img[1] == 0xD8;
  final png = img[0] == 0x89 && img[1] == 0x50;
  return (jpg || png) ? img : null;
}

String _cleanGenre(String g) {
  final s = g.trim();
  if (RegExp(r'^\(?\d+\)?$').hasMatch(s)) return '';
  return s;
}

Id3Tags readId3(String path, {bool cover = false}) {
  final out = Id3Tags();
  RandomAccessFile? f;
  try {
    f = File(path).openSync();
    final len = f.lengthSync();
    if (len < 10) return out;
    final h = f.readSync(10);
    if (h.length < 10 || h[0] != 0x49 || h[1] != 0x44 || h[2] != 0x33 || h[3] < 3) {
      return out;
    }
    final ver = h[3];
    final tagSize = ((h[6] & 0x7F) << 21) |
        ((h[7] & 0x7F) << 14) |
        ((h[8] & 0x7F) << 7) |
        (h[9] & 0x7F);
    final end = min(10 + tagSize, len);
    var pos = 10;
    while (pos + 10 <= end) {
      f.setPositionSync(pos);
      final fh = f.readSync(10);
      if (fh.length < 10 || fh[0] == 0) break;
      final id = String.fromCharCodes(fh.sublist(0, 4));
      int sz;
      if (ver == 4) {
        sz = ((fh[4] & 0x7F) << 21) |
            ((fh[5] & 0x7F) << 14) |
            ((fh[6] & 0x7F) << 7) |
            (fh[7] & 0x7F);
      } else {
        sz = (fh[4] << 24) | (fh[5] << 16) | (fh[6] << 8) | fh[7];
      }
      pos += 10;
      if (sz <= 0 || pos + sz > end) break;
      if (id == 'TIT2' || id == 'TPE1' || id == 'TALB' || id == 'TCON') {
        final txt = _text(f.readSync(sz));
        if (id == 'TIT2') out.title = txt;
        if (id == 'TPE1') out.artist = txt;
        if (id == 'TALB') out.album = txt;
        if (id == 'TCON') out.genre = _cleanGenre(txt);
      } else if (id == 'APIC' && cover && sz < 6000000) {
        out.cover = _coverBytes(f.readSync(sz));
      }
      pos += sz;
      if (!cover && out.title.isNotEmpty && out.artist.isNotEmpty &&
          out.album.isNotEmpty && out.genre.isNotEmpty) {
        break;
      }
    }
  } catch (_) {
    // archivo ilegible: se queda con lo que haya
  } finally {
    f?.closeSync();
  }
  return out;
}

/// Se usa con compute(): devuelve [ruta, título, artista, álbum, género] por canción.
List<List<String>> readTagsBatch(List<String> paths) {
  final res = <List<String>>[];
  for (final p in paths) {
    final t = readId3(p);
    res.add([p, t.title, t.artist, t.album, t.genre]);
  }
  return res;
}

Uint8List? readCoverOf(String path) => readId3(path, cover: true).cover;
