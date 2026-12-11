class Track {
  final String path;
  String title;
  String artist;
  String album;
  String genre;
  bool tagged;

  Track({
    required this.path,
    required this.title,
    this.artist = '',
    this.album = '',
    this.genre = '',
    this.tagged = false,
  });

  static String titleFromPath(String p) {
    var n = p.split('/').last;
    final i = n.lastIndexOf('.');
    if (i > 0) n = n.substring(0, i);
    return n;
  }

  Map<String, dynamic> toJson() => {
        'p': path,
        't': title,
        'a': artist,
        'al': album,
        'g': genre,
        'tg': tagged ? 1 : 0,
      };

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        path: j['p'] as String,
        title: (j['t'] as String?) ?? Track.titleFromPath(j['p'] as String),
        artist: (j['a'] as String?) ?? '',
        album: (j['al'] as String?) ?? '',
        genre: (j['g'] as String?) ?? '',
        tagged: (j['tg'] as int?) == 1,
      );
}
