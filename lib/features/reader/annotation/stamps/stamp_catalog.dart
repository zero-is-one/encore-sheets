// Plain Dart (no Flutter), so tool/smufl/gen_glyphs.dart can read it.

/// One stamp in the palette: a SMuFL glyph drawn in Bravura, or a text
/// marking. [id] is what a placed stamp stores; [terms] are extra words
/// search matches (a glyph's SMuFL description is matched too).
sealed class StampDef {
  const StampDef({this.terms = ''});

  final String terms;
  String get id;
}

/// A SMuFL glyph, by its SMuFL name (e.g. `dynamicMF`). Stored as
/// `smufl:<name>`, so the font or its codepoints can change later.
class GlyphStamp extends StampDef {
  const GlyphStamp(this.name, {super.terms});

  final String name;

  @override
  String get id => '$smuflPrefix$name';
}

/// A text marking (rit., cresc.), drawn in italic serif.
class TextStamp extends StampDef {
  const TextStamp(this.text, {super.terms});

  final String text;

  @override
  String get id => text;
}

/// A stamp the user saved from their own ink (see `custom_stamps.dart`),
/// stored as `mine:<n>`.
class MyStamp extends StampDef {
  const MyStamp(this.id, this.name);

  @override
  final String id;
  final String name;

  @override
  String get terms => name;
}

const smuflPrefix = 'smufl:';
const minePrefix = 'mine:';

/// A palette tab. [name] is its id; `stampTabLabel` (stamp_tabs.dart)
/// gives the name shown, so a new category needs a string there too.
class StampCategory {
  const StampCategory(this.name, this.stamps);

  final String name;
  final List<StampDef> stamps;
}

const stampCategories = <StampCategory>[
  StampCategory('Dynamics', [
    GlyphStamp('dynamicPPP', terms: 'ppp pianississimo'),
    GlyphStamp('dynamicPP', terms: 'pp pianissimo'),
    GlyphStamp('dynamicPiano', terms: 'p piano'),
    GlyphStamp('dynamicMP', terms: 'mp mezzo piano'),
    GlyphStamp('dynamicMF', terms: 'mf mezzo forte'),
    GlyphStamp('dynamicForte', terms: 'f forte'),
    GlyphStamp('dynamicFF', terms: 'ff fortissimo'),
    GlyphStamp('dynamicFFF', terms: 'fff fortississimo'),
    GlyphStamp('dynamicFortePiano', terms: 'fp fortepiano'),
    GlyphStamp('dynamicSforzando1', terms: 'sf sforzando'),
    GlyphStamp('dynamicSforzato', terms: 'sfz sforzato'),
    GlyphStamp('dynamicSforzatoFF', terms: 'sffz'),
    GlyphStamp('dynamicSforzandoPiano', terms: 'sfp'),
    GlyphStamp('dynamicForzando', terms: 'fz forzando'),
    GlyphStamp('dynamicRinforzando1', terms: 'rf rinforzando'),
    GlyphStamp('dynamicRinforzando2', terms: 'rfz rinforzando'),
    GlyphStamp('dynamicNiente', terms: 'n niente'),
    GlyphStamp('dynamicCrescendoHairpin', terms: 'crescendo hairpin <'),
    GlyphStamp('dynamicDiminuendoHairpin', terms: 'diminuendo hairpin >'),
    TextStamp('cresc.', terms: 'crescendo'),
    TextStamp('dim.', terms: 'diminuendo'),
    TextStamp('decresc.', terms: 'decrescendo'),
    TextStamp('subito'),
    TextStamp('poco a poco'),
    TextStamp('molto'),
    TextStamp('sempre'),
    TextStamp('espress.', terms: 'espressivo'),
    TextStamp('dolce'),
  ]),
  StampCategory('Accidentals', [
    GlyphStamp('accidentalFlat', terms: 'flat b'),
    GlyphStamp('accidentalSharp', terms: 'sharp #'),
    GlyphStamp('accidentalNatural', terms: 'natural'),
    GlyphStamp('accidentalDoubleFlat', terms: 'double flat bb'),
    GlyphStamp('accidentalDoubleSharp', terms: 'double sharp x'),
    GlyphStamp('accidentalQuarterToneFlatStein', terms: 'quarter flat'),
    GlyphStamp('accidentalQuarterToneSharpStein', terms: 'quarter sharp'),
    GlyphStamp('accidentalParensLeft', terms: 'bracket cautionary ('),
    GlyphStamp('accidentalParensRight', terms: 'bracket cautionary )'),
  ]),
  StampCategory('Articulation', [
    GlyphStamp('articAccentAbove', terms: 'accent >'),
    GlyphStamp('articStaccatoAbove', terms: 'staccato dot'),
    GlyphStamp('articTenutoAbove', terms: 'tenuto line'),
    GlyphStamp('articMarcatoAbove', terms: 'marcato ^ hat'),
    GlyphStamp('articStaccatissimoAbove', terms: 'staccatissimo wedge'),
    GlyphStamp('articAccentStaccatoAbove', terms: 'accent staccato'),
    GlyphStamp('articTenutoStaccatoAbove', terms: 'portato louré'),
    GlyphStamp('articTenutoAccentAbove', terms: 'tenuto accent'),
    GlyphStamp('articStressAbove', terms: 'stress'),
    GlyphStamp('articUnstressAbove', terms: 'unstress'),
    GlyphStamp('fermataAbove', terms: 'fermata pause hold'),
    GlyphStamp('fermataShortAbove', terms: 'short fermata'),
    GlyphStamp('fermataLongAbove', terms: 'long fermata'),
    GlyphStamp('fermataVeryLongAbove', terms: 'very long fermata'),
    GlyphStamp('breathMarkComma', terms: 'breath comma ,'),
    GlyphStamp('breathMarkTick', terms: 'breath tick'),
    GlyphStamp('caesura', terms: 'caesura railroad tracks //'),
  ]),
  StampCategory('Ornaments', [
    GlyphStamp('ornamentTrill', terms: 'trill tr'),
    GlyphStamp('ornamentTurn', terms: 'turn gruppetto'),
    GlyphStamp('ornamentTurnInverted', terms: 'inverted turn'),
    GlyphStamp('ornamentMordent', terms: 'mordent'),
    GlyphStamp('ornamentShortTrill', terms: 'short trill pralltriller'),
    GlyphStamp('ornamentTremblement', terms: 'long trill tremblement'),
    GlyphStamp('graceNoteAcciaccaturaStemUp', terms: 'grace acciaccatura'),
    GlyphStamp('graceNoteAppoggiaturaStemUp', terms: 'grace appoggiatura'),
    GlyphStamp('tremolo1', terms: 'tremolo'),
    GlyphStamp('tremolo2', terms: 'tremolo'),
    GlyphStamp('tremolo3', terms: 'tremolo'),
    GlyphStamp('arpeggiatoUp', terms: 'arpeggio roll'),
  ]),
  StampCategory('Tempo', [
    TextStamp('rit.', terms: 'ritardando ritard'),
    TextStamp('rall.', terms: 'rallentando'),
    TextStamp('accel.', terms: 'accelerando'),
    TextStamp('a tempo'),
    TextStamp('Tempo I', terms: 'tempo primo'),
    TextStamp('rubato'),
    TextStamp('allarg.', terms: 'allargando'),
    TextStamp('string.', terms: 'stringendo'),
    TextStamp('morendo'),
    TextStamp('ten.', terms: 'tenuto'),
    TextStamp('L.V.', terms: 'let vibrate laissez vibrer'),
    GlyphStamp('metNoteQuarterUp', terms: 'crotchet quarter metronome'),
    GlyphStamp('metNoteHalfUp', terms: 'minim half metronome'),
    GlyphStamp('metNote8thUp', terms: 'quaver eighth metronome'),
  ]),
  StampCategory('Jazz', [
    GlyphStamp('brassScoop', terms: 'scoop'),
    GlyphStamp('brassLiftShort', terms: 'lift'),
    GlyphStamp('brassDoitShort', terms: 'doit'),
    GlyphStamp('brassDoitLong', terms: 'long doit'),
    GlyphStamp('brassFallLipShort', terms: 'fall'),
    GlyphStamp('brassFallLipLong', terms: 'long fall'),
    GlyphStamp('brassFallSmoothShort', terms: 'smooth fall'),
    GlyphStamp('brassPlop', terms: 'plop'),
    GlyphStamp('brassFlip', terms: 'flip'),
    GlyphStamp('brassSmear', terms: 'smear'),
    GlyphStamp('brassBend', terms: 'bend'),
    GlyphStamp('brassJazzTurn', terms: 'jazz turn'),
    GlyphStamp('brassMuteClosed', terms: 'closed mute +'),
    GlyphStamp('brassMuteOpen', terms: 'open o'),
    GlyphStamp('brassHarmonMuteClosed', terms: 'harmon mute'),
    GlyphStamp('csymMajorSeventh', terms: 'major seventh maj7 triangle'),
    GlyphStamp('csymHalfDiminished', terms: 'half diminished m7b5 ø'),
    GlyphStamp('csymDiminished', terms: 'diminished dim °'),
    GlyphStamp('csymAugmented', terms: 'augmented aug +'),
    TextStamp('swing'),
    TextStamp('solo'),
    TextStamp('soli'),
    TextStamp('tutti'),
  ]),
  StampCategory('Fingering', [
    GlyphStamp('fingering0', terms: '0 open'),
    GlyphStamp('fingering1', terms: '1'),
    GlyphStamp('fingering2', terms: '2'),
    GlyphStamp('fingering3', terms: '3'),
    GlyphStamp('fingering4', terms: '4'),
    GlyphStamp('fingering5', terms: '5'),
    GlyphStamp('fingeringTLower', terms: 'thumb t'),
    GlyphStamp('stringsDownBow', terms: 'down bow'),
    GlyphStamp('stringsUpBow', terms: 'up bow'),
    GlyphStamp('stringsHarmonic', terms: 'harmonic'),
    GlyphStamp('stringsThumbPosition', terms: 'thumb position'),
    GlyphStamp('pluckedSnapPizzicatoAbove', terms: 'snap bartok pizzicato'),
    GlyphStamp('pluckedLeftHandPizzicato', terms: 'left hand pizzicato +'),
    TextStamp('pizz.', terms: 'pizzicato'),
    TextStamp('arco'),
    TextStamp('sul pont.', terms: 'sul ponticello'),
    TextStamp('sul tasto'),
    TextStamp('con sord.', terms: 'mute con sordino'),
    TextStamp('senza sord.', terms: 'senza sordino'),
    TextStamp('div.', terms: 'divisi'),
    TextStamp('unis.', terms: 'unison'),
  ]),
  StampCategory('Signs', [
    GlyphStamp('segno', terms: 'segno sign ds'),
    GlyphStamp('coda', terms: 'coda'),
    GlyphStamp('codaSquare', terms: 'square coda'),
    GlyphStamp('repeat1Bar', terms: 'simile repeat bar'),
    GlyphStamp('repeat2Bars', terms: 'repeat two bars'),
    GlyphStamp('ottavaAlta', terms: '8va ottava octave'),
    GlyphStamp('ottavaBassaVb', terms: '8vb ottava bassa octave'),
    GlyphStamp('keyboardPedalPed', terms: 'pedal ped'),
    GlyphStamp('keyboardPedalUp', terms: 'pedal up release *'),
    GlyphStamp('keyboardPedalHalf2', terms: 'half pedal'),
    TextStamp('D.S.', terms: 'dal segno'),
    TextStamp('D.C.', terms: 'da capo'),
    TextStamp('D.S. al Coda'),
    TextStamp('D.C. al Fine'),
    TextStamp('To Coda'),
    TextStamp('Fine', terms: 'end'),
    TextStamp('simile'),
    TextStamp('loco'),
    TextStamp('V.S.', terms: 'volti subito turn page'),
  ]),
];
