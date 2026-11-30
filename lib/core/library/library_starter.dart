part of 'library.dart';

/// Where the starter pieces' engravings come from (shown in credits).
const starterScoresCredit =
    'Engravings from the Mutopia Project (mutopiaproject.org), public domain.';

/// The starter setlist's id and uid (the same on every device, so two new
/// libraries that sync don't double it).
const starterSetlistId = 'starter';
const starterSetlistUid = 'starter-setlist-try';

/// Short public-domain pieces a new library starts with, after the bundled
/// test score: each one's asset and its score (ids 2…). Every uid is fixed,
/// so two new libraries that sync merge them instead of doubling them.
final starterScores = <({String asset, Score score})>[
  (
    asset: 'assets/scores/satie_gymnopedie_1.pdf',
    score: const Score(
      id: 2,
      title: 'Gymnopédie No. 1',
      subtitle: 'Lent et douloureux',
      composer: 'Erik Satie',
      era: 'Impressionist',
      pages: 2,
      tags: ['Piano'],
      cover: CoverStyle.navy,
      difficulty: 1,
      keySignature: 'D major',
      seconds: 200,
      uid: 'starter-satie-gymnopedie-1',
    ),
  ),
  (
    asset: 'assets/scores/joplin_the_entertainer.pdf',
    score: const Score(
      id: 3,
      title: 'The Entertainer',
      subtitle: 'A Rag Time Two Step',
      composer: 'Scott Joplin',
      era: 'Ragtime',
      pages: 4,
      tags: ['Piano'],
      cover: CoverStyle.burgundy,
      difficulty: 2,
      keySignature: 'C major',
      seconds: 240,
      uid: 'starter-joplin-entertainer',
    ),
  ),
  (
    asset: 'assets/scores/joplin_pineapple_rag.pdf',
    score: const Score(
      id: 4,
      title: 'Pineapple Rag',
      composer: 'Scott Joplin',
      era: 'Ragtime',
      pages: 4,
      tags: ['Piano'],
      cover: CoverStyle.schirmer,
      difficulty: 2,
      keySignature: 'B♭ major',
      seconds: 210,
      uid: 'starter-joplin-pineapple-rag',
    ),
  ),
  (
    asset: 'assets/scores/bach_polonaise_bwv_anh_117a.pdf',
    score: const Score(
      id: 5,
      title: 'Polonaise in F Major',
      subtitle: 'BWV Anh. 117a',
      composer: 'J. S. Bach',
      era: 'Baroque',
      tags: ['Piano'],
      cover: CoverStyle.henle,
      difficulty: 1,
      keySignature: 'F major',
      seconds: 70,
      uid: 'starter-bach-polonaise-bwv-anh-117a',
    ),
  ),
  (
    asset: 'assets/scores/chopin_etude_op10_no1.pdf',
    score: const Score(
      id: 6,
      title: 'Étude in C Major',
      subtitle: 'Op. 10 No. 1',
      composer: 'Frédéric Chopin',
      era: 'Romantic',
      pages: 7,
      tags: ['Piano'],
      cover: CoverStyle.peters,
      difficulty: 3,
      keySignature: 'C major',
      seconds: 130,
      uid: 'starter-chopin-etude-op10-no1',
    ),
  ),
  (
    asset: 'assets/scores/bach_flute_partita_bwv_1013.pdf',
    score: const Score(
      id: 7,
      title: 'Partita in A Minor',
      subtitle: 'BWV 1013',
      composer: 'J. S. Bach',
      era: 'Baroque',
      pages: 5,
      tags: ['Flute'],
      cover: CoverStyle.paper,
      difficulty: 3,
      keySignature: 'A minor',
      uid: 'starter-bach-flute-partita-bwv-1013',
    ),
  ),
];

/// A short running order of piano pieces, to try setlist play on.
const starterSetlist = Setlist(
  id: starterSetlistId,
  name: 'Try a setlist',
  meta: 'Starter',
  scoreIds: [5, 2, 4, 3],
  uid: starterSetlistUid,
);

/// The starter pieces, each copied into the library folder as
/// `scores/<id>.pdf`.
Future<List<Score>> _starterScores() async {
  final now = DateTime.now();
  return [
    for (final (:asset, :score) in starterScores)
      score.copyWith(file: await _copyAsset(asset, score.id), addedAt: now),
  ];
}

/// Copies [asset] to `scores/<id>.pdf` and returns that file name.
Future<String> _copyAsset(String asset, int id) async {
  final file = 'scores/$id.pdf';
  final data = await rootBundle.load(asset);
  final f = AppStorage.file(file);
  await f.parent.create(recursive: true);
  await f.writeAsBytes(data.buffer.asUint8List());
  return file;
}
