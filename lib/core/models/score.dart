/// Printed-edition cover styles for score thumbnails.
enum CoverStyle { henle, peters, schirmer, burgundy, navy, paper }

class Score {
  const Score({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.composer,
    required this.era,
    required this.pages,
    required this.tags,
    required this.cover,
    required this.lastOpened,
    this.favorite = false,
    this.annotated = false,
    this.open = false,
  });

  final int id;
  final String title;
  final String subtitle;
  final String composer;
  final String era;
  final int pages;
  final List<String> tags;
  final CoverStyle cover;
  final String lastOpened;
  final bool favorite;
  final bool annotated;

  /// Currently open in the reader.
  final bool open;

  /// Rough performance length.
  int get minutes => (pages * 0.9 + 0.6).round();

  String get composerSurname => composer.split(' ').last;
}
