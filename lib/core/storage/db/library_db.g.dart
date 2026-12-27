// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_db.dart';

// ignore_for_file: type=lint
class $ScoresTable extends Scores with TableInfo<$ScoresTable, ScoreRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScoresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _composerMeta = const VerificationMeta(
    'composer',
  );
  @override
  late final GeneratedColumn<String> composer = GeneratedColumn<String>(
    'composer',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _eraMeta = const VerificationMeta('era');
  @override
  late final GeneratedColumn<String> era = GeneratedColumn<String>(
    'era',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _pagesMeta = const VerificationMeta('pages');
  @override
  late final GeneratedColumn<int> pages = GeneratedColumn<int>(
    'pages',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _openedAtMeta = const VerificationMeta(
    'openedAt',
  );
  @override
  late final GeneratedColumn<String> openedAt = GeneratedColumn<String>(
    'opened_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<String> addedAt = GeneratedColumn<String>(
    'added_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _annotatedMeta = const VerificationMeta(
    'annotated',
  );
  @override
  late final GeneratedColumn<bool> annotated = GeneratedColumn<bool>(
    'annotated',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("annotated" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
    'rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta(
    'difficulty',
  );
  @override
  late final GeneratedColumn<int> difficulty = GeneratedColumn<int>(
    'difficulty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _keySignatureMeta = const VerificationMeta(
    'keySignature',
  );
  @override
  late final GeneratedColumn<String> keySignature = GeneratedColumn<String>(
    'key_signature',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _secondsMeta = const VerificationMeta(
    'seconds',
  );
  @override
  late final GeneratedColumn<int> seconds = GeneratedColumn<int>(
    'seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileMeta = const VerificationMeta('file');
  @override
  late final GeneratedColumn<String> file = GeneratedColumn<String>(
    'file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentMeta = const VerificationMeta('parent');
  @override
  late final GeneratedColumn<String> parent = GeneratedColumn<String>(
    'parent',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _fromPageMeta = const VerificationMeta(
    'fromPage',
  );
  @override
  late final GeneratedColumn<int> fromPage = GeneratedColumn<int>(
    'from_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _toPageMeta = const VerificationMeta('toPage');
  @override
  late final GeneratedColumn<int> toPage = GeneratedColumn<int>(
    'to_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _editedDocumentMeta = const VerificationMeta(
    'editedDocument',
  );
  @override
  late final GeneratedColumn<String> editedDocument = GeneratedColumn<String>(
    'edited_document',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editedDetailsMeta = const VerificationMeta(
    'editedDetails',
  );
  @override
  late final GeneratedColumn<String> editedDetails = GeneratedColumn<String>(
    'edited_details',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editedGroupsMeta = const VerificationMeta(
    'editedGroups',
  );
  @override
  late final GeneratedColumn<String> editedGroups = GeneratedColumn<String>(
    'edited_groups',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editedDisplayMeta = const VerificationMeta(
    'editedDisplay',
  );
  @override
  late final GeneratedColumn<String> editedDisplay = GeneratedColumn<String>(
    'edited_display',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editedMidiMeta = const VerificationMeta(
    'editedMidi',
  );
  @override
  late final GeneratedColumn<String> editedMidi = GeneratedColumn<String>(
    'edited_midi',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editedAnnotationsMeta = const VerificationMeta(
    'editedAnnotations',
  );
  @override
  late final GeneratedColumn<String> editedAnnotations =
      GeneratedColumn<String>(
        'edited_annotations',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _editedAudioMeta = const VerificationMeta(
    'editedAudio',
  );
  @override
  late final GeneratedColumn<String> editedAudio = GeneratedColumn<String>(
    'edited_audio',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trashedAtMeta = const VerificationMeta(
    'trashedAt',
  );
  @override
  late final GeneratedColumn<String> trashedAt = GeneratedColumn<String>(
    'trashed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<double> sortKey = GeneratedColumn<double>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uid,
    title,
    composer,
    era,
    pages,
    openedAt,
    addedAt,
    annotated,
    rating,
    difficulty,
    keySignature,
    seconds,
    file,
    updatedAt,
    parent,
    fromPage,
    toPage,
    editedDocument,
    editedDetails,
    editedGroups,
    editedDisplay,
    editedMidi,
    editedAnnotations,
    editedAudio,
    trashedAt,
    sortKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scores';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScoreRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('composer')) {
      context.handle(
        _composerMeta,
        composer.isAcceptableOrUnknown(data['composer']!, _composerMeta),
      );
    }
    if (data.containsKey('era')) {
      context.handle(
        _eraMeta,
        era.isAcceptableOrUnknown(data['era']!, _eraMeta),
      );
    }
    if (data.containsKey('pages')) {
      context.handle(
        _pagesMeta,
        pages.isAcceptableOrUnknown(data['pages']!, _pagesMeta),
      );
    }
    if (data.containsKey('opened_at')) {
      context.handle(
        _openedAtMeta,
        openedAt.isAcceptableOrUnknown(data['opened_at']!, _openedAtMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('annotated')) {
      context.handle(
        _annotatedMeta,
        annotated.isAcceptableOrUnknown(data['annotated']!, _annotatedMeta),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('difficulty')) {
      context.handle(
        _difficultyMeta,
        difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta),
      );
    }
    if (data.containsKey('key_signature')) {
      context.handle(
        _keySignatureMeta,
        keySignature.isAcceptableOrUnknown(
          data['key_signature']!,
          _keySignatureMeta,
        ),
      );
    }
    if (data.containsKey('seconds')) {
      context.handle(
        _secondsMeta,
        seconds.isAcceptableOrUnknown(data['seconds']!, _secondsMeta),
      );
    }
    if (data.containsKey('file')) {
      context.handle(
        _fileMeta,
        file.isAcceptableOrUnknown(data['file']!, _fileMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('parent')) {
      context.handle(
        _parentMeta,
        parent.isAcceptableOrUnknown(data['parent']!, _parentMeta),
      );
    }
    if (data.containsKey('from_page')) {
      context.handle(
        _fromPageMeta,
        fromPage.isAcceptableOrUnknown(data['from_page']!, _fromPageMeta),
      );
    }
    if (data.containsKey('to_page')) {
      context.handle(
        _toPageMeta,
        toPage.isAcceptableOrUnknown(data['to_page']!, _toPageMeta),
      );
    }
    if (data.containsKey('edited_document')) {
      context.handle(
        _editedDocumentMeta,
        editedDocument.isAcceptableOrUnknown(
          data['edited_document']!,
          _editedDocumentMeta,
        ),
      );
    }
    if (data.containsKey('edited_details')) {
      context.handle(
        _editedDetailsMeta,
        editedDetails.isAcceptableOrUnknown(
          data['edited_details']!,
          _editedDetailsMeta,
        ),
      );
    }
    if (data.containsKey('edited_groups')) {
      context.handle(
        _editedGroupsMeta,
        editedGroups.isAcceptableOrUnknown(
          data['edited_groups']!,
          _editedGroupsMeta,
        ),
      );
    }
    if (data.containsKey('edited_display')) {
      context.handle(
        _editedDisplayMeta,
        editedDisplay.isAcceptableOrUnknown(
          data['edited_display']!,
          _editedDisplayMeta,
        ),
      );
    }
    if (data.containsKey('edited_midi')) {
      context.handle(
        _editedMidiMeta,
        editedMidi.isAcceptableOrUnknown(data['edited_midi']!, _editedMidiMeta),
      );
    }
    if (data.containsKey('edited_annotations')) {
      context.handle(
        _editedAnnotationsMeta,
        editedAnnotations.isAcceptableOrUnknown(
          data['edited_annotations']!,
          _editedAnnotationsMeta,
        ),
      );
    }
    if (data.containsKey('edited_audio')) {
      context.handle(
        _editedAudioMeta,
        editedAudio.isAcceptableOrUnknown(
          data['edited_audio']!,
          _editedAudioMeta,
        ),
      );
    }
    if (data.containsKey('trashed_at')) {
      context.handle(
        _trashedAtMeta,
        trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_sortKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScoreRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScoreRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      composer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}composer'],
      )!,
      era: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}era'],
      )!,
      pages: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pages'],
      )!,
      openedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}opened_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}added_at'],
      ),
      annotated: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}annotated'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rating'],
      )!,
      difficulty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}difficulty'],
      )!,
      keySignature: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key_signature'],
      )!,
      seconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seconds'],
      ),
      file: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
      parent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent'],
      )!,
      fromPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_page'],
      )!,
      toPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_page'],
      )!,
      editedDocument: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_document'],
      ),
      editedDetails: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_details'],
      ),
      editedGroups: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_groups'],
      ),
      editedDisplay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_display'],
      ),
      editedMidi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_midi'],
      ),
      editedAnnotations: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_annotations'],
      ),
      editedAudio: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_audio'],
      ),
      trashedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trashed_at'],
      ),
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_key'],
      )!,
    );
  }

  @override
  $ScoresTable createAlias(String alias) {
    return $ScoresTable(attachedDatabase, alias);
  }
}

class ScoreRow extends DataClass implements Insertable<ScoreRow> {
  /// This device's own id ([Score.id]).
  final int id;
  final String uid;
  final String title;
  final String composer;
  final String era;
  final int pages;
  final String? openedAt;
  final String? addedAt;
  final bool annotated;
  final int rating;
  final int difficulty;
  final String keySignature;
  final int? seconds;
  final String? file;
  final String? updatedAt;
  final String parent;
  final int fromPage;
  final int toPage;

  /// When each part last changed ([ScoreSection]); null: not dated.
  final String? editedDocument;
  final String? editedDetails;
  final String? editedGroups;
  final String? editedDisplay;
  final String? editedMidi;
  final String? editedAnnotations;
  final String? editedAudio;

  /// In the Trash since then; null: in the library.
  final String? trashedAt;

  /// Its place in its list (the library's, most recently opened first, or
  /// the Trash's, newest first): ascending.
  final double sortKey;
  const ScoreRow({
    required this.id,
    required this.uid,
    required this.title,
    required this.composer,
    required this.era,
    required this.pages,
    this.openedAt,
    this.addedAt,
    required this.annotated,
    required this.rating,
    required this.difficulty,
    required this.keySignature,
    this.seconds,
    this.file,
    this.updatedAt,
    required this.parent,
    required this.fromPage,
    required this.toPage,
    this.editedDocument,
    this.editedDetails,
    this.editedGroups,
    this.editedDisplay,
    this.editedMidi,
    this.editedAnnotations,
    this.editedAudio,
    this.trashedAt,
    required this.sortKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uid'] = Variable<String>(uid);
    map['title'] = Variable<String>(title);
    map['composer'] = Variable<String>(composer);
    map['era'] = Variable<String>(era);
    map['pages'] = Variable<int>(pages);
    if (!nullToAbsent || openedAt != null) {
      map['opened_at'] = Variable<String>(openedAt);
    }
    if (!nullToAbsent || addedAt != null) {
      map['added_at'] = Variable<String>(addedAt);
    }
    map['annotated'] = Variable<bool>(annotated);
    map['rating'] = Variable<int>(rating);
    map['difficulty'] = Variable<int>(difficulty);
    map['key_signature'] = Variable<String>(keySignature);
    if (!nullToAbsent || seconds != null) {
      map['seconds'] = Variable<int>(seconds);
    }
    if (!nullToAbsent || file != null) {
      map['file'] = Variable<String>(file);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    map['parent'] = Variable<String>(parent);
    map['from_page'] = Variable<int>(fromPage);
    map['to_page'] = Variable<int>(toPage);
    if (!nullToAbsent || editedDocument != null) {
      map['edited_document'] = Variable<String>(editedDocument);
    }
    if (!nullToAbsent || editedDetails != null) {
      map['edited_details'] = Variable<String>(editedDetails);
    }
    if (!nullToAbsent || editedGroups != null) {
      map['edited_groups'] = Variable<String>(editedGroups);
    }
    if (!nullToAbsent || editedDisplay != null) {
      map['edited_display'] = Variable<String>(editedDisplay);
    }
    if (!nullToAbsent || editedMidi != null) {
      map['edited_midi'] = Variable<String>(editedMidi);
    }
    if (!nullToAbsent || editedAnnotations != null) {
      map['edited_annotations'] = Variable<String>(editedAnnotations);
    }
    if (!nullToAbsent || editedAudio != null) {
      map['edited_audio'] = Variable<String>(editedAudio);
    }
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<String>(trashedAt);
    }
    map['sort_key'] = Variable<double>(sortKey);
    return map;
  }

  ScoresCompanion toCompanion(bool nullToAbsent) {
    return ScoresCompanion(
      id: Value(id),
      uid: Value(uid),
      title: Value(title),
      composer: Value(composer),
      era: Value(era),
      pages: Value(pages),
      openedAt: openedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(openedAt),
      addedAt: addedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(addedAt),
      annotated: Value(annotated),
      rating: Value(rating),
      difficulty: Value(difficulty),
      keySignature: Value(keySignature),
      seconds: seconds == null && nullToAbsent
          ? const Value.absent()
          : Value(seconds),
      file: file == null && nullToAbsent ? const Value.absent() : Value(file),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      parent: Value(parent),
      fromPage: Value(fromPage),
      toPage: Value(toPage),
      editedDocument: editedDocument == null && nullToAbsent
          ? const Value.absent()
          : Value(editedDocument),
      editedDetails: editedDetails == null && nullToAbsent
          ? const Value.absent()
          : Value(editedDetails),
      editedGroups: editedGroups == null && nullToAbsent
          ? const Value.absent()
          : Value(editedGroups),
      editedDisplay: editedDisplay == null && nullToAbsent
          ? const Value.absent()
          : Value(editedDisplay),
      editedMidi: editedMidi == null && nullToAbsent
          ? const Value.absent()
          : Value(editedMidi),
      editedAnnotations: editedAnnotations == null && nullToAbsent
          ? const Value.absent()
          : Value(editedAnnotations),
      editedAudio: editedAudio == null && nullToAbsent
          ? const Value.absent()
          : Value(editedAudio),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      sortKey: Value(sortKey),
    );
  }

  factory ScoreRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScoreRow(
      id: serializer.fromJson<int>(json['id']),
      uid: serializer.fromJson<String>(json['uid']),
      title: serializer.fromJson<String>(json['title']),
      composer: serializer.fromJson<String>(json['composer']),
      era: serializer.fromJson<String>(json['era']),
      pages: serializer.fromJson<int>(json['pages']),
      openedAt: serializer.fromJson<String?>(json['openedAt']),
      addedAt: serializer.fromJson<String?>(json['addedAt']),
      annotated: serializer.fromJson<bool>(json['annotated']),
      rating: serializer.fromJson<int>(json['rating']),
      difficulty: serializer.fromJson<int>(json['difficulty']),
      keySignature: serializer.fromJson<String>(json['keySignature']),
      seconds: serializer.fromJson<int?>(json['seconds']),
      file: serializer.fromJson<String?>(json['file']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
      parent: serializer.fromJson<String>(json['parent']),
      fromPage: serializer.fromJson<int>(json['fromPage']),
      toPage: serializer.fromJson<int>(json['toPage']),
      editedDocument: serializer.fromJson<String?>(json['editedDocument']),
      editedDetails: serializer.fromJson<String?>(json['editedDetails']),
      editedGroups: serializer.fromJson<String?>(json['editedGroups']),
      editedDisplay: serializer.fromJson<String?>(json['editedDisplay']),
      editedMidi: serializer.fromJson<String?>(json['editedMidi']),
      editedAnnotations: serializer.fromJson<String?>(
        json['editedAnnotations'],
      ),
      editedAudio: serializer.fromJson<String?>(json['editedAudio']),
      trashedAt: serializer.fromJson<String?>(json['trashedAt']),
      sortKey: serializer.fromJson<double>(json['sortKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uid': serializer.toJson<String>(uid),
      'title': serializer.toJson<String>(title),
      'composer': serializer.toJson<String>(composer),
      'era': serializer.toJson<String>(era),
      'pages': serializer.toJson<int>(pages),
      'openedAt': serializer.toJson<String?>(openedAt),
      'addedAt': serializer.toJson<String?>(addedAt),
      'annotated': serializer.toJson<bool>(annotated),
      'rating': serializer.toJson<int>(rating),
      'difficulty': serializer.toJson<int>(difficulty),
      'keySignature': serializer.toJson<String>(keySignature),
      'seconds': serializer.toJson<int?>(seconds),
      'file': serializer.toJson<String?>(file),
      'updatedAt': serializer.toJson<String?>(updatedAt),
      'parent': serializer.toJson<String>(parent),
      'fromPage': serializer.toJson<int>(fromPage),
      'toPage': serializer.toJson<int>(toPage),
      'editedDocument': serializer.toJson<String?>(editedDocument),
      'editedDetails': serializer.toJson<String?>(editedDetails),
      'editedGroups': serializer.toJson<String?>(editedGroups),
      'editedDisplay': serializer.toJson<String?>(editedDisplay),
      'editedMidi': serializer.toJson<String?>(editedMidi),
      'editedAnnotations': serializer.toJson<String?>(editedAnnotations),
      'editedAudio': serializer.toJson<String?>(editedAudio),
      'trashedAt': serializer.toJson<String?>(trashedAt),
      'sortKey': serializer.toJson<double>(sortKey),
    };
  }

  ScoreRow copyWith({
    int? id,
    String? uid,
    String? title,
    String? composer,
    String? era,
    int? pages,
    Value<String?> openedAt = const Value.absent(),
    Value<String?> addedAt = const Value.absent(),
    bool? annotated,
    int? rating,
    int? difficulty,
    String? keySignature,
    Value<int?> seconds = const Value.absent(),
    Value<String?> file = const Value.absent(),
    Value<String?> updatedAt = const Value.absent(),
    String? parent,
    int? fromPage,
    int? toPage,
    Value<String?> editedDocument = const Value.absent(),
    Value<String?> editedDetails = const Value.absent(),
    Value<String?> editedGroups = const Value.absent(),
    Value<String?> editedDisplay = const Value.absent(),
    Value<String?> editedMidi = const Value.absent(),
    Value<String?> editedAnnotations = const Value.absent(),
    Value<String?> editedAudio = const Value.absent(),
    Value<String?> trashedAt = const Value.absent(),
    double? sortKey,
  }) => ScoreRow(
    id: id ?? this.id,
    uid: uid ?? this.uid,
    title: title ?? this.title,
    composer: composer ?? this.composer,
    era: era ?? this.era,
    pages: pages ?? this.pages,
    openedAt: openedAt.present ? openedAt.value : this.openedAt,
    addedAt: addedAt.present ? addedAt.value : this.addedAt,
    annotated: annotated ?? this.annotated,
    rating: rating ?? this.rating,
    difficulty: difficulty ?? this.difficulty,
    keySignature: keySignature ?? this.keySignature,
    seconds: seconds.present ? seconds.value : this.seconds,
    file: file.present ? file.value : this.file,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    parent: parent ?? this.parent,
    fromPage: fromPage ?? this.fromPage,
    toPage: toPage ?? this.toPage,
    editedDocument: editedDocument.present
        ? editedDocument.value
        : this.editedDocument,
    editedDetails: editedDetails.present
        ? editedDetails.value
        : this.editedDetails,
    editedGroups: editedGroups.present ? editedGroups.value : this.editedGroups,
    editedDisplay: editedDisplay.present
        ? editedDisplay.value
        : this.editedDisplay,
    editedMidi: editedMidi.present ? editedMidi.value : this.editedMidi,
    editedAnnotations: editedAnnotations.present
        ? editedAnnotations.value
        : this.editedAnnotations,
    editedAudio: editedAudio.present ? editedAudio.value : this.editedAudio,
    trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
    sortKey: sortKey ?? this.sortKey,
  );
  ScoreRow copyWithCompanion(ScoresCompanion data) {
    return ScoreRow(
      id: data.id.present ? data.id.value : this.id,
      uid: data.uid.present ? data.uid.value : this.uid,
      title: data.title.present ? data.title.value : this.title,
      composer: data.composer.present ? data.composer.value : this.composer,
      era: data.era.present ? data.era.value : this.era,
      pages: data.pages.present ? data.pages.value : this.pages,
      openedAt: data.openedAt.present ? data.openedAt.value : this.openedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      annotated: data.annotated.present ? data.annotated.value : this.annotated,
      rating: data.rating.present ? data.rating.value : this.rating,
      difficulty: data.difficulty.present
          ? data.difficulty.value
          : this.difficulty,
      keySignature: data.keySignature.present
          ? data.keySignature.value
          : this.keySignature,
      seconds: data.seconds.present ? data.seconds.value : this.seconds,
      file: data.file.present ? data.file.value : this.file,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      parent: data.parent.present ? data.parent.value : this.parent,
      fromPage: data.fromPage.present ? data.fromPage.value : this.fromPage,
      toPage: data.toPage.present ? data.toPage.value : this.toPage,
      editedDocument: data.editedDocument.present
          ? data.editedDocument.value
          : this.editedDocument,
      editedDetails: data.editedDetails.present
          ? data.editedDetails.value
          : this.editedDetails,
      editedGroups: data.editedGroups.present
          ? data.editedGroups.value
          : this.editedGroups,
      editedDisplay: data.editedDisplay.present
          ? data.editedDisplay.value
          : this.editedDisplay,
      editedMidi: data.editedMidi.present
          ? data.editedMidi.value
          : this.editedMidi,
      editedAnnotations: data.editedAnnotations.present
          ? data.editedAnnotations.value
          : this.editedAnnotations,
      editedAudio: data.editedAudio.present
          ? data.editedAudio.value
          : this.editedAudio,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScoreRow(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('title: $title, ')
          ..write('composer: $composer, ')
          ..write('era: $era, ')
          ..write('pages: $pages, ')
          ..write('openedAt: $openedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('annotated: $annotated, ')
          ..write('rating: $rating, ')
          ..write('difficulty: $difficulty, ')
          ..write('keySignature: $keySignature, ')
          ..write('seconds: $seconds, ')
          ..write('file: $file, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('parent: $parent, ')
          ..write('fromPage: $fromPage, ')
          ..write('toPage: $toPage, ')
          ..write('editedDocument: $editedDocument, ')
          ..write('editedDetails: $editedDetails, ')
          ..write('editedGroups: $editedGroups, ')
          ..write('editedDisplay: $editedDisplay, ')
          ..write('editedMidi: $editedMidi, ')
          ..write('editedAnnotations: $editedAnnotations, ')
          ..write('editedAudio: $editedAudio, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('sortKey: $sortKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    uid,
    title,
    composer,
    era,
    pages,
    openedAt,
    addedAt,
    annotated,
    rating,
    difficulty,
    keySignature,
    seconds,
    file,
    updatedAt,
    parent,
    fromPage,
    toPage,
    editedDocument,
    editedDetails,
    editedGroups,
    editedDisplay,
    editedMidi,
    editedAnnotations,
    editedAudio,
    trashedAt,
    sortKey,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScoreRow &&
          other.id == this.id &&
          other.uid == this.uid &&
          other.title == this.title &&
          other.composer == this.composer &&
          other.era == this.era &&
          other.pages == this.pages &&
          other.openedAt == this.openedAt &&
          other.addedAt == this.addedAt &&
          other.annotated == this.annotated &&
          other.rating == this.rating &&
          other.difficulty == this.difficulty &&
          other.keySignature == this.keySignature &&
          other.seconds == this.seconds &&
          other.file == this.file &&
          other.updatedAt == this.updatedAt &&
          other.parent == this.parent &&
          other.fromPage == this.fromPage &&
          other.toPage == this.toPage &&
          other.editedDocument == this.editedDocument &&
          other.editedDetails == this.editedDetails &&
          other.editedGroups == this.editedGroups &&
          other.editedDisplay == this.editedDisplay &&
          other.editedMidi == this.editedMidi &&
          other.editedAnnotations == this.editedAnnotations &&
          other.editedAudio == this.editedAudio &&
          other.trashedAt == this.trashedAt &&
          other.sortKey == this.sortKey);
}

class ScoresCompanion extends UpdateCompanion<ScoreRow> {
  final Value<int> id;
  final Value<String> uid;
  final Value<String> title;
  final Value<String> composer;
  final Value<String> era;
  final Value<int> pages;
  final Value<String?> openedAt;
  final Value<String?> addedAt;
  final Value<bool> annotated;
  final Value<int> rating;
  final Value<int> difficulty;
  final Value<String> keySignature;
  final Value<int?> seconds;
  final Value<String?> file;
  final Value<String?> updatedAt;
  final Value<String> parent;
  final Value<int> fromPage;
  final Value<int> toPage;
  final Value<String?> editedDocument;
  final Value<String?> editedDetails;
  final Value<String?> editedGroups;
  final Value<String?> editedDisplay;
  final Value<String?> editedMidi;
  final Value<String?> editedAnnotations;
  final Value<String?> editedAudio;
  final Value<String?> trashedAt;
  final Value<double> sortKey;
  const ScoresCompanion({
    this.id = const Value.absent(),
    this.uid = const Value.absent(),
    this.title = const Value.absent(),
    this.composer = const Value.absent(),
    this.era = const Value.absent(),
    this.pages = const Value.absent(),
    this.openedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.annotated = const Value.absent(),
    this.rating = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.keySignature = const Value.absent(),
    this.seconds = const Value.absent(),
    this.file = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.parent = const Value.absent(),
    this.fromPage = const Value.absent(),
    this.toPage = const Value.absent(),
    this.editedDocument = const Value.absent(),
    this.editedDetails = const Value.absent(),
    this.editedGroups = const Value.absent(),
    this.editedDisplay = const Value.absent(),
    this.editedMidi = const Value.absent(),
    this.editedAnnotations = const Value.absent(),
    this.editedAudio = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.sortKey = const Value.absent(),
  });
  ScoresCompanion.insert({
    this.id = const Value.absent(),
    required String uid,
    required String title,
    this.composer = const Value.absent(),
    this.era = const Value.absent(),
    this.pages = const Value.absent(),
    this.openedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.annotated = const Value.absent(),
    this.rating = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.keySignature = const Value.absent(),
    this.seconds = const Value.absent(),
    this.file = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.parent = const Value.absent(),
    this.fromPage = const Value.absent(),
    this.toPage = const Value.absent(),
    this.editedDocument = const Value.absent(),
    this.editedDetails = const Value.absent(),
    this.editedGroups = const Value.absent(),
    this.editedDisplay = const Value.absent(),
    this.editedMidi = const Value.absent(),
    this.editedAnnotations = const Value.absent(),
    this.editedAudio = const Value.absent(),
    this.trashedAt = const Value.absent(),
    required double sortKey,
  }) : uid = Value(uid),
       title = Value(title),
       sortKey = Value(sortKey);
  static Insertable<ScoreRow> custom({
    Expression<int>? id,
    Expression<String>? uid,
    Expression<String>? title,
    Expression<String>? composer,
    Expression<String>? era,
    Expression<int>? pages,
    Expression<String>? openedAt,
    Expression<String>? addedAt,
    Expression<bool>? annotated,
    Expression<int>? rating,
    Expression<int>? difficulty,
    Expression<String>? keySignature,
    Expression<int>? seconds,
    Expression<String>? file,
    Expression<String>? updatedAt,
    Expression<String>? parent,
    Expression<int>? fromPage,
    Expression<int>? toPage,
    Expression<String>? editedDocument,
    Expression<String>? editedDetails,
    Expression<String>? editedGroups,
    Expression<String>? editedDisplay,
    Expression<String>? editedMidi,
    Expression<String>? editedAnnotations,
    Expression<String>? editedAudio,
    Expression<String>? trashedAt,
    Expression<double>? sortKey,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uid != null) 'uid': uid,
      if (title != null) 'title': title,
      if (composer != null) 'composer': composer,
      if (era != null) 'era': era,
      if (pages != null) 'pages': pages,
      if (openedAt != null) 'opened_at': openedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (annotated != null) 'annotated': annotated,
      if (rating != null) 'rating': rating,
      if (difficulty != null) 'difficulty': difficulty,
      if (keySignature != null) 'key_signature': keySignature,
      if (seconds != null) 'seconds': seconds,
      if (file != null) 'file': file,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (parent != null) 'parent': parent,
      if (fromPage != null) 'from_page': fromPage,
      if (toPage != null) 'to_page': toPage,
      if (editedDocument != null) 'edited_document': editedDocument,
      if (editedDetails != null) 'edited_details': editedDetails,
      if (editedGroups != null) 'edited_groups': editedGroups,
      if (editedDisplay != null) 'edited_display': editedDisplay,
      if (editedMidi != null) 'edited_midi': editedMidi,
      if (editedAnnotations != null) 'edited_annotations': editedAnnotations,
      if (editedAudio != null) 'edited_audio': editedAudio,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (sortKey != null) 'sort_key': sortKey,
    });
  }

  ScoresCompanion copyWith({
    Value<int>? id,
    Value<String>? uid,
    Value<String>? title,
    Value<String>? composer,
    Value<String>? era,
    Value<int>? pages,
    Value<String?>? openedAt,
    Value<String?>? addedAt,
    Value<bool>? annotated,
    Value<int>? rating,
    Value<int>? difficulty,
    Value<String>? keySignature,
    Value<int?>? seconds,
    Value<String?>? file,
    Value<String?>? updatedAt,
    Value<String>? parent,
    Value<int>? fromPage,
    Value<int>? toPage,
    Value<String?>? editedDocument,
    Value<String?>? editedDetails,
    Value<String?>? editedGroups,
    Value<String?>? editedDisplay,
    Value<String?>? editedMidi,
    Value<String?>? editedAnnotations,
    Value<String?>? editedAudio,
    Value<String?>? trashedAt,
    Value<double>? sortKey,
  }) {
    return ScoresCompanion(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      title: title ?? this.title,
      composer: composer ?? this.composer,
      era: era ?? this.era,
      pages: pages ?? this.pages,
      openedAt: openedAt ?? this.openedAt,
      addedAt: addedAt ?? this.addedAt,
      annotated: annotated ?? this.annotated,
      rating: rating ?? this.rating,
      difficulty: difficulty ?? this.difficulty,
      keySignature: keySignature ?? this.keySignature,
      seconds: seconds ?? this.seconds,
      file: file ?? this.file,
      updatedAt: updatedAt ?? this.updatedAt,
      parent: parent ?? this.parent,
      fromPage: fromPage ?? this.fromPage,
      toPage: toPage ?? this.toPage,
      editedDocument: editedDocument ?? this.editedDocument,
      editedDetails: editedDetails ?? this.editedDetails,
      editedGroups: editedGroups ?? this.editedGroups,
      editedDisplay: editedDisplay ?? this.editedDisplay,
      editedMidi: editedMidi ?? this.editedMidi,
      editedAnnotations: editedAnnotations ?? this.editedAnnotations,
      editedAudio: editedAudio ?? this.editedAudio,
      trashedAt: trashedAt ?? this.trashedAt,
      sortKey: sortKey ?? this.sortKey,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (composer.present) {
      map['composer'] = Variable<String>(composer.value);
    }
    if (era.present) {
      map['era'] = Variable<String>(era.value);
    }
    if (pages.present) {
      map['pages'] = Variable<int>(pages.value);
    }
    if (openedAt.present) {
      map['opened_at'] = Variable<String>(openedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<String>(addedAt.value);
    }
    if (annotated.present) {
      map['annotated'] = Variable<bool>(annotated.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<int>(difficulty.value);
    }
    if (keySignature.present) {
      map['key_signature'] = Variable<String>(keySignature.value);
    }
    if (seconds.present) {
      map['seconds'] = Variable<int>(seconds.value);
    }
    if (file.present) {
      map['file'] = Variable<String>(file.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (parent.present) {
      map['parent'] = Variable<String>(parent.value);
    }
    if (fromPage.present) {
      map['from_page'] = Variable<int>(fromPage.value);
    }
    if (toPage.present) {
      map['to_page'] = Variable<int>(toPage.value);
    }
    if (editedDocument.present) {
      map['edited_document'] = Variable<String>(editedDocument.value);
    }
    if (editedDetails.present) {
      map['edited_details'] = Variable<String>(editedDetails.value);
    }
    if (editedGroups.present) {
      map['edited_groups'] = Variable<String>(editedGroups.value);
    }
    if (editedDisplay.present) {
      map['edited_display'] = Variable<String>(editedDisplay.value);
    }
    if (editedMidi.present) {
      map['edited_midi'] = Variable<String>(editedMidi.value);
    }
    if (editedAnnotations.present) {
      map['edited_annotations'] = Variable<String>(editedAnnotations.value);
    }
    if (editedAudio.present) {
      map['edited_audio'] = Variable<String>(editedAudio.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<String>(trashedAt.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<double>(sortKey.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScoresCompanion(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('title: $title, ')
          ..write('composer: $composer, ')
          ..write('era: $era, ')
          ..write('pages: $pages, ')
          ..write('openedAt: $openedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('annotated: $annotated, ')
          ..write('rating: $rating, ')
          ..write('difficulty: $difficulty, ')
          ..write('keySignature: $keySignature, ')
          ..write('seconds: $seconds, ')
          ..write('file: $file, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('parent: $parent, ')
          ..write('fromPage: $fromPage, ')
          ..write('toPage: $toPage, ')
          ..write('editedDocument: $editedDocument, ')
          ..write('editedDetails: $editedDetails, ')
          ..write('editedGroups: $editedGroups, ')
          ..write('editedDisplay: $editedDisplay, ')
          ..write('editedMidi: $editedMidi, ')
          ..write('editedAnnotations: $editedAnnotations, ')
          ..write('editedAudio: $editedAudio, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('sortKey: $sortKey')
          ..write(')'))
        .toString();
  }
}

class $ScoreLibrariesTable extends ScoreLibraries
    with TableInfo<$ScoreLibrariesTable, ScoreLibraryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScoreLibrariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scoreIdMeta = const VerificationMeta(
    'scoreId',
  );
  @override
  late final GeneratedColumn<int> scoreId = GeneratedColumn<int>(
    'score_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES scores (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _libraryUidMeta = const VerificationMeta(
    'libraryUid',
  );
  @override
  late final GeneratedColumn<String> libraryUid = GeneratedColumn<String>(
    'library_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [scoreId, libraryUid, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'score_libraries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScoreLibraryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('score_id')) {
      context.handle(
        _scoreIdMeta,
        scoreId.isAcceptableOrUnknown(data['score_id']!, _scoreIdMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreIdMeta);
    }
    if (data.containsKey('library_uid')) {
      context.handle(
        _libraryUidMeta,
        libraryUid.isAcceptableOrUnknown(data['library_uid']!, _libraryUidMeta),
      );
    } else if (isInserting) {
      context.missing(_libraryUidMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scoreId, libraryUid};
  @override
  ScoreLibraryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScoreLibraryRow(
      scoreId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score_id'],
      )!,
      libraryUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}library_uid'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $ScoreLibrariesTable createAlias(String alias) {
    return $ScoreLibrariesTable(attachedDatabase, alias);
  }
}

class ScoreLibraryRow extends DataClass implements Insertable<ScoreLibraryRow> {
  final int scoreId;
  final String libraryUid;
  final int position;
  const ScoreLibraryRow({
    required this.scoreId,
    required this.libraryUid,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['score_id'] = Variable<int>(scoreId);
    map['library_uid'] = Variable<String>(libraryUid);
    map['position'] = Variable<int>(position);
    return map;
  }

  ScoreLibrariesCompanion toCompanion(bool nullToAbsent) {
    return ScoreLibrariesCompanion(
      scoreId: Value(scoreId),
      libraryUid: Value(libraryUid),
      position: Value(position),
    );
  }

  factory ScoreLibraryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScoreLibraryRow(
      scoreId: serializer.fromJson<int>(json['scoreId']),
      libraryUid: serializer.fromJson<String>(json['libraryUid']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scoreId': serializer.toJson<int>(scoreId),
      'libraryUid': serializer.toJson<String>(libraryUid),
      'position': serializer.toJson<int>(position),
    };
  }

  ScoreLibraryRow copyWith({int? scoreId, String? libraryUid, int? position}) =>
      ScoreLibraryRow(
        scoreId: scoreId ?? this.scoreId,
        libraryUid: libraryUid ?? this.libraryUid,
        position: position ?? this.position,
      );
  ScoreLibraryRow copyWithCompanion(ScoreLibrariesCompanion data) {
    return ScoreLibraryRow(
      scoreId: data.scoreId.present ? data.scoreId.value : this.scoreId,
      libraryUid: data.libraryUid.present
          ? data.libraryUid.value
          : this.libraryUid,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScoreLibraryRow(')
          ..write('scoreId: $scoreId, ')
          ..write('libraryUid: $libraryUid, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scoreId, libraryUid, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScoreLibraryRow &&
          other.scoreId == this.scoreId &&
          other.libraryUid == this.libraryUid &&
          other.position == this.position);
}

class ScoreLibrariesCompanion extends UpdateCompanion<ScoreLibraryRow> {
  final Value<int> scoreId;
  final Value<String> libraryUid;
  final Value<int> position;
  final Value<int> rowid;
  const ScoreLibrariesCompanion({
    this.scoreId = const Value.absent(),
    this.libraryUid = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScoreLibrariesCompanion.insert({
    required int scoreId,
    required String libraryUid,
    required int position,
    this.rowid = const Value.absent(),
  }) : scoreId = Value(scoreId),
       libraryUid = Value(libraryUid),
       position = Value(position);
  static Insertable<ScoreLibraryRow> custom({
    Expression<int>? scoreId,
    Expression<String>? libraryUid,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scoreId != null) 'score_id': scoreId,
      if (libraryUid != null) 'library_uid': libraryUid,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScoreLibrariesCompanion copyWith({
    Value<int>? scoreId,
    Value<String>? libraryUid,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return ScoreLibrariesCompanion(
      scoreId: scoreId ?? this.scoreId,
      libraryUid: libraryUid ?? this.libraryUid,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scoreId.present) {
      map['score_id'] = Variable<int>(scoreId.value);
    }
    if (libraryUid.present) {
      map['library_uid'] = Variable<String>(libraryUid.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScoreLibrariesCompanion(')
          ..write('scoreId: $scoreId, ')
          ..write('libraryUid: $libraryUid, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MusicLibrariesTable extends MusicLibraries
    with TableInfo<$MusicLibrariesTable, MusicLibraryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MusicLibrariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foldersMeta = const VerificationMeta(
    'folders',
  );
  @override
  late final GeneratedColumn<String> folders = GeneratedColumn<String>(
    'folders',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    uid,
    name,
    updatedAt,
    position,
    folders,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'music_libraries';
  @override
  VerificationContext validateIntegrity(
    Insertable<MusicLibraryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('folders')) {
      context.handle(
        _foldersMeta,
        folders.isAcceptableOrUnknown(data['folders']!, _foldersMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {uid};
  @override
  MusicLibraryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MusicLibraryRow(
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      folders: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folders'],
      )!,
    );
  }

  @override
  $MusicLibrariesTable createAlias(String alias) {
    return $MusicLibrariesTable(attachedDatabase, alias);
  }
}

class MusicLibraryRow extends DataClass implements Insertable<MusicLibraryRow> {
  final String uid;
  final String name;
  final String? updatedAt;
  final int position;

  /// Its setlist folders and their order ([SetlistFolders]), as JSON.
  final String folders;
  const MusicLibraryRow({
    required this.uid,
    required this.name,
    this.updatedAt,
    required this.position,
    required this.folders,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['uid'] = Variable<String>(uid);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    map['position'] = Variable<int>(position);
    map['folders'] = Variable<String>(folders);
    return map;
  }

  MusicLibrariesCompanion toCompanion(bool nullToAbsent) {
    return MusicLibrariesCompanion(
      uid: Value(uid),
      name: Value(name),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      position: Value(position),
      folders: Value(folders),
    );
  }

  factory MusicLibraryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MusicLibraryRow(
      uid: serializer.fromJson<String>(json['uid']),
      name: serializer.fromJson<String>(json['name']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
      position: serializer.fromJson<int>(json['position']),
      folders: serializer.fromJson<String>(json['folders']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'uid': serializer.toJson<String>(uid),
      'name': serializer.toJson<String>(name),
      'updatedAt': serializer.toJson<String?>(updatedAt),
      'position': serializer.toJson<int>(position),
      'folders': serializer.toJson<String>(folders),
    };
  }

  MusicLibraryRow copyWith({
    String? uid,
    String? name,
    Value<String?> updatedAt = const Value.absent(),
    int? position,
    String? folders,
  }) => MusicLibraryRow(
    uid: uid ?? this.uid,
    name: name ?? this.name,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    position: position ?? this.position,
    folders: folders ?? this.folders,
  );
  MusicLibraryRow copyWithCompanion(MusicLibrariesCompanion data) {
    return MusicLibraryRow(
      uid: data.uid.present ? data.uid.value : this.uid,
      name: data.name.present ? data.name.value : this.name,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      position: data.position.present ? data.position.value : this.position,
      folders: data.folders.present ? data.folders.value : this.folders,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MusicLibraryRow(')
          ..write('uid: $uid, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('position: $position, ')
          ..write('folders: $folders')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(uid, name, updatedAt, position, folders);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MusicLibraryRow &&
          other.uid == this.uid &&
          other.name == this.name &&
          other.updatedAt == this.updatedAt &&
          other.position == this.position &&
          other.folders == this.folders);
}

class MusicLibrariesCompanion extends UpdateCompanion<MusicLibraryRow> {
  final Value<String> uid;
  final Value<String> name;
  final Value<String?> updatedAt;
  final Value<int> position;
  final Value<String> folders;
  final Value<int> rowid;
  const MusicLibrariesCompanion({
    this.uid = const Value.absent(),
    this.name = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.position = const Value.absent(),
    this.folders = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MusicLibrariesCompanion.insert({
    required String uid,
    required String name,
    this.updatedAt = const Value.absent(),
    required int position,
    this.folders = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : uid = Value(uid),
       name = Value(name),
       position = Value(position);
  static Insertable<MusicLibraryRow> custom({
    Expression<String>? uid,
    Expression<String>? name,
    Expression<String>? updatedAt,
    Expression<int>? position,
    Expression<String>? folders,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (uid != null) 'uid': uid,
      if (name != null) 'name': name,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (position != null) 'position': position,
      if (folders != null) 'folders': folders,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MusicLibrariesCompanion copyWith({
    Value<String>? uid,
    Value<String>? name,
    Value<String?>? updatedAt,
    Value<int>? position,
    Value<String>? folders,
    Value<int>? rowid,
  }) {
    return MusicLibrariesCompanion(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
      position: position ?? this.position,
      folders: folders ?? this.folders,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (folders.present) {
      map['folders'] = Variable<String>(folders.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MusicLibrariesCompanion(')
          ..write('uid: $uid, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('position: $position, ')
          ..write('folders: $folders, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, CategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _libraryUidMeta = const VerificationMeta(
    'libraryUid',
  );
  @override
  late final GeneratedColumn<String> libraryUid = GeneratedColumn<String>(
    'library_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _singleMeta = const VerificationMeta('single');
  @override
  late final GeneratedColumn<bool> single = GeneratedColumn<bool>(
    'single',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("single" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    uid,
    libraryUid,
    name,
    color,
    single,
    position,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('library_uid')) {
      context.handle(
        _libraryUidMeta,
        libraryUid.isAcceptableOrUnknown(data['library_uid']!, _libraryUidMeta),
      );
    } else if (isInserting) {
      context.missing(_libraryUidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('single')) {
      context.handle(
        _singleMeta,
        single.isAcceptableOrUnknown(data['single']!, _singleMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {uid};
  @override
  CategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRow(
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      libraryUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}library_uid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      )!,
      single: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}single'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class CategoryRow extends DataClass implements Insertable<CategoryRow> {
  final String uid;

  /// '' for [tagsCategory].
  final String libraryUid;
  final String name;
  final int color;
  final bool single;
  final int position;
  const CategoryRow({
    required this.uid,
    required this.libraryUid,
    required this.name,
    required this.color,
    required this.single,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['uid'] = Variable<String>(uid);
    map['library_uid'] = Variable<String>(libraryUid);
    map['name'] = Variable<String>(name);
    map['color'] = Variable<int>(color);
    map['single'] = Variable<bool>(single);
    map['position'] = Variable<int>(position);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      uid: Value(uid),
      libraryUid: Value(libraryUid),
      name: Value(name),
      color: Value(color),
      single: Value(single),
      position: Value(position),
    );
  }

  factory CategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRow(
      uid: serializer.fromJson<String>(json['uid']),
      libraryUid: serializer.fromJson<String>(json['libraryUid']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int>(json['color']),
      single: serializer.fromJson<bool>(json['single']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'uid': serializer.toJson<String>(uid),
      'libraryUid': serializer.toJson<String>(libraryUid),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int>(color),
      'single': serializer.toJson<bool>(single),
      'position': serializer.toJson<int>(position),
    };
  }

  CategoryRow copyWith({
    String? uid,
    String? libraryUid,
    String? name,
    int? color,
    bool? single,
    int? position,
  }) => CategoryRow(
    uid: uid ?? this.uid,
    libraryUid: libraryUid ?? this.libraryUid,
    name: name ?? this.name,
    color: color ?? this.color,
    single: single ?? this.single,
    position: position ?? this.position,
  );
  CategoryRow copyWithCompanion(CategoriesCompanion data) {
    return CategoryRow(
      uid: data.uid.present ? data.uid.value : this.uid,
      libraryUid: data.libraryUid.present
          ? data.libraryUid.value
          : this.libraryUid,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      single: data.single.present ? data.single.value : this.single,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRow(')
          ..write('uid: $uid, ')
          ..write('libraryUid: $libraryUid, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('single: $single, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(uid, libraryUid, name, color, single, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRow &&
          other.uid == this.uid &&
          other.libraryUid == this.libraryUid &&
          other.name == this.name &&
          other.color == this.color &&
          other.single == this.single &&
          other.position == this.position);
}

class CategoriesCompanion extends UpdateCompanion<CategoryRow> {
  final Value<String> uid;
  final Value<String> libraryUid;
  final Value<String> name;
  final Value<int> color;
  final Value<bool> single;
  final Value<int> position;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.uid = const Value.absent(),
    this.libraryUid = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.single = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String uid,
    required String libraryUid,
    required String name,
    this.color = const Value.absent(),
    this.single = const Value.absent(),
    required int position,
    this.rowid = const Value.absent(),
  }) : uid = Value(uid),
       libraryUid = Value(libraryUid),
       name = Value(name),
       position = Value(position);
  static Insertable<CategoryRow> custom({
    Expression<String>? uid,
    Expression<String>? libraryUid,
    Expression<String>? name,
    Expression<int>? color,
    Expression<bool>? single,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (uid != null) 'uid': uid,
      if (libraryUid != null) 'library_uid': libraryUid,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (single != null) 'single': single,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? uid,
    Value<String>? libraryUid,
    Value<String>? name,
    Value<int>? color,
    Value<bool>? single,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      uid: uid ?? this.uid,
      libraryUid: libraryUid ?? this.libraryUid,
      name: name ?? this.name,
      color: color ?? this.color,
      single: single ?? this.single,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (libraryUid.present) {
      map['library_uid'] = Variable<String>(libraryUid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (single.present) {
      map['single'] = Variable<bool>(single.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('uid: $uid, ')
          ..write('libraryUid: $libraryUid, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('single: $single, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryValuesTable extends CategoryValues
    with TableInfo<$CategoryValuesTable, CategoryValueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _categoryUidMeta = const VerificationMeta(
    'categoryUid',
  );
  @override
  late final GeneratedColumn<String> categoryUid = GeneratedColumn<String>(
    'category_uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uid,
    categoryUid,
    name,
    nameKey,
    position,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryValueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('category_uid')) {
      context.handle(
        _categoryUidMeta,
        categoryUid.isAcceptableOrUnknown(
          data['category_uid']!,
          _categoryUidMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoryUidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_nameKeyMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {categoryUid, nameKey},
  ];
  @override
  CategoryValueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryValueRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      categoryUid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_uid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      ),
    );
  }

  @override
  $CategoryValuesTable createAlias(String alias) {
    return $CategoryValuesTable(attachedDatabase, alias);
  }
}

class CategoryValueRow extends DataClass
    implements Insertable<CategoryValueRow> {
  final int id;

  /// Permanent id, the same on every synced device.
  final String uid;
  final String categoryUid;

  /// As typed ("Piano").
  final String name;

  /// [name] folded (`foldValue`): "piano".
  final String nameKey;

  /// Its place in the category's list (Filters, Metadata); null: used by
  /// scores but not listed (every tag).
  final int? position;
  const CategoryValueRow({
    required this.id,
    required this.uid,
    required this.categoryUid,
    required this.name,
    required this.nameKey,
    this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['uid'] = Variable<String>(uid);
    map['category_uid'] = Variable<String>(categoryUid);
    map['name'] = Variable<String>(name);
    map['name_key'] = Variable<String>(nameKey);
    if (!nullToAbsent || position != null) {
      map['position'] = Variable<int>(position);
    }
    return map;
  }

  CategoryValuesCompanion toCompanion(bool nullToAbsent) {
    return CategoryValuesCompanion(
      id: Value(id),
      uid: Value(uid),
      categoryUid: Value(categoryUid),
      name: Value(name),
      nameKey: Value(nameKey),
      position: position == null && nullToAbsent
          ? const Value.absent()
          : Value(position),
    );
  }

  factory CategoryValueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryValueRow(
      id: serializer.fromJson<int>(json['id']),
      uid: serializer.fromJson<String>(json['uid']),
      categoryUid: serializer.fromJson<String>(json['categoryUid']),
      name: serializer.fromJson<String>(json['name']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
      position: serializer.fromJson<int?>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uid': serializer.toJson<String>(uid),
      'categoryUid': serializer.toJson<String>(categoryUid),
      'name': serializer.toJson<String>(name),
      'nameKey': serializer.toJson<String>(nameKey),
      'position': serializer.toJson<int?>(position),
    };
  }

  CategoryValueRow copyWith({
    int? id,
    String? uid,
    String? categoryUid,
    String? name,
    String? nameKey,
    Value<int?> position = const Value.absent(),
  }) => CategoryValueRow(
    id: id ?? this.id,
    uid: uid ?? this.uid,
    categoryUid: categoryUid ?? this.categoryUid,
    name: name ?? this.name,
    nameKey: nameKey ?? this.nameKey,
    position: position.present ? position.value : this.position,
  );
  CategoryValueRow copyWithCompanion(CategoryValuesCompanion data) {
    return CategoryValueRow(
      id: data.id.present ? data.id.value : this.id,
      uid: data.uid.present ? data.uid.value : this.uid,
      categoryUid: data.categoryUid.present
          ? data.categoryUid.value
          : this.categoryUid,
      name: data.name.present ? data.name.value : this.name,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryValueRow(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('categoryUid: $categoryUid, ')
          ..write('name: $name, ')
          ..write('nameKey: $nameKey, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, uid, categoryUid, name, nameKey, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryValueRow &&
          other.id == this.id &&
          other.uid == this.uid &&
          other.categoryUid == this.categoryUid &&
          other.name == this.name &&
          other.nameKey == this.nameKey &&
          other.position == this.position);
}

class CategoryValuesCompanion extends UpdateCompanion<CategoryValueRow> {
  final Value<int> id;
  final Value<String> uid;
  final Value<String> categoryUid;
  final Value<String> name;
  final Value<String> nameKey;
  final Value<int?> position;
  const CategoryValuesCompanion({
    this.id = const Value.absent(),
    this.uid = const Value.absent(),
    this.categoryUid = const Value.absent(),
    this.name = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.position = const Value.absent(),
  });
  CategoryValuesCompanion.insert({
    this.id = const Value.absent(),
    required String uid,
    required String categoryUid,
    required String name,
    required String nameKey,
    this.position = const Value.absent(),
  }) : uid = Value(uid),
       categoryUid = Value(categoryUid),
       name = Value(name),
       nameKey = Value(nameKey);
  static Insertable<CategoryValueRow> custom({
    Expression<int>? id,
    Expression<String>? uid,
    Expression<String>? categoryUid,
    Expression<String>? name,
    Expression<String>? nameKey,
    Expression<int>? position,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uid != null) 'uid': uid,
      if (categoryUid != null) 'category_uid': categoryUid,
      if (name != null) 'name': name,
      if (nameKey != null) 'name_key': nameKey,
      if (position != null) 'position': position,
    });
  }

  CategoryValuesCompanion copyWith({
    Value<int>? id,
    Value<String>? uid,
    Value<String>? categoryUid,
    Value<String>? name,
    Value<String>? nameKey,
    Value<int?>? position,
  }) {
    return CategoryValuesCompanion(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      categoryUid: categoryUid ?? this.categoryUid,
      name: name ?? this.name,
      nameKey: nameKey ?? this.nameKey,
      position: position ?? this.position,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (categoryUid.present) {
      map['category_uid'] = Variable<String>(categoryUid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryValuesCompanion(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('categoryUid: $categoryUid, ')
          ..write('name: $name, ')
          ..write('nameKey: $nameKey, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }
}

class $ScoreValuesTable extends ScoreValues
    with TableInfo<$ScoreValuesTable, ScoreValueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScoreValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scoreIdMeta = const VerificationMeta(
    'scoreId',
  );
  @override
  late final GeneratedColumn<int> scoreId = GeneratedColumn<int>(
    'score_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES scores (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _valueIdMeta = const VerificationMeta(
    'valueId',
  );
  @override
  late final GeneratedColumn<int> valueId = GeneratedColumn<int>(
    'value_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES category_values (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [scoreId, valueId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'score_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScoreValueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('score_id')) {
      context.handle(
        _scoreIdMeta,
        scoreId.isAcceptableOrUnknown(data['score_id']!, _scoreIdMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreIdMeta);
    }
    if (data.containsKey('value_id')) {
      context.handle(
        _valueIdMeta,
        valueId.isAcceptableOrUnknown(data['value_id']!, _valueIdMeta),
      );
    } else if (isInserting) {
      context.missing(_valueIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scoreId, valueId};
  @override
  ScoreValueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScoreValueRow(
      scoreId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score_id'],
      )!,
      valueId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $ScoreValuesTable createAlias(String alias) {
    return $ScoreValuesTable(attachedDatabase, alias);
  }
}

class ScoreValueRow extends DataClass implements Insertable<ScoreValueRow> {
  final int scoreId;
  final int valueId;
  final int position;
  const ScoreValueRow({
    required this.scoreId,
    required this.valueId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['score_id'] = Variable<int>(scoreId);
    map['value_id'] = Variable<int>(valueId);
    map['position'] = Variable<int>(position);
    return map;
  }

  ScoreValuesCompanion toCompanion(bool nullToAbsent) {
    return ScoreValuesCompanion(
      scoreId: Value(scoreId),
      valueId: Value(valueId),
      position: Value(position),
    );
  }

  factory ScoreValueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScoreValueRow(
      scoreId: serializer.fromJson<int>(json['scoreId']),
      valueId: serializer.fromJson<int>(json['valueId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scoreId': serializer.toJson<int>(scoreId),
      'valueId': serializer.toJson<int>(valueId),
      'position': serializer.toJson<int>(position),
    };
  }

  ScoreValueRow copyWith({int? scoreId, int? valueId, int? position}) =>
      ScoreValueRow(
        scoreId: scoreId ?? this.scoreId,
        valueId: valueId ?? this.valueId,
        position: position ?? this.position,
      );
  ScoreValueRow copyWithCompanion(ScoreValuesCompanion data) {
    return ScoreValueRow(
      scoreId: data.scoreId.present ? data.scoreId.value : this.scoreId,
      valueId: data.valueId.present ? data.valueId.value : this.valueId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScoreValueRow(')
          ..write('scoreId: $scoreId, ')
          ..write('valueId: $valueId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scoreId, valueId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScoreValueRow &&
          other.scoreId == this.scoreId &&
          other.valueId == this.valueId &&
          other.position == this.position);
}

class ScoreValuesCompanion extends UpdateCompanion<ScoreValueRow> {
  final Value<int> scoreId;
  final Value<int> valueId;
  final Value<int> position;
  final Value<int> rowid;
  const ScoreValuesCompanion({
    this.scoreId = const Value.absent(),
    this.valueId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScoreValuesCompanion.insert({
    required int scoreId,
    required int valueId,
    required int position,
    this.rowid = const Value.absent(),
  }) : scoreId = Value(scoreId),
       valueId = Value(valueId),
       position = Value(position);
  static Insertable<ScoreValueRow> custom({
    Expression<int>? scoreId,
    Expression<int>? valueId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scoreId != null) 'score_id': scoreId,
      if (valueId != null) 'value_id': valueId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScoreValuesCompanion copyWith({
    Value<int>? scoreId,
    Value<int>? valueId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return ScoreValuesCompanion(
      scoreId: scoreId ?? this.scoreId,
      valueId: valueId ?? this.valueId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scoreId.present) {
      map['score_id'] = Variable<int>(scoreId.value);
    }
    if (valueId.present) {
      map['value_id'] = Variable<int>(valueId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScoreValuesCompanion(')
          ..write('scoreId: $scoreId, ')
          ..write('valueId: $valueId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetlistsTable extends Setlists
    with TableInfo<$SetlistsTable, SetlistRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetlistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metaMeta = const VerificationMeta('meta');
  @override
  late final GeneratedColumn<String> meta = GeneratedColumn<String>(
    'meta',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _folderMeta = const VerificationMeta('folder');
  @override
  late final GeneratedColumn<String> folder = GeneratedColumn<String>(
    'folder',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _libraryMeta = const VerificationMeta(
    'library',
  );
  @override
  late final GeneratedColumn<String> library = GeneratedColumn<String>(
    'library',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _notesColorMeta = const VerificationMeta(
    'notesColor',
  );
  @override
  late final GeneratedColumn<int> notesColor = GeneratedColumn<int>(
    'notes_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stickiesMeta = const VerificationMeta(
    'stickies',
  );
  @override
  late final GeneratedColumn<String> stickies = GeneratedColumn<String>(
    'stickies',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _performMeta = const VerificationMeta(
    'perform',
  );
  @override
  late final GeneratedColumn<bool> perform = GeneratedColumn<bool>(
    'perform',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("perform" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _playOrderMeta = const VerificationMeta(
    'playOrder',
  );
  @override
  late final GeneratedColumn<String> playOrder = GeneratedColumn<String>(
    'play_order',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  static const VerificationMeta _placeholdersMeta = const VerificationMeta(
    'placeholders',
  );
  @override
  late final GeneratedColumn<String> placeholders = GeneratedColumn<String>(
    'placeholders',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _waitingMeta = const VerificationMeta(
    'waiting',
  );
  @override
  late final GeneratedColumn<String> waiting = GeneratedColumn<String>(
    'waiting',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _playedAtMeta = const VerificationMeta(
    'playedAt',
  );
  @override
  late final GeneratedColumn<String> playedAt = GeneratedColumn<String>(
    'played_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<String> addedAt = GeneratedColumn<String>(
    'added_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trashedAtMeta = const VerificationMeta(
    'trashedAt',
  );
  @override
  late final GeneratedColumn<String> trashedAt = GeneratedColumn<String>(
    'trashed_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortKeyMeta = const VerificationMeta(
    'sortKey',
  );
  @override
  late final GeneratedColumn<double> sortKey = GeneratedColumn<double>(
    'sort_key',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    uid,
    name,
    meta,
    folder,
    library,
    notes,
    notesColor,
    stickies,
    perform,
    playOrder,
    placeholders,
    waiting,
    playedAt,
    addedAt,
    updatedAt,
    trashedAt,
    sortKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'setlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<SetlistRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('meta')) {
      context.handle(
        _metaMeta,
        meta.isAcceptableOrUnknown(data['meta']!, _metaMeta),
      );
    }
    if (data.containsKey('folder')) {
      context.handle(
        _folderMeta,
        folder.isAcceptableOrUnknown(data['folder']!, _folderMeta),
      );
    }
    if (data.containsKey('library')) {
      context.handle(
        _libraryMeta,
        library.isAcceptableOrUnknown(data['library']!, _libraryMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('notes_color')) {
      context.handle(
        _notesColorMeta,
        notesColor.isAcceptableOrUnknown(data['notes_color']!, _notesColorMeta),
      );
    }
    if (data.containsKey('stickies')) {
      context.handle(
        _stickiesMeta,
        stickies.isAcceptableOrUnknown(data['stickies']!, _stickiesMeta),
      );
    }
    if (data.containsKey('perform')) {
      context.handle(
        _performMeta,
        perform.isAcceptableOrUnknown(data['perform']!, _performMeta),
      );
    }
    if (data.containsKey('play_order')) {
      context.handle(
        _playOrderMeta,
        playOrder.isAcceptableOrUnknown(data['play_order']!, _playOrderMeta),
      );
    }
    if (data.containsKey('placeholders')) {
      context.handle(
        _placeholdersMeta,
        placeholders.isAcceptableOrUnknown(
          data['placeholders']!,
          _placeholdersMeta,
        ),
      );
    }
    if (data.containsKey('waiting')) {
      context.handle(
        _waitingMeta,
        waiting.isAcceptableOrUnknown(data['waiting']!, _waitingMeta),
      );
    }
    if (data.containsKey('played_at')) {
      context.handle(
        _playedAtMeta,
        playedAt.isAcceptableOrUnknown(data['played_at']!, _playedAtMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('trashed_at')) {
      context.handle(
        _trashedAtMeta,
        trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta),
      );
    }
    if (data.containsKey('sort_key')) {
      context.handle(
        _sortKeyMeta,
        sortKey.isAcceptableOrUnknown(data['sort_key']!, _sortKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_sortKeyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SetlistRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SetlistRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      meta: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}meta'],
      )!,
      folder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder'],
      )!,
      library: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}library'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      notesColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}notes_color'],
      ),
      stickies: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stickies'],
      )!,
      perform: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}perform'],
      )!,
      playOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}play_order'],
      )!,
      placeholders: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}placeholders'],
      )!,
      waiting: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}waiting'],
      )!,
      playedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}played_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}added_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_at'],
      ),
      trashedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trashed_at'],
      ),
      sortKey: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sort_key'],
      )!,
    );
  }

  @override
  $SetlistsTable createAlias(String alias) {
    return $SetlistsTable(attachedDatabase, alias);
  }
}

class SetlistRow extends DataClass implements Insertable<SetlistRow> {
  final String id;
  final String uid;
  final String name;
  final String meta;
  final String folder;
  final String library;
  final String notes;

  /// The paper of [notes] as a sticky; null: yellow.
  final int? notesColor;

  /// Its other notes: a small JSON list.
  final String stickies;
  final bool perform;
  final String playOrder;

  /// Empty slots and slots waiting for a score: small JSON lists.
  final String placeholders;
  final String waiting;
  final String? playedAt;
  final String? addedAt;
  final String? updatedAt;

  /// In the Trash since then; null: in the library.
  final String? trashedAt;
  final double sortKey;
  const SetlistRow({
    required this.id,
    required this.uid,
    required this.name,
    required this.meta,
    required this.folder,
    required this.library,
    required this.notes,
    this.notesColor,
    required this.stickies,
    required this.perform,
    required this.playOrder,
    required this.placeholders,
    required this.waiting,
    this.playedAt,
    this.addedAt,
    this.updatedAt,
    this.trashedAt,
    required this.sortKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['uid'] = Variable<String>(uid);
    map['name'] = Variable<String>(name);
    map['meta'] = Variable<String>(meta);
    map['folder'] = Variable<String>(folder);
    map['library'] = Variable<String>(library);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || notesColor != null) {
      map['notes_color'] = Variable<int>(notesColor);
    }
    map['stickies'] = Variable<String>(stickies);
    map['perform'] = Variable<bool>(perform);
    map['play_order'] = Variable<String>(playOrder);
    map['placeholders'] = Variable<String>(placeholders);
    map['waiting'] = Variable<String>(waiting);
    if (!nullToAbsent || playedAt != null) {
      map['played_at'] = Variable<String>(playedAt);
    }
    if (!nullToAbsent || addedAt != null) {
      map['added_at'] = Variable<String>(addedAt);
    }
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<String>(updatedAt);
    }
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<String>(trashedAt);
    }
    map['sort_key'] = Variable<double>(sortKey);
    return map;
  }

  SetlistsCompanion toCompanion(bool nullToAbsent) {
    return SetlistsCompanion(
      id: Value(id),
      uid: Value(uid),
      name: Value(name),
      meta: Value(meta),
      folder: Value(folder),
      library: Value(library),
      notes: Value(notes),
      notesColor: notesColor == null && nullToAbsent
          ? const Value.absent()
          : Value(notesColor),
      stickies: Value(stickies),
      perform: Value(perform),
      playOrder: Value(playOrder),
      placeholders: Value(placeholders),
      waiting: Value(waiting),
      playedAt: playedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(playedAt),
      addedAt: addedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(addedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      trashedAt: trashedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(trashedAt),
      sortKey: Value(sortKey),
    );
  }

  factory SetlistRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SetlistRow(
      id: serializer.fromJson<String>(json['id']),
      uid: serializer.fromJson<String>(json['uid']),
      name: serializer.fromJson<String>(json['name']),
      meta: serializer.fromJson<String>(json['meta']),
      folder: serializer.fromJson<String>(json['folder']),
      library: serializer.fromJson<String>(json['library']),
      notes: serializer.fromJson<String>(json['notes']),
      notesColor: serializer.fromJson<int?>(json['notesColor']),
      stickies: serializer.fromJson<String>(json['stickies']),
      perform: serializer.fromJson<bool>(json['perform']),
      playOrder: serializer.fromJson<String>(json['playOrder']),
      placeholders: serializer.fromJson<String>(json['placeholders']),
      waiting: serializer.fromJson<String>(json['waiting']),
      playedAt: serializer.fromJson<String?>(json['playedAt']),
      addedAt: serializer.fromJson<String?>(json['addedAt']),
      updatedAt: serializer.fromJson<String?>(json['updatedAt']),
      trashedAt: serializer.fromJson<String?>(json['trashedAt']),
      sortKey: serializer.fromJson<double>(json['sortKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'uid': serializer.toJson<String>(uid),
      'name': serializer.toJson<String>(name),
      'meta': serializer.toJson<String>(meta),
      'folder': serializer.toJson<String>(folder),
      'library': serializer.toJson<String>(library),
      'notes': serializer.toJson<String>(notes),
      'notesColor': serializer.toJson<int?>(notesColor),
      'stickies': serializer.toJson<String>(stickies),
      'perform': serializer.toJson<bool>(perform),
      'playOrder': serializer.toJson<String>(playOrder),
      'placeholders': serializer.toJson<String>(placeholders),
      'waiting': serializer.toJson<String>(waiting),
      'playedAt': serializer.toJson<String?>(playedAt),
      'addedAt': serializer.toJson<String?>(addedAt),
      'updatedAt': serializer.toJson<String?>(updatedAt),
      'trashedAt': serializer.toJson<String?>(trashedAt),
      'sortKey': serializer.toJson<double>(sortKey),
    };
  }

  SetlistRow copyWith({
    String? id,
    String? uid,
    String? name,
    String? meta,
    String? folder,
    String? library,
    String? notes,
    Value<int?> notesColor = const Value.absent(),
    String? stickies,
    bool? perform,
    String? playOrder,
    String? placeholders,
    String? waiting,
    Value<String?> playedAt = const Value.absent(),
    Value<String?> addedAt = const Value.absent(),
    Value<String?> updatedAt = const Value.absent(),
    Value<String?> trashedAt = const Value.absent(),
    double? sortKey,
  }) => SetlistRow(
    id: id ?? this.id,
    uid: uid ?? this.uid,
    name: name ?? this.name,
    meta: meta ?? this.meta,
    folder: folder ?? this.folder,
    library: library ?? this.library,
    notes: notes ?? this.notes,
    notesColor: notesColor.present ? notesColor.value : this.notesColor,
    stickies: stickies ?? this.stickies,
    perform: perform ?? this.perform,
    playOrder: playOrder ?? this.playOrder,
    placeholders: placeholders ?? this.placeholders,
    waiting: waiting ?? this.waiting,
    playedAt: playedAt.present ? playedAt.value : this.playedAt,
    addedAt: addedAt.present ? addedAt.value : this.addedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
    sortKey: sortKey ?? this.sortKey,
  );
  SetlistRow copyWithCompanion(SetlistsCompanion data) {
    return SetlistRow(
      id: data.id.present ? data.id.value : this.id,
      uid: data.uid.present ? data.uid.value : this.uid,
      name: data.name.present ? data.name.value : this.name,
      meta: data.meta.present ? data.meta.value : this.meta,
      folder: data.folder.present ? data.folder.value : this.folder,
      library: data.library.present ? data.library.value : this.library,
      notes: data.notes.present ? data.notes.value : this.notes,
      notesColor: data.notesColor.present
          ? data.notesColor.value
          : this.notesColor,
      stickies: data.stickies.present ? data.stickies.value : this.stickies,
      perform: data.perform.present ? data.perform.value : this.perform,
      playOrder: data.playOrder.present ? data.playOrder.value : this.playOrder,
      placeholders: data.placeholders.present
          ? data.placeholders.value
          : this.placeholders,
      waiting: data.waiting.present ? data.waiting.value : this.waiting,
      playedAt: data.playedAt.present ? data.playedAt.value : this.playedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      sortKey: data.sortKey.present ? data.sortKey.value : this.sortKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SetlistRow(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('name: $name, ')
          ..write('meta: $meta, ')
          ..write('folder: $folder, ')
          ..write('library: $library, ')
          ..write('notes: $notes, ')
          ..write('notesColor: $notesColor, ')
          ..write('stickies: $stickies, ')
          ..write('perform: $perform, ')
          ..write('playOrder: $playOrder, ')
          ..write('placeholders: $placeholders, ')
          ..write('waiting: $waiting, ')
          ..write('playedAt: $playedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('sortKey: $sortKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    uid,
    name,
    meta,
    folder,
    library,
    notes,
    notesColor,
    stickies,
    perform,
    playOrder,
    placeholders,
    waiting,
    playedAt,
    addedAt,
    updatedAt,
    trashedAt,
    sortKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetlistRow &&
          other.id == this.id &&
          other.uid == this.uid &&
          other.name == this.name &&
          other.meta == this.meta &&
          other.folder == this.folder &&
          other.library == this.library &&
          other.notes == this.notes &&
          other.notesColor == this.notesColor &&
          other.stickies == this.stickies &&
          other.perform == this.perform &&
          other.playOrder == this.playOrder &&
          other.placeholders == this.placeholders &&
          other.waiting == this.waiting &&
          other.playedAt == this.playedAt &&
          other.addedAt == this.addedAt &&
          other.updatedAt == this.updatedAt &&
          other.trashedAt == this.trashedAt &&
          other.sortKey == this.sortKey);
}

class SetlistsCompanion extends UpdateCompanion<SetlistRow> {
  final Value<String> id;
  final Value<String> uid;
  final Value<String> name;
  final Value<String> meta;
  final Value<String> folder;
  final Value<String> library;
  final Value<String> notes;
  final Value<int?> notesColor;
  final Value<String> stickies;
  final Value<bool> perform;
  final Value<String> playOrder;
  final Value<String> placeholders;
  final Value<String> waiting;
  final Value<String?> playedAt;
  final Value<String?> addedAt;
  final Value<String?> updatedAt;
  final Value<String?> trashedAt;
  final Value<double> sortKey;
  final Value<int> rowid;
  const SetlistsCompanion({
    this.id = const Value.absent(),
    this.uid = const Value.absent(),
    this.name = const Value.absent(),
    this.meta = const Value.absent(),
    this.folder = const Value.absent(),
    this.library = const Value.absent(),
    this.notes = const Value.absent(),
    this.notesColor = const Value.absent(),
    this.stickies = const Value.absent(),
    this.perform = const Value.absent(),
    this.playOrder = const Value.absent(),
    this.placeholders = const Value.absent(),
    this.waiting = const Value.absent(),
    this.playedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.sortKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetlistsCompanion.insert({
    required String id,
    required String uid,
    required String name,
    this.meta = const Value.absent(),
    this.folder = const Value.absent(),
    this.library = const Value.absent(),
    this.notes = const Value.absent(),
    this.notesColor = const Value.absent(),
    this.stickies = const Value.absent(),
    this.perform = const Value.absent(),
    this.playOrder = const Value.absent(),
    this.placeholders = const Value.absent(),
    this.waiting = const Value.absent(),
    this.playedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.trashedAt = const Value.absent(),
    required double sortKey,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       uid = Value(uid),
       name = Value(name),
       sortKey = Value(sortKey);
  static Insertable<SetlistRow> custom({
    Expression<String>? id,
    Expression<String>? uid,
    Expression<String>? name,
    Expression<String>? meta,
    Expression<String>? folder,
    Expression<String>? library,
    Expression<String>? notes,
    Expression<int>? notesColor,
    Expression<String>? stickies,
    Expression<bool>? perform,
    Expression<String>? playOrder,
    Expression<String>? placeholders,
    Expression<String>? waiting,
    Expression<String>? playedAt,
    Expression<String>? addedAt,
    Expression<String>? updatedAt,
    Expression<String>? trashedAt,
    Expression<double>? sortKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uid != null) 'uid': uid,
      if (name != null) 'name': name,
      if (meta != null) 'meta': meta,
      if (folder != null) 'folder': folder,
      if (library != null) 'library': library,
      if (notes != null) 'notes': notes,
      if (notesColor != null) 'notes_color': notesColor,
      if (stickies != null) 'stickies': stickies,
      if (perform != null) 'perform': perform,
      if (playOrder != null) 'play_order': playOrder,
      if (placeholders != null) 'placeholders': placeholders,
      if (waiting != null) 'waiting': waiting,
      if (playedAt != null) 'played_at': playedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (sortKey != null) 'sort_key': sortKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetlistsCompanion copyWith({
    Value<String>? id,
    Value<String>? uid,
    Value<String>? name,
    Value<String>? meta,
    Value<String>? folder,
    Value<String>? library,
    Value<String>? notes,
    Value<int?>? notesColor,
    Value<String>? stickies,
    Value<bool>? perform,
    Value<String>? playOrder,
    Value<String>? placeholders,
    Value<String>? waiting,
    Value<String?>? playedAt,
    Value<String?>? addedAt,
    Value<String?>? updatedAt,
    Value<String?>? trashedAt,
    Value<double>? sortKey,
    Value<int>? rowid,
  }) {
    return SetlistsCompanion(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      name: name ?? this.name,
      meta: meta ?? this.meta,
      folder: folder ?? this.folder,
      library: library ?? this.library,
      notes: notes ?? this.notes,
      notesColor: notesColor ?? this.notesColor,
      stickies: stickies ?? this.stickies,
      perform: perform ?? this.perform,
      playOrder: playOrder ?? this.playOrder,
      placeholders: placeholders ?? this.placeholders,
      waiting: waiting ?? this.waiting,
      playedAt: playedAt ?? this.playedAt,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      trashedAt: trashedAt ?? this.trashedAt,
      sortKey: sortKey ?? this.sortKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (meta.present) {
      map['meta'] = Variable<String>(meta.value);
    }
    if (folder.present) {
      map['folder'] = Variable<String>(folder.value);
    }
    if (library.present) {
      map['library'] = Variable<String>(library.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (notesColor.present) {
      map['notes_color'] = Variable<int>(notesColor.value);
    }
    if (stickies.present) {
      map['stickies'] = Variable<String>(stickies.value);
    }
    if (perform.present) {
      map['perform'] = Variable<bool>(perform.value);
    }
    if (playOrder.present) {
      map['play_order'] = Variable<String>(playOrder.value);
    }
    if (placeholders.present) {
      map['placeholders'] = Variable<String>(placeholders.value);
    }
    if (waiting.present) {
      map['waiting'] = Variable<String>(waiting.value);
    }
    if (playedAt.present) {
      map['played_at'] = Variable<String>(playedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<String>(addedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<String>(trashedAt.value);
    }
    if (sortKey.present) {
      map['sort_key'] = Variable<double>(sortKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetlistsCompanion(')
          ..write('id: $id, ')
          ..write('uid: $uid, ')
          ..write('name: $name, ')
          ..write('meta: $meta, ')
          ..write('folder: $folder, ')
          ..write('library: $library, ')
          ..write('notes: $notes, ')
          ..write('notesColor: $notesColor, ')
          ..write('stickies: $stickies, ')
          ..write('perform: $perform, ')
          ..write('playOrder: $playOrder, ')
          ..write('placeholders: $placeholders, ')
          ..write('waiting: $waiting, ')
          ..write('playedAt: $playedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('sortKey: $sortKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetlistEntriesTable extends SetlistEntries
    with TableInfo<$SetlistEntriesTable, SetlistEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetlistEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _setlistIdMeta = const VerificationMeta(
    'setlistId',
  );
  @override
  late final GeneratedColumn<String> setlistId = GeneratedColumn<String>(
    'setlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES setlists (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scoreIdMeta = const VerificationMeta(
    'scoreId',
  );
  @override
  late final GeneratedColumn<int> scoreId = GeneratedColumn<int>(
    'score_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [setlistId, position, scoreId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'setlist_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SetlistEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('setlist_id')) {
      context.handle(
        _setlistIdMeta,
        setlistId.isAcceptableOrUnknown(data['setlist_id']!, _setlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_setlistIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('score_id')) {
      context.handle(
        _scoreIdMeta,
        scoreId.isAcceptableOrUnknown(data['score_id']!, _scoreIdMeta),
      );
    } else if (isInserting) {
      context.missing(_scoreIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {setlistId, position};
  @override
  SetlistEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SetlistEntryRow(
      setlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}setlist_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      scoreId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}score_id'],
      )!,
    );
  }

  @override
  $SetlistEntriesTable createAlias(String alias) {
    return $SetlistEntriesTable(attachedDatabase, alias);
  }
}

class SetlistEntryRow extends DataClass implements Insertable<SetlistEntryRow> {
  final String setlistId;
  final int position;
  final int scoreId;
  const SetlistEntryRow({
    required this.setlistId,
    required this.position,
    required this.scoreId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['setlist_id'] = Variable<String>(setlistId);
    map['position'] = Variable<int>(position);
    map['score_id'] = Variable<int>(scoreId);
    return map;
  }

  SetlistEntriesCompanion toCompanion(bool nullToAbsent) {
    return SetlistEntriesCompanion(
      setlistId: Value(setlistId),
      position: Value(position),
      scoreId: Value(scoreId),
    );
  }

  factory SetlistEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SetlistEntryRow(
      setlistId: serializer.fromJson<String>(json['setlistId']),
      position: serializer.fromJson<int>(json['position']),
      scoreId: serializer.fromJson<int>(json['scoreId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'setlistId': serializer.toJson<String>(setlistId),
      'position': serializer.toJson<int>(position),
      'scoreId': serializer.toJson<int>(scoreId),
    };
  }

  SetlistEntryRow copyWith({String? setlistId, int? position, int? scoreId}) =>
      SetlistEntryRow(
        setlistId: setlistId ?? this.setlistId,
        position: position ?? this.position,
        scoreId: scoreId ?? this.scoreId,
      );
  SetlistEntryRow copyWithCompanion(SetlistEntriesCompanion data) {
    return SetlistEntryRow(
      setlistId: data.setlistId.present ? data.setlistId.value : this.setlistId,
      position: data.position.present ? data.position.value : this.position,
      scoreId: data.scoreId.present ? data.scoreId.value : this.scoreId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SetlistEntryRow(')
          ..write('setlistId: $setlistId, ')
          ..write('position: $position, ')
          ..write('scoreId: $scoreId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(setlistId, position, scoreId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetlistEntryRow &&
          other.setlistId == this.setlistId &&
          other.position == this.position &&
          other.scoreId == this.scoreId);
}

class SetlistEntriesCompanion extends UpdateCompanion<SetlistEntryRow> {
  final Value<String> setlistId;
  final Value<int> position;
  final Value<int> scoreId;
  final Value<int> rowid;
  const SetlistEntriesCompanion({
    this.setlistId = const Value.absent(),
    this.position = const Value.absent(),
    this.scoreId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetlistEntriesCompanion.insert({
    required String setlistId,
    required int position,
    required int scoreId,
    this.rowid = const Value.absent(),
  }) : setlistId = Value(setlistId),
       position = Value(position),
       scoreId = Value(scoreId);
  static Insertable<SetlistEntryRow> custom({
    Expression<String>? setlistId,
    Expression<int>? position,
    Expression<int>? scoreId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (setlistId != null) 'setlist_id': setlistId,
      if (position != null) 'position': position,
      if (scoreId != null) 'score_id': scoreId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetlistEntriesCompanion copyWith({
    Value<String>? setlistId,
    Value<int>? position,
    Value<int>? scoreId,
    Value<int>? rowid,
  }) {
    return SetlistEntriesCompanion(
      setlistId: setlistId ?? this.setlistId,
      position: position ?? this.position,
      scoreId: scoreId ?? this.scoreId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (setlistId.present) {
      map['setlist_id'] = Variable<String>(setlistId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (scoreId.present) {
      map['score_id'] = Variable<int>(scoreId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SetlistEntriesCompanion(')
          ..write('setlistId: $setlistId, ')
          ..write('position: $position, ')
          ..write('scoreId: $scoreId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TombstonesTable extends Tombstones
    with TableInfo<$TombstonesTable, TombstoneRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TombstonesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _uidMeta = const VerificationMeta('uid');
  @override
  late final GeneratedColumn<String> uid = GeneratedColumn<String>(
    'uid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<String> at = GeneratedColumn<String>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, uid, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tombstones';
  @override
  VerificationContext validateIntegrity(
    Insertable<TombstoneRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('uid')) {
      context.handle(
        _uidMeta,
        uid.isAcceptableOrUnknown(data['uid']!, _uidMeta),
      );
    } else if (isInserting) {
      context.missing(_uidMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, uid};
  @override
  TombstoneRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TombstoneRow(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      uid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}uid'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}at'],
      )!,
    );
  }

  @override
  $TombstonesTable createAlias(String alias) {
    return $TombstonesTable(attachedDatabase, alias);
  }
}

class TombstoneRow extends DataClass implements Insertable<TombstoneRow> {
  /// 'scores', 'setlists' or 'libraries'.
  final String kind;
  final String uid;
  final String at;
  const TombstoneRow({required this.kind, required this.uid, required this.at});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['uid'] = Variable<String>(uid);
    map['at'] = Variable<String>(at);
    return map;
  }

  TombstonesCompanion toCompanion(bool nullToAbsent) {
    return TombstonesCompanion(
      kind: Value(kind),
      uid: Value(uid),
      at: Value(at),
    );
  }

  factory TombstoneRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TombstoneRow(
      kind: serializer.fromJson<String>(json['kind']),
      uid: serializer.fromJson<String>(json['uid']),
      at: serializer.fromJson<String>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'uid': serializer.toJson<String>(uid),
      'at': serializer.toJson<String>(at),
    };
  }

  TombstoneRow copyWith({String? kind, String? uid, String? at}) =>
      TombstoneRow(
        kind: kind ?? this.kind,
        uid: uid ?? this.uid,
        at: at ?? this.at,
      );
  TombstoneRow copyWithCompanion(TombstonesCompanion data) {
    return TombstoneRow(
      kind: data.kind.present ? data.kind.value : this.kind,
      uid: data.uid.present ? data.uid.value : this.uid,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TombstoneRow(')
          ..write('kind: $kind, ')
          ..write('uid: $uid, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, uid, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TombstoneRow &&
          other.kind == this.kind &&
          other.uid == this.uid &&
          other.at == this.at);
}

class TombstonesCompanion extends UpdateCompanion<TombstoneRow> {
  final Value<String> kind;
  final Value<String> uid;
  final Value<String> at;
  final Value<int> rowid;
  const TombstonesCompanion({
    this.kind = const Value.absent(),
    this.uid = const Value.absent(),
    this.at = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TombstonesCompanion.insert({
    required String kind,
    required String uid,
    required String at,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       uid = Value(uid),
       at = Value(at);
  static Insertable<TombstoneRow> custom({
    Expression<String>? kind,
    Expression<String>? uid,
    Expression<String>? at,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (uid != null) 'uid': uid,
      if (at != null) 'at': at,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TombstonesCompanion copyWith({
    Value<String>? kind,
    Value<String>? uid,
    Value<String>? at,
    Value<int>? rowid,
  }) {
    return TombstonesCompanion(
      kind: kind ?? this.kind,
      uid: uid ?? this.uid,
      at: at ?? this.at,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (uid.present) {
      map['uid'] = Variable<String>(uid.value);
    }
    if (at.present) {
      map['at'] = Variable<String>(at.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TombstonesCompanion(')
          ..write('kind: $kind, ')
          ..write('uid: $uid, ')
          ..write('at: $at, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LibraryStateTable extends LibraryState
    with TableInfo<$LibraryStateTable, LibraryStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LibraryStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'library_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<LibraryStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  LibraryStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LibraryStateRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $LibraryStateTable createAlias(String alias) {
    return $LibraryStateTable(attachedDatabase, alias);
  }
}

class LibraryStateRow extends DataClass implements Insertable<LibraryStateRow> {
  final String key;
  final String value;
  const LibraryStateRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  LibraryStateCompanion toCompanion(bool nullToAbsent) {
    return LibraryStateCompanion(key: Value(key), value: Value(value));
  }

  factory LibraryStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LibraryStateRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  LibraryStateRow copyWith({String? key, String? value}) =>
      LibraryStateRow(key: key ?? this.key, value: value ?? this.value);
  LibraryStateRow copyWithCompanion(LibraryStateCompanion data) {
    return LibraryStateRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LibraryStateRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LibraryStateRow &&
          other.key == this.key &&
          other.value == this.value);
}

class LibraryStateCompanion extends UpdateCompanion<LibraryStateRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const LibraryStateCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LibraryStateCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<LibraryStateRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LibraryStateCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return LibraryStateCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LibraryStateCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LibraryDb extends GeneratedDatabase {
  _$LibraryDb(QueryExecutor e) : super(e);
  $LibraryDbManager get managers => $LibraryDbManager(this);
  late final $ScoresTable scores = $ScoresTable(this);
  late final $ScoreLibrariesTable scoreLibraries = $ScoreLibrariesTable(this);
  late final $MusicLibrariesTable musicLibraries = $MusicLibrariesTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $CategoryValuesTable categoryValues = $CategoryValuesTable(this);
  late final $ScoreValuesTable scoreValues = $ScoreValuesTable(this);
  late final $SetlistsTable setlists = $SetlistsTable(this);
  late final $SetlistEntriesTable setlistEntries = $SetlistEntriesTable(this);
  late final $TombstonesTable tombstones = $TombstonesTable(this);
  late final $LibraryStateTable libraryState = $LibraryStateTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    scores,
    scoreLibraries,
    musicLibraries,
    categories,
    categoryValues,
    scoreValues,
    setlists,
    setlistEntries,
    tombstones,
    libraryState,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'scores',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('score_libraries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'scores',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('score_values', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'category_values',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('score_values', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'setlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('setlist_entries', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ScoresTableCreateCompanionBuilder = ScoresCompanion Function({
  Value<int> id,
  required String uid,
  required String title,
  Value<String> composer,
  Value<String> era,
  Value<int> pages,
  Value<String?> openedAt,
  Value<String?> addedAt,
  Value<bool> annotated,
  Value<int> rating,
  Value<int> difficulty,
  Value<String> keySignature,
  Value<int?> seconds,
  Value<String?> file,
  Value<String?> updatedAt,
  Value<String> parent,
  Value<int> fromPage,
  Value<int> toPage,
  Value<String?> editedDocument,
  Value<String?> editedDetails,
  Value<String?> editedGroups,
  Value<String?> editedDisplay,
  Value<String?> editedMidi,
  Value<String?> editedAnnotations,
  Value<String?> editedAudio,
  Value<String?> trashedAt,
  required double sortKey,
});
typedef $$ScoresTableUpdateCompanionBuilder = ScoresCompanion Function({
  Value<int> id,
  Value<String> uid,
  Value<String> title,
  Value<String> composer,
  Value<String> era,
  Value<int> pages,
  Value<String?> openedAt,
  Value<String?> addedAt,
  Value<bool> annotated,
  Value<int> rating,
  Value<int> difficulty,
  Value<String> keySignature,
  Value<int?> seconds,
  Value<String?> file,
  Value<String?> updatedAt,
  Value<String> parent,
  Value<int> fromPage,
  Value<int> toPage,
  Value<String?> editedDocument,
  Value<String?> editedDetails,
  Value<String?> editedGroups,
  Value<String?> editedDisplay,
  Value<String?> editedMidi,
  Value<String?> editedAnnotations,
  Value<String?> editedAudio,
  Value<String?> trashedAt,
  Value<double> sortKey,
});

final class $$ScoresTableReferences
    extends BaseReferences<_$LibraryDb, $ScoresTable, ScoreRow> {
  $$ScoresTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ScoreLibrariesTable, List<ScoreLibraryRow>>
  _scoreLibrariesRefsTable(_$LibraryDb db) => MultiTypedResultKey.fromTable(
    db.scoreLibraries,
    aliasName: 'scores__id__score_libraries__score_id',
  );

  $$ScoreLibrariesTableProcessedTableManager get scoreLibrariesRefs {
    final manager = $$ScoreLibrariesTableTableManager(
      $_db,
      $_db.scoreLibraries,
    ).filter((f) => f.scoreId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_scoreLibrariesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ScoreValuesTable, List<ScoreValueRow>>
  _scoreValuesRefsTable(_$LibraryDb db) => MultiTypedResultKey.fromTable(
    db.scoreValues,
    aliasName: 'scores__id__score_values__score_id',
  );

  $$ScoreValuesTableProcessedTableManager get scoreValuesRefs {
    final manager = $$ScoreValuesTableTableManager(
      $_db,
      $_db.scoreValues,
    ).filter((f) => f.scoreId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_scoreValuesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ScoresTableFilterComposer extends Composer<_$LibraryDb, $ScoresTable> {
  $$ScoresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get era => $composableBuilder(
    column: $table.era,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get openedAt => $composableBuilder(
    column: $table.openedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get annotated => $composableBuilder(
    column: $table.annotated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keySignature => $composableBuilder(
    column: $table.keySignature,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parent => $composableBuilder(
    column: $table.parent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromPage => $composableBuilder(
    column: $table.fromPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toPage => $composableBuilder(
    column: $table.toPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedDocument => $composableBuilder(
    column: $table.editedDocument,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedDetails => $composableBuilder(
    column: $table.editedDetails,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedGroups => $composableBuilder(
    column: $table.editedGroups,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedDisplay => $composableBuilder(
    column: $table.editedDisplay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedMidi => $composableBuilder(
    column: $table.editedMidi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedAnnotations => $composableBuilder(
    column: $table.editedAnnotations,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedAudio => $composableBuilder(
    column: $table.editedAudio,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> scoreLibrariesRefs(
    Expression<bool> Function($$ScoreLibrariesTableFilterComposer f) f,
  ) {
    final $$ScoreLibrariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreLibraries,
      getReferencedColumn: (t) => t.scoreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreLibrariesTableFilterComposer(
            $db: $db,
            $table: $db.scoreLibraries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> scoreValuesRefs(
    Expression<bool> Function($$ScoreValuesTableFilterComposer f) f,
  ) {
    final $$ScoreValuesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreValues,
      getReferencedColumn: (t) => t.scoreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreValuesTableFilterComposer(
            $db: $db,
            $table: $db.scoreValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ScoresTableOrderingComposer
    extends Composer<_$LibraryDb, $ScoresTable> {
  $$ScoresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get era => $composableBuilder(
    column: $table.era,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get openedAt => $composableBuilder(
    column: $table.openedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get annotated => $composableBuilder(
    column: $table.annotated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keySignature => $composableBuilder(
    column: $table.keySignature,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parent => $composableBuilder(
    column: $table.parent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromPage => $composableBuilder(
    column: $table.fromPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toPage => $composableBuilder(
    column: $table.toPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedDocument => $composableBuilder(
    column: $table.editedDocument,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedDetails => $composableBuilder(
    column: $table.editedDetails,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedGroups => $composableBuilder(
    column: $table.editedGroups,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedDisplay => $composableBuilder(
    column: $table.editedDisplay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedMidi => $composableBuilder(
    column: $table.editedMidi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedAnnotations => $composableBuilder(
    column: $table.editedAnnotations,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedAudio => $composableBuilder(
    column: $table.editedAudio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScoresTableAnnotationComposer
    extends Composer<_$LibraryDb, $ScoresTable> {
  $$ScoresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get composer =>
      $composableBuilder(column: $table.composer, builder: (column) => column);

  GeneratedColumn<String> get era =>
      $composableBuilder(column: $table.era, builder: (column) => column);

  GeneratedColumn<int> get pages =>
      $composableBuilder(column: $table.pages, builder: (column) => column);

  GeneratedColumn<String> get openedAt =>
      $composableBuilder(column: $table.openedAt, builder: (column) => column);

  GeneratedColumn<String> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<bool> get annotated =>
      $composableBuilder(column: $table.annotated, builder: (column) => column);

  GeneratedColumn<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<int> get difficulty => $composableBuilder(
    column: $table.difficulty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get keySignature => $composableBuilder(
    column: $table.keySignature,
    builder: (column) => column,
  );

  GeneratedColumn<int> get seconds =>
      $composableBuilder(column: $table.seconds, builder: (column) => column);

  GeneratedColumn<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get parent =>
      $composableBuilder(column: $table.parent, builder: (column) => column);

  GeneratedColumn<int> get fromPage =>
      $composableBuilder(column: $table.fromPage, builder: (column) => column);

  GeneratedColumn<int> get toPage =>
      $composableBuilder(column: $table.toPage, builder: (column) => column);

  GeneratedColumn<String> get editedDocument => $composableBuilder(
    column: $table.editedDocument,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedDetails => $composableBuilder(
    column: $table.editedDetails,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedGroups => $composableBuilder(
    column: $table.editedGroups,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedDisplay => $composableBuilder(
    column: $table.editedDisplay,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedMidi => $composableBuilder(
    column: $table.editedMidi,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedAnnotations => $composableBuilder(
    column: $table.editedAnnotations,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedAudio => $composableBuilder(
    column: $table.editedAudio,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<double> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  Expression<T> scoreLibrariesRefs<T extends Object>(
    Expression<T> Function($$ScoreLibrariesTableAnnotationComposer a) f,
  ) {
    final $$ScoreLibrariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreLibraries,
      getReferencedColumn: (t) => t.scoreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreLibrariesTableAnnotationComposer(
            $db: $db,
            $table: $db.scoreLibraries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> scoreValuesRefs<T extends Object>(
    Expression<T> Function($$ScoreValuesTableAnnotationComposer a) f,
  ) {
    final $$ScoreValuesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreValues,
      getReferencedColumn: (t) => t.scoreId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreValuesTableAnnotationComposer(
            $db: $db,
            $table: $db.scoreValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ScoresTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $ScoresTable,
          ScoreRow,
          $$ScoresTableFilterComposer,
          $$ScoresTableOrderingComposer,
          $$ScoresTableAnnotationComposer,
          $$ScoresTableCreateCompanionBuilder,
          $$ScoresTableUpdateCompanionBuilder,
          (ScoreRow, $$ScoresTableReferences),
          ScoreRow,
          PrefetchHooks Function({
            bool scoreLibrariesRefs,
            bool scoreValuesRefs,
          })
        > {
  $$ScoresTableTableManager(_$LibraryDb db, $ScoresTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScoresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScoresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScoresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> uid = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> composer = const Value.absent(),
                Value<String> era = const Value.absent(),
                Value<int> pages = const Value.absent(),
                Value<String?> openedAt = const Value.absent(),
                Value<String?> addedAt = const Value.absent(),
                Value<bool> annotated = const Value.absent(),
                Value<int> rating = const Value.absent(),
                Value<int> difficulty = const Value.absent(),
                Value<String> keySignature = const Value.absent(),
                Value<int?> seconds = const Value.absent(),
                Value<String?> file = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<String> parent = const Value.absent(),
                Value<int> fromPage = const Value.absent(),
                Value<int> toPage = const Value.absent(),
                Value<String?> editedDocument = const Value.absent(),
                Value<String?> editedDetails = const Value.absent(),
                Value<String?> editedGroups = const Value.absent(),
                Value<String?> editedDisplay = const Value.absent(),
                Value<String?> editedMidi = const Value.absent(),
                Value<String?> editedAnnotations = const Value.absent(),
                Value<String?> editedAudio = const Value.absent(),
                Value<String?> trashedAt = const Value.absent(),
                Value<double> sortKey = const Value.absent(),
              }) => ScoresCompanion(
                id: id,
                uid: uid,
                title: title,
                composer: composer,
                era: era,
                pages: pages,
                openedAt: openedAt,
                addedAt: addedAt,
                annotated: annotated,
                rating: rating,
                difficulty: difficulty,
                keySignature: keySignature,
                seconds: seconds,
                file: file,
                updatedAt: updatedAt,
                parent: parent,
                fromPage: fromPage,
                toPage: toPage,
                editedDocument: editedDocument,
                editedDetails: editedDetails,
                editedGroups: editedGroups,
                editedDisplay: editedDisplay,
                editedMidi: editedMidi,
                editedAnnotations: editedAnnotations,
                editedAudio: editedAudio,
                trashedAt: trashedAt,
                sortKey: sortKey,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String uid,
                required String title,
                Value<String> composer = const Value.absent(),
                Value<String> era = const Value.absent(),
                Value<int> pages = const Value.absent(),
                Value<String?> openedAt = const Value.absent(),
                Value<String?> addedAt = const Value.absent(),
                Value<bool> annotated = const Value.absent(),
                Value<int> rating = const Value.absent(),
                Value<int> difficulty = const Value.absent(),
                Value<String> keySignature = const Value.absent(),
                Value<int?> seconds = const Value.absent(),
                Value<String?> file = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<String> parent = const Value.absent(),
                Value<int> fromPage = const Value.absent(),
                Value<int> toPage = const Value.absent(),
                Value<String?> editedDocument = const Value.absent(),
                Value<String?> editedDetails = const Value.absent(),
                Value<String?> editedGroups = const Value.absent(),
                Value<String?> editedDisplay = const Value.absent(),
                Value<String?> editedMidi = const Value.absent(),
                Value<String?> editedAnnotations = const Value.absent(),
                Value<String?> editedAudio = const Value.absent(),
                Value<String?> trashedAt = const Value.absent(),
                required double sortKey,
              }) => ScoresCompanion.insert(
                id: id,
                uid: uid,
                title: title,
                composer: composer,
                era: era,
                pages: pages,
                openedAt: openedAt,
                addedAt: addedAt,
                annotated: annotated,
                rating: rating,
                difficulty: difficulty,
                keySignature: keySignature,
                seconds: seconds,
                file: file,
                updatedAt: updatedAt,
                parent: parent,
                fromPage: fromPage,
                toPage: toPage,
                editedDocument: editedDocument,
                editedDetails: editedDetails,
                editedGroups: editedGroups,
                editedDisplay: editedDisplay,
                editedMidi: editedMidi,
                editedAnnotations: editedAnnotations,
                editedAudio: editedAudio,
                trashedAt: trashedAt,
                sortKey: sortKey,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScoresTable, ScoreRow>(table),
                  $$ScoresTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({scoreLibrariesRefs = false, scoreValuesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (scoreLibrariesRefs) db.scoreLibraries,
                    if (scoreValuesRefs) db.scoreValues,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (scoreLibrariesRefs)
                        await $_getPrefetchedDataByColumns<
                          ScoreRow,
                          $ScoresTable,
                          ScoreLibraryRow,
                          $ScoreLibrariesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ScoresTableReferences
                              ._scoreLibrariesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ScoresTableReferences(
                                db,
                                table,
                                p0,
                              ).scoreLibrariesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'score_id',
                          typedResults: items,
                        ),
                      if (scoreValuesRefs)
                        await $_getPrefetchedDataByColumns<
                          ScoreRow,
                          $ScoresTable,
                          ScoreValueRow,
                          $ScoreValuesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ScoresTableReferences
                              ._scoreValuesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ScoresTableReferences(
                                db,
                                table,
                                p0,
                              ).scoreValuesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'score_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ScoresTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $ScoresTable,
      ScoreRow,
      $$ScoresTableFilterComposer,
      $$ScoresTableOrderingComposer,
      $$ScoresTableAnnotationComposer,
      $$ScoresTableCreateCompanionBuilder,
      $$ScoresTableUpdateCompanionBuilder,
      (ScoreRow, $$ScoresTableReferences),
      ScoreRow,
      PrefetchHooks Function({bool scoreLibrariesRefs, bool scoreValuesRefs})
    >;
typedef $$ScoreLibrariesTableCreateCompanionBuilder =
    ScoreLibrariesCompanion Function({
      required int scoreId,
      required String libraryUid,
      required int position,
      Value<int> rowid,
    });
typedef $$ScoreLibrariesTableUpdateCompanionBuilder =
    ScoreLibrariesCompanion Function({
      Value<int> scoreId,
      Value<String> libraryUid,
      Value<int> position,
      Value<int> rowid,
    });

final class $$ScoreLibrariesTableReferences
    extends BaseReferences<_$LibraryDb, $ScoreLibrariesTable, ScoreLibraryRow> {
  $$ScoreLibrariesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ScoresTable _scoreIdTable(_$LibraryDb db) =>
      db.scores.createAlias('score_libraries__score_id__scores__id');

  $$ScoresTableProcessedTableManager get scoreId {
    final $_column = $_itemColumn<int>('score_id')!;

    final manager = $$ScoresTableTableManager(
      $_db,
      $_db.scores,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_scoreIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ScoreLibrariesTableFilterComposer
    extends Composer<_$LibraryDb, $ScoreLibrariesTable> {
  $$ScoreLibrariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  $$ScoresTableFilterComposer get scoreId {
    final $$ScoresTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableFilterComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreLibrariesTableOrderingComposer
    extends Composer<_$LibraryDb, $ScoreLibrariesTable> {
  $$ScoreLibrariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  $$ScoresTableOrderingComposer get scoreId {
    final $$ScoresTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableOrderingComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreLibrariesTableAnnotationComposer
    extends Composer<_$LibraryDb, $ScoreLibrariesTable> {
  $$ScoreLibrariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  $$ScoresTableAnnotationComposer get scoreId {
    final $$ScoresTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableAnnotationComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreLibrariesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $ScoreLibrariesTable,
          ScoreLibraryRow,
          $$ScoreLibrariesTableFilterComposer,
          $$ScoreLibrariesTableOrderingComposer,
          $$ScoreLibrariesTableAnnotationComposer,
          $$ScoreLibrariesTableCreateCompanionBuilder,
          $$ScoreLibrariesTableUpdateCompanionBuilder,
          (ScoreLibraryRow, $$ScoreLibrariesTableReferences),
          ScoreLibraryRow,
          PrefetchHooks Function({bool scoreId})
        > {
  $$ScoreLibrariesTableTableManager(_$LibraryDb db, $ScoreLibrariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScoreLibrariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScoreLibrariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScoreLibrariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> scoreId = const Value.absent(),
                Value<String> libraryUid = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScoreLibrariesCompanion(
                scoreId: scoreId,
                libraryUid: libraryUid,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int scoreId,
                required String libraryUid,
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => ScoreLibrariesCompanion.insert(
                scoreId: scoreId,
                libraryUid: libraryUid,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScoreLibrariesTable, ScoreLibraryRow>(table),
                  $$ScoreLibrariesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({scoreId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (scoreId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.scoreId,
                        referencedTable: $$ScoreLibrariesTableReferences
                            ._scoreIdTable(db),
                        referencedColumn: $$ScoreLibrariesTableReferences
                            ._scoreIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ScoreLibrariesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $ScoreLibrariesTable,
      ScoreLibraryRow,
      $$ScoreLibrariesTableFilterComposer,
      $$ScoreLibrariesTableOrderingComposer,
      $$ScoreLibrariesTableAnnotationComposer,
      $$ScoreLibrariesTableCreateCompanionBuilder,
      $$ScoreLibrariesTableUpdateCompanionBuilder,
      (ScoreLibraryRow, $$ScoreLibrariesTableReferences),
      ScoreLibraryRow,
      PrefetchHooks Function({bool scoreId})
    >;
typedef $$MusicLibrariesTableCreateCompanionBuilder =
    MusicLibrariesCompanion Function({
      required String uid,
      required String name,
      Value<String?> updatedAt,
      required int position,
      Value<String> folders,
      Value<int> rowid,
    });
typedef $$MusicLibrariesTableUpdateCompanionBuilder =
    MusicLibrariesCompanion Function({
      Value<String> uid,
      Value<String> name,
      Value<String?> updatedAt,
      Value<int> position,
      Value<String> folders,
      Value<int> rowid,
    });

class $$MusicLibrariesTableFilterComposer
    extends Composer<_$LibraryDb, $MusicLibrariesTable> {
  $$MusicLibrariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folders => $composableBuilder(
    column: $table.folders,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MusicLibrariesTableOrderingComposer
    extends Composer<_$LibraryDb, $MusicLibrariesTable> {
  $$MusicLibrariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folders => $composableBuilder(
    column: $table.folders,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MusicLibrariesTableAnnotationComposer
    extends Composer<_$LibraryDb, $MusicLibrariesTable> {
  $$MusicLibrariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get folders =>
      $composableBuilder(column: $table.folders, builder: (column) => column);
}

class $$MusicLibrariesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $MusicLibrariesTable,
          MusicLibraryRow,
          $$MusicLibrariesTableFilterComposer,
          $$MusicLibrariesTableOrderingComposer,
          $$MusicLibrariesTableAnnotationComposer,
          $$MusicLibrariesTableCreateCompanionBuilder,
          $$MusicLibrariesTableUpdateCompanionBuilder,
          (
            MusicLibraryRow,
            BaseReferences<_$LibraryDb, $MusicLibrariesTable, MusicLibraryRow>,
          ),
          MusicLibraryRow,
          PrefetchHooks Function()
        > {
  $$MusicLibrariesTableTableManager(_$LibraryDb db, $MusicLibrariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MusicLibrariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MusicLibrariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MusicLibrariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> uid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> folders = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicLibrariesCompanion(
                uid: uid,
                name: name,
                updatedAt: updatedAt,
                position: position,
                folders: folders,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String uid,
                required String name,
                Value<String?> updatedAt = const Value.absent(),
                required int position,
                Value<String> folders = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicLibrariesCompanion.insert(
                uid: uid,
                name: name,
                updatedAt: updatedAt,
                position: position,
                folders: folders,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MusicLibrariesTable, MusicLibraryRow>(table),
                  BaseReferences<
                    _$LibraryDb,
                    $MusicLibrariesTable,
                    MusicLibraryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MusicLibrariesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $MusicLibrariesTable,
      MusicLibraryRow,
      $$MusicLibrariesTableFilterComposer,
      $$MusicLibrariesTableOrderingComposer,
      $$MusicLibrariesTableAnnotationComposer,
      $$MusicLibrariesTableCreateCompanionBuilder,
      $$MusicLibrariesTableUpdateCompanionBuilder,
      (
        MusicLibraryRow,
        BaseReferences<_$LibraryDb, $MusicLibrariesTable, MusicLibraryRow>,
      ),
      MusicLibraryRow,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  required String uid,
  required String libraryUid,
  required String name,
  Value<int> color,
  Value<bool> single,
  required int position,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> uid,
  Value<String> libraryUid,
  Value<String> name,
  Value<int> color,
  Value<bool> single,
  Value<int> position,
  Value<int> rowid,
});

class $$CategoriesTableFilterComposer
    extends Composer<_$LibraryDb, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get single => $composableBuilder(
    column: $table.single,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$LibraryDb, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get single => $composableBuilder(
    column: $table.single,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$LibraryDb, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get libraryUid => $composableBuilder(
    column: $table.libraryUid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<bool> get single =>
      $composableBuilder(column: $table.single, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $CategoriesTable,
          CategoryRow,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (
            CategoryRow,
            BaseReferences<_$LibraryDb, $CategoriesTable, CategoryRow>,
          ),
          CategoryRow,
          PrefetchHooks Function()
        > {
  $$CategoriesTableTableManager(_$LibraryDb db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> uid = const Value.absent(),
                Value<String> libraryUid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<bool> single = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                uid: uid,
                libraryUid: libraryUid,
                name: name,
                color: color,
                single: single,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String uid,
                required String libraryUid,
                required String name,
                Value<int> color = const Value.absent(),
                Value<bool> single = const Value.absent(),
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                uid: uid,
                libraryUid: libraryUid,
                name: name,
                color: color,
                single: single,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, CategoryRow>(table),
                  BaseReferences<_$LibraryDb, $CategoriesTable, CategoryRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $CategoriesTable,
      CategoryRow,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (CategoryRow, BaseReferences<_$LibraryDb, $CategoriesTable, CategoryRow>),
      CategoryRow,
      PrefetchHooks Function()
    >;
typedef $$CategoryValuesTableCreateCompanionBuilder =
    CategoryValuesCompanion Function({
      Value<int> id,
      required String uid,
      required String categoryUid,
      required String name,
      required String nameKey,
      Value<int?> position,
    });
typedef $$CategoryValuesTableUpdateCompanionBuilder =
    CategoryValuesCompanion Function({
      Value<int> id,
      Value<String> uid,
      Value<String> categoryUid,
      Value<String> name,
      Value<String> nameKey,
      Value<int?> position,
    });

final class $$CategoryValuesTableReferences
    extends
        BaseReferences<_$LibraryDb, $CategoryValuesTable, CategoryValueRow> {
  $$CategoryValuesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$ScoreValuesTable, List<ScoreValueRow>>
  _scoreValuesRefsTable(_$LibraryDb db) => MultiTypedResultKey.fromTable(
    db.scoreValues,
    aliasName: 'category_values__id__score_values__value_id',
  );

  $$ScoreValuesTableProcessedTableManager get scoreValuesRefs {
    final manager = $$ScoreValuesTableTableManager(
      $_db,
      $_db.scoreValues,
    ).filter((f) => f.valueId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_scoreValuesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoryValuesTableFilterComposer
    extends Composer<_$LibraryDb, $CategoryValuesTable> {
  $$CategoryValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryUid => $composableBuilder(
    column: $table.categoryUid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> scoreValuesRefs(
    Expression<bool> Function($$ScoreValuesTableFilterComposer f) f,
  ) {
    final $$ScoreValuesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreValues,
      getReferencedColumn: (t) => t.valueId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreValuesTableFilterComposer(
            $db: $db,
            $table: $db.scoreValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryValuesTableOrderingComposer
    extends Composer<_$LibraryDb, $CategoryValuesTable> {
  $$CategoryValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryUid => $composableBuilder(
    column: $table.categoryUid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoryValuesTableAnnotationComposer
    extends Composer<_$LibraryDb, $CategoryValuesTable> {
  $$CategoryValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get categoryUid => $composableBuilder(
    column: $table.categoryUid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  Expression<T> scoreValuesRefs<T extends Object>(
    Expression<T> Function($$ScoreValuesTableAnnotationComposer a) f,
  ) {
    final $$ScoreValuesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scoreValues,
      getReferencedColumn: (t) => t.valueId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoreValuesTableAnnotationComposer(
            $db: $db,
            $table: $db.scoreValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoryValuesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $CategoryValuesTable,
          CategoryValueRow,
          $$CategoryValuesTableFilterComposer,
          $$CategoryValuesTableOrderingComposer,
          $$CategoryValuesTableAnnotationComposer,
          $$CategoryValuesTableCreateCompanionBuilder,
          $$CategoryValuesTableUpdateCompanionBuilder,
          (CategoryValueRow, $$CategoryValuesTableReferences),
          CategoryValueRow,
          PrefetchHooks Function({bool scoreValuesRefs})
        > {
  $$CategoryValuesTableTableManager(_$LibraryDb db, $CategoryValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> uid = const Value.absent(),
                Value<String> categoryUid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<int?> position = const Value.absent(),
              }) => CategoryValuesCompanion(
                id: id,
                uid: uid,
                categoryUid: categoryUid,
                name: name,
                nameKey: nameKey,
                position: position,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String uid,
                required String categoryUid,
                required String name,
                required String nameKey,
                Value<int?> position = const Value.absent(),
              }) => CategoryValuesCompanion.insert(
                id: id,
                uid: uid,
                categoryUid: categoryUid,
                name: name,
                nameKey: nameKey,
                position: position,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoryValuesTable, CategoryValueRow>(table),
                  $$CategoryValuesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({scoreValuesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (scoreValuesRefs) db.scoreValues],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (scoreValuesRefs)
                    await $_getPrefetchedDataByColumns<
                      CategoryValueRow,
                      $CategoryValuesTable,
                      ScoreValueRow,
                      $ScoreValuesTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoryValuesTableReferences
                          ._scoreValuesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoryValuesTableReferences(
                            db,
                            table,
                            p0,
                          ).scoreValuesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'value_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoryValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $CategoryValuesTable,
      CategoryValueRow,
      $$CategoryValuesTableFilterComposer,
      $$CategoryValuesTableOrderingComposer,
      $$CategoryValuesTableAnnotationComposer,
      $$CategoryValuesTableCreateCompanionBuilder,
      $$CategoryValuesTableUpdateCompanionBuilder,
      (CategoryValueRow, $$CategoryValuesTableReferences),
      CategoryValueRow,
      PrefetchHooks Function({bool scoreValuesRefs})
    >;
typedef $$ScoreValuesTableCreateCompanionBuilder =
    ScoreValuesCompanion Function({
      required int scoreId,
      required int valueId,
      required int position,
      Value<int> rowid,
    });
typedef $$ScoreValuesTableUpdateCompanionBuilder =
    ScoreValuesCompanion Function({
      Value<int> scoreId,
      Value<int> valueId,
      Value<int> position,
      Value<int> rowid,
    });

final class $$ScoreValuesTableReferences
    extends BaseReferences<_$LibraryDb, $ScoreValuesTable, ScoreValueRow> {
  $$ScoreValuesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ScoresTable _scoreIdTable(_$LibraryDb db) =>
      db.scores.createAlias('score_values__score_id__scores__id');

  $$ScoresTableProcessedTableManager get scoreId {
    final $_column = $_itemColumn<int>('score_id')!;

    final manager = $$ScoresTableTableManager(
      $_db,
      $_db.scores,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_scoreIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoryValuesTable _valueIdTable(_$LibraryDb db) => db.categoryValues
      .createAlias('score_values__value_id__category_values__id');

  $$CategoryValuesTableProcessedTableManager get valueId {
    final $_column = $_itemColumn<int>('value_id')!;

    final manager = $$CategoryValuesTableTableManager(
      $_db,
      $_db.categoryValues,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_valueIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ScoreValuesTableFilterComposer
    extends Composer<_$LibraryDb, $ScoreValuesTable> {
  $$ScoreValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  $$ScoresTableFilterComposer get scoreId {
    final $$ScoresTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableFilterComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryValuesTableFilterComposer get valueId {
    final $$CategoryValuesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.valueId,
      referencedTable: $db.categoryValues,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryValuesTableFilterComposer(
            $db: $db,
            $table: $db.categoryValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreValuesTableOrderingComposer
    extends Composer<_$LibraryDb, $ScoreValuesTable> {
  $$ScoreValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  $$ScoresTableOrderingComposer get scoreId {
    final $$ScoresTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableOrderingComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryValuesTableOrderingComposer get valueId {
    final $$CategoryValuesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.valueId,
      referencedTable: $db.categoryValues,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryValuesTableOrderingComposer(
            $db: $db,
            $table: $db.categoryValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreValuesTableAnnotationComposer
    extends Composer<_$LibraryDb, $ScoreValuesTable> {
  $$ScoreValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  $$ScoresTableAnnotationComposer get scoreId {
    final $$ScoresTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.scoreId,
      referencedTable: $db.scores,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScoresTableAnnotationComposer(
            $db: $db,
            $table: $db.scores,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoryValuesTableAnnotationComposer get valueId {
    final $$CategoryValuesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.valueId,
      referencedTable: $db.categoryValues,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoryValuesTableAnnotationComposer(
            $db: $db,
            $table: $db.categoryValues,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScoreValuesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $ScoreValuesTable,
          ScoreValueRow,
          $$ScoreValuesTableFilterComposer,
          $$ScoreValuesTableOrderingComposer,
          $$ScoreValuesTableAnnotationComposer,
          $$ScoreValuesTableCreateCompanionBuilder,
          $$ScoreValuesTableUpdateCompanionBuilder,
          (ScoreValueRow, $$ScoreValuesTableReferences),
          ScoreValueRow,
          PrefetchHooks Function({bool scoreId, bool valueId})
        > {
  $$ScoreValuesTableTableManager(_$LibraryDb db, $ScoreValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScoreValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScoreValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScoreValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> scoreId = const Value.absent(),
                Value<int> valueId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScoreValuesCompanion(
                scoreId: scoreId,
                valueId: valueId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int scoreId,
                required int valueId,
                required int position,
                Value<int> rowid = const Value.absent(),
              }) => ScoreValuesCompanion.insert(
                scoreId: scoreId,
                valueId: valueId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScoreValuesTable, ScoreValueRow>(table),
                  $$ScoreValuesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({scoreId = false, valueId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (scoreId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.scoreId,
                        referencedTable: $$ScoreValuesTableReferences
                            ._scoreIdTable(db),
                        referencedColumn: $$ScoreValuesTableReferences
                            ._scoreIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (valueId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.valueId,
                        referencedTable: $$ScoreValuesTableReferences
                            ._valueIdTable(db),
                        referencedColumn: $$ScoreValuesTableReferences
                            ._valueIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ScoreValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $ScoreValuesTable,
      ScoreValueRow,
      $$ScoreValuesTableFilterComposer,
      $$ScoreValuesTableOrderingComposer,
      $$ScoreValuesTableAnnotationComposer,
      $$ScoreValuesTableCreateCompanionBuilder,
      $$ScoreValuesTableUpdateCompanionBuilder,
      (ScoreValueRow, $$ScoreValuesTableReferences),
      ScoreValueRow,
      PrefetchHooks Function({bool scoreId, bool valueId})
    >;
typedef $$SetlistsTableCreateCompanionBuilder = SetlistsCompanion Function({
  required String id,
  required String uid,
  required String name,
  Value<String> meta,
  Value<String> folder,
  Value<String> library,
  Value<String> notes,
  Value<int?> notesColor,
  Value<String> stickies,
  Value<bool> perform,
  Value<String> playOrder,
  Value<String> placeholders,
  Value<String> waiting,
  Value<String?> playedAt,
  Value<String?> addedAt,
  Value<String?> updatedAt,
  Value<String?> trashedAt,
  required double sortKey,
  Value<int> rowid,
});
typedef $$SetlistsTableUpdateCompanionBuilder = SetlistsCompanion Function({
  Value<String> id,
  Value<String> uid,
  Value<String> name,
  Value<String> meta,
  Value<String> folder,
  Value<String> library,
  Value<String> notes,
  Value<int?> notesColor,
  Value<String> stickies,
  Value<bool> perform,
  Value<String> playOrder,
  Value<String> placeholders,
  Value<String> waiting,
  Value<String?> playedAt,
  Value<String?> addedAt,
  Value<String?> updatedAt,
  Value<String?> trashedAt,
  Value<double> sortKey,
  Value<int> rowid,
});

final class $$SetlistsTableReferences
    extends BaseReferences<_$LibraryDb, $SetlistsTable, SetlistRow> {
  $$SetlistsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SetlistEntriesTable, List<SetlistEntryRow>>
  _setlistEntriesRefsTable(_$LibraryDb db) => MultiTypedResultKey.fromTable(
    db.setlistEntries,
    aliasName: 'setlists__id__setlist_entries__setlist_id',
  );

  $$SetlistEntriesTableProcessedTableManager get setlistEntriesRefs {
    final manager = $$SetlistEntriesTableTableManager(
      $_db,
      $_db.setlistEntries,
    ).filter((f) => f.setlistId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_setlistEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SetlistsTableFilterComposer
    extends Composer<_$LibraryDb, $SetlistsTable> {
  $$SetlistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get meta => $composableBuilder(
    column: $table.meta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get library => $composableBuilder(
    column: $table.library,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get notesColor => $composableBuilder(
    column: $table.notesColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stickies => $composableBuilder(
    column: $table.stickies,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get perform => $composableBuilder(
    column: $table.perform,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get playOrder => $composableBuilder(
    column: $table.playOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get placeholders => $composableBuilder(
    column: $table.placeholders,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get waiting => $composableBuilder(
    column: $table.waiting,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> setlistEntriesRefs(
    Expression<bool> Function($$SetlistEntriesTableFilterComposer f) f,
  ) {
    final $$SetlistEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.setlistEntries,
      getReferencedColumn: (t) => t.setlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetlistEntriesTableFilterComposer(
            $db: $db,
            $table: $db.setlistEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SetlistsTableOrderingComposer
    extends Composer<_$LibraryDb, $SetlistsTable> {
  $$SetlistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get meta => $composableBuilder(
    column: $table.meta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folder => $composableBuilder(
    column: $table.folder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get library => $composableBuilder(
    column: $table.library,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get notesColor => $composableBuilder(
    column: $table.notesColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stickies => $composableBuilder(
    column: $table.stickies,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get perform => $composableBuilder(
    column: $table.perform,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get playOrder => $composableBuilder(
    column: $table.playOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get placeholders => $composableBuilder(
    column: $table.placeholders,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get waiting => $composableBuilder(
    column: $table.waiting,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trashedAt => $composableBuilder(
    column: $table.trashedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sortKey => $composableBuilder(
    column: $table.sortKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SetlistsTableAnnotationComposer
    extends Composer<_$LibraryDb, $SetlistsTable> {
  $$SetlistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get meta =>
      $composableBuilder(column: $table.meta, builder: (column) => column);

  GeneratedColumn<String> get folder =>
      $composableBuilder(column: $table.folder, builder: (column) => column);

  GeneratedColumn<String> get library =>
      $composableBuilder(column: $table.library, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get notesColor => $composableBuilder(
    column: $table.notesColor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stickies =>
      $composableBuilder(column: $table.stickies, builder: (column) => column);

  GeneratedColumn<bool> get perform =>
      $composableBuilder(column: $table.perform, builder: (column) => column);

  GeneratedColumn<String> get playOrder =>
      $composableBuilder(column: $table.playOrder, builder: (column) => column);

  GeneratedColumn<String> get placeholders => $composableBuilder(
    column: $table.placeholders,
    builder: (column) => column,
  );

  GeneratedColumn<String> get waiting =>
      $composableBuilder(column: $table.waiting, builder: (column) => column);

  GeneratedColumn<String> get playedAt =>
      $composableBuilder(column: $table.playedAt, builder: (column) => column);

  GeneratedColumn<String> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<double> get sortKey =>
      $composableBuilder(column: $table.sortKey, builder: (column) => column);

  Expression<T> setlistEntriesRefs<T extends Object>(
    Expression<T> Function($$SetlistEntriesTableAnnotationComposer a) f,
  ) {
    final $$SetlistEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.setlistEntries,
      getReferencedColumn: (t) => t.setlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetlistEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.setlistEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SetlistsTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $SetlistsTable,
          SetlistRow,
          $$SetlistsTableFilterComposer,
          $$SetlistsTableOrderingComposer,
          $$SetlistsTableAnnotationComposer,
          $$SetlistsTableCreateCompanionBuilder,
          $$SetlistsTableUpdateCompanionBuilder,
          (SetlistRow, $$SetlistsTableReferences),
          SetlistRow,
          PrefetchHooks Function({bool setlistEntriesRefs})
        > {
  $$SetlistsTableTableManager(_$LibraryDb db, $SetlistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetlistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetlistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetlistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> uid = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> meta = const Value.absent(),
                Value<String> folder = const Value.absent(),
                Value<String> library = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> notesColor = const Value.absent(),
                Value<String> stickies = const Value.absent(),
                Value<bool> perform = const Value.absent(),
                Value<String> playOrder = const Value.absent(),
                Value<String> placeholders = const Value.absent(),
                Value<String> waiting = const Value.absent(),
                Value<String?> playedAt = const Value.absent(),
                Value<String?> addedAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<String?> trashedAt = const Value.absent(),
                Value<double> sortKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetlistsCompanion(
                id: id,
                uid: uid,
                name: name,
                meta: meta,
                folder: folder,
                library: library,
                notes: notes,
                notesColor: notesColor,
                stickies: stickies,
                perform: perform,
                playOrder: playOrder,
                placeholders: placeholders,
                waiting: waiting,
                playedAt: playedAt,
                addedAt: addedAt,
                updatedAt: updatedAt,
                trashedAt: trashedAt,
                sortKey: sortKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String uid,
                required String name,
                Value<String> meta = const Value.absent(),
                Value<String> folder = const Value.absent(),
                Value<String> library = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> notesColor = const Value.absent(),
                Value<String> stickies = const Value.absent(),
                Value<bool> perform = const Value.absent(),
                Value<String> playOrder = const Value.absent(),
                Value<String> placeholders = const Value.absent(),
                Value<String> waiting = const Value.absent(),
                Value<String?> playedAt = const Value.absent(),
                Value<String?> addedAt = const Value.absent(),
                Value<String?> updatedAt = const Value.absent(),
                Value<String?> trashedAt = const Value.absent(),
                required double sortKey,
                Value<int> rowid = const Value.absent(),
              }) => SetlistsCompanion.insert(
                id: id,
                uid: uid,
                name: name,
                meta: meta,
                folder: folder,
                library: library,
                notes: notes,
                notesColor: notesColor,
                stickies: stickies,
                perform: perform,
                playOrder: playOrder,
                placeholders: placeholders,
                waiting: waiting,
                playedAt: playedAt,
                addedAt: addedAt,
                updatedAt: updatedAt,
                trashedAt: trashedAt,
                sortKey: sortKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetlistsTable, SetlistRow>(table),
                  $$SetlistsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({setlistEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (setlistEntriesRefs) db.setlistEntries,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (setlistEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                      SetlistRow,
                      $SetlistsTable,
                      SetlistEntryRow,
                      $SetlistEntriesTable
                    >(
                      currentTable: table,
                      referencedTable: $$SetlistsTableReferences
                          ._setlistEntriesRefsTable(db),
                      managerFromTypedResult: (p0) => $$SetlistsTableReferences(
                        db,
                        table,
                        p0,
                      ).setlistEntriesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'setlist_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SetlistsTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $SetlistsTable,
      SetlistRow,
      $$SetlistsTableFilterComposer,
      $$SetlistsTableOrderingComposer,
      $$SetlistsTableAnnotationComposer,
      $$SetlistsTableCreateCompanionBuilder,
      $$SetlistsTableUpdateCompanionBuilder,
      (SetlistRow, $$SetlistsTableReferences),
      SetlistRow,
      PrefetchHooks Function({bool setlistEntriesRefs})
    >;
typedef $$SetlistEntriesTableCreateCompanionBuilder =
    SetlistEntriesCompanion Function({
      required String setlistId,
      required int position,
      required int scoreId,
      Value<int> rowid,
    });
typedef $$SetlistEntriesTableUpdateCompanionBuilder =
    SetlistEntriesCompanion Function({
      Value<String> setlistId,
      Value<int> position,
      Value<int> scoreId,
      Value<int> rowid,
    });

final class $$SetlistEntriesTableReferences
    extends BaseReferences<_$LibraryDb, $SetlistEntriesTable, SetlistEntryRow> {
  $$SetlistEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SetlistsTable _setlistIdTable(_$LibraryDb db) =>
      db.setlists.createAlias('setlist_entries__setlist_id__setlists__id');

  $$SetlistsTableProcessedTableManager get setlistId {
    final $_column = $_itemColumn<String>('setlist_id')!;

    final manager = $$SetlistsTableTableManager(
      $_db,
      $_db.setlists,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_setlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SetlistEntriesTableFilterComposer
    extends Composer<_$LibraryDb, $SetlistEntriesTable> {
  $$SetlistEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scoreId => $composableBuilder(
    column: $table.scoreId,
    builder: (column) => ColumnFilters(column),
  );

  $$SetlistsTableFilterComposer get setlistId {
    final $$SetlistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setlistId,
      referencedTable: $db.setlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetlistsTableFilterComposer(
            $db: $db,
            $table: $db.setlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetlistEntriesTableOrderingComposer
    extends Composer<_$LibraryDb, $SetlistEntriesTable> {
  $$SetlistEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scoreId => $composableBuilder(
    column: $table.scoreId,
    builder: (column) => ColumnOrderings(column),
  );

  $$SetlistsTableOrderingComposer get setlistId {
    final $$SetlistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setlistId,
      referencedTable: $db.setlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetlistsTableOrderingComposer(
            $db: $db,
            $table: $db.setlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetlistEntriesTableAnnotationComposer
    extends Composer<_$LibraryDb, $SetlistEntriesTable> {
  $$SetlistEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get scoreId =>
      $composableBuilder(column: $table.scoreId, builder: (column) => column);

  $$SetlistsTableAnnotationComposer get setlistId {
    final $$SetlistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.setlistId,
      referencedTable: $db.setlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SetlistsTableAnnotationComposer(
            $db: $db,
            $table: $db.setlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SetlistEntriesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $SetlistEntriesTable,
          SetlistEntryRow,
          $$SetlistEntriesTableFilterComposer,
          $$SetlistEntriesTableOrderingComposer,
          $$SetlistEntriesTableAnnotationComposer,
          $$SetlistEntriesTableCreateCompanionBuilder,
          $$SetlistEntriesTableUpdateCompanionBuilder,
          (SetlistEntryRow, $$SetlistEntriesTableReferences),
          SetlistEntryRow,
          PrefetchHooks Function({bool setlistId})
        > {
  $$SetlistEntriesTableTableManager(_$LibraryDb db, $SetlistEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetlistEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetlistEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetlistEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> setlistId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> scoreId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetlistEntriesCompanion(
                setlistId: setlistId,
                position: position,
                scoreId: scoreId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String setlistId,
                required int position,
                required int scoreId,
                Value<int> rowid = const Value.absent(),
              }) => SetlistEntriesCompanion.insert(
                setlistId: setlistId,
                position: position,
                scoreId: scoreId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SetlistEntriesTable, SetlistEntryRow>(table),
                  $$SetlistEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({setlistId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (setlistId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.setlistId,
                        referencedTable: $$SetlistEntriesTableReferences
                            ._setlistIdTable(db),
                        referencedColumn: $$SetlistEntriesTableReferences
                            ._setlistIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SetlistEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $SetlistEntriesTable,
      SetlistEntryRow,
      $$SetlistEntriesTableFilterComposer,
      $$SetlistEntriesTableOrderingComposer,
      $$SetlistEntriesTableAnnotationComposer,
      $$SetlistEntriesTableCreateCompanionBuilder,
      $$SetlistEntriesTableUpdateCompanionBuilder,
      (SetlistEntryRow, $$SetlistEntriesTableReferences),
      SetlistEntryRow,
      PrefetchHooks Function({bool setlistId})
    >;
typedef $$TombstonesTableCreateCompanionBuilder = TombstonesCompanion Function({
  required String kind,
  required String uid,
  required String at,
  Value<int> rowid,
});
typedef $$TombstonesTableUpdateCompanionBuilder = TombstonesCompanion Function({
  Value<String> kind,
  Value<String> uid,
  Value<String> at,
  Value<int> rowid,
});

class $$TombstonesTableFilterComposer
    extends Composer<_$LibraryDb, $TombstonesTable> {
  $$TombstonesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TombstonesTableOrderingComposer
    extends Composer<_$LibraryDb, $TombstonesTable> {
  $$TombstonesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uid => $composableBuilder(
    column: $table.uid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TombstonesTableAnnotationComposer
    extends Composer<_$LibraryDb, $TombstonesTable> {
  $$TombstonesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get uid =>
      $composableBuilder(column: $table.uid, builder: (column) => column);

  GeneratedColumn<String> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$TombstonesTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $TombstonesTable,
          TombstoneRow,
          $$TombstonesTableFilterComposer,
          $$TombstonesTableOrderingComposer,
          $$TombstonesTableAnnotationComposer,
          $$TombstonesTableCreateCompanionBuilder,
          $$TombstonesTableUpdateCompanionBuilder,
          (
            TombstoneRow,
            BaseReferences<_$LibraryDb, $TombstonesTable, TombstoneRow>,
          ),
          TombstoneRow,
          PrefetchHooks Function()
        > {
  $$TombstonesTableTableManager(_$LibraryDb db, $TombstonesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TombstonesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TombstonesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TombstonesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> kind = const Value.absent(),
            Value<String> uid = const Value.absent(),
            Value<String> at = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => TombstonesCompanion(kind: kind, uid: uid, at: at, rowid: rowid),
          createCompanionCallback:
              ({
                required String kind,
                required String uid,
                required String at,
                Value<int> rowid = const Value.absent(),
              }) => TombstonesCompanion.insert(
                kind: kind,
                uid: uid,
                at: at,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TombstonesTable, TombstoneRow>(table),
                  BaseReferences<_$LibraryDb, $TombstonesTable, TombstoneRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TombstonesTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $TombstonesTable,
      TombstoneRow,
      $$TombstonesTableFilterComposer,
      $$TombstonesTableOrderingComposer,
      $$TombstonesTableAnnotationComposer,
      $$TombstonesTableCreateCompanionBuilder,
      $$TombstonesTableUpdateCompanionBuilder,
      (
        TombstoneRow,
        BaseReferences<_$LibraryDb, $TombstonesTable, TombstoneRow>,
      ),
      TombstoneRow,
      PrefetchHooks Function()
    >;
typedef $$LibraryStateTableCreateCompanionBuilder =
    LibraryStateCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$LibraryStateTableUpdateCompanionBuilder =
    LibraryStateCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$LibraryStateTableFilterComposer
    extends Composer<_$LibraryDb, $LibraryStateTable> {
  $$LibraryStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LibraryStateTableOrderingComposer
    extends Composer<_$LibraryDb, $LibraryStateTable> {
  $$LibraryStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LibraryStateTableAnnotationComposer
    extends Composer<_$LibraryDb, $LibraryStateTable> {
  $$LibraryStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$LibraryStateTableTableManager
    extends
        RootTableManager<
          _$LibraryDb,
          $LibraryStateTable,
          LibraryStateRow,
          $$LibraryStateTableFilterComposer,
          $$LibraryStateTableOrderingComposer,
          $$LibraryStateTableAnnotationComposer,
          $$LibraryStateTableCreateCompanionBuilder,
          $$LibraryStateTableUpdateCompanionBuilder,
          (
            LibraryStateRow,
            BaseReferences<_$LibraryDb, $LibraryStateTable, LibraryStateRow>,
          ),
          LibraryStateRow,
          PrefetchHooks Function()
        > {
  $$LibraryStateTableTableManager(_$LibraryDb db, $LibraryStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LibraryStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LibraryStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LibraryStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => LibraryStateCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => LibraryStateCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LibraryStateTable, LibraryStateRow>(table),
                  BaseReferences<
                    _$LibraryDb,
                    $LibraryStateTable,
                    LibraryStateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LibraryStateTableProcessedTableManager =
    ProcessedTableManager<
      _$LibraryDb,
      $LibraryStateTable,
      LibraryStateRow,
      $$LibraryStateTableFilterComposer,
      $$LibraryStateTableOrderingComposer,
      $$LibraryStateTableAnnotationComposer,
      $$LibraryStateTableCreateCompanionBuilder,
      $$LibraryStateTableUpdateCompanionBuilder,
      (
        LibraryStateRow,
        BaseReferences<_$LibraryDb, $LibraryStateTable, LibraryStateRow>,
      ),
      LibraryStateRow,
      PrefetchHooks Function()
    >;

class $LibraryDbManager {
  final _$LibraryDb _db;
  $LibraryDbManager(this._db);
  $$ScoresTableTableManager get scores =>
      $$ScoresTableTableManager(_db, _db.scores);
  $$ScoreLibrariesTableTableManager get scoreLibraries =>
      $$ScoreLibrariesTableTableManager(_db, _db.scoreLibraries);
  $$MusicLibrariesTableTableManager get musicLibraries =>
      $$MusicLibrariesTableTableManager(_db, _db.musicLibraries);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$CategoryValuesTableTableManager get categoryValues =>
      $$CategoryValuesTableTableManager(_db, _db.categoryValues);
  $$ScoreValuesTableTableManager get scoreValues =>
      $$ScoreValuesTableTableManager(_db, _db.scoreValues);
  $$SetlistsTableTableManager get setlists =>
      $$SetlistsTableTableManager(_db, _db.setlists);
  $$SetlistEntriesTableTableManager get setlistEntries =>
      $$SetlistEntriesTableTableManager(_db, _db.setlistEntries);
  $$TombstonesTableTableManager get tombstones =>
      $$TombstonesTableTableManager(_db, _db.tombstones);
  $$LibraryStateTableTableManager get libraryState =>
      $$LibraryStateTableTableManager(_db, _db.libraryState);
}
