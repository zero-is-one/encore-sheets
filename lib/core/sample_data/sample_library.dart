// Sample library: what tests (and an unsaved, in-memory library) start with.
// Mirrors the data in the Library and Reader design references.

import '../library/library.dart';
import '../models/score.dart';
import '../models/setlist.dart';

export '../library/library.dart'
    show Library, LibrarySetlists, LibraryTrash, TrashedScore;
export '../models/score.dart';
export '../models/setlist.dart';

/// The bundled test score every sample score reads.
const testScoreAsset = 'assets/test_scores/minuet_in_g.pdf';

DateTime _ago(int hours) => DateTime.now().subtract(Duration(hours: hours));

/// The score with [id] in the shared library (or its Trash).
Score scoreById(int id) => Library.shared.byId(id);

final List<Score> sampleScores = <Score>[
  Score(
    id: 1,
    title: 'Minuet in G Major',
    subtitle: 'BWV Anh. 114',
    composer: 'J. S. Bach',
    era: 'Baroque',
    pages: 4,
    tags: ['Recital', 'Grade 3'],
    cover: CoverStyle.henle,
    favorite: true,
    annotated: true,
    openedAt: _ago(0),
  ),
  Score(
    id: 2,
    title: 'Prelude in C Major',
    subtitle: 'BWV 846',
    composer: 'J. S. Bach',
    era: 'Baroque',
    pages: 2,
    tags: ['Recital'],
    cover: CoverStyle.paper,
    favorite: true,
    annotated: true,
    openedAt: _ago(1),
  ),
  Score(
    id: 3,
    title: 'Gymnopédie No. 1',
    subtitle: 'Lent et douloureux',
    composer: 'Erik Satie',
    era: 'Impressionist',
    pages: 3,
    tags: ['Recital'],
    cover: CoverStyle.navy,
    favorite: true,
    openedAt: _ago(26),
  ),
  Score(
    id: 4,
    title: 'Nocturne Op. 9 No. 2',
    subtitle: 'E-flat major',
    composer: 'Frédéric Chopin',
    era: 'Romantic',
    pages: 6,
    tags: ['Recital'],
    cover: CoverStyle.peters,
    annotated: true,
    openedAt: _ago(26),
  ),
  Score(
    id: 5,
    title: 'Für Elise',
    subtitle: 'WoO 59',
    composer: 'Ludwig van Beethoven',
    era: 'Classical',
    pages: 4,
    tags: ['Recital'],
    cover: CoverStyle.schirmer,
    annotated: true,
    openedAt: _ago(50),
  ),
  Score(
    id: 6,
    title: 'Clair de Lune',
    subtitle: 'Suite bergamasque',
    composer: 'Claude Debussy',
    era: 'Impressionist',
    pages: 8,
    tags: ['Sunday'],
    cover: CoverStyle.burgundy,
    favorite: true,
    openedAt: _ago(74),
  ),
  Score(
    id: 7,
    title: 'Sonatina in C',
    subtitle: 'Op. 36 No. 1',
    composer: 'Muzio Clementi',
    era: 'Classical',
    pages: 5,
    tags: ['Grade 3'],
    cover: CoverStyle.henle,
    annotated: true,
    openedAt: _ago(98),
  ),
  Score(
    id: 8,
    title: 'Invention No. 8 in F',
    subtitle: 'BWV 779',
    composer: 'J. S. Bach',
    era: 'Baroque',
    pages: 2,
    tags: ['Grade 3', 'Technique'],
    cover: CoverStyle.paper,
    openedAt: _ago(200),
  ),
  Score(
    id: 9,
    title: 'Waltz in A minor',
    subtitle: 'B. 150',
    composer: 'Frédéric Chopin',
    era: 'Romantic',
    pages: 3,
    tags: ['Grade 3'],
    cover: CoverStyle.peters,
    openedAt: _ago(200),
  ),
  Score(
    id: 10,
    title: 'Canon in D',
    subtitle: 'arr. piano solo',
    composer: 'Johann Pachelbel',
    era: 'Baroque',
    pages: 5,
    tags: ['Sunday'],
    cover: CoverStyle.navy,
    annotated: true,
    openedAt: _ago(200),
  ),
  Score(
    id: 11,
    title: 'Träumerei',
    subtitle: 'Op. 15 No. 7',
    composer: 'Robert Schumann',
    era: 'Romantic',
    pages: 2,
    tags: ['Sunday'],
    cover: CoverStyle.burgundy,
    favorite: true,
    openedAt: _ago(340),
  ),
  Score(
    id: 12,
    title: 'The Entertainer',
    subtitle: 'A Rag Time Two Step',
    composer: 'Scott Joplin',
    era: 'Ragtime',
    pages: 4,
    tags: ['Technique'],
    cover: CoverStyle.schirmer,
    openedAt: _ago(340),
  ),
  Score(
    id: 13,
    title: 'Prelude in E minor',
    subtitle: 'Op. 28 No. 4',
    composer: 'Frédéric Chopin',
    era: 'Romantic',
    pages: 2,
    tags: ['Sunday'],
    cover: CoverStyle.paper,
    openedAt: _ago(500),
  ),
  Score(
    id: 14,
    title: 'Arabesque No. 1',
    subtitle: 'L. 66',
    composer: 'Claude Debussy',
    era: 'Impressionist',
    pages: 6,
    tags: ['Sunday'],
    cover: CoverStyle.henle,
    openedAt: _ago(800),
  ),
  Score(
    id: 15,
    title: 'Moonlight Sonata',
    subtitle: 'I. Adagio sostenuto',
    composer: 'Ludwig van Beethoven',
    era: 'Classical',
    pages: 6,
    tags: ['Sunday'],
    cover: CoverStyle.navy,
    favorite: true,
    annotated: true,
    openedAt: _ago(800),
  ),
  Score(
    id: 16,
    title: 'River Flows in You',
    subtitle: 'piano solo',
    composer: 'Yiruma',
    era: 'Contemporary',
    pages: 5,
    tags: ['Sunday'],
    cover: CoverStyle.paper,
    openedAt: _ago(800),
  ),
];

const sampleSetlists = <Setlist>[
  Setlist(
    id: 'spring',
    name: 'Spring Recital 2025',
    meta: 'Apr 12',
    scoreIds: [2, 1, 3, 5, 4],
  ),
  Setlist(
    id: 'sunday',
    name: 'Sunday Service',
    meta: 'Weekly',
    scoreIds: [10, 6, 11, 13, 16, 14, 15],
  ),
  Setlist(
    id: 'grade3',
    name: 'Grade 3 Exam',
    meta: 'May 3',
    scoreIds: [1, 7, 8, 9],
  ),
  Setlist(
    id: 'warmup',
    name: 'Daily Warm-ups',
    meta: 'Practice',
    scoreIds: [8, 2, 7, 12, 5, 1],
  ),
];

/// Bookmarks of the open test score (Minuet in G Major), one per page.
const sampleBookmarks = [
  'Minuet I — A section',
  'Minuet I — B section',
  'Minuet II in G minor',
  'Da capo / ending',
];

/// Two scores in the sample Trash, not in the library.
const sampleTrash = <Score>[
  Score(
    id: 101,
    title: 'Gnossienne No. 1',
    subtitle: 'Lent',
    composer: 'Erik Satie',
    era: 'Impressionist',
    pages: 3,
    tags: ['Recital'],
    cover: CoverStyle.navy,
  ),
  Score(
    id: 102,
    title: 'Sonatina in G',
    subtitle: 'Anh. 5 No. 1',
    composer: 'Ludwig van Beethoven',
    era: 'Classical',
    pages: 2,
    tags: ['Grade 3'],
    cover: CoverStyle.paper,
  ),
];
