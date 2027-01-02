/// The words of the pictures that aren't the app's own (those come from
/// lib/l10n): the titles, and the names in the made-up library.
class Words {
  const Words({
    required this.titles,
    required this.setlists,
    required this.weddings,
    required this.practiceNote,
  });

  /// What each store picture says above the app, by [Shot.name].
  final Map<String, String> titles;

  /// Setlist names. The last two are in the folder [weddings].
  final List<String> setlists;
  final String weddings;

  /// Written on the music in the Annotate picture.
  final String practiceNote;

  static const all = {
    'en': Words(
      titles: {
        '01-library': 'Your entire music library',
        '02-read': 'Read scores without distractions',
        '03-annotate': 'Annotate with your stylus',
        '04-setlists': 'Build setlists for every performance',
        '05-hands-free': 'Turn pages hands-free',
        '06-practice': 'Practice with built-in musical tools',
        '07-ensemble': 'Play together with Ensemble',
        '08-backup': 'Back up and sync your library',
        '09-import': 'Bring in your music from anywhere',
        '10-reflow': 'Big, readable music on any screen',
      },
      setlists: [
        'Spring Recital',
        'Sunday Morning',
        'Student Showcase',
        'Café Trio',
        'Daily Warm-ups',
        'Garden Party',
        'Lee Wedding',
        'Park Wedding',
      ],
      weddings: 'Weddings',
      practiceNote: 'Slow practice first',
    ),
    'de': Words(
      titles: {
        '01-library': 'Deine ganze Notenbibliothek',
        '02-read': 'Noten lesen ohne Ablenkung',
        '03-annotate': 'Notizen mit dem Stift eintragen',
        '04-setlists': 'Setlists für jeden Auftritt',
        '05-hands-free': 'Freihändig umblättern',
        '06-practice': 'Üben mit integrierten Musikwerkzeugen',
        '07-ensemble': 'Zusammen spielen mit Ensemble',
        '08-backup': 'Bibliothek sichern und synchronisieren',
        '09-import': 'Noten von überall importieren',
        '10-reflow': 'Große, gut lesbare Noten auf jedem Display',
      },
      setlists: [
        'Frühjahrskonzert',
        'Sonntagmorgen',
        'Schülervorspiel',
        'Café-Trio',
        'Tägliches Einspielen',
        'Gartenfest',
        'Hochzeit Lee',
        'Hochzeit Park',
      ],
      weddings: 'Hochzeiten',
      practiceNote: 'Erst langsam üben',
    ),
    'fr': Words(
      titles: {
        '01-library': 'Toute votre bibliothèque musicale',
        '02-read': 'Lisez vos partitions sans distraction',
        '03-annotate': 'Annotez avec votre stylet',
        '04-setlists': 'Des setlists pour chaque concert',
        '05-hands-free': 'Tournez les pages sans les mains',
        '06-practice': 'Travaillez avec des outils musicaux intégrés',
        '07-ensemble': 'Jouez à plusieurs avec Ensemble',
        '08-backup': 'Sauvegarde et synchro de votre bibliothèque',
        '09-import': 'Importez votre musique de partout',
        '10-reflow': 'Des notes grandes et lisibles sur tout écran',
      },
      setlists: [
        'Récital de printemps',
        'Dimanche matin',
        'Audition des élèves',
        'Trio du café',
        'Échauffements',
        'Garden-party',
        'Mariage Lee',
        'Mariage Park',
      ],
      weddings: 'Mariages',
      practiceNote: "D'abord lentement",
    ),
    // For Spain and Mexico both, so only words that suit either.
    'es': Words(
      titles: {
        '01-library': 'Toda tu biblioteca musical',
        '02-read': 'Lee partituras sin distracciones',
        '03-annotate': 'Anota con tu lápiz digital',
        '04-setlists': 'Crea setlists para cada concierto',
        '05-hands-free': 'Pasa las páginas sin usar las manos',
        '06-practice': 'Practica con herramientas integradas',
        '07-ensemble': 'Toca en grupo con Conjunto',
        '08-backup': 'Protege y sincroniza tu biblioteca',
        '09-import': 'Trae tu música desde cualquier lugar',
        '10-reflow': 'Música grande y legible en cualquier pantalla',
      },
      setlists: [
        'Recital de primavera',
        'Domingo por la mañana',
        'Audición de alumnos',
        'Trío del café',
        'Calentamiento diario',
        'Fiesta en el jardín',
        'Boda Lee',
        'Boda Park',
      ],
      weddings: 'Bodas',
      practiceNote: 'Primero despacio',
    ),
    // Brazilian.
    'pt': Words(
      titles: {
        '01-library': 'Toda a sua biblioteca musical',
        '02-read': 'Leia partituras sem distrações',
        '03-annotate': 'Faça anotações com a caneta',
        '04-setlists': 'Monte setlists para cada apresentação',
        '05-hands-free': 'Vire as páginas sem usar as mãos',
        '06-practice': 'Pratique com ferramentas integradas',
        '07-ensemble': 'Toque em grupo com o Conjunto',
        '08-backup': 'Faça backup e sincronize sua biblioteca',
        '09-import': 'Traga sua música de qualquer lugar',
        '10-reflow': 'Música grande e legível em qualquer tela',
      },
      setlists: [
        'Recital de primavera',
        'Domingo de manhã',
        'Audição dos alunos',
        'Trio do café',
        'Aquecimento diário',
        'Festa no jardim',
        'Casamento Lee',
        'Casamento Park',
      ],
      weddings: 'Casamentos',
      practiceNote: 'Primeiro devagar',
    ),
  };
}

/// The language of this run: `--dart-define=language=fr`.
const language = String.fromEnvironment('language', defaultValue: 'en');

final Words words =
    Words.all[language] ??
    (throw ArgumentError('No words for "$language" in words.dart'));
