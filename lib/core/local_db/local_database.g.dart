// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_database.dart';

// ignore_for_file: type=lint
class $LocalRowsTable extends LocalRows
    with TableInfo<$LocalRowsTable, LocalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stampMeta = const VerificationMeta('stamp');
  @override
  late final GeneratedColumn<String> stamp = GeneratedColumn<String>(
    'stamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _writtenAtMeta = const VerificationMeta(
    'writtenAt',
  );
  @override
  late final GeneratedColumn<int> writtenAt = GeneratedColumn<int>(
    'written_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    kind,
    id,
    spaceId,
    stamp,
    body,
    writtenAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalRow> instance, {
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
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('stamp')) {
      context.handle(
        _stampMeta,
        stamp.isAcceptableOrUnknown(data['stamp']!, _stampMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('written_at')) {
      context.handle(
        _writtenAtMeta,
        writtenAt.isAcceptableOrUnknown(data['written_at']!, _writtenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_writtenAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, id};
  @override
  LocalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalRow(
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      stamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stamp'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      writtenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}written_at'],
      )!,
    );
  }

  @override
  $LocalRowsTable createAlias(String alias) {
    return $LocalRowsTable(attachedDatabase, alias);
  }
}

class LocalRow extends DataClass implements Insertable<LocalRow> {
  final String kind;
  final String id;
  final String spaceId;

  /// `updated_at` from the sync manifest that brought the row; empty means
  /// "fetch it again" (it was changed on this phone).
  final String stamp;
  final String body;

  /// Milliseconds since epoch when this phone wrote the row.
  final int writtenAt;
  const LocalRow({
    required this.kind,
    required this.id,
    required this.spaceId,
    required this.stamp,
    required this.body,
    required this.writtenAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kind'] = Variable<String>(kind);
    map['id'] = Variable<String>(id);
    map['space_id'] = Variable<String>(spaceId);
    map['stamp'] = Variable<String>(stamp);
    map['body'] = Variable<String>(body);
    map['written_at'] = Variable<int>(writtenAt);
    return map;
  }

  LocalRowsCompanion toCompanion(bool nullToAbsent) {
    return LocalRowsCompanion(
      kind: Value(kind),
      id: Value(id),
      spaceId: Value(spaceId),
      stamp: Value(stamp),
      body: Value(body),
      writtenAt: Value(writtenAt),
    );
  }

  factory LocalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalRow(
      kind: serializer.fromJson<String>(json['kind']),
      id: serializer.fromJson<String>(json['id']),
      spaceId: serializer.fromJson<String>(json['spaceId']),
      stamp: serializer.fromJson<String>(json['stamp']),
      body: serializer.fromJson<String>(json['body']),
      writtenAt: serializer.fromJson<int>(json['writtenAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(kind),
      'id': serializer.toJson<String>(id),
      'spaceId': serializer.toJson<String>(spaceId),
      'stamp': serializer.toJson<String>(stamp),
      'body': serializer.toJson<String>(body),
      'writtenAt': serializer.toJson<int>(writtenAt),
    };
  }

  LocalRow copyWith({
    String? kind,
    String? id,
    String? spaceId,
    String? stamp,
    String? body,
    int? writtenAt,
  }) => LocalRow(
    kind: kind ?? this.kind,
    id: id ?? this.id,
    spaceId: spaceId ?? this.spaceId,
    stamp: stamp ?? this.stamp,
    body: body ?? this.body,
    writtenAt: writtenAt ?? this.writtenAt,
  );
  LocalRow copyWithCompanion(LocalRowsCompanion data) {
    return LocalRow(
      kind: data.kind.present ? data.kind.value : this.kind,
      id: data.id.present ? data.id.value : this.id,
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      stamp: data.stamp.present ? data.stamp.value : this.stamp,
      body: data.body.present ? data.body.value : this.body,
      writtenAt: data.writtenAt.present ? data.writtenAt.value : this.writtenAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalRow(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('spaceId: $spaceId, ')
          ..write('stamp: $stamp, ')
          ..write('body: $body, ')
          ..write('writtenAt: $writtenAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, id, spaceId, stamp, body, writtenAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalRow &&
          other.kind == this.kind &&
          other.id == this.id &&
          other.spaceId == this.spaceId &&
          other.stamp == this.stamp &&
          other.body == this.body &&
          other.writtenAt == this.writtenAt);
}

class LocalRowsCompanion extends UpdateCompanion<LocalRow> {
  final Value<String> kind;
  final Value<String> id;
  final Value<String> spaceId;
  final Value<String> stamp;
  final Value<String> body;
  final Value<int> writtenAt;
  final Value<int> rowid;
  const LocalRowsCompanion({
    this.kind = const Value.absent(),
    this.id = const Value.absent(),
    this.spaceId = const Value.absent(),
    this.stamp = const Value.absent(),
    this.body = const Value.absent(),
    this.writtenAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalRowsCompanion.insert({
    required String kind,
    required String id,
    required String spaceId,
    this.stamp = const Value.absent(),
    required String body,
    required int writtenAt,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       id = Value(id),
       spaceId = Value(spaceId),
       body = Value(body),
       writtenAt = Value(writtenAt);
  static Insertable<LocalRow> custom({
    Expression<String>? kind,
    Expression<String>? id,
    Expression<String>? spaceId,
    Expression<String>? stamp,
    Expression<String>? body,
    Expression<int>? writtenAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (id != null) 'id': id,
      if (spaceId != null) 'space_id': spaceId,
      if (stamp != null) 'stamp': stamp,
      if (body != null) 'body': body,
      if (writtenAt != null) 'written_at': writtenAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalRowsCompanion copyWith({
    Value<String>? kind,
    Value<String>? id,
    Value<String>? spaceId,
    Value<String>? stamp,
    Value<String>? body,
    Value<int>? writtenAt,
    Value<int>? rowid,
  }) {
    return LocalRowsCompanion(
      kind: kind ?? this.kind,
      id: id ?? this.id,
      spaceId: spaceId ?? this.spaceId,
      stamp: stamp ?? this.stamp,
      body: body ?? this.body,
      writtenAt: writtenAt ?? this.writtenAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (stamp.present) {
      map['stamp'] = Variable<String>(stamp.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (writtenAt.present) {
      map['written_at'] = Variable<int>(writtenAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalRowsCompanion(')
          ..write('kind: $kind, ')
          ..write('id: $id, ')
          ..write('spaceId: $spaceId, ')
          ..write('stamp: $stamp, ')
          ..write('body: $body, ')
          ..write('writtenAt: $writtenAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxEntriesTable extends OutboxEntries
    with TableInfo<$OutboxEntriesTable, OutboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowKindMeta = const VerificationMeta(
    'rowKind',
  );
  @override
  late final GeneratedColumn<String> rowKind = GeneratedColumn<String>(
    'row_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<String> rowId = GeneratedColumn<String>(
    'row_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextTryAtMeta = const VerificationMeta(
    'nextTryAt',
  );
  @override
  late final GeneratedColumn<int> nextTryAt = GeneratedColumn<int>(
    'next_try_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorKindMeta = const VerificationMeta(
    'lastErrorKind',
  );
  @override
  late final GeneratedColumn<String> lastErrorKind = GeneratedColumn<String>(
    'last_error_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    op,
    rowKind,
    rowId,
    payload,
    createdAt,
    attempts,
    nextTryAt,
    lastErrorKind,
    state,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('row_kind')) {
      context.handle(
        _rowKindMeta,
        rowKind.isAcceptableOrUnknown(data['row_kind']!, _rowKindMeta),
      );
    } else if (isInserting) {
      context.missing(_rowKindMeta);
    }
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_try_at')) {
      context.handle(
        _nextTryAtMeta,
        nextTryAt.isAcceptableOrUnknown(data['next_try_at']!, _nextTryAtMeta),
      );
    }
    if (data.containsKey('last_error_kind')) {
      context.handle(
        _lastErrorKindMeta,
        lastErrorKind.isAcceptableOrUnknown(
          data['last_error_kind']!,
          _lastErrorKindMeta,
        ),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  OutboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxEntry(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      rowKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_kind'],
      )!,
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextTryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_try_at'],
      )!,
      lastErrorKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error_kind'],
      ),
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
    );
  }

  @override
  $OutboxEntriesTable createAlias(String alias) {
    return $OutboxEntriesTable(attachedDatabase, alias);
  }
}

class OutboxEntry extends DataClass implements Insertable<OutboxEntry> {
  final int seq;
  final String op;
  final String rowKind;
  final String rowId;
  final String payload;
  final int createdAt;
  final int attempts;
  final int nextTryAt;
  final String? lastErrorKind;

  /// `pending` or `failed` (the server refused it; the user can retry).
  final String state;
  const OutboxEntry({
    required this.seq,
    required this.op,
    required this.rowKind,
    required this.rowId,
    required this.payload,
    required this.createdAt,
    required this.attempts,
    required this.nextTryAt,
    this.lastErrorKind,
    required this.state,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['op'] = Variable<String>(op);
    map['row_kind'] = Variable<String>(rowKind);
    map['row_id'] = Variable<String>(rowId);
    map['payload'] = Variable<String>(payload);
    map['created_at'] = Variable<int>(createdAt);
    map['attempts'] = Variable<int>(attempts);
    map['next_try_at'] = Variable<int>(nextTryAt);
    if (!nullToAbsent || lastErrorKind != null) {
      map['last_error_kind'] = Variable<String>(lastErrorKind);
    }
    map['state'] = Variable<String>(state);
    return map;
  }

  OutboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return OutboxEntriesCompanion(
      seq: Value(seq),
      op: Value(op),
      rowKind: Value(rowKind),
      rowId: Value(rowId),
      payload: Value(payload),
      createdAt: Value(createdAt),
      attempts: Value(attempts),
      nextTryAt: Value(nextTryAt),
      lastErrorKind: lastErrorKind == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorKind),
      state: Value(state),
    );
  }

  factory OutboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxEntry(
      seq: serializer.fromJson<int>(json['seq']),
      op: serializer.fromJson<String>(json['op']),
      rowKind: serializer.fromJson<String>(json['rowKind']),
      rowId: serializer.fromJson<String>(json['rowId']),
      payload: serializer.fromJson<String>(json['payload']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextTryAt: serializer.fromJson<int>(json['nextTryAt']),
      lastErrorKind: serializer.fromJson<String?>(json['lastErrorKind']),
      state: serializer.fromJson<String>(json['state']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'op': serializer.toJson<String>(op),
      'rowKind': serializer.toJson<String>(rowKind),
      'rowId': serializer.toJson<String>(rowId),
      'payload': serializer.toJson<String>(payload),
      'createdAt': serializer.toJson<int>(createdAt),
      'attempts': serializer.toJson<int>(attempts),
      'nextTryAt': serializer.toJson<int>(nextTryAt),
      'lastErrorKind': serializer.toJson<String?>(lastErrorKind),
      'state': serializer.toJson<String>(state),
    };
  }

  OutboxEntry copyWith({
    int? seq,
    String? op,
    String? rowKind,
    String? rowId,
    String? payload,
    int? createdAt,
    int? attempts,
    int? nextTryAt,
    Value<String?> lastErrorKind = const Value.absent(),
    String? state,
  }) => OutboxEntry(
    seq: seq ?? this.seq,
    op: op ?? this.op,
    rowKind: rowKind ?? this.rowKind,
    rowId: rowId ?? this.rowId,
    payload: payload ?? this.payload,
    createdAt: createdAt ?? this.createdAt,
    attempts: attempts ?? this.attempts,
    nextTryAt: nextTryAt ?? this.nextTryAt,
    lastErrorKind: lastErrorKind.present
        ? lastErrorKind.value
        : this.lastErrorKind,
    state: state ?? this.state,
  );
  OutboxEntry copyWithCompanion(OutboxEntriesCompanion data) {
    return OutboxEntry(
      seq: data.seq.present ? data.seq.value : this.seq,
      op: data.op.present ? data.op.value : this.op,
      rowKind: data.rowKind.present ? data.rowKind.value : this.rowKind,
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      payload: data.payload.present ? data.payload.value : this.payload,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextTryAt: data.nextTryAt.present ? data.nextTryAt.value : this.nextTryAt,
      lastErrorKind: data.lastErrorKind.present
          ? data.lastErrorKind.value
          : this.lastErrorKind,
      state: data.state.present ? data.state.value : this.state,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntry(')
          ..write('seq: $seq, ')
          ..write('op: $op, ')
          ..write('rowKind: $rowKind, ')
          ..write('rowId: $rowId, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastErrorKind: $lastErrorKind, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seq,
    op,
    rowKind,
    rowId,
    payload,
    createdAt,
    attempts,
    nextTryAt,
    lastErrorKind,
    state,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxEntry &&
          other.seq == this.seq &&
          other.op == this.op &&
          other.rowKind == this.rowKind &&
          other.rowId == this.rowId &&
          other.payload == this.payload &&
          other.createdAt == this.createdAt &&
          other.attempts == this.attempts &&
          other.nextTryAt == this.nextTryAt &&
          other.lastErrorKind == this.lastErrorKind &&
          other.state == this.state);
}

class OutboxEntriesCompanion extends UpdateCompanion<OutboxEntry> {
  final Value<int> seq;
  final Value<String> op;
  final Value<String> rowKind;
  final Value<String> rowId;
  final Value<String> payload;
  final Value<int> createdAt;
  final Value<int> attempts;
  final Value<int> nextTryAt;
  final Value<String?> lastErrorKind;
  final Value<String> state;
  const OutboxEntriesCompanion({
    this.seq = const Value.absent(),
    this.op = const Value.absent(),
    this.rowKind = const Value.absent(),
    this.rowId = const Value.absent(),
    this.payload = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.lastErrorKind = const Value.absent(),
    this.state = const Value.absent(),
  });
  OutboxEntriesCompanion.insert({
    this.seq = const Value.absent(),
    required String op,
    required String rowKind,
    required String rowId,
    required String payload,
    required int createdAt,
    this.attempts = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.lastErrorKind = const Value.absent(),
    this.state = const Value.absent(),
  }) : op = Value(op),
       rowKind = Value(rowKind),
       rowId = Value(rowId),
       payload = Value(payload),
       createdAt = Value(createdAt);
  static Insertable<OutboxEntry> custom({
    Expression<int>? seq,
    Expression<String>? op,
    Expression<String>? rowKind,
    Expression<String>? rowId,
    Expression<String>? payload,
    Expression<int>? createdAt,
    Expression<int>? attempts,
    Expression<int>? nextTryAt,
    Expression<String>? lastErrorKind,
    Expression<String>? state,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (op != null) 'op': op,
      if (rowKind != null) 'row_kind': rowKind,
      if (rowId != null) 'row_id': rowId,
      if (payload != null) 'payload': payload,
      if (createdAt != null) 'created_at': createdAt,
      if (attempts != null) 'attempts': attempts,
      if (nextTryAt != null) 'next_try_at': nextTryAt,
      if (lastErrorKind != null) 'last_error_kind': lastErrorKind,
      if (state != null) 'state': state,
    });
  }

  OutboxEntriesCompanion copyWith({
    Value<int>? seq,
    Value<String>? op,
    Value<String>? rowKind,
    Value<String>? rowId,
    Value<String>? payload,
    Value<int>? createdAt,
    Value<int>? attempts,
    Value<int>? nextTryAt,
    Value<String?>? lastErrorKind,
    Value<String>? state,
  }) {
    return OutboxEntriesCompanion(
      seq: seq ?? this.seq,
      op: op ?? this.op,
      rowKind: rowKind ?? this.rowKind,
      rowId: rowId ?? this.rowId,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
      attempts: attempts ?? this.attempts,
      nextTryAt: nextTryAt ?? this.nextTryAt,
      lastErrorKind: lastErrorKind ?? this.lastErrorKind,
      state: state ?? this.state,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (rowKind.present) {
      map['row_kind'] = Variable<String>(rowKind.value);
    }
    if (rowId.present) {
      map['row_id'] = Variable<String>(rowId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextTryAt.present) {
      map['next_try_at'] = Variable<int>(nextTryAt.value);
    }
    if (lastErrorKind.present) {
      map['last_error_kind'] = Variable<String>(lastErrorKind.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxEntriesCompanion(')
          ..write('seq: $seq, ')
          ..write('op: $op, ')
          ..write('rowKind: $rowKind, ')
          ..write('rowId: $rowId, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastErrorKind: $lastErrorKind, ')
          ..write('state: $state')
          ..write(')'))
        .toString();
  }
}

class $SyncMetaTable extends SyncMeta
    with TableInfo<$SyncMetaTable, SyncMetaData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetaTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'sync_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncMetaData> instance, {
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
  SyncMetaData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetaData(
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
  $SyncMetaTable createAlias(String alias) {
    return $SyncMetaTable(attachedDatabase, alias);
  }
}

class SyncMetaData extends DataClass implements Insertable<SyncMetaData> {
  final String key;
  final String value;
  const SyncMetaData({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SyncMetaCompanion toCompanion(bool nullToAbsent) {
    return SyncMetaCompanion(key: Value(key), value: Value(value));
  }

  factory SyncMetaData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetaData(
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

  SyncMetaData copyWith({String? key, String? value}) =>
      SyncMetaData(key: key ?? this.key, value: value ?? this.value);
  SyncMetaData copyWithCompanion(SyncMetaCompanion data) {
    return SyncMetaData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetaData(')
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
      (other is SyncMetaData &&
          other.key == this.key &&
          other.value == this.value);
}

class SyncMetaCompanion extends UpdateCompanion<SyncMetaData> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SyncMetaCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncMetaCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SyncMetaData> custom({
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

  SyncMetaCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return SyncMetaCompanion(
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
    return (StringBuffer('SyncMetaCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ListeningTable extends Listening
    with TableInfo<$ListeningTable, ListeningData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ListeningTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta(
    'storyId',
  );
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<int> finishedAt = GeneratedColumn<int>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    storyId,
    positionMs,
    finishedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'listening';
  @override
  VerificationContext validateIntegrity(
    Insertable<ListeningData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(
        _storyIdMeta,
        storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId};
  @override
  ListeningData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ListeningData(
      storyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story_id'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}finished_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ListeningTable createAlias(String alias) {
    return $ListeningTable(attachedDatabase, alias);
  }
}

class ListeningData extends DataClass implements Insertable<ListeningData> {
  final String storyId;
  final int positionMs;
  final int? finishedAt;
  final int updatedAt;
  const ListeningData({
    required this.storyId,
    required this.positionMs,
    this.finishedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    map['position_ms'] = Variable<int>(positionMs);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<int>(finishedAt);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ListeningCompanion toCompanion(bool nullToAbsent) {
    return ListeningCompanion(
      storyId: Value(storyId),
      positionMs: Value(positionMs),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory ListeningData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ListeningData(
      storyId: serializer.fromJson<String>(json['storyId']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      finishedAt: serializer.fromJson<int?>(json['finishedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'positionMs': serializer.toJson<int>(positionMs),
      'finishedAt': serializer.toJson<int?>(finishedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ListeningData copyWith({
    String? storyId,
    int? positionMs,
    Value<int?> finishedAt = const Value.absent(),
    int? updatedAt,
  }) => ListeningData(
    storyId: storyId ?? this.storyId,
    positionMs: positionMs ?? this.positionMs,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ListeningData copyWithCompanion(ListeningCompanion data) {
    return ListeningData(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ListeningData(')
          ..write('storyId: $storyId, ')
          ..write('positionMs: $positionMs, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storyId, positionMs, finishedAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ListeningData &&
          other.storyId == this.storyId &&
          other.positionMs == this.positionMs &&
          other.finishedAt == this.finishedAt &&
          other.updatedAt == this.updatedAt);
}

class ListeningCompanion extends UpdateCompanion<ListeningData> {
  final Value<String> storyId;
  final Value<int> positionMs;
  final Value<int?> finishedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ListeningCompanion({
    this.storyId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ListeningCompanion.insert({
    required String storyId,
    this.positionMs = const Value.absent(),
    this.finishedAt = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       updatedAt = Value(updatedAt);
  static Insertable<ListeningData> custom({
    Expression<String>? storyId,
    Expression<int>? positionMs,
    Expression<int>? finishedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (positionMs != null) 'position_ms': positionMs,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ListeningCompanion copyWith({
    Value<String>? storyId,
    Value<int>? positionMs,
    Value<int?>? finishedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ListeningCompanion(
      storyId: storyId ?? this.storyId,
      positionMs: positionMs ?? this.positionMs,
      finishedAt: finishedAt ?? this.finishedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<int>(finishedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ListeningCompanion(')
          ..write('storyId: $storyId, ')
          ..write('positionMs: $positionMs, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransfersTable extends Transfers
    with TableInfo<$TransfersTable, TransferRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta(
    'storyId',
  );
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _draftIdMeta = const VerificationMeta(
    'draftId',
  );
  @override
  late final GeneratedColumn<String> draftId = GeneratedColumn<String>(
    'draft_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _spaceIdMeta = const VerificationMeta(
    'spaceId',
  );
  @override
  late final GeneratedColumn<String> spaceId = GeneratedColumn<String>(
    'space_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storyMeta = const VerificationMeta('story');
  @override
  late final GeneratedColumn<String> story = GeneratedColumn<String>(
    'story',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wavPathMeta = const VerificationMeta(
    'wavPath',
  );
  @override
  late final GeneratedColumn<String> wavPath = GeneratedColumn<String>(
    'wav_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _storagePathMeta = const VerificationMeta(
    'storagePath',
  );
  @override
  late final GeneratedColumn<String> storagePath = GeneratedColumn<String>(
    'storage_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _compressedMeta = const VerificationMeta(
    'compressed',
  );
  @override
  late final GeneratedColumn<bool> compressed = GeneratedColumn<bool>(
    'compressed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("compressed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _stageMeta = const VerificationMeta('stage');
  @override
  late final GeneratedColumn<String> stage = GeneratedColumn<String>(
    'stage',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextTryAtMeta = const VerificationMeta(
    'nextTryAt',
  );
  @override
  late final GeneratedColumn<int> nextTryAt = GeneratedColumn<int>(
    'next_try_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorKindMeta = const VerificationMeta(
    'lastErrorKind',
  );
  @override
  late final GeneratedColumn<String> lastErrorKind = GeneratedColumn<String>(
    'last_error_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reuploadedMeta = const VerificationMeta(
    'reuploaded',
  );
  @override
  late final GeneratedColumn<bool> reuploaded = GeneratedColumn<bool>(
    'reuploaded',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reuploaded" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    storyId,
    draftId,
    spaceId,
    story,
    wavPath,
    filePath,
    contentType,
    bytes,
    storagePath,
    compressed,
    stage,
    attempts,
    nextTryAt,
    lastErrorKind,
    reuploaded,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transfers';
  @override
  VerificationContext validateIntegrity(
    Insertable<TransferRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(
        _storyIdMeta,
        storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('draft_id')) {
      context.handle(
        _draftIdMeta,
        draftId.isAcceptableOrUnknown(data['draft_id']!, _draftIdMeta),
      );
    } else if (isInserting) {
      context.missing(_draftIdMeta);
    }
    if (data.containsKey('space_id')) {
      context.handle(
        _spaceIdMeta,
        spaceId.isAcceptableOrUnknown(data['space_id']!, _spaceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_spaceIdMeta);
    }
    if (data.containsKey('story')) {
      context.handle(
        _storyMeta,
        story.isAcceptableOrUnknown(data['story']!, _storyMeta),
      );
    } else if (isInserting) {
      context.missing(_storyMeta);
    }
    if (data.containsKey('wav_path')) {
      context.handle(
        _wavPathMeta,
        wavPath.isAcceptableOrUnknown(data['wav_path']!, _wavPathMeta),
      );
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    }
    if (data.containsKey('storage_path')) {
      context.handle(
        _storagePathMeta,
        storagePath.isAcceptableOrUnknown(
          data['storage_path']!,
          _storagePathMeta,
        ),
      );
    }
    if (data.containsKey('compressed')) {
      context.handle(
        _compressedMeta,
        compressed.isAcceptableOrUnknown(data['compressed']!, _compressedMeta),
      );
    }
    if (data.containsKey('stage')) {
      context.handle(
        _stageMeta,
        stage.isAcceptableOrUnknown(data['stage']!, _stageMeta),
      );
    } else if (isInserting) {
      context.missing(_stageMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_try_at')) {
      context.handle(
        _nextTryAtMeta,
        nextTryAt.isAcceptableOrUnknown(data['next_try_at']!, _nextTryAtMeta),
      );
    }
    if (data.containsKey('last_error_kind')) {
      context.handle(
        _lastErrorKindMeta,
        lastErrorKind.isAcceptableOrUnknown(
          data['last_error_kind']!,
          _lastErrorKindMeta,
        ),
      );
    }
    if (data.containsKey('reuploaded')) {
      context.handle(
        _reuploadedMeta,
        reuploaded.isAcceptableOrUnknown(data['reuploaded']!, _reuploadedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId};
  @override
  TransferRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TransferRow(
      storyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story_id'],
      )!,
      draftId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}draft_id'],
      )!,
      spaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}space_id'],
      )!,
      story: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story'],
      )!,
      wavPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wav_path'],
      ),
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      ),
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      ),
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes'],
      ),
      storagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_path'],
      ),
      compressed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}compressed'],
      )!,
      stage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stage'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextTryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_try_at'],
      )!,
      lastErrorKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error_kind'],
      ),
      reuploaded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reuploaded'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TransfersTable createAlias(String alias) {
    return $TransfersTable(attachedDatabase, alias);
  }
}

class TransferRow extends DataClass implements Insertable<TransferRow> {
  final String storyId;
  final String draftId;
  final String spaceId;

  /// The story as JSON, in the shape of the backend row.
  final String story;

  /// The joined WAV, while there is one (the player can use it).
  final String? wavPath;
  final String? filePath;
  final String? contentType;
  final int? bytes;
  final String? storagePath;
  final bool compressed;
  final String stage;
  final int attempts;
  final int nextTryAt;
  final String? lastErrorKind;
  final bool reuploaded;
  final int createdAt;
  final int updatedAt;
  const TransferRow({
    required this.storyId,
    required this.draftId,
    required this.spaceId,
    required this.story,
    this.wavPath,
    this.filePath,
    this.contentType,
    this.bytes,
    this.storagePath,
    required this.compressed,
    required this.stage,
    required this.attempts,
    required this.nextTryAt,
    this.lastErrorKind,
    required this.reuploaded,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    map['draft_id'] = Variable<String>(draftId);
    map['space_id'] = Variable<String>(spaceId);
    map['story'] = Variable<String>(story);
    if (!nullToAbsent || wavPath != null) {
      map['wav_path'] = Variable<String>(wavPath);
    }
    if (!nullToAbsent || filePath != null) {
      map['file_path'] = Variable<String>(filePath);
    }
    if (!nullToAbsent || contentType != null) {
      map['content_type'] = Variable<String>(contentType);
    }
    if (!nullToAbsent || bytes != null) {
      map['bytes'] = Variable<int>(bytes);
    }
    if (!nullToAbsent || storagePath != null) {
      map['storage_path'] = Variable<String>(storagePath);
    }
    map['compressed'] = Variable<bool>(compressed);
    map['stage'] = Variable<String>(stage);
    map['attempts'] = Variable<int>(attempts);
    map['next_try_at'] = Variable<int>(nextTryAt);
    if (!nullToAbsent || lastErrorKind != null) {
      map['last_error_kind'] = Variable<String>(lastErrorKind);
    }
    map['reuploaded'] = Variable<bool>(reuploaded);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  TransfersCompanion toCompanion(bool nullToAbsent) {
    return TransfersCompanion(
      storyId: Value(storyId),
      draftId: Value(draftId),
      spaceId: Value(spaceId),
      story: Value(story),
      wavPath: wavPath == null && nullToAbsent
          ? const Value.absent()
          : Value(wavPath),
      filePath: filePath == null && nullToAbsent
          ? const Value.absent()
          : Value(filePath),
      contentType: contentType == null && nullToAbsent
          ? const Value.absent()
          : Value(contentType),
      bytes: bytes == null && nullToAbsent
          ? const Value.absent()
          : Value(bytes),
      storagePath: storagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(storagePath),
      compressed: Value(compressed),
      stage: Value(stage),
      attempts: Value(attempts),
      nextTryAt: Value(nextTryAt),
      lastErrorKind: lastErrorKind == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorKind),
      reuploaded: Value(reuploaded),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory TransferRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TransferRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      draftId: serializer.fromJson<String>(json['draftId']),
      spaceId: serializer.fromJson<String>(json['spaceId']),
      story: serializer.fromJson<String>(json['story']),
      wavPath: serializer.fromJson<String?>(json['wavPath']),
      filePath: serializer.fromJson<String?>(json['filePath']),
      contentType: serializer.fromJson<String?>(json['contentType']),
      bytes: serializer.fromJson<int?>(json['bytes']),
      storagePath: serializer.fromJson<String?>(json['storagePath']),
      compressed: serializer.fromJson<bool>(json['compressed']),
      stage: serializer.fromJson<String>(json['stage']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextTryAt: serializer.fromJson<int>(json['nextTryAt']),
      lastErrorKind: serializer.fromJson<String?>(json['lastErrorKind']),
      reuploaded: serializer.fromJson<bool>(json['reuploaded']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'draftId': serializer.toJson<String>(draftId),
      'spaceId': serializer.toJson<String>(spaceId),
      'story': serializer.toJson<String>(story),
      'wavPath': serializer.toJson<String?>(wavPath),
      'filePath': serializer.toJson<String?>(filePath),
      'contentType': serializer.toJson<String?>(contentType),
      'bytes': serializer.toJson<int?>(bytes),
      'storagePath': serializer.toJson<String?>(storagePath),
      'compressed': serializer.toJson<bool>(compressed),
      'stage': serializer.toJson<String>(stage),
      'attempts': serializer.toJson<int>(attempts),
      'nextTryAt': serializer.toJson<int>(nextTryAt),
      'lastErrorKind': serializer.toJson<String?>(lastErrorKind),
      'reuploaded': serializer.toJson<bool>(reuploaded),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  TransferRow copyWith({
    String? storyId,
    String? draftId,
    String? spaceId,
    String? story,
    Value<String?> wavPath = const Value.absent(),
    Value<String?> filePath = const Value.absent(),
    Value<String?> contentType = const Value.absent(),
    Value<int?> bytes = const Value.absent(),
    Value<String?> storagePath = const Value.absent(),
    bool? compressed,
    String? stage,
    int? attempts,
    int? nextTryAt,
    Value<String?> lastErrorKind = const Value.absent(),
    bool? reuploaded,
    int? createdAt,
    int? updatedAt,
  }) => TransferRow(
    storyId: storyId ?? this.storyId,
    draftId: draftId ?? this.draftId,
    spaceId: spaceId ?? this.spaceId,
    story: story ?? this.story,
    wavPath: wavPath.present ? wavPath.value : this.wavPath,
    filePath: filePath.present ? filePath.value : this.filePath,
    contentType: contentType.present ? contentType.value : this.contentType,
    bytes: bytes.present ? bytes.value : this.bytes,
    storagePath: storagePath.present ? storagePath.value : this.storagePath,
    compressed: compressed ?? this.compressed,
    stage: stage ?? this.stage,
    attempts: attempts ?? this.attempts,
    nextTryAt: nextTryAt ?? this.nextTryAt,
    lastErrorKind: lastErrorKind.present
        ? lastErrorKind.value
        : this.lastErrorKind,
    reuploaded: reuploaded ?? this.reuploaded,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TransferRow copyWithCompanion(TransfersCompanion data) {
    return TransferRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      draftId: data.draftId.present ? data.draftId.value : this.draftId,
      spaceId: data.spaceId.present ? data.spaceId.value : this.spaceId,
      story: data.story.present ? data.story.value : this.story,
      wavPath: data.wavPath.present ? data.wavPath.value : this.wavPath,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      storagePath: data.storagePath.present
          ? data.storagePath.value
          : this.storagePath,
      compressed: data.compressed.present
          ? data.compressed.value
          : this.compressed,
      stage: data.stage.present ? data.stage.value : this.stage,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextTryAt: data.nextTryAt.present ? data.nextTryAt.value : this.nextTryAt,
      lastErrorKind: data.lastErrorKind.present
          ? data.lastErrorKind.value
          : this.lastErrorKind,
      reuploaded: data.reuploaded.present
          ? data.reuploaded.value
          : this.reuploaded,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TransferRow(')
          ..write('storyId: $storyId, ')
          ..write('draftId: $draftId, ')
          ..write('spaceId: $spaceId, ')
          ..write('story: $story, ')
          ..write('wavPath: $wavPath, ')
          ..write('filePath: $filePath, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('storagePath: $storagePath, ')
          ..write('compressed: $compressed, ')
          ..write('stage: $stage, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastErrorKind: $lastErrorKind, ')
          ..write('reuploaded: $reuploaded, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    storyId,
    draftId,
    spaceId,
    story,
    wavPath,
    filePath,
    contentType,
    bytes,
    storagePath,
    compressed,
    stage,
    attempts,
    nextTryAt,
    lastErrorKind,
    reuploaded,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TransferRow &&
          other.storyId == this.storyId &&
          other.draftId == this.draftId &&
          other.spaceId == this.spaceId &&
          other.story == this.story &&
          other.wavPath == this.wavPath &&
          other.filePath == this.filePath &&
          other.contentType == this.contentType &&
          other.bytes == this.bytes &&
          other.storagePath == this.storagePath &&
          other.compressed == this.compressed &&
          other.stage == this.stage &&
          other.attempts == this.attempts &&
          other.nextTryAt == this.nextTryAt &&
          other.lastErrorKind == this.lastErrorKind &&
          other.reuploaded == this.reuploaded &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class TransfersCompanion extends UpdateCompanion<TransferRow> {
  final Value<String> storyId;
  final Value<String> draftId;
  final Value<String> spaceId;
  final Value<String> story;
  final Value<String?> wavPath;
  final Value<String?> filePath;
  final Value<String?> contentType;
  final Value<int?> bytes;
  final Value<String?> storagePath;
  final Value<bool> compressed;
  final Value<String> stage;
  final Value<int> attempts;
  final Value<int> nextTryAt;
  final Value<String?> lastErrorKind;
  final Value<bool> reuploaded;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const TransfersCompanion({
    this.storyId = const Value.absent(),
    this.draftId = const Value.absent(),
    this.spaceId = const Value.absent(),
    this.story = const Value.absent(),
    this.wavPath = const Value.absent(),
    this.filePath = const Value.absent(),
    this.contentType = const Value.absent(),
    this.bytes = const Value.absent(),
    this.storagePath = const Value.absent(),
    this.compressed = const Value.absent(),
    this.stage = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.lastErrorKind = const Value.absent(),
    this.reuploaded = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransfersCompanion.insert({
    required String storyId,
    required String draftId,
    required String spaceId,
    required String story,
    this.wavPath = const Value.absent(),
    this.filePath = const Value.absent(),
    this.contentType = const Value.absent(),
    this.bytes = const Value.absent(),
    this.storagePath = const Value.absent(),
    this.compressed = const Value.absent(),
    required String stage,
    this.attempts = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.lastErrorKind = const Value.absent(),
    this.reuploaded = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       draftId = Value(draftId),
       spaceId = Value(spaceId),
       story = Value(story),
       stage = Value(stage),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<TransferRow> custom({
    Expression<String>? storyId,
    Expression<String>? draftId,
    Expression<String>? spaceId,
    Expression<String>? story,
    Expression<String>? wavPath,
    Expression<String>? filePath,
    Expression<String>? contentType,
    Expression<int>? bytes,
    Expression<String>? storagePath,
    Expression<bool>? compressed,
    Expression<String>? stage,
    Expression<int>? attempts,
    Expression<int>? nextTryAt,
    Expression<String>? lastErrorKind,
    Expression<bool>? reuploaded,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (draftId != null) 'draft_id': draftId,
      if (spaceId != null) 'space_id': spaceId,
      if (story != null) 'story': story,
      if (wavPath != null) 'wav_path': wavPath,
      if (filePath != null) 'file_path': filePath,
      if (contentType != null) 'content_type': contentType,
      if (bytes != null) 'bytes': bytes,
      if (storagePath != null) 'storage_path': storagePath,
      if (compressed != null) 'compressed': compressed,
      if (stage != null) 'stage': stage,
      if (attempts != null) 'attempts': attempts,
      if (nextTryAt != null) 'next_try_at': nextTryAt,
      if (lastErrorKind != null) 'last_error_kind': lastErrorKind,
      if (reuploaded != null) 'reuploaded': reuploaded,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransfersCompanion copyWith({
    Value<String>? storyId,
    Value<String>? draftId,
    Value<String>? spaceId,
    Value<String>? story,
    Value<String?>? wavPath,
    Value<String?>? filePath,
    Value<String?>? contentType,
    Value<int?>? bytes,
    Value<String?>? storagePath,
    Value<bool>? compressed,
    Value<String>? stage,
    Value<int>? attempts,
    Value<int>? nextTryAt,
    Value<String?>? lastErrorKind,
    Value<bool>? reuploaded,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return TransfersCompanion(
      storyId: storyId ?? this.storyId,
      draftId: draftId ?? this.draftId,
      spaceId: spaceId ?? this.spaceId,
      story: story ?? this.story,
      wavPath: wavPath ?? this.wavPath,
      filePath: filePath ?? this.filePath,
      contentType: contentType ?? this.contentType,
      bytes: bytes ?? this.bytes,
      storagePath: storagePath ?? this.storagePath,
      compressed: compressed ?? this.compressed,
      stage: stage ?? this.stage,
      attempts: attempts ?? this.attempts,
      nextTryAt: nextTryAt ?? this.nextTryAt,
      lastErrorKind: lastErrorKind ?? this.lastErrorKind,
      reuploaded: reuploaded ?? this.reuploaded,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (draftId.present) {
      map['draft_id'] = Variable<String>(draftId.value);
    }
    if (spaceId.present) {
      map['space_id'] = Variable<String>(spaceId.value);
    }
    if (story.present) {
      map['story'] = Variable<String>(story.value);
    }
    if (wavPath.present) {
      map['wav_path'] = Variable<String>(wavPath.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (storagePath.present) {
      map['storage_path'] = Variable<String>(storagePath.value);
    }
    if (compressed.present) {
      map['compressed'] = Variable<bool>(compressed.value);
    }
    if (stage.present) {
      map['stage'] = Variable<String>(stage.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextTryAt.present) {
      map['next_try_at'] = Variable<int>(nextTryAt.value);
    }
    if (lastErrorKind.present) {
      map['last_error_kind'] = Variable<String>(lastErrorKind.value);
    }
    if (reuploaded.present) {
      map['reuploaded'] = Variable<bool>(reuploaded.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransfersCompanion(')
          ..write('storyId: $storyId, ')
          ..write('draftId: $draftId, ')
          ..write('spaceId: $spaceId, ')
          ..write('story: $story, ')
          ..write('wavPath: $wavPath, ')
          ..write('filePath: $filePath, ')
          ..write('contentType: $contentType, ')
          ..write('bytes: $bytes, ')
          ..write('storagePath: $storagePath, ')
          ..write('compressed: $compressed, ')
          ..write('stage: $stage, ')
          ..write('attempts: $attempts, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('lastErrorKind: $lastErrorKind, ')
          ..write('reuploaded: $reuploaded, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AudioFilesTable extends AudioFiles
    with TableInfo<$AudioFilesTable, AudioFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AudioFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta(
    'storyId',
  );
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<int> lastPlayedAt = GeneratedColumn<int>(
    'last_played_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    storyId,
    path,
    bytes,
    source,
    pinned,
    lastPlayedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audio_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<AudioFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(
        _storyIdMeta,
        storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
        _bytesMeta,
        bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta),
      );
    } else if (isInserting) {
      context.missing(_bytesMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId};
  @override
  AudioFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AudioFileRow(
      storyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story_id'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      bytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_played_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AudioFilesTable createAlias(String alias) {
    return $AudioFilesTable(attachedDatabase, alias);
  }
}

class AudioFileRow extends DataClass implements Insertable<AudioFileRow> {
  final String storyId;

  /// Relative to the app support directory.
  final String path;
  final int bytes;

  /// `own` (recorded here) or `downloaded`.
  final String source;
  final bool pinned;
  final int? lastPlayedAt;
  final int createdAt;
  const AudioFileRow({
    required this.storyId,
    required this.path,
    required this.bytes,
    required this.source,
    required this.pinned,
    this.lastPlayedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    map['path'] = Variable<String>(path);
    map['bytes'] = Variable<int>(bytes);
    map['source'] = Variable<String>(source);
    map['pinned'] = Variable<bool>(pinned);
    if (!nullToAbsent || lastPlayedAt != null) {
      map['last_played_at'] = Variable<int>(lastPlayedAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  AudioFilesCompanion toCompanion(bool nullToAbsent) {
    return AudioFilesCompanion(
      storyId: Value(storyId),
      path: Value(path),
      bytes: Value(bytes),
      source: Value(source),
      pinned: Value(pinned),
      lastPlayedAt: lastPlayedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPlayedAt),
      createdAt: Value(createdAt),
    );
  }

  factory AudioFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AudioFileRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      path: serializer.fromJson<String>(json['path']),
      bytes: serializer.fromJson<int>(json['bytes']),
      source: serializer.fromJson<String>(json['source']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      lastPlayedAt: serializer.fromJson<int?>(json['lastPlayedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'path': serializer.toJson<String>(path),
      'bytes': serializer.toJson<int>(bytes),
      'source': serializer.toJson<String>(source),
      'pinned': serializer.toJson<bool>(pinned),
      'lastPlayedAt': serializer.toJson<int?>(lastPlayedAt),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  AudioFileRow copyWith({
    String? storyId,
    String? path,
    int? bytes,
    String? source,
    bool? pinned,
    Value<int?> lastPlayedAt = const Value.absent(),
    int? createdAt,
  }) => AudioFileRow(
    storyId: storyId ?? this.storyId,
    path: path ?? this.path,
    bytes: bytes ?? this.bytes,
    source: source ?? this.source,
    pinned: pinned ?? this.pinned,
    lastPlayedAt: lastPlayedAt.present ? lastPlayedAt.value : this.lastPlayedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  AudioFileRow copyWithCompanion(AudioFilesCompanion data) {
    return AudioFileRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      path: data.path.present ? data.path.value : this.path,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      source: data.source.present ? data.source.value : this.source,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AudioFileRow(')
          ..write('storyId: $storyId, ')
          ..write('path: $path, ')
          ..write('bytes: $bytes, ')
          ..write('source: $source, ')
          ..write('pinned: $pinned, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    storyId,
    path,
    bytes,
    source,
    pinned,
    lastPlayedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AudioFileRow &&
          other.storyId == this.storyId &&
          other.path == this.path &&
          other.bytes == this.bytes &&
          other.source == this.source &&
          other.pinned == this.pinned &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.createdAt == this.createdAt);
}

class AudioFilesCompanion extends UpdateCompanion<AudioFileRow> {
  final Value<String> storyId;
  final Value<String> path;
  final Value<int> bytes;
  final Value<String> source;
  final Value<bool> pinned;
  final Value<int?> lastPlayedAt;
  final Value<int> createdAt;
  final Value<int> rowid;
  const AudioFilesCompanion({
    this.storyId = const Value.absent(),
    this.path = const Value.absent(),
    this.bytes = const Value.absent(),
    this.source = const Value.absent(),
    this.pinned = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AudioFilesCompanion.insert({
    required String storyId,
    required String path,
    required int bytes,
    required String source,
    this.pinned = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       path = Value(path),
       bytes = Value(bytes),
       source = Value(source),
       createdAt = Value(createdAt);
  static Insertable<AudioFileRow> custom({
    Expression<String>? storyId,
    Expression<String>? path,
    Expression<int>? bytes,
    Expression<String>? source,
    Expression<bool>? pinned,
    Expression<int>? lastPlayedAt,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (path != null) 'path': path,
      if (bytes != null) 'bytes': bytes,
      if (source != null) 'source': source,
      if (pinned != null) 'pinned': pinned,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AudioFilesCompanion copyWith({
    Value<String>? storyId,
    Value<String>? path,
    Value<int>? bytes,
    Value<String>? source,
    Value<bool>? pinned,
    Value<int?>? lastPlayedAt,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return AudioFilesCompanion(
      storyId: storyId ?? this.storyId,
      path: path ?? this.path,
      bytes: bytes ?? this.bytes,
      source: source ?? this.source,
      pinned: pinned ?? this.pinned,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<int>(lastPlayedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AudioFilesCompanion(')
          ..write('storyId: $storyId, ')
          ..write('path: $path, ')
          ..write('bytes: $bytes, ')
          ..write('source: $source, ')
          ..write('pinned: $pinned, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AudioPinsTable extends AudioPins
    with TableInfo<$AudioPinsTable, AudioPinRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AudioPinsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [scope, targetId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audio_pins';
  @override
  VerificationContext validateIntegrity(
    Insertable<AudioPinRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scope, targetId};
  @override
  AudioPinRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AudioPinRow(
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AudioPinsTable createAlias(String alias) {
    return $AudioPinsTable(attachedDatabase, alias);
  }
}

class AudioPinRow extends DataClass implements Insertable<AudioPinRow> {
  /// `story`, `person` or `all`.
  final String scope;

  /// The story or person id; empty for `all`.
  final String targetId;
  final int createdAt;
  const AudioPinRow({
    required this.scope,
    required this.targetId,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scope'] = Variable<String>(scope);
    map['target_id'] = Variable<String>(targetId);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  AudioPinsCompanion toCompanion(bool nullToAbsent) {
    return AudioPinsCompanion(
      scope: Value(scope),
      targetId: Value(targetId),
      createdAt: Value(createdAt),
    );
  }

  factory AudioPinRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AudioPinRow(
      scope: serializer.fromJson<String>(json['scope']),
      targetId: serializer.fromJson<String>(json['targetId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scope': serializer.toJson<String>(scope),
      'targetId': serializer.toJson<String>(targetId),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  AudioPinRow copyWith({String? scope, String? targetId, int? createdAt}) =>
      AudioPinRow(
        scope: scope ?? this.scope,
        targetId: targetId ?? this.targetId,
        createdAt: createdAt ?? this.createdAt,
      );
  AudioPinRow copyWithCompanion(AudioPinsCompanion data) {
    return AudioPinRow(
      scope: data.scope.present ? data.scope.value : this.scope,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AudioPinRow(')
          ..write('scope: $scope, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scope, targetId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AudioPinRow &&
          other.scope == this.scope &&
          other.targetId == this.targetId &&
          other.createdAt == this.createdAt);
}

class AudioPinsCompanion extends UpdateCompanion<AudioPinRow> {
  final Value<String> scope;
  final Value<String> targetId;
  final Value<int> createdAt;
  final Value<int> rowid;
  const AudioPinsCompanion({
    this.scope = const Value.absent(),
    this.targetId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AudioPinsCompanion.insert({
    required String scope,
    required String targetId,
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : scope = Value(scope),
       targetId = Value(targetId),
       createdAt = Value(createdAt);
  static Insertable<AudioPinRow> custom({
    Expression<String>? scope,
    Expression<String>? targetId,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scope != null) 'scope': scope,
      if (targetId != null) 'target_id': targetId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AudioPinsCompanion copyWith({
    Value<String>? scope,
    Value<String>? targetId,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return AudioPinsCompanion(
      scope: scope ?? this.scope,
      targetId: targetId ?? this.targetId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AudioPinsCompanion(')
          ..write('scope: $scope, ')
          ..write('targetId: $targetId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MemoryFeedbackEntriesTable extends MemoryFeedbackEntries
    with TableInfo<$MemoryFeedbackEntriesTable, MemoryFeedbackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MemoryFeedbackEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _memoryKeyMeta = const VerificationMeta(
    'memoryKey',
  );
  @override
  late final GeneratedColumn<String> memoryKey = GeneratedColumn<String>(
    'memory_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hiddenAtMeta = const VerificationMeta(
    'hiddenAt',
  );
  @override
  late final GeneratedColumn<int> hiddenAt = GeneratedColumn<int>(
    'hidden_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fewerKindMeta = const VerificationMeta(
    'fewerKind',
  );
  @override
  late final GeneratedColumn<String> fewerKind = GeneratedColumn<String>(
    'fewer_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [memoryKey, hiddenAt, fewerKind];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'memory_feedback';
  @override
  VerificationContext validateIntegrity(
    Insertable<MemoryFeedbackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('memory_key')) {
      context.handle(
        _memoryKeyMeta,
        memoryKey.isAcceptableOrUnknown(data['memory_key']!, _memoryKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_memoryKeyMeta);
    }
    if (data.containsKey('hidden_at')) {
      context.handle(
        _hiddenAtMeta,
        hiddenAt.isAcceptableOrUnknown(data['hidden_at']!, _hiddenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_hiddenAtMeta);
    }
    if (data.containsKey('fewer_kind')) {
      context.handle(
        _fewerKindMeta,
        fewerKind.isAcceptableOrUnknown(data['fewer_kind']!, _fewerKindMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {memoryKey};
  @override
  MemoryFeedbackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MemoryFeedbackRow(
      memoryKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}memory_key'],
      )!,
      hiddenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hidden_at'],
      )!,
      fewerKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fewer_kind'],
      ),
    );
  }

  @override
  $MemoryFeedbackEntriesTable createAlias(String alias) {
    return $MemoryFeedbackEntriesTable(attachedDatabase, alias);
  }
}

class MemoryFeedbackRow extends DataClass
    implements Insertable<MemoryFeedbackRow> {
  /// `<kind>:<id>` for a hidden memory, `fewer:<kind>` for "Fewer like this".
  final String memoryKey;

  /// Milliseconds since epoch when it was chosen.
  final int hiddenAt;
  final String? fewerKind;
  const MemoryFeedbackRow({
    required this.memoryKey,
    required this.hiddenAt,
    this.fewerKind,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['memory_key'] = Variable<String>(memoryKey);
    map['hidden_at'] = Variable<int>(hiddenAt);
    if (!nullToAbsent || fewerKind != null) {
      map['fewer_kind'] = Variable<String>(fewerKind);
    }
    return map;
  }

  MemoryFeedbackEntriesCompanion toCompanion(bool nullToAbsent) {
    return MemoryFeedbackEntriesCompanion(
      memoryKey: Value(memoryKey),
      hiddenAt: Value(hiddenAt),
      fewerKind: fewerKind == null && nullToAbsent
          ? const Value.absent()
          : Value(fewerKind),
    );
  }

  factory MemoryFeedbackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MemoryFeedbackRow(
      memoryKey: serializer.fromJson<String>(json['memoryKey']),
      hiddenAt: serializer.fromJson<int>(json['hiddenAt']),
      fewerKind: serializer.fromJson<String?>(json['fewerKind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'memoryKey': serializer.toJson<String>(memoryKey),
      'hiddenAt': serializer.toJson<int>(hiddenAt),
      'fewerKind': serializer.toJson<String?>(fewerKind),
    };
  }

  MemoryFeedbackRow copyWith({
    String? memoryKey,
    int? hiddenAt,
    Value<String?> fewerKind = const Value.absent(),
  }) => MemoryFeedbackRow(
    memoryKey: memoryKey ?? this.memoryKey,
    hiddenAt: hiddenAt ?? this.hiddenAt,
    fewerKind: fewerKind.present ? fewerKind.value : this.fewerKind,
  );
  MemoryFeedbackRow copyWithCompanion(MemoryFeedbackEntriesCompanion data) {
    return MemoryFeedbackRow(
      memoryKey: data.memoryKey.present ? data.memoryKey.value : this.memoryKey,
      hiddenAt: data.hiddenAt.present ? data.hiddenAt.value : this.hiddenAt,
      fewerKind: data.fewerKind.present ? data.fewerKind.value : this.fewerKind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MemoryFeedbackRow(')
          ..write('memoryKey: $memoryKey, ')
          ..write('hiddenAt: $hiddenAt, ')
          ..write('fewerKind: $fewerKind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(memoryKey, hiddenAt, fewerKind);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MemoryFeedbackRow &&
          other.memoryKey == this.memoryKey &&
          other.hiddenAt == this.hiddenAt &&
          other.fewerKind == this.fewerKind);
}

class MemoryFeedbackEntriesCompanion
    extends UpdateCompanion<MemoryFeedbackRow> {
  final Value<String> memoryKey;
  final Value<int> hiddenAt;
  final Value<String?> fewerKind;
  final Value<int> rowid;
  const MemoryFeedbackEntriesCompanion({
    this.memoryKey = const Value.absent(),
    this.hiddenAt = const Value.absent(),
    this.fewerKind = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MemoryFeedbackEntriesCompanion.insert({
    required String memoryKey,
    required int hiddenAt,
    this.fewerKind = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : memoryKey = Value(memoryKey),
       hiddenAt = Value(hiddenAt);
  static Insertable<MemoryFeedbackRow> custom({
    Expression<String>? memoryKey,
    Expression<int>? hiddenAt,
    Expression<String>? fewerKind,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (memoryKey != null) 'memory_key': memoryKey,
      if (hiddenAt != null) 'hidden_at': hiddenAt,
      if (fewerKind != null) 'fewer_kind': fewerKind,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MemoryFeedbackEntriesCompanion copyWith({
    Value<String>? memoryKey,
    Value<int>? hiddenAt,
    Value<String?>? fewerKind,
    Value<int>? rowid,
  }) {
    return MemoryFeedbackEntriesCompanion(
      memoryKey: memoryKey ?? this.memoryKey,
      hiddenAt: hiddenAt ?? this.hiddenAt,
      fewerKind: fewerKind ?? this.fewerKind,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (memoryKey.present) {
      map['memory_key'] = Variable<String>(memoryKey.value);
    }
    if (hiddenAt.present) {
      map['hidden_at'] = Variable<int>(hiddenAt.value);
    }
    if (fewerKind.present) {
      map['fewer_kind'] = Variable<String>(fewerKind.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MemoryFeedbackEntriesCompanion(')
          ..write('memoryKey: $memoryKey, ')
          ..write('hiddenAt: $hiddenAt, ')
          ..write('fewerKind: $fewerKind, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedWordsTable extends CachedWords
    with TableInfo<$CachedWordsTable, CachedWordsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedWordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _storyIdMeta = const VerificationMeta(
    'storyId',
  );
  @override
  late final GeneratedColumn<String> storyId = GeneratedColumn<String>(
    'story_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [storyId, body];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_words';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedWordsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('story_id')) {
      context.handle(
        _storyIdMeta,
        storyId.isAcceptableOrUnknown(data['story_id']!, _storyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_storyIdMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {storyId};
  @override
  CachedWordsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedWordsRow(
      storyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}story_id'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
    );
  }

  @override
  $CachedWordsTable createAlias(String alias) {
    return $CachedWordsTable(attachedDatabase, alias);
  }
}

class CachedWordsRow extends DataClass implements Insertable<CachedWordsRow> {
  final String storyId;
  final String body;
  const CachedWordsRow({required this.storyId, required this.body});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['story_id'] = Variable<String>(storyId);
    map['body'] = Variable<String>(body);
    return map;
  }

  CachedWordsCompanion toCompanion(bool nullToAbsent) {
    return CachedWordsCompanion(storyId: Value(storyId), body: Value(body));
  }

  factory CachedWordsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedWordsRow(
      storyId: serializer.fromJson<String>(json['storyId']),
      body: serializer.fromJson<String>(json['body']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'storyId': serializer.toJson<String>(storyId),
      'body': serializer.toJson<String>(body),
    };
  }

  CachedWordsRow copyWith({String? storyId, String? body}) =>
      CachedWordsRow(storyId: storyId ?? this.storyId, body: body ?? this.body);
  CachedWordsRow copyWithCompanion(CachedWordsCompanion data) {
    return CachedWordsRow(
      storyId: data.storyId.present ? data.storyId.value : this.storyId,
      body: data.body.present ? data.body.value : this.body,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedWordsRow(')
          ..write('storyId: $storyId, ')
          ..write('body: $body')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(storyId, body);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedWordsRow &&
          other.storyId == this.storyId &&
          other.body == this.body);
}

class CachedWordsCompanion extends UpdateCompanion<CachedWordsRow> {
  final Value<String> storyId;
  final Value<String> body;
  final Value<int> rowid;
  const CachedWordsCompanion({
    this.storyId = const Value.absent(),
    this.body = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedWordsCompanion.insert({
    required String storyId,
    required String body,
    this.rowid = const Value.absent(),
  }) : storyId = Value(storyId),
       body = Value(body);
  static Insertable<CachedWordsRow> custom({
    Expression<String>? storyId,
    Expression<String>? body,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (storyId != null) 'story_id': storyId,
      if (body != null) 'body': body,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedWordsCompanion copyWith({
    Value<String>? storyId,
    Value<String>? body,
    Value<int>? rowid,
  }) {
    return CachedWordsCompanion(
      storyId: storyId ?? this.storyId,
      body: body ?? this.body,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (storyId.present) {
      map['story_id'] = Variable<String>(storyId.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedWordsCompanion(')
          ..write('storyId: $storyId, ')
          ..write('body: $body, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalDatabase extends GeneratedDatabase {
  _$LocalDatabase(QueryExecutor e) : super(e);
  $LocalDatabaseManager get managers => $LocalDatabaseManager(this);
  late final $LocalRowsTable localRows = $LocalRowsTable(this);
  late final $OutboxEntriesTable outboxEntries = $OutboxEntriesTable(this);
  late final $SyncMetaTable syncMeta = $SyncMetaTable(this);
  late final $ListeningTable listening = $ListeningTable(this);
  late final $TransfersTable transfers = $TransfersTable(this);
  late final $AudioFilesTable audioFiles = $AudioFilesTable(this);
  late final $AudioPinsTable audioPins = $AudioPinsTable(this);
  late final $MemoryFeedbackEntriesTable memoryFeedbackEntries =
      $MemoryFeedbackEntriesTable(this);
  late final $CachedWordsTable cachedWords = $CachedWordsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localRows,
    outboxEntries,
    syncMeta,
    listening,
    transfers,
    audioFiles,
    audioPins,
    memoryFeedbackEntries,
    cachedWords,
  ];
}

typedef $$LocalRowsTableCreateCompanionBuilder =
    LocalRowsCompanion Function({
      required String kind,
      required String id,
      required String spaceId,
      Value<String> stamp,
      required String body,
      required int writtenAt,
      Value<int> rowid,
    });
typedef $$LocalRowsTableUpdateCompanionBuilder =
    LocalRowsCompanion Function({
      Value<String> kind,
      Value<String> id,
      Value<String> spaceId,
      Value<String> stamp,
      Value<String> body,
      Value<int> writtenAt,
      Value<int> rowid,
    });

class $$LocalRowsTableFilterComposer
    extends Composer<_$LocalDatabase, $LocalRowsTable> {
  $$LocalRowsTableFilterComposer({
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

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get writtenAt => $composableBuilder(
    column: $table.writtenAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalRowsTableOrderingComposer
    extends Composer<_$LocalDatabase, $LocalRowsTable> {
  $$LocalRowsTableOrderingComposer({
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

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stamp => $composableBuilder(
    column: $table.stamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get writtenAt => $composableBuilder(
    column: $table.writtenAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalRowsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $LocalRowsTable> {
  $$LocalRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<String> get stamp =>
      $composableBuilder(column: $table.stamp, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get writtenAt =>
      $composableBuilder(column: $table.writtenAt, builder: (column) => column);
}

class $$LocalRowsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $LocalRowsTable,
          LocalRow,
          $$LocalRowsTableFilterComposer,
          $$LocalRowsTableOrderingComposer,
          $$LocalRowsTableAnnotationComposer,
          $$LocalRowsTableCreateCompanionBuilder,
          $$LocalRowsTableUpdateCompanionBuilder,
          (
            LocalRow,
            BaseReferences<_$LocalDatabase, $LocalRowsTable, LocalRow>,
          ),
          LocalRow,
          PrefetchHooks Function()
        > {
  $$LocalRowsTableTableManager(_$LocalDatabase db, $LocalRowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> kind = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> spaceId = const Value.absent(),
                Value<String> stamp = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> writtenAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRowsCompanion(
                kind: kind,
                id: id,
                spaceId: spaceId,
                stamp: stamp,
                body: body,
                writtenAt: writtenAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String kind,
                required String id,
                required String spaceId,
                Value<String> stamp = const Value.absent(),
                required String body,
                required int writtenAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalRowsCompanion.insert(
                kind: kind,
                id: id,
                spaceId: spaceId,
                stamp: stamp,
                body: body,
                writtenAt: writtenAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalRowsTable, LocalRow>(table),
                  BaseReferences<_$LocalDatabase, $LocalRowsTable, LocalRow>(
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

typedef $$LocalRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $LocalRowsTable,
      LocalRow,
      $$LocalRowsTableFilterComposer,
      $$LocalRowsTableOrderingComposer,
      $$LocalRowsTableAnnotationComposer,
      $$LocalRowsTableCreateCompanionBuilder,
      $$LocalRowsTableUpdateCompanionBuilder,
      (LocalRow, BaseReferences<_$LocalDatabase, $LocalRowsTable, LocalRow>),
      LocalRow,
      PrefetchHooks Function()
    >;
typedef $$OutboxEntriesTableCreateCompanionBuilder =
    OutboxEntriesCompanion Function({
      Value<int> seq,
      required String op,
      required String rowKind,
      required String rowId,
      required String payload,
      required int createdAt,
      Value<int> attempts,
      Value<int> nextTryAt,
      Value<String?> lastErrorKind,
      Value<String> state,
    });
typedef $$OutboxEntriesTableUpdateCompanionBuilder =
    OutboxEntriesCompanion Function({
      Value<int> seq,
      Value<String> op,
      Value<String> rowKind,
      Value<String> rowId,
      Value<String> payload,
      Value<int> createdAt,
      Value<int> attempts,
      Value<int> nextTryAt,
      Value<String?> lastErrorKind,
      Value<String> state,
    });

class $$OutboxEntriesTableFilterComposer
    extends Composer<_$LocalDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowKind => $composableBuilder(
    column: $table.rowKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxEntriesTableOrderingComposer
    extends Composer<_$LocalDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowKind => $composableBuilder(
    column: $table.rowKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxEntriesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $OutboxEntriesTable> {
  $$OutboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<String> get rowKind =>
      $composableBuilder(column: $table.rowKind, builder: (column) => column);

  GeneratedColumn<String> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextTryAt =>
      $composableBuilder(column: $table.nextTryAt, builder: (column) => column);

  GeneratedColumn<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => column,
  );

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);
}

class $$OutboxEntriesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $OutboxEntriesTable,
          OutboxEntry,
          $$OutboxEntriesTableFilterComposer,
          $$OutboxEntriesTableOrderingComposer,
          $$OutboxEntriesTableAnnotationComposer,
          $$OutboxEntriesTableCreateCompanionBuilder,
          $$OutboxEntriesTableUpdateCompanionBuilder,
          (
            OutboxEntry,
            BaseReferences<_$LocalDatabase, $OutboxEntriesTable, OutboxEntry>,
          ),
          OutboxEntry,
          PrefetchHooks Function()
        > {
  $$OutboxEntriesTableTableManager(
    _$LocalDatabase db,
    $OutboxEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<String> rowKind = const Value.absent(),
                Value<String> rowId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> nextTryAt = const Value.absent(),
                Value<String?> lastErrorKind = const Value.absent(),
                Value<String> state = const Value.absent(),
              }) => OutboxEntriesCompanion(
                seq: seq,
                op: op,
                rowKind: rowKind,
                rowId: rowId,
                payload: payload,
                createdAt: createdAt,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastErrorKind: lastErrorKind,
                state: state,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String op,
                required String rowKind,
                required String rowId,
                required String payload,
                required int createdAt,
                Value<int> attempts = const Value.absent(),
                Value<int> nextTryAt = const Value.absent(),
                Value<String?> lastErrorKind = const Value.absent(),
                Value<String> state = const Value.absent(),
              }) => OutboxEntriesCompanion.insert(
                seq: seq,
                op: op,
                rowKind: rowKind,
                rowId: rowId,
                payload: payload,
                createdAt: createdAt,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastErrorKind: lastErrorKind,
                state: state,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxEntriesTable, OutboxEntry>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $OutboxEntriesTable,
                    OutboxEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $OutboxEntriesTable,
      OutboxEntry,
      $$OutboxEntriesTableFilterComposer,
      $$OutboxEntriesTableOrderingComposer,
      $$OutboxEntriesTableAnnotationComposer,
      $$OutboxEntriesTableCreateCompanionBuilder,
      $$OutboxEntriesTableUpdateCompanionBuilder,
      (
        OutboxEntry,
        BaseReferences<_$LocalDatabase, $OutboxEntriesTable, OutboxEntry>,
      ),
      OutboxEntry,
      PrefetchHooks Function()
    >;
typedef $$SyncMetaTableCreateCompanionBuilder =
    SyncMetaCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$SyncMetaTableUpdateCompanionBuilder =
    SyncMetaCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$SyncMetaTableFilterComposer
    extends Composer<_$LocalDatabase, $SyncMetaTable> {
  $$SyncMetaTableFilterComposer({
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

class $$SyncMetaTableOrderingComposer
    extends Composer<_$LocalDatabase, $SyncMetaTable> {
  $$SyncMetaTableOrderingComposer({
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

class $$SyncMetaTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SyncMetaTable> {
  $$SyncMetaTableAnnotationComposer({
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

class $$SyncMetaTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SyncMetaTable,
          SyncMetaData,
          $$SyncMetaTableFilterComposer,
          $$SyncMetaTableOrderingComposer,
          $$SyncMetaTableAnnotationComposer,
          $$SyncMetaTableCreateCompanionBuilder,
          $$SyncMetaTableUpdateCompanionBuilder,
          (
            SyncMetaData,
            BaseReferences<_$LocalDatabase, $SyncMetaTable, SyncMetaData>,
          ),
          SyncMetaData,
          PrefetchHooks Function()
        > {
  $$SyncMetaTableTableManager(_$LocalDatabase db, $SyncMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncMetaCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => SyncMetaCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncMetaTable, SyncMetaData>(table),
                  BaseReferences<_$LocalDatabase, $SyncMetaTable, SyncMetaData>(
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

typedef $$SyncMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SyncMetaTable,
      SyncMetaData,
      $$SyncMetaTableFilterComposer,
      $$SyncMetaTableOrderingComposer,
      $$SyncMetaTableAnnotationComposer,
      $$SyncMetaTableCreateCompanionBuilder,
      $$SyncMetaTableUpdateCompanionBuilder,
      (
        SyncMetaData,
        BaseReferences<_$LocalDatabase, $SyncMetaTable, SyncMetaData>,
      ),
      SyncMetaData,
      PrefetchHooks Function()
    >;
typedef $$ListeningTableCreateCompanionBuilder =
    ListeningCompanion Function({
      required String storyId,
      Value<int> positionMs,
      Value<int?> finishedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ListeningTableUpdateCompanionBuilder =
    ListeningCompanion Function({
      Value<String> storyId,
      Value<int> positionMs,
      Value<int?> finishedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ListeningTableFilterComposer
    extends Composer<_$LocalDatabase, $ListeningTable> {
  $$ListeningTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ListeningTableOrderingComposer
    extends Composer<_$LocalDatabase, $ListeningTable> {
  $$ListeningTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ListeningTableAnnotationComposer
    extends Composer<_$LocalDatabase, $ListeningTable> {
  $$ListeningTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ListeningTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $ListeningTable,
          ListeningData,
          $$ListeningTableFilterComposer,
          $$ListeningTableOrderingComposer,
          $$ListeningTableAnnotationComposer,
          $$ListeningTableCreateCompanionBuilder,
          $$ListeningTableUpdateCompanionBuilder,
          (
            ListeningData,
            BaseReferences<_$LocalDatabase, $ListeningTable, ListeningData>,
          ),
          ListeningData,
          PrefetchHooks Function()
        > {
  $$ListeningTableTableManager(_$LocalDatabase db, $ListeningTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ListeningTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ListeningTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ListeningTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int?> finishedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ListeningCompanion(
                storyId: storyId,
                positionMs: positionMs,
                finishedAt: finishedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                Value<int> positionMs = const Value.absent(),
                Value<int?> finishedAt = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ListeningCompanion.insert(
                storyId: storyId,
                positionMs: positionMs,
                finishedAt: finishedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ListeningTable, ListeningData>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $ListeningTable,
                    ListeningData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ListeningTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $ListeningTable,
      ListeningData,
      $$ListeningTableFilterComposer,
      $$ListeningTableOrderingComposer,
      $$ListeningTableAnnotationComposer,
      $$ListeningTableCreateCompanionBuilder,
      $$ListeningTableUpdateCompanionBuilder,
      (
        ListeningData,
        BaseReferences<_$LocalDatabase, $ListeningTable, ListeningData>,
      ),
      ListeningData,
      PrefetchHooks Function()
    >;
typedef $$TransfersTableCreateCompanionBuilder =
    TransfersCompanion Function({
      required String storyId,
      required String draftId,
      required String spaceId,
      required String story,
      Value<String?> wavPath,
      Value<String?> filePath,
      Value<String?> contentType,
      Value<int?> bytes,
      Value<String?> storagePath,
      Value<bool> compressed,
      required String stage,
      Value<int> attempts,
      Value<int> nextTryAt,
      Value<String?> lastErrorKind,
      Value<bool> reuploaded,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$TransfersTableUpdateCompanionBuilder =
    TransfersCompanion Function({
      Value<String> storyId,
      Value<String> draftId,
      Value<String> spaceId,
      Value<String> story,
      Value<String?> wavPath,
      Value<String?> filePath,
      Value<String?> contentType,
      Value<int?> bytes,
      Value<String?> storagePath,
      Value<bool> compressed,
      Value<String> stage,
      Value<int> attempts,
      Value<int> nextTryAt,
      Value<String?> lastErrorKind,
      Value<bool> reuploaded,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$TransfersTableFilterComposer
    extends Composer<_$LocalDatabase, $TransfersTable> {
  $$TransfersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get draftId => $composableBuilder(
    column: $table.draftId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get story => $composableBuilder(
    column: $table.story,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wavPath => $composableBuilder(
    column: $table.wavPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stage => $composableBuilder(
    column: $table.stage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reuploaded => $composableBuilder(
    column: $table.reuploaded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransfersTableOrderingComposer
    extends Composer<_$LocalDatabase, $TransfersTable> {
  $$TransfersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get draftId => $composableBuilder(
    column: $table.draftId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spaceId => $composableBuilder(
    column: $table.spaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get story => $composableBuilder(
    column: $table.story,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wavPath => $composableBuilder(
    column: $table.wavPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stage => $composableBuilder(
    column: $table.stage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reuploaded => $composableBuilder(
    column: $table.reuploaded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransfersTableAnnotationComposer
    extends Composer<_$LocalDatabase, $TransfersTable> {
  $$TransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<String> get draftId =>
      $composableBuilder(column: $table.draftId, builder: (column) => column);

  GeneratedColumn<String> get spaceId =>
      $composableBuilder(column: $table.spaceId, builder: (column) => column);

  GeneratedColumn<String> get story =>
      $composableBuilder(column: $table.story, builder: (column) => column);

  GeneratedColumn<String> get wavPath =>
      $composableBuilder(column: $table.wavPath, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get storagePath => $composableBuilder(
    column: $table.storagePath,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stage =>
      $composableBuilder(column: $table.stage, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<int> get nextTryAt =>
      $composableBuilder(column: $table.nextTryAt, builder: (column) => column);

  GeneratedColumn<String> get lastErrorKind => $composableBuilder(
    column: $table.lastErrorKind,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get reuploaded => $composableBuilder(
    column: $table.reuploaded,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TransfersTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $TransfersTable,
          TransferRow,
          $$TransfersTableFilterComposer,
          $$TransfersTableOrderingComposer,
          $$TransfersTableAnnotationComposer,
          $$TransfersTableCreateCompanionBuilder,
          $$TransfersTableUpdateCompanionBuilder,
          (
            TransferRow,
            BaseReferences<_$LocalDatabase, $TransfersTable, TransferRow>,
          ),
          TransferRow,
          PrefetchHooks Function()
        > {
  $$TransfersTableTableManager(_$LocalDatabase db, $TransfersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransfersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<String> draftId = const Value.absent(),
                Value<String> spaceId = const Value.absent(),
                Value<String> story = const Value.absent(),
                Value<String?> wavPath = const Value.absent(),
                Value<String?> filePath = const Value.absent(),
                Value<String?> contentType = const Value.absent(),
                Value<int?> bytes = const Value.absent(),
                Value<String?> storagePath = const Value.absent(),
                Value<bool> compressed = const Value.absent(),
                Value<String> stage = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<int> nextTryAt = const Value.absent(),
                Value<String?> lastErrorKind = const Value.absent(),
                Value<bool> reuploaded = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion(
                storyId: storyId,
                draftId: draftId,
                spaceId: spaceId,
                story: story,
                wavPath: wavPath,
                filePath: filePath,
                contentType: contentType,
                bytes: bytes,
                storagePath: storagePath,
                compressed: compressed,
                stage: stage,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastErrorKind: lastErrorKind,
                reuploaded: reuploaded,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                required String draftId,
                required String spaceId,
                required String story,
                Value<String?> wavPath = const Value.absent(),
                Value<String?> filePath = const Value.absent(),
                Value<String?> contentType = const Value.absent(),
                Value<int?> bytes = const Value.absent(),
                Value<String?> storagePath = const Value.absent(),
                Value<bool> compressed = const Value.absent(),
                required String stage,
                Value<int> attempts = const Value.absent(),
                Value<int> nextTryAt = const Value.absent(),
                Value<String?> lastErrorKind = const Value.absent(),
                Value<bool> reuploaded = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion.insert(
                storyId: storyId,
                draftId: draftId,
                spaceId: spaceId,
                story: story,
                wavPath: wavPath,
                filePath: filePath,
                contentType: contentType,
                bytes: bytes,
                storagePath: storagePath,
                compressed: compressed,
                stage: stage,
                attempts: attempts,
                nextTryAt: nextTryAt,
                lastErrorKind: lastErrorKind,
                reuploaded: reuploaded,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransfersTable, TransferRow>(table),
                  BaseReferences<_$LocalDatabase, $TransfersTable, TransferRow>(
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

typedef $$TransfersTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $TransfersTable,
      TransferRow,
      $$TransfersTableFilterComposer,
      $$TransfersTableOrderingComposer,
      $$TransfersTableAnnotationComposer,
      $$TransfersTableCreateCompanionBuilder,
      $$TransfersTableUpdateCompanionBuilder,
      (
        TransferRow,
        BaseReferences<_$LocalDatabase, $TransfersTable, TransferRow>,
      ),
      TransferRow,
      PrefetchHooks Function()
    >;
typedef $$AudioFilesTableCreateCompanionBuilder =
    AudioFilesCompanion Function({
      required String storyId,
      required String path,
      required int bytes,
      required String source,
      Value<bool> pinned,
      Value<int?> lastPlayedAt,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$AudioFilesTableUpdateCompanionBuilder =
    AudioFilesCompanion Function({
      Value<String> storyId,
      Value<String> path,
      Value<int> bytes,
      Value<String> source,
      Value<bool> pinned,
      Value<int?> lastPlayedAt,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$AudioFilesTableFilterComposer
    extends Composer<_$LocalDatabase, $AudioFilesTable> {
  $$AudioFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AudioFilesTableOrderingComposer
    extends Composer<_$LocalDatabase, $AudioFilesTable> {
  $$AudioFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytes => $composableBuilder(
    column: $table.bytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AudioFilesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $AudioFilesTable> {
  $$AudioFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$AudioFilesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $AudioFilesTable,
          AudioFileRow,
          $$AudioFilesTableFilterComposer,
          $$AudioFilesTableOrderingComposer,
          $$AudioFilesTableAnnotationComposer,
          $$AudioFilesTableCreateCompanionBuilder,
          $$AudioFilesTableUpdateCompanionBuilder,
          (
            AudioFileRow,
            BaseReferences<_$LocalDatabase, $AudioFilesTable, AudioFileRow>,
          ),
          AudioFileRow,
          PrefetchHooks Function()
        > {
  $$AudioFilesTableTableManager(_$LocalDatabase db, $AudioFilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AudioFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AudioFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AudioFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<int?> lastPlayedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioFilesCompanion(
                storyId: storyId,
                path: path,
                bytes: bytes,
                source: source,
                pinned: pinned,
                lastPlayedAt: lastPlayedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                required String path,
                required int bytes,
                required String source,
                Value<bool> pinned = const Value.absent(),
                Value<int?> lastPlayedAt = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AudioFilesCompanion.insert(
                storyId: storyId,
                path: path,
                bytes: bytes,
                source: source,
                pinned: pinned,
                lastPlayedAt: lastPlayedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AudioFilesTable, AudioFileRow>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $AudioFilesTable,
                    AudioFileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AudioFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $AudioFilesTable,
      AudioFileRow,
      $$AudioFilesTableFilterComposer,
      $$AudioFilesTableOrderingComposer,
      $$AudioFilesTableAnnotationComposer,
      $$AudioFilesTableCreateCompanionBuilder,
      $$AudioFilesTableUpdateCompanionBuilder,
      (
        AudioFileRow,
        BaseReferences<_$LocalDatabase, $AudioFilesTable, AudioFileRow>,
      ),
      AudioFileRow,
      PrefetchHooks Function()
    >;
typedef $$AudioPinsTableCreateCompanionBuilder =
    AudioPinsCompanion Function({
      required String scope,
      required String targetId,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$AudioPinsTableUpdateCompanionBuilder =
    AudioPinsCompanion Function({
      Value<String> scope,
      Value<String> targetId,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$AudioPinsTableFilterComposer
    extends Composer<_$LocalDatabase, $AudioPinsTable> {
  $$AudioPinsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AudioPinsTableOrderingComposer
    extends Composer<_$LocalDatabase, $AudioPinsTable> {
  $$AudioPinsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AudioPinsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $AudioPinsTable> {
  $$AudioPinsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$AudioPinsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $AudioPinsTable,
          AudioPinRow,
          $$AudioPinsTableFilterComposer,
          $$AudioPinsTableOrderingComposer,
          $$AudioPinsTableAnnotationComposer,
          $$AudioPinsTableCreateCompanionBuilder,
          $$AudioPinsTableUpdateCompanionBuilder,
          (
            AudioPinRow,
            BaseReferences<_$LocalDatabase, $AudioPinsTable, AudioPinRow>,
          ),
          AudioPinRow,
          PrefetchHooks Function()
        > {
  $$AudioPinsTableTableManager(_$LocalDatabase db, $AudioPinsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AudioPinsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AudioPinsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AudioPinsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> scope = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioPinsCompanion(
                scope: scope,
                targetId: targetId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String scope,
                required String targetId,
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AudioPinsCompanion.insert(
                scope: scope,
                targetId: targetId,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AudioPinsTable, AudioPinRow>(table),
                  BaseReferences<_$LocalDatabase, $AudioPinsTable, AudioPinRow>(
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

typedef $$AudioPinsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $AudioPinsTable,
      AudioPinRow,
      $$AudioPinsTableFilterComposer,
      $$AudioPinsTableOrderingComposer,
      $$AudioPinsTableAnnotationComposer,
      $$AudioPinsTableCreateCompanionBuilder,
      $$AudioPinsTableUpdateCompanionBuilder,
      (
        AudioPinRow,
        BaseReferences<_$LocalDatabase, $AudioPinsTable, AudioPinRow>,
      ),
      AudioPinRow,
      PrefetchHooks Function()
    >;
typedef $$MemoryFeedbackEntriesTableCreateCompanionBuilder =
    MemoryFeedbackEntriesCompanion Function({
      required String memoryKey,
      required int hiddenAt,
      Value<String?> fewerKind,
      Value<int> rowid,
    });
typedef $$MemoryFeedbackEntriesTableUpdateCompanionBuilder =
    MemoryFeedbackEntriesCompanion Function({
      Value<String> memoryKey,
      Value<int> hiddenAt,
      Value<String?> fewerKind,
      Value<int> rowid,
    });

class $$MemoryFeedbackEntriesTableFilterComposer
    extends Composer<_$LocalDatabase, $MemoryFeedbackEntriesTable> {
  $$MemoryFeedbackEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get memoryKey => $composableBuilder(
    column: $table.memoryKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hiddenAt => $composableBuilder(
    column: $table.hiddenAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fewerKind => $composableBuilder(
    column: $table.fewerKind,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MemoryFeedbackEntriesTableOrderingComposer
    extends Composer<_$LocalDatabase, $MemoryFeedbackEntriesTable> {
  $$MemoryFeedbackEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get memoryKey => $composableBuilder(
    column: $table.memoryKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hiddenAt => $composableBuilder(
    column: $table.hiddenAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fewerKind => $composableBuilder(
    column: $table.fewerKind,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MemoryFeedbackEntriesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $MemoryFeedbackEntriesTable> {
  $$MemoryFeedbackEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get memoryKey =>
      $composableBuilder(column: $table.memoryKey, builder: (column) => column);

  GeneratedColumn<int> get hiddenAt =>
      $composableBuilder(column: $table.hiddenAt, builder: (column) => column);

  GeneratedColumn<String> get fewerKind =>
      $composableBuilder(column: $table.fewerKind, builder: (column) => column);
}

class $$MemoryFeedbackEntriesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $MemoryFeedbackEntriesTable,
          MemoryFeedbackRow,
          $$MemoryFeedbackEntriesTableFilterComposer,
          $$MemoryFeedbackEntriesTableOrderingComposer,
          $$MemoryFeedbackEntriesTableAnnotationComposer,
          $$MemoryFeedbackEntriesTableCreateCompanionBuilder,
          $$MemoryFeedbackEntriesTableUpdateCompanionBuilder,
          (
            MemoryFeedbackRow,
            BaseReferences<
              _$LocalDatabase,
              $MemoryFeedbackEntriesTable,
              MemoryFeedbackRow
            >,
          ),
          MemoryFeedbackRow,
          PrefetchHooks Function()
        > {
  $$MemoryFeedbackEntriesTableTableManager(
    _$LocalDatabase db,
    $MemoryFeedbackEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MemoryFeedbackEntriesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$MemoryFeedbackEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MemoryFeedbackEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> memoryKey = const Value.absent(),
                Value<int> hiddenAt = const Value.absent(),
                Value<String?> fewerKind = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MemoryFeedbackEntriesCompanion(
                memoryKey: memoryKey,
                hiddenAt: hiddenAt,
                fewerKind: fewerKind,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String memoryKey,
                required int hiddenAt,
                Value<String?> fewerKind = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MemoryFeedbackEntriesCompanion.insert(
                memoryKey: memoryKey,
                hiddenAt: hiddenAt,
                fewerKind: fewerKind,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MemoryFeedbackEntriesTable, MemoryFeedbackRow>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalDatabase,
                    $MemoryFeedbackEntriesTable,
                    MemoryFeedbackRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MemoryFeedbackEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $MemoryFeedbackEntriesTable,
      MemoryFeedbackRow,
      $$MemoryFeedbackEntriesTableFilterComposer,
      $$MemoryFeedbackEntriesTableOrderingComposer,
      $$MemoryFeedbackEntriesTableAnnotationComposer,
      $$MemoryFeedbackEntriesTableCreateCompanionBuilder,
      $$MemoryFeedbackEntriesTableUpdateCompanionBuilder,
      (
        MemoryFeedbackRow,
        BaseReferences<
          _$LocalDatabase,
          $MemoryFeedbackEntriesTable,
          MemoryFeedbackRow
        >,
      ),
      MemoryFeedbackRow,
      PrefetchHooks Function()
    >;
typedef $$CachedWordsTableCreateCompanionBuilder =
    CachedWordsCompanion Function({
      required String storyId,
      required String body,
      Value<int> rowid,
    });
typedef $$CachedWordsTableUpdateCompanionBuilder =
    CachedWordsCompanion Function({
      Value<String> storyId,
      Value<String> body,
      Value<int> rowid,
    });

class $$CachedWordsTableFilterComposer
    extends Composer<_$LocalDatabase, $CachedWordsTable> {
  $$CachedWordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedWordsTableOrderingComposer
    extends Composer<_$LocalDatabase, $CachedWordsTable> {
  $$CachedWordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get storyId => $composableBuilder(
    column: $table.storyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedWordsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $CachedWordsTable> {
  $$CachedWordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get storyId =>
      $composableBuilder(column: $table.storyId, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);
}

class $$CachedWordsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $CachedWordsTable,
          CachedWordsRow,
          $$CachedWordsTableFilterComposer,
          $$CachedWordsTableOrderingComposer,
          $$CachedWordsTableAnnotationComposer,
          $$CachedWordsTableCreateCompanionBuilder,
          $$CachedWordsTableUpdateCompanionBuilder,
          (
            CachedWordsRow,
            BaseReferences<_$LocalDatabase, $CachedWordsTable, CachedWordsRow>,
          ),
          CachedWordsRow,
          PrefetchHooks Function()
        > {
  $$CachedWordsTableTableManager(_$LocalDatabase db, $CachedWordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedWordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedWordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedWordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> storyId = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedWordsCompanion(
                storyId: storyId,
                body: body,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String storyId,
                required String body,
                Value<int> rowid = const Value.absent(),
              }) => CachedWordsCompanion.insert(
                storyId: storyId,
                body: body,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedWordsTable, CachedWordsRow>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $CachedWordsTable,
                    CachedWordsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedWordsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $CachedWordsTable,
      CachedWordsRow,
      $$CachedWordsTableFilterComposer,
      $$CachedWordsTableOrderingComposer,
      $$CachedWordsTableAnnotationComposer,
      $$CachedWordsTableCreateCompanionBuilder,
      $$CachedWordsTableUpdateCompanionBuilder,
      (
        CachedWordsRow,
        BaseReferences<_$LocalDatabase, $CachedWordsTable, CachedWordsRow>,
      ),
      CachedWordsRow,
      PrefetchHooks Function()
    >;

class $LocalDatabaseManager {
  final _$LocalDatabase _db;
  $LocalDatabaseManager(this._db);
  $$LocalRowsTableTableManager get localRows =>
      $$LocalRowsTableTableManager(_db, _db.localRows);
  $$OutboxEntriesTableTableManager get outboxEntries =>
      $$OutboxEntriesTableTableManager(_db, _db.outboxEntries);
  $$SyncMetaTableTableManager get syncMeta =>
      $$SyncMetaTableTableManager(_db, _db.syncMeta);
  $$ListeningTableTableManager get listening =>
      $$ListeningTableTableManager(_db, _db.listening);
  $$TransfersTableTableManager get transfers =>
      $$TransfersTableTableManager(_db, _db.transfers);
  $$AudioFilesTableTableManager get audioFiles =>
      $$AudioFilesTableTableManager(_db, _db.audioFiles);
  $$AudioPinsTableTableManager get audioPins =>
      $$AudioPinsTableTableManager(_db, _db.audioPins);
  $$MemoryFeedbackEntriesTableTableManager get memoryFeedbackEntries =>
      $$MemoryFeedbackEntriesTableTableManager(_db, _db.memoryFeedbackEntries);
  $$CachedWordsTableTableManager get cachedWords =>
      $$CachedWordsTableTableManager(_db, _db.cachedWords);
}
