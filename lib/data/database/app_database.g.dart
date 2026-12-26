// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $HabitsTable extends Habits with TableInfo<$HabitsTable, Habit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parentIdMeta =
      const VerificationMeta('parentId');
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
      'parent_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _purposeMeta =
      const VerificationMeta('purpose');
  @override
  late final GeneratedColumn<String> purpose = GeneratedColumn<String>(
      'purpose', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _goalMeta = const VerificationMeta('goal');
  @override
  late final GeneratedColumn<int> goal = GeneratedColumn<int>(
      'goal', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _goalUnitMeta =
      const VerificationMeta('goalUnit');
  @override
  late final GeneratedColumn<String> goalUnit = GeneratedColumn<String>(
      'goal_unit', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('min'));
  static const VerificationMeta _defaultSessionTitleMeta =
      const VerificationMeta('defaultSessionTitle');
  @override
  late final GeneratedColumn<String> defaultSessionTitle =
      GeneratedColumn<String>('default_session_title', aliasedName, false,
          type: DriftSqlType.string,
          requiredDuringInsert: false,
          defaultValue: const Constant(''));
  static const VerificationMeta _calendarColorIdMeta =
      const VerificationMeta('calendarColorId');
  @override
  late final GeneratedColumn<String> calendarColorId = GeneratedColumn<String>(
      'calendar_color_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('7'));
  static const VerificationMeta _presetsJsonMeta =
      const VerificationMeta('presetsJson');
  @override
  late final GeneratedColumn<String> presetsJson = GeneratedColumn<String>(
      'presets_json', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('[]'));
  static const VerificationMeta _isGroupMeta =
      const VerificationMeta('isGroup');
  @override
  late final GeneratedColumn<bool> isGroup = GeneratedColumn<bool>(
      'is_group', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_group" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _sortOrderMeta =
      const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
      'sort_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _isArchivedMeta =
      const VerificationMeta('isArchived');
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
      'is_archived', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_archived" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        parentId,
        name,
        type,
        purpose,
        goal,
        goalUnit,
        defaultSessionTitle,
        calendarColorId,
        presetsJson,
        isGroup,
        sortOrder,
        createdAt,
        isArchived
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habits';
  @override
  VerificationContext validateIntegrity(Insertable<Habit> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(_parentIdMeta,
          parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('purpose')) {
      context.handle(_purposeMeta,
          purpose.isAcceptableOrUnknown(data['purpose']!, _purposeMeta));
    } else if (isInserting) {
      context.missing(_purposeMeta);
    }
    if (data.containsKey('goal')) {
      context.handle(
          _goalMeta, goal.isAcceptableOrUnknown(data['goal']!, _goalMeta));
    } else if (isInserting) {
      context.missing(_goalMeta);
    }
    if (data.containsKey('goal_unit')) {
      context.handle(_goalUnitMeta,
          goalUnit.isAcceptableOrUnknown(data['goal_unit']!, _goalUnitMeta));
    }
    if (data.containsKey('default_session_title')) {
      context.handle(
          _defaultSessionTitleMeta,
          defaultSessionTitle.isAcceptableOrUnknown(
              data['default_session_title']!, _defaultSessionTitleMeta));
    }
    if (data.containsKey('calendar_color_id')) {
      context.handle(
          _calendarColorIdMeta,
          calendarColorId.isAcceptableOrUnknown(
              data['calendar_color_id']!, _calendarColorIdMeta));
    }
    if (data.containsKey('presets_json')) {
      context.handle(
          _presetsJsonMeta,
          presetsJson.isAcceptableOrUnknown(
              data['presets_json']!, _presetsJsonMeta));
    }
    if (data.containsKey('is_group')) {
      context.handle(_isGroupMeta,
          isGroup.isAcceptableOrUnknown(data['is_group']!, _isGroupMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta,
          sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('is_archived')) {
      context.handle(
          _isArchivedMeta,
          isArchived.isAcceptableOrUnknown(
              data['is_archived']!, _isArchivedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Habit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Habit(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      parentId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parent_id']),
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      purpose: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}purpose'])!,
      goal: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}goal'])!,
      goalUnit: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}goal_unit'])!,
      defaultSessionTitle: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}default_session_title'])!,
      calendarColorId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}calendar_color_id'])!,
      presetsJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}presets_json'])!,
      isGroup: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_group'])!,
      sortOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
      isArchived: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_archived'])!,
    );
  }

  @override
  $HabitsTable createAlias(String alias) {
    return $HabitsTable(attachedDatabase, alias);
  }
}

class Habit extends DataClass implements Insertable<Habit> {
  final String id;
  final String? parentId;
  final String name;
  final String type;
  final String purpose;
  final int goal;
  final String goalUnit;
  final String defaultSessionTitle;
  final String calendarColorId;
  final String presetsJson;
  final bool isGroup;
  final int sortOrder;
  final int createdAt;
  final bool isArchived;
  const Habit(
      {required this.id,
      this.parentId,
      required this.name,
      required this.type,
      required this.purpose,
      required this.goal,
      required this.goalUnit,
      required this.defaultSessionTitle,
      required this.calendarColorId,
      required this.presetsJson,
      required this.isGroup,
      required this.sortOrder,
      required this.createdAt,
      required this.isArchived});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['purpose'] = Variable<String>(purpose);
    map['goal'] = Variable<int>(goal);
    map['goal_unit'] = Variable<String>(goalUnit);
    map['default_session_title'] = Variable<String>(defaultSessionTitle);
    map['calendar_color_id'] = Variable<String>(calendarColorId);
    map['presets_json'] = Variable<String>(presetsJson);
    map['is_group'] = Variable<bool>(isGroup);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<int>(createdAt);
    map['is_archived'] = Variable<bool>(isArchived);
    return map;
  }

  HabitsCompanion toCompanion(bool nullToAbsent) {
    return HabitsCompanion(
      id: Value(id),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      name: Value(name),
      type: Value(type),
      purpose: Value(purpose),
      goal: Value(goal),
      goalUnit: Value(goalUnit),
      defaultSessionTitle: Value(defaultSessionTitle),
      calendarColorId: Value(calendarColorId),
      presetsJson: Value(presetsJson),
      isGroup: Value(isGroup),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      isArchived: Value(isArchived),
    );
  }

  factory Habit.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Habit(
      id: serializer.fromJson<String>(json['id']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      purpose: serializer.fromJson<String>(json['purpose']),
      goal: serializer.fromJson<int>(json['goal']),
      goalUnit: serializer.fromJson<String>(json['goalUnit']),
      defaultSessionTitle:
          serializer.fromJson<String>(json['defaultSessionTitle']),
      calendarColorId: serializer.fromJson<String>(json['calendarColorId']),
      presetsJson: serializer.fromJson<String>(json['presetsJson']),
      isGroup: serializer.fromJson<bool>(json['isGroup']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'parentId': serializer.toJson<String?>(parentId),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'purpose': serializer.toJson<String>(purpose),
      'goal': serializer.toJson<int>(goal),
      'goalUnit': serializer.toJson<String>(goalUnit),
      'defaultSessionTitle': serializer.toJson<String>(defaultSessionTitle),
      'calendarColorId': serializer.toJson<String>(calendarColorId),
      'presetsJson': serializer.toJson<String>(presetsJson),
      'isGroup': serializer.toJson<bool>(isGroup),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<int>(createdAt),
      'isArchived': serializer.toJson<bool>(isArchived),
    };
  }

  Habit copyWith(
          {String? id,
          Value<String?> parentId = const Value.absent(),
          String? name,
          String? type,
          String? purpose,
          int? goal,
          String? goalUnit,
          String? defaultSessionTitle,
          String? calendarColorId,
          String? presetsJson,
          bool? isGroup,
          int? sortOrder,
          int? createdAt,
          bool? isArchived}) =>
      Habit(
        id: id ?? this.id,
        parentId: parentId.present ? parentId.value : this.parentId,
        name: name ?? this.name,
        type: type ?? this.type,
        purpose: purpose ?? this.purpose,
        goal: goal ?? this.goal,
        goalUnit: goalUnit ?? this.goalUnit,
        defaultSessionTitle: defaultSessionTitle ?? this.defaultSessionTitle,
        calendarColorId: calendarColorId ?? this.calendarColorId,
        presetsJson: presetsJson ?? this.presetsJson,
        isGroup: isGroup ?? this.isGroup,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
        isArchived: isArchived ?? this.isArchived,
      );
  Habit copyWithCompanion(HabitsCompanion data) {
    return Habit(
      id: data.id.present ? data.id.value : this.id,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      purpose: data.purpose.present ? data.purpose.value : this.purpose,
      goal: data.goal.present ? data.goal.value : this.goal,
      goalUnit: data.goalUnit.present ? data.goalUnit.value : this.goalUnit,
      defaultSessionTitle: data.defaultSessionTitle.present
          ? data.defaultSessionTitle.value
          : this.defaultSessionTitle,
      calendarColorId: data.calendarColorId.present
          ? data.calendarColorId.value
          : this.calendarColorId,
      presetsJson:
          data.presetsJson.present ? data.presetsJson.value : this.presetsJson,
      isGroup: data.isGroup.present ? data.isGroup.value : this.isGroup,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      isArchived:
          data.isArchived.present ? data.isArchived.value : this.isArchived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Habit(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('purpose: $purpose, ')
          ..write('goal: $goal, ')
          ..write('goalUnit: $goalUnit, ')
          ..write('defaultSessionTitle: $defaultSessionTitle, ')
          ..write('calendarColorId: $calendarColorId, ')
          ..write('presetsJson: $presetsJson, ')
          ..write('isGroup: $isGroup, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('isArchived: $isArchived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      parentId,
      name,
      type,
      purpose,
      goal,
      goalUnit,
      defaultSessionTitle,
      calendarColorId,
      presetsJson,
      isGroup,
      sortOrder,
      createdAt,
      isArchived);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Habit &&
          other.id == this.id &&
          other.parentId == this.parentId &&
          other.name == this.name &&
          other.type == this.type &&
          other.purpose == this.purpose &&
          other.goal == this.goal &&
          other.goalUnit == this.goalUnit &&
          other.defaultSessionTitle == this.defaultSessionTitle &&
          other.calendarColorId == this.calendarColorId &&
          other.presetsJson == this.presetsJson &&
          other.isGroup == this.isGroup &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.isArchived == this.isArchived);
}

class HabitsCompanion extends UpdateCompanion<Habit> {
  final Value<String> id;
  final Value<String?> parentId;
  final Value<String> name;
  final Value<String> type;
  final Value<String> purpose;
  final Value<int> goal;
  final Value<String> goalUnit;
  final Value<String> defaultSessionTitle;
  final Value<String> calendarColorId;
  final Value<String> presetsJson;
  final Value<bool> isGroup;
  final Value<int> sortOrder;
  final Value<int> createdAt;
  final Value<bool> isArchived;
  final Value<int> rowid;
  const HabitsCompanion({
    this.id = const Value.absent(),
    this.parentId = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.purpose = const Value.absent(),
    this.goal = const Value.absent(),
    this.goalUnit = const Value.absent(),
    this.defaultSessionTitle = const Value.absent(),
    this.calendarColorId = const Value.absent(),
    this.presetsJson = const Value.absent(),
    this.isGroup = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitsCompanion.insert({
    required String id,
    this.parentId = const Value.absent(),
    required String name,
    required String type,
    required String purpose,
    required int goal,
    this.goalUnit = const Value.absent(),
    this.defaultSessionTitle = const Value.absent(),
    this.calendarColorId = const Value.absent(),
    this.presetsJson = const Value.absent(),
    this.isGroup = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required int createdAt,
    this.isArchived = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        type = Value(type),
        purpose = Value(purpose),
        goal = Value(goal),
        createdAt = Value(createdAt);
  static Insertable<Habit> custom({
    Expression<String>? id,
    Expression<String>? parentId,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? purpose,
    Expression<int>? goal,
    Expression<String>? goalUnit,
    Expression<String>? defaultSessionTitle,
    Expression<String>? calendarColorId,
    Expression<String>? presetsJson,
    Expression<bool>? isGroup,
    Expression<int>? sortOrder,
    Expression<int>? createdAt,
    Expression<bool>? isArchived,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (parentId != null) 'parent_id': parentId,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (purpose != null) 'purpose': purpose,
      if (goal != null) 'goal': goal,
      if (goalUnit != null) 'goal_unit': goalUnit,
      if (defaultSessionTitle != null)
        'default_session_title': defaultSessionTitle,
      if (calendarColorId != null) 'calendar_color_id': calendarColorId,
      if (presetsJson != null) 'presets_json': presetsJson,
      if (isGroup != null) 'is_group': isGroup,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (isArchived != null) 'is_archived': isArchived,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitsCompanion copyWith(
      {Value<String>? id,
      Value<String?>? parentId,
      Value<String>? name,
      Value<String>? type,
      Value<String>? purpose,
      Value<int>? goal,
      Value<String>? goalUnit,
      Value<String>? defaultSessionTitle,
      Value<String>? calendarColorId,
      Value<String>? presetsJson,
      Value<bool>? isGroup,
      Value<int>? sortOrder,
      Value<int>? createdAt,
      Value<bool>? isArchived,
      Value<int>? rowid}) {
    return HabitsCompanion(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      type: type ?? this.type,
      purpose: purpose ?? this.purpose,
      goal: goal ?? this.goal,
      goalUnit: goalUnit ?? this.goalUnit,
      defaultSessionTitle: defaultSessionTitle ?? this.defaultSessionTitle,
      calendarColorId: calendarColorId ?? this.calendarColorId,
      presetsJson: presetsJson ?? this.presetsJson,
      isGroup: isGroup ?? this.isGroup,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      isArchived: isArchived ?? this.isArchived,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (purpose.present) {
      map['purpose'] = Variable<String>(purpose.value);
    }
    if (goal.present) {
      map['goal'] = Variable<int>(goal.value);
    }
    if (goalUnit.present) {
      map['goal_unit'] = Variable<String>(goalUnit.value);
    }
    if (defaultSessionTitle.present) {
      map['default_session_title'] =
          Variable<String>(defaultSessionTitle.value);
    }
    if (calendarColorId.present) {
      map['calendar_color_id'] = Variable<String>(calendarColorId.value);
    }
    if (presetsJson.present) {
      map['presets_json'] = Variable<String>(presetsJson.value);
    }
    if (isGroup.present) {
      map['is_group'] = Variable<bool>(isGroup.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitsCompanion(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('purpose: $purpose, ')
          ..write('goal: $goal, ')
          ..write('goalUnit: $goalUnit, ')
          ..write('defaultSessionTitle: $defaultSessionTitle, ')
          ..write('calendarColorId: $calendarColorId, ')
          ..write('presetsJson: $presetsJson, ')
          ..write('isGroup: $isGroup, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('isArchived: $isArchived, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _habitIdMeta =
      const VerificationMeta('habitId');
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
      'habit_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<int> startedAt = GeneratedColumn<int>(
      'started_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<int> endedAt = GeneratedColumn<int>(
      'ended_at', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _activeBlockEndAtMeta =
      const VerificationMeta('activeBlockEndAt');
  @override
  late final GeneratedColumn<int> activeBlockEndAt = GeneratedColumn<int>(
      'active_block_end_at', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _isStopwatchMeta =
      const VerificationMeta('isStopwatch');
  @override
  late final GeneratedColumn<bool> isStopwatch = GeneratedColumn<bool>(
      'is_stopwatch', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_stopwatch" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _totalMinutesMeta =
      const VerificationMeta('totalMinutes');
  @override
  late final GeneratedColumn<int> totalMinutes = GeneratedColumn<int>(
      'total_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _blockCountMeta =
      const VerificationMeta('blockCount');
  @override
  late final GeneratedColumn<int> blockCount = GeneratedColumn<int>(
      'block_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _calendarEventIdMeta =
      const VerificationMeta('calendarEventId');
  @override
  late final GeneratedColumn<String> calendarEventId = GeneratedColumn<String>(
      'calendar_event_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _localDateMeta =
      const VerificationMeta('localDate');
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
      'local_date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        habitId,
        title,
        startedAt,
        endedAt,
        activeBlockEndAt,
        isStopwatch,
        status,
        totalMinutes,
        blockCount,
        calendarEventId,
        localDate,
        notes
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(Insertable<Session> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(_habitIdMeta,
          habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta));
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    }
    if (data.containsKey('active_block_end_at')) {
      context.handle(
          _activeBlockEndAtMeta,
          activeBlockEndAt.isAcceptableOrUnknown(
              data['active_block_end_at']!, _activeBlockEndAtMeta));
    }
    if (data.containsKey('is_stopwatch')) {
      context.handle(
          _isStopwatchMeta,
          isStopwatch.isAcceptableOrUnknown(
              data['is_stopwatch']!, _isStopwatchMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('total_minutes')) {
      context.handle(
          _totalMinutesMeta,
          totalMinutes.isAcceptableOrUnknown(
              data['total_minutes']!, _totalMinutesMeta));
    }
    if (data.containsKey('block_count')) {
      context.handle(
          _blockCountMeta,
          blockCount.isAcceptableOrUnknown(
              data['block_count']!, _blockCountMeta));
    }
    if (data.containsKey('calendar_event_id')) {
      context.handle(
          _calendarEventIdMeta,
          calendarEventId.isAcceptableOrUnknown(
              data['calendar_event_id']!, _calendarEventIdMeta));
    }
    if (data.containsKey('local_date')) {
      context.handle(_localDateMeta,
          localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta));
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      habitId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}habit_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}ended_at']),
      activeBlockEndAt: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}active_block_end_at']),
      isStopwatch: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_stopwatch'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      totalMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}total_minutes'])!,
      blockCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_count'])!,
      calendarEventId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}calendar_event_id']),
      localDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_date'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final String id;
  final String habitId;
  final String title;
  final int startedAt;
  final int? endedAt;
  final int? activeBlockEndAt;
  final bool isStopwatch;
  final String status;
  final int totalMinutes;
  final int blockCount;
  final String? calendarEventId;
  final String localDate;
  final String? notes;
  const Session(
      {required this.id,
      required this.habitId,
      required this.title,
      required this.startedAt,
      this.endedAt,
      this.activeBlockEndAt,
      required this.isStopwatch,
      required this.status,
      required this.totalMinutes,
      required this.blockCount,
      this.calendarEventId,
      required this.localDate,
      this.notes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    map['title'] = Variable<String>(title);
    map['started_at'] = Variable<int>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<int>(endedAt);
    }
    if (!nullToAbsent || activeBlockEndAt != null) {
      map['active_block_end_at'] = Variable<int>(activeBlockEndAt);
    }
    map['is_stopwatch'] = Variable<bool>(isStopwatch);
    map['status'] = Variable<String>(status);
    map['total_minutes'] = Variable<int>(totalMinutes);
    map['block_count'] = Variable<int>(blockCount);
    if (!nullToAbsent || calendarEventId != null) {
      map['calendar_event_id'] = Variable<String>(calendarEventId);
    }
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      habitId: Value(habitId),
      title: Value(title),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      activeBlockEndAt: activeBlockEndAt == null && nullToAbsent
          ? const Value.absent()
          : Value(activeBlockEndAt),
      isStopwatch: Value(isStopwatch),
      status: Value(status),
      totalMinutes: Value(totalMinutes),
      blockCount: Value(blockCount),
      calendarEventId: calendarEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(calendarEventId),
      localDate: Value(localDate),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
    );
  }

  factory Session.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      title: serializer.fromJson<String>(json['title']),
      startedAt: serializer.fromJson<int>(json['startedAt']),
      endedAt: serializer.fromJson<int?>(json['endedAt']),
      activeBlockEndAt: serializer.fromJson<int?>(json['activeBlockEndAt']),
      isStopwatch: serializer.fromJson<bool>(json['isStopwatch']),
      status: serializer.fromJson<String>(json['status']),
      totalMinutes: serializer.fromJson<int>(json['totalMinutes']),
      blockCount: serializer.fromJson<int>(json['blockCount']),
      calendarEventId: serializer.fromJson<String?>(json['calendarEventId']),
      localDate: serializer.fromJson<String>(json['localDate']),
      notes: serializer.fromJson<String?>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'title': serializer.toJson<String>(title),
      'startedAt': serializer.toJson<int>(startedAt),
      'endedAt': serializer.toJson<int?>(endedAt),
      'activeBlockEndAt': serializer.toJson<int?>(activeBlockEndAt),
      'isStopwatch': serializer.toJson<bool>(isStopwatch),
      'status': serializer.toJson<String>(status),
      'totalMinutes': serializer.toJson<int>(totalMinutes),
      'blockCount': serializer.toJson<int>(blockCount),
      'calendarEventId': serializer.toJson<String?>(calendarEventId),
      'localDate': serializer.toJson<String>(localDate),
      'notes': serializer.toJson<String?>(notes),
    };
  }

  Session copyWith(
          {String? id,
          String? habitId,
          String? title,
          int? startedAt,
          Value<int?> endedAt = const Value.absent(),
          Value<int?> activeBlockEndAt = const Value.absent(),
          bool? isStopwatch,
          String? status,
          int? totalMinutes,
          int? blockCount,
          Value<String?> calendarEventId = const Value.absent(),
          String? localDate,
          Value<String?> notes = const Value.absent()}) =>
      Session(
        id: id ?? this.id,
        habitId: habitId ?? this.habitId,
        title: title ?? this.title,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt.present ? endedAt.value : this.endedAt,
        activeBlockEndAt: activeBlockEndAt.present
            ? activeBlockEndAt.value
            : this.activeBlockEndAt,
        isStopwatch: isStopwatch ?? this.isStopwatch,
        status: status ?? this.status,
        totalMinutes: totalMinutes ?? this.totalMinutes,
        blockCount: blockCount ?? this.blockCount,
        calendarEventId: calendarEventId.present
            ? calendarEventId.value
            : this.calendarEventId,
        localDate: localDate ?? this.localDate,
        notes: notes.present ? notes.value : this.notes,
      );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      title: data.title.present ? data.title.value : this.title,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      activeBlockEndAt: data.activeBlockEndAt.present
          ? data.activeBlockEndAt.value
          : this.activeBlockEndAt,
      isStopwatch:
          data.isStopwatch.present ? data.isStopwatch.value : this.isStopwatch,
      status: data.status.present ? data.status.value : this.status,
      totalMinutes: data.totalMinutes.present
          ? data.totalMinutes.value
          : this.totalMinutes,
      blockCount:
          data.blockCount.present ? data.blockCount.value : this.blockCount,
      calendarEventId: data.calendarEventId.present
          ? data.calendarEventId.value
          : this.calendarEventId,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('title: $title, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeBlockEndAt: $activeBlockEndAt, ')
          ..write('isStopwatch: $isStopwatch, ')
          ..write('status: $status, ')
          ..write('totalMinutes: $totalMinutes, ')
          ..write('blockCount: $blockCount, ')
          ..write('calendarEventId: $calendarEventId, ')
          ..write('localDate: $localDate, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      habitId,
      title,
      startedAt,
      endedAt,
      activeBlockEndAt,
      isStopwatch,
      status,
      totalMinutes,
      blockCount,
      calendarEventId,
      localDate,
      notes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.title == this.title &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.activeBlockEndAt == this.activeBlockEndAt &&
          other.isStopwatch == this.isStopwatch &&
          other.status == this.status &&
          other.totalMinutes == this.totalMinutes &&
          other.blockCount == this.blockCount &&
          other.calendarEventId == this.calendarEventId &&
          other.localDate == this.localDate &&
          other.notes == this.notes);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<String> title;
  final Value<int> startedAt;
  final Value<int?> endedAt;
  final Value<int?> activeBlockEndAt;
  final Value<bool> isStopwatch;
  final Value<String> status;
  final Value<int> totalMinutes;
  final Value<int> blockCount;
  final Value<String?> calendarEventId;
  final Value<String> localDate;
  final Value<String?> notes;
  final Value<int> rowid;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.title = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.activeBlockEndAt = const Value.absent(),
    this.isStopwatch = const Value.absent(),
    this.status = const Value.absent(),
    this.totalMinutes = const Value.absent(),
    this.blockCount = const Value.absent(),
    this.calendarEventId = const Value.absent(),
    this.localDate = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionsCompanion.insert({
    required String id,
    required String habitId,
    required String title,
    required int startedAt,
    this.endedAt = const Value.absent(),
    this.activeBlockEndAt = const Value.absent(),
    this.isStopwatch = const Value.absent(),
    required String status,
    this.totalMinutes = const Value.absent(),
    this.blockCount = const Value.absent(),
    this.calendarEventId = const Value.absent(),
    required String localDate,
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        habitId = Value(habitId),
        title = Value(title),
        startedAt = Value(startedAt),
        status = Value(status),
        localDate = Value(localDate);
  static Insertable<Session> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<String>? title,
    Expression<int>? startedAt,
    Expression<int>? endedAt,
    Expression<int>? activeBlockEndAt,
    Expression<bool>? isStopwatch,
    Expression<String>? status,
    Expression<int>? totalMinutes,
    Expression<int>? blockCount,
    Expression<String>? calendarEventId,
    Expression<String>? localDate,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (title != null) 'title': title,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (activeBlockEndAt != null) 'active_block_end_at': activeBlockEndAt,
      if (isStopwatch != null) 'is_stopwatch': isStopwatch,
      if (status != null) 'status': status,
      if (totalMinutes != null) 'total_minutes': totalMinutes,
      if (blockCount != null) 'block_count': blockCount,
      if (calendarEventId != null) 'calendar_event_id': calendarEventId,
      if (localDate != null) 'local_date': localDate,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionsCompanion copyWith(
      {Value<String>? id,
      Value<String>? habitId,
      Value<String>? title,
      Value<int>? startedAt,
      Value<int?>? endedAt,
      Value<int?>? activeBlockEndAt,
      Value<bool>? isStopwatch,
      Value<String>? status,
      Value<int>? totalMinutes,
      Value<int>? blockCount,
      Value<String?>? calendarEventId,
      Value<String>? localDate,
      Value<String?>? notes,
      Value<int>? rowid}) {
    return SessionsCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      title: title ?? this.title,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      activeBlockEndAt: activeBlockEndAt ?? this.activeBlockEndAt,
      isStopwatch: isStopwatch ?? this.isStopwatch,
      status: status ?? this.status,
      totalMinutes: totalMinutes ?? this.totalMinutes,
      blockCount: blockCount ?? this.blockCount,
      calendarEventId: calendarEventId ?? this.calendarEventId,
      localDate: localDate ?? this.localDate,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<int>(endedAt.value);
    }
    if (activeBlockEndAt.present) {
      map['active_block_end_at'] = Variable<int>(activeBlockEndAt.value);
    }
    if (isStopwatch.present) {
      map['is_stopwatch'] = Variable<bool>(isStopwatch.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (totalMinutes.present) {
      map['total_minutes'] = Variable<int>(totalMinutes.value);
    }
    if (blockCount.present) {
      map['block_count'] = Variable<int>(blockCount.value);
    }
    if (calendarEventId.present) {
      map['calendar_event_id'] = Variable<String>(calendarEventId.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('title: $title, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('activeBlockEndAt: $activeBlockEndAt, ')
          ..write('isStopwatch: $isStopwatch, ')
          ..write('status: $status, ')
          ..write('totalMinutes: $totalMinutes, ')
          ..write('blockCount: $blockCount, ')
          ..write('calendarEventId: $calendarEventId, ')
          ..write('localDate: $localDate, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionBlocksTable extends SessionBlocks
    with TableInfo<$SessionBlocksTable, SessionBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
      'session_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _habitIdMeta =
      const VerificationMeta('habitId');
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
      'habit_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _blockIndexMeta =
      const VerificationMeta('blockIndex');
  @override
  late final GeneratedColumn<int> blockIndex = GeneratedColumn<int>(
      'block_index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _durationMinutesMeta =
      const VerificationMeta('durationMinutes');
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
      'duration_minutes', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _isStopwatchMeta =
      const VerificationMeta('isStopwatch');
  @override
  late final GeneratedColumn<bool> isStopwatch = GeneratedColumn<bool>(
      'is_stopwatch', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_stopwatch" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<int> startedAt = GeneratedColumn<int>(
      'started_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _targetEndAtMeta =
      const VerificationMeta('targetEndAt');
  @override
  late final GeneratedColumn<int> targetEndAt = GeneratedColumn<int>(
      'target_end_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _completedAtMeta =
      const VerificationMeta('completedAt');
  @override
  late final GeneratedColumn<int> completedAt = GeneratedColumn<int>(
      'completed_at', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _localDateMeta =
      const VerificationMeta('localDate');
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
      'local_date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sessionId,
        habitId,
        blockIndex,
        durationMinutes,
        isStopwatch,
        startedAt,
        targetEndAt,
        completedAt,
        localDate
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_blocks';
  @override
  VerificationContext validateIntegrity(Insertable<SessionBlock> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(_habitIdMeta,
          habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta));
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('block_index')) {
      context.handle(
          _blockIndexMeta,
          blockIndex.isAcceptableOrUnknown(
              data['block_index']!, _blockIndexMeta));
    } else if (isInserting) {
      context.missing(_blockIndexMeta);
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
          _durationMinutesMeta,
          durationMinutes.isAcceptableOrUnknown(
              data['duration_minutes']!, _durationMinutesMeta));
    } else if (isInserting) {
      context.missing(_durationMinutesMeta);
    }
    if (data.containsKey('is_stopwatch')) {
      context.handle(
          _isStopwatchMeta,
          isStopwatch.isAcceptableOrUnknown(
              data['is_stopwatch']!, _isStopwatchMeta));
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('target_end_at')) {
      context.handle(
          _targetEndAtMeta,
          targetEndAt.isAcceptableOrUnknown(
              data['target_end_at']!, _targetEndAtMeta));
    } else if (isInserting) {
      context.missing(_targetEndAtMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
          _completedAtMeta,
          completedAt.isAcceptableOrUnknown(
              data['completed_at']!, _completedAtMeta));
    }
    if (data.containsKey('local_date')) {
      context.handle(_localDateMeta,
          localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta));
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionBlock(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session_id'])!,
      habitId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}habit_id'])!,
      blockIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}block_index'])!,
      durationMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_minutes'])!,
      isStopwatch: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_stopwatch'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}started_at'])!,
      targetEndAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}target_end_at'])!,
      completedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}completed_at']),
      localDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_date'])!,
    );
  }

  @override
  $SessionBlocksTable createAlias(String alias) {
    return $SessionBlocksTable(attachedDatabase, alias);
  }
}

class SessionBlock extends DataClass implements Insertable<SessionBlock> {
  final String id;
  final String sessionId;
  final String habitId;
  final int blockIndex;
  final int durationMinutes;
  final bool isStopwatch;
  final int startedAt;
  final int targetEndAt;
  final int? completedAt;
  final String localDate;
  const SessionBlock(
      {required this.id,
      required this.sessionId,
      required this.habitId,
      required this.blockIndex,
      required this.durationMinutes,
      required this.isStopwatch,
      required this.startedAt,
      required this.targetEndAt,
      this.completedAt,
      required this.localDate});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['habit_id'] = Variable<String>(habitId);
    map['block_index'] = Variable<int>(blockIndex);
    map['duration_minutes'] = Variable<int>(durationMinutes);
    map['is_stopwatch'] = Variable<bool>(isStopwatch);
    map['started_at'] = Variable<int>(startedAt);
    map['target_end_at'] = Variable<int>(targetEndAt);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<int>(completedAt);
    }
    map['local_date'] = Variable<String>(localDate);
    return map;
  }

  SessionBlocksCompanion toCompanion(bool nullToAbsent) {
    return SessionBlocksCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      habitId: Value(habitId),
      blockIndex: Value(blockIndex),
      durationMinutes: Value(durationMinutes),
      isStopwatch: Value(isStopwatch),
      startedAt: Value(startedAt),
      targetEndAt: Value(targetEndAt),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      localDate: Value(localDate),
    );
  }

  factory SessionBlock.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionBlock(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      habitId: serializer.fromJson<String>(json['habitId']),
      blockIndex: serializer.fromJson<int>(json['blockIndex']),
      durationMinutes: serializer.fromJson<int>(json['durationMinutes']),
      isStopwatch: serializer.fromJson<bool>(json['isStopwatch']),
      startedAt: serializer.fromJson<int>(json['startedAt']),
      targetEndAt: serializer.fromJson<int>(json['targetEndAt']),
      completedAt: serializer.fromJson<int?>(json['completedAt']),
      localDate: serializer.fromJson<String>(json['localDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'habitId': serializer.toJson<String>(habitId),
      'blockIndex': serializer.toJson<int>(blockIndex),
      'durationMinutes': serializer.toJson<int>(durationMinutes),
      'isStopwatch': serializer.toJson<bool>(isStopwatch),
      'startedAt': serializer.toJson<int>(startedAt),
      'targetEndAt': serializer.toJson<int>(targetEndAt),
      'completedAt': serializer.toJson<int?>(completedAt),
      'localDate': serializer.toJson<String>(localDate),
    };
  }

  SessionBlock copyWith(
          {String? id,
          String? sessionId,
          String? habitId,
          int? blockIndex,
          int? durationMinutes,
          bool? isStopwatch,
          int? startedAt,
          int? targetEndAt,
          Value<int?> completedAt = const Value.absent(),
          String? localDate}) =>
      SessionBlock(
        id: id ?? this.id,
        sessionId: sessionId ?? this.sessionId,
        habitId: habitId ?? this.habitId,
        blockIndex: blockIndex ?? this.blockIndex,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        isStopwatch: isStopwatch ?? this.isStopwatch,
        startedAt: startedAt ?? this.startedAt,
        targetEndAt: targetEndAt ?? this.targetEndAt,
        completedAt: completedAt.present ? completedAt.value : this.completedAt,
        localDate: localDate ?? this.localDate,
      );
  SessionBlock copyWithCompanion(SessionBlocksCompanion data) {
    return SessionBlock(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      blockIndex:
          data.blockIndex.present ? data.blockIndex.value : this.blockIndex,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      isStopwatch:
          data.isStopwatch.present ? data.isStopwatch.value : this.isStopwatch,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      targetEndAt:
          data.targetEndAt.present ? data.targetEndAt.value : this.targetEndAt,
      completedAt:
          data.completedAt.present ? data.completedAt.value : this.completedAt,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionBlock(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('habitId: $habitId, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('isStopwatch: $isStopwatch, ')
          ..write('startedAt: $startedAt, ')
          ..write('targetEndAt: $targetEndAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('localDate: $localDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      sessionId,
      habitId,
      blockIndex,
      durationMinutes,
      isStopwatch,
      startedAt,
      targetEndAt,
      completedAt,
      localDate);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionBlock &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.habitId == this.habitId &&
          other.blockIndex == this.blockIndex &&
          other.durationMinutes == this.durationMinutes &&
          other.isStopwatch == this.isStopwatch &&
          other.startedAt == this.startedAt &&
          other.targetEndAt == this.targetEndAt &&
          other.completedAt == this.completedAt &&
          other.localDate == this.localDate);
}

class SessionBlocksCompanion extends UpdateCompanion<SessionBlock> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<String> habitId;
  final Value<int> blockIndex;
  final Value<int> durationMinutes;
  final Value<bool> isStopwatch;
  final Value<int> startedAt;
  final Value<int> targetEndAt;
  final Value<int?> completedAt;
  final Value<String> localDate;
  final Value<int> rowid;
  const SessionBlocksCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.habitId = const Value.absent(),
    this.blockIndex = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.isStopwatch = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.targetEndAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.localDate = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionBlocksCompanion.insert({
    required String id,
    required String sessionId,
    required String habitId,
    required int blockIndex,
    required int durationMinutes,
    this.isStopwatch = const Value.absent(),
    required int startedAt,
    required int targetEndAt,
    this.completedAt = const Value.absent(),
    required String localDate,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        sessionId = Value(sessionId),
        habitId = Value(habitId),
        blockIndex = Value(blockIndex),
        durationMinutes = Value(durationMinutes),
        startedAt = Value(startedAt),
        targetEndAt = Value(targetEndAt),
        localDate = Value(localDate);
  static Insertable<SessionBlock> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<String>? habitId,
    Expression<int>? blockIndex,
    Expression<int>? durationMinutes,
    Expression<bool>? isStopwatch,
    Expression<int>? startedAt,
    Expression<int>? targetEndAt,
    Expression<int>? completedAt,
    Expression<String>? localDate,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (habitId != null) 'habit_id': habitId,
      if (blockIndex != null) 'block_index': blockIndex,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (isStopwatch != null) 'is_stopwatch': isStopwatch,
      if (startedAt != null) 'started_at': startedAt,
      if (targetEndAt != null) 'target_end_at': targetEndAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (localDate != null) 'local_date': localDate,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionBlocksCompanion copyWith(
      {Value<String>? id,
      Value<String>? sessionId,
      Value<String>? habitId,
      Value<int>? blockIndex,
      Value<int>? durationMinutes,
      Value<bool>? isStopwatch,
      Value<int>? startedAt,
      Value<int>? targetEndAt,
      Value<int?>? completedAt,
      Value<String>? localDate,
      Value<int>? rowid}) {
    return SessionBlocksCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      habitId: habitId ?? this.habitId,
      blockIndex: blockIndex ?? this.blockIndex,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      isStopwatch: isStopwatch ?? this.isStopwatch,
      startedAt: startedAt ?? this.startedAt,
      targetEndAt: targetEndAt ?? this.targetEndAt,
      completedAt: completedAt ?? this.completedAt,
      localDate: localDate ?? this.localDate,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (blockIndex.present) {
      map['block_index'] = Variable<int>(blockIndex.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (isStopwatch.present) {
      map['is_stopwatch'] = Variable<bool>(isStopwatch.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(startedAt.value);
    }
    if (targetEndAt.present) {
      map['target_end_at'] = Variable<int>(targetEndAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<int>(completedAt.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionBlocksCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('habitId: $habitId, ')
          ..write('blockIndex: $blockIndex, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('isStopwatch: $isStopwatch, ')
          ..write('startedAt: $startedAt, ')
          ..write('targetEndAt: $targetEndAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('localDate: $localDate, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RepLogsTable extends RepLogs with TableInfo<$RepLogsTable, RepLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RepLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _habitIdMeta =
      const VerificationMeta('habitId');
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
      'habit_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parentHabitIdMeta =
      const VerificationMeta('parentHabitId');
  @override
  late final GeneratedColumn<String> parentHabitId = GeneratedColumn<String>(
      'parent_habit_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
      'reps', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _loggedAtMeta =
      const VerificationMeta('loggedAt');
  @override
  late final GeneratedColumn<int> loggedAt = GeneratedColumn<int>(
      'logged_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _localDateMeta =
      const VerificationMeta('localDate');
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
      'local_date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, habitId, parentHabitId, reps, loggedAt, localDate, notes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rep_logs';
  @override
  VerificationContext validateIntegrity(Insertable<RepLog> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(_habitIdMeta,
          habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta));
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('parent_habit_id')) {
      context.handle(
          _parentHabitIdMeta,
          parentHabitId.isAcceptableOrUnknown(
              data['parent_habit_id']!, _parentHabitIdMeta));
    }
    if (data.containsKey('reps')) {
      context.handle(
          _repsMeta, reps.isAcceptableOrUnknown(data['reps']!, _repsMeta));
    } else if (isInserting) {
      context.missing(_repsMeta);
    }
    if (data.containsKey('logged_at')) {
      context.handle(_loggedAtMeta,
          loggedAt.isAcceptableOrUnknown(data['logged_at']!, _loggedAtMeta));
    } else if (isInserting) {
      context.missing(_loggedAtMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(_localDateMeta,
          localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta));
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RepLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RepLog(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      habitId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}habit_id'])!,
      parentHabitId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parent_habit_id']),
      reps: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}reps'])!,
      loggedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}logged_at'])!,
      localDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_date'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes']),
    );
  }

  @override
  $RepLogsTable createAlias(String alias) {
    return $RepLogsTable(attachedDatabase, alias);
  }
}

class RepLog extends DataClass implements Insertable<RepLog> {
  final String id;
  final String habitId;
  final String? parentHabitId;
  final int reps;
  final int loggedAt;
  final String localDate;
  final String? notes;
  const RepLog(
      {required this.id,
      required this.habitId,
      this.parentHabitId,
      required this.reps,
      required this.loggedAt,
      required this.localDate,
      this.notes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    if (!nullToAbsent || parentHabitId != null) {
      map['parent_habit_id'] = Variable<String>(parentHabitId);
    }
    map['reps'] = Variable<int>(reps);
    map['logged_at'] = Variable<int>(loggedAt);
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    return map;
  }

  RepLogsCompanion toCompanion(bool nullToAbsent) {
    return RepLogsCompanion(
      id: Value(id),
      habitId: Value(habitId),
      parentHabitId: parentHabitId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentHabitId),
      reps: Value(reps),
      loggedAt: Value(loggedAt),
      localDate: Value(localDate),
      notes:
          notes == null && nullToAbsent ? const Value.absent() : Value(notes),
    );
  }

  factory RepLog.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RepLog(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      parentHabitId: serializer.fromJson<String?>(json['parentHabitId']),
      reps: serializer.fromJson<int>(json['reps']),
      loggedAt: serializer.fromJson<int>(json['loggedAt']),
      localDate: serializer.fromJson<String>(json['localDate']),
      notes: serializer.fromJson<String?>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'parentHabitId': serializer.toJson<String?>(parentHabitId),
      'reps': serializer.toJson<int>(reps),
      'loggedAt': serializer.toJson<int>(loggedAt),
      'localDate': serializer.toJson<String>(localDate),
      'notes': serializer.toJson<String?>(notes),
    };
  }

  RepLog copyWith(
          {String? id,
          String? habitId,
          Value<String?> parentHabitId = const Value.absent(),
          int? reps,
          int? loggedAt,
          String? localDate,
          Value<String?> notes = const Value.absent()}) =>
      RepLog(
        id: id ?? this.id,
        habitId: habitId ?? this.habitId,
        parentHabitId:
            parentHabitId.present ? parentHabitId.value : this.parentHabitId,
        reps: reps ?? this.reps,
        loggedAt: loggedAt ?? this.loggedAt,
        localDate: localDate ?? this.localDate,
        notes: notes.present ? notes.value : this.notes,
      );
  RepLog copyWithCompanion(RepLogsCompanion data) {
    return RepLog(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      parentHabitId: data.parentHabitId.present
          ? data.parentHabitId.value
          : this.parentHabitId,
      reps: data.reps.present ? data.reps.value : this.reps,
      loggedAt: data.loggedAt.present ? data.loggedAt.value : this.loggedAt,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RepLog(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('parentHabitId: $parentHabitId, ')
          ..write('reps: $reps, ')
          ..write('loggedAt: $loggedAt, ')
          ..write('localDate: $localDate, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, habitId, parentHabitId, reps, loggedAt, localDate, notes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RepLog &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.parentHabitId == this.parentHabitId &&
          other.reps == this.reps &&
          other.loggedAt == this.loggedAt &&
          other.localDate == this.localDate &&
          other.notes == this.notes);
}

class RepLogsCompanion extends UpdateCompanion<RepLog> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<String?> parentHabitId;
  final Value<int> reps;
  final Value<int> loggedAt;
  final Value<String> localDate;
  final Value<String?> notes;
  final Value<int> rowid;
  const RepLogsCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.parentHabitId = const Value.absent(),
    this.reps = const Value.absent(),
    this.loggedAt = const Value.absent(),
    this.localDate = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RepLogsCompanion.insert({
    required String id,
    required String habitId,
    this.parentHabitId = const Value.absent(),
    required int reps,
    required int loggedAt,
    required String localDate,
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        habitId = Value(habitId),
        reps = Value(reps),
        loggedAt = Value(loggedAt),
        localDate = Value(localDate);
  static Insertable<RepLog> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<String>? parentHabitId,
    Expression<int>? reps,
    Expression<int>? loggedAt,
    Expression<String>? localDate,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (parentHabitId != null) 'parent_habit_id': parentHabitId,
      if (reps != null) 'reps': reps,
      if (loggedAt != null) 'logged_at': loggedAt,
      if (localDate != null) 'local_date': localDate,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RepLogsCompanion copyWith(
      {Value<String>? id,
      Value<String>? habitId,
      Value<String?>? parentHabitId,
      Value<int>? reps,
      Value<int>? loggedAt,
      Value<String>? localDate,
      Value<String?>? notes,
      Value<int>? rowid}) {
    return RepLogsCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      parentHabitId: parentHabitId ?? this.parentHabitId,
      reps: reps ?? this.reps,
      loggedAt: loggedAt ?? this.loggedAt,
      localDate: localDate ?? this.localDate,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (parentHabitId.present) {
      map['parent_habit_id'] = Variable<String>(parentHabitId.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (loggedAt.present) {
      map['logged_at'] = Variable<int>(loggedAt.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RepLogsCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('parentHabitId: $parentHabitId, ')
          ..write('reps: $reps, ')
          ..write('loggedAt: $loggedAt, ')
          ..write('localDate: $localDate, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarLinksTable extends CalendarLinks
    with TableInfo<$CalendarLinksTable, CalendarLink> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarLinksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityTypeMeta =
      const VerificationMeta('entityType');
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
      'entity_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _entityIdMeta =
      const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
      'entity_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _habitIdMeta =
      const VerificationMeta('habitId');
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
      'habit_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _localDateMeta =
      const VerificationMeta('localDate');
  @override
  late final GeneratedColumn<String> localDate = GeneratedColumn<String>(
      'local_date', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _googleEventIdMeta =
      const VerificationMeta('googleEventId');
  @override
  late final GeneratedColumn<String> googleEventId = GeneratedColumn<String>(
      'google_event_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _calendarIdMeta =
      const VerificationMeta('calendarId');
  @override
  late final GeneratedColumn<String> calendarId = GeneratedColumn<String>(
      'calendar_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _lastSyncedAtMeta =
      const VerificationMeta('lastSyncedAt');
  @override
  late final GeneratedColumn<int> lastSyncedAt = GeneratedColumn<int>(
      'last_synced_at', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _lastErrorMeta =
      const VerificationMeta('lastError');
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
      'last_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _retryCountMeta =
      const VerificationMeta('retryCount');
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
      'retry_count', aliasedName, true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        entityType,
        entityId,
        habitId,
        localDate,
        googleEventId,
        calendarId,
        syncStatus,
        payloadJson,
        lastSyncedAt,
        lastError,
        updatedAt,
        retryCount
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_links';
  @override
  VerificationContext validateIntegrity(Insertable<CalendarLink> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
          _entityTypeMeta,
          entityType.isAcceptableOrUnknown(
              data['entity_type']!, _entityTypeMeta));
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta,
          entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(_habitIdMeta,
          habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta));
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('local_date')) {
      context.handle(_localDateMeta,
          localDate.isAcceptableOrUnknown(data['local_date']!, _localDateMeta));
    } else if (isInserting) {
      context.missing(_localDateMeta);
    }
    if (data.containsKey('google_event_id')) {
      context.handle(
          _googleEventIdMeta,
          googleEventId.isAcceptableOrUnknown(
              data['google_event_id']!, _googleEventIdMeta));
    }
    if (data.containsKey('calendar_id')) {
      context.handle(
          _calendarIdMeta,
          calendarId.isAcceptableOrUnknown(
              data['calendar_id']!, _calendarIdMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    } else if (isInserting) {
      context.missing(_syncStatusMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
          _lastSyncedAtMeta,
          lastSyncedAt.isAcceptableOrUnknown(
              data['last_synced_at']!, _lastSyncedAtMeta));
    }
    if (data.containsKey('last_error')) {
      context.handle(_lastErrorMeta,
          lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('retry_count')) {
      context.handle(
          _retryCountMeta,
          retryCount.isAcceptableOrUnknown(
              data['retry_count']!, _retryCountMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarLink map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarLink(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      entityType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_type'])!,
      entityId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_id'])!,
      habitId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}habit_id'])!,
      localDate: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_date'])!,
      googleEventId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}google_event_id']),
      calendarId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}calendar_id']),
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      lastSyncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}last_synced_at']),
      lastError: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}last_error']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
      retryCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}retry_count']),
    );
  }

  @override
  $CalendarLinksTable createAlias(String alias) {
    return $CalendarLinksTable(attachedDatabase, alias);
  }
}

class CalendarLink extends DataClass implements Insertable<CalendarLink> {
  final String id;
  final String entityType;
  final String entityId;
  final String habitId;
  final String localDate;
  final String? googleEventId;
  final String? calendarId;
  final String syncStatus;
  final String payloadJson;
  final int? lastSyncedAt;
  final String? lastError;
  final int updatedAt;
  final int? retryCount;
  const CalendarLink(
      {required this.id,
      required this.entityType,
      required this.entityId,
      required this.habitId,
      required this.localDate,
      this.googleEventId,
      this.calendarId,
      required this.syncStatus,
      required this.payloadJson,
      this.lastSyncedAt,
      this.lastError,
      required this.updatedAt,
      this.retryCount});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['habit_id'] = Variable<String>(habitId);
    map['local_date'] = Variable<String>(localDate);
    if (!nullToAbsent || googleEventId != null) {
      map['google_event_id'] = Variable<String>(googleEventId);
    }
    if (!nullToAbsent || calendarId != null) {
      map['calendar_id'] = Variable<String>(calendarId);
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['payload_json'] = Variable<String>(payloadJson);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<int>(lastSyncedAt);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || retryCount != null) {
      map['retry_count'] = Variable<int>(retryCount);
    }
    return map;
  }

  CalendarLinksCompanion toCompanion(bool nullToAbsent) {
    return CalendarLinksCompanion(
      id: Value(id),
      entityType: Value(entityType),
      entityId: Value(entityId),
      habitId: Value(habitId),
      localDate: Value(localDate),
      googleEventId: googleEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(googleEventId),
      calendarId: calendarId == null && nullToAbsent
          ? const Value.absent()
          : Value(calendarId),
      syncStatus: Value(syncStatus),
      payloadJson: Value(payloadJson),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      updatedAt: Value(updatedAt),
      retryCount: retryCount == null && nullToAbsent
          ? const Value.absent()
          : Value(retryCount),
    );
  }

  factory CalendarLink.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarLink(
      id: serializer.fromJson<String>(json['id']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      habitId: serializer.fromJson<String>(json['habitId']),
      localDate: serializer.fromJson<String>(json['localDate']),
      googleEventId: serializer.fromJson<String?>(json['googleEventId']),
      calendarId: serializer.fromJson<String?>(json['calendarId']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      lastSyncedAt: serializer.fromJson<int?>(json['lastSyncedAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      retryCount: serializer.fromJson<int?>(json['retryCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'habitId': serializer.toJson<String>(habitId),
      'localDate': serializer.toJson<String>(localDate),
      'googleEventId': serializer.toJson<String?>(googleEventId),
      'calendarId': serializer.toJson<String?>(calendarId),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'lastSyncedAt': serializer.toJson<int?>(lastSyncedAt),
      'lastError': serializer.toJson<String?>(lastError),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'retryCount': serializer.toJson<int?>(retryCount),
    };
  }

  CalendarLink copyWith(
          {String? id,
          String? entityType,
          String? entityId,
          String? habitId,
          String? localDate,
          Value<String?> googleEventId = const Value.absent(),
          Value<String?> calendarId = const Value.absent(),
          String? syncStatus,
          String? payloadJson,
          Value<int?> lastSyncedAt = const Value.absent(),
          Value<String?> lastError = const Value.absent(),
          int? updatedAt,
          Value<int?> retryCount = const Value.absent()}) =>
      CalendarLink(
        id: id ?? this.id,
        entityType: entityType ?? this.entityType,
        entityId: entityId ?? this.entityId,
        habitId: habitId ?? this.habitId,
        localDate: localDate ?? this.localDate,
        googleEventId:
            googleEventId.present ? googleEventId.value : this.googleEventId,
        calendarId: calendarId.present ? calendarId.value : this.calendarId,
        syncStatus: syncStatus ?? this.syncStatus,
        payloadJson: payloadJson ?? this.payloadJson,
        lastSyncedAt:
            lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
        lastError: lastError.present ? lastError.value : this.lastError,
        updatedAt: updatedAt ?? this.updatedAt,
        retryCount: retryCount.present ? retryCount.value : this.retryCount,
      );
  CalendarLink copyWithCompanion(CalendarLinksCompanion data) {
    return CalendarLink(
      id: data.id.present ? data.id.value : this.id,
      entityType:
          data.entityType.present ? data.entityType.value : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      localDate: data.localDate.present ? data.localDate.value : this.localDate,
      googleEventId: data.googleEventId.present
          ? data.googleEventId.value
          : this.googleEventId,
      calendarId:
          data.calendarId.present ? data.calendarId.value : this.calendarId,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      retryCount:
          data.retryCount.present ? data.retryCount.value : this.retryCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarLink(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('habitId: $habitId, ')
          ..write('localDate: $localDate, ')
          ..write('googleEventId: $googleEventId, ')
          ..write('calendarId: $calendarId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('lastError: $lastError, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('retryCount: $retryCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      entityType,
      entityId,
      habitId,
      localDate,
      googleEventId,
      calendarId,
      syncStatus,
      payloadJson,
      lastSyncedAt,
      lastError,
      updatedAt,
      retryCount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarLink &&
          other.id == this.id &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.habitId == this.habitId &&
          other.localDate == this.localDate &&
          other.googleEventId == this.googleEventId &&
          other.calendarId == this.calendarId &&
          other.syncStatus == this.syncStatus &&
          other.payloadJson == this.payloadJson &&
          other.lastSyncedAt == this.lastSyncedAt &&
          other.lastError == this.lastError &&
          other.updatedAt == this.updatedAt &&
          other.retryCount == this.retryCount);
}

class CalendarLinksCompanion extends UpdateCompanion<CalendarLink> {
  final Value<String> id;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> habitId;
  final Value<String> localDate;
  final Value<String?> googleEventId;
  final Value<String?> calendarId;
  final Value<String> syncStatus;
  final Value<String> payloadJson;
  final Value<int?> lastSyncedAt;
  final Value<String?> lastError;
  final Value<int> updatedAt;
  final Value<int?> retryCount;
  final Value<int> rowid;
  const CalendarLinksCompanion({
    this.id = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.habitId = const Value.absent(),
    this.localDate = const Value.absent(),
    this.googleEventId = const Value.absent(),
    this.calendarId = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarLinksCompanion.insert({
    required String id,
    required String entityType,
    required String entityId,
    required String habitId,
    required String localDate,
    this.googleEventId = const Value.absent(),
    this.calendarId = const Value.absent(),
    required String syncStatus,
    required String payloadJson,
    this.lastSyncedAt = const Value.absent(),
    this.lastError = const Value.absent(),
    required int updatedAt,
    this.retryCount = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        entityType = Value(entityType),
        entityId = Value(entityId),
        habitId = Value(habitId),
        localDate = Value(localDate),
        syncStatus = Value(syncStatus),
        payloadJson = Value(payloadJson),
        updatedAt = Value(updatedAt);
  static Insertable<CalendarLink> custom({
    Expression<String>? id,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? habitId,
    Expression<String>? localDate,
    Expression<String>? googleEventId,
    Expression<String>? calendarId,
    Expression<String>? syncStatus,
    Expression<String>? payloadJson,
    Expression<int>? lastSyncedAt,
    Expression<String>? lastError,
    Expression<int>? updatedAt,
    Expression<int>? retryCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (habitId != null) 'habit_id': habitId,
      if (localDate != null) 'local_date': localDate,
      if (googleEventId != null) 'google_event_id': googleEventId,
      if (calendarId != null) 'calendar_id': calendarId,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (lastError != null) 'last_error': lastError,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (retryCount != null) 'retry_count': retryCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarLinksCompanion copyWith(
      {Value<String>? id,
      Value<String>? entityType,
      Value<String>? entityId,
      Value<String>? habitId,
      Value<String>? localDate,
      Value<String?>? googleEventId,
      Value<String?>? calendarId,
      Value<String>? syncStatus,
      Value<String>? payloadJson,
      Value<int?>? lastSyncedAt,
      Value<String?>? lastError,
      Value<int>? updatedAt,
      Value<int?>? retryCount,
      Value<int>? rowid}) {
    return CalendarLinksCompanion(
      id: id ?? this.id,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      habitId: habitId ?? this.habitId,
      localDate: localDate ?? this.localDate,
      googleEventId: googleEventId ?? this.googleEventId,
      calendarId: calendarId ?? this.calendarId,
      syncStatus: syncStatus ?? this.syncStatus,
      payloadJson: payloadJson ?? this.payloadJson,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: lastError ?? this.lastError,
      updatedAt: updatedAt ?? this.updatedAt,
      retryCount: retryCount ?? this.retryCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (localDate.present) {
      map['local_date'] = Variable<String>(localDate.value);
    }
    if (googleEventId.present) {
      map['google_event_id'] = Variable<String>(googleEventId.value);
    }
    if (calendarId.present) {
      map['calendar_id'] = Variable<String>(calendarId.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<int>(lastSyncedAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarLinksCompanion(')
          ..write('id: $id, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('habitId: $habitId, ')
          ..write('localDate: $localDate, ')
          ..write('googleEventId: $googleEventId, ')
          ..write('calendarId: $calendarId, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('lastError: $lastError, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('retryCount: $retryCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
      'key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<Setting> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
          _keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      key: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class Setting extends DataClass implements Insertable<Setting> {
  final String key;
  final String value;
  const Setting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(
      key: Value(key),
      value: Value(value),
    );
  }

  factory Setting.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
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

  Setting copyWith({String? key, String? value}) => Setting(
        key: key ?? this.key,
        value: value ?? this.value,
      );
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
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
      (other is Setting && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  })  : key = Value(key),
        value = Value(value);
  static Insertable<Setting> custom({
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

  SettingsCompanion copyWith(
      {Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(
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
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $HabitsTable habits = $HabitsTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $SessionBlocksTable sessionBlocks = $SessionBlocksTable(this);
  late final $RepLogsTable repLogs = $RepLogsTable(this);
  late final $CalendarLinksTable calendarLinks = $CalendarLinksTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [habits, sessions, sessionBlocks, repLogs, calendarLinks, settings];
}

typedef $$HabitsTableCreateCompanionBuilder = HabitsCompanion Function({
  required String id,
  Value<String?> parentId,
  required String name,
  required String type,
  required String purpose,
  required int goal,
  Value<String> goalUnit,
  Value<String> defaultSessionTitle,
  Value<String> calendarColorId,
  Value<String> presetsJson,
  Value<bool> isGroup,
  Value<int> sortOrder,
  required int createdAt,
  Value<bool> isArchived,
  Value<int> rowid,
});
typedef $$HabitsTableUpdateCompanionBuilder = HabitsCompanion Function({
  Value<String> id,
  Value<String?> parentId,
  Value<String> name,
  Value<String> type,
  Value<String> purpose,
  Value<int> goal,
  Value<String> goalUnit,
  Value<String> defaultSessionTitle,
  Value<String> calendarColorId,
  Value<String> presetsJson,
  Value<bool> isGroup,
  Value<int> sortOrder,
  Value<int> createdAt,
  Value<bool> isArchived,
  Value<int> rowid,
});

class $$HabitsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get purpose => $composableBuilder(
      column: $table.purpose, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get goal => $composableBuilder(
      column: $table.goal, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get goalUnit => $composableBuilder(
      column: $table.goalUnit, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get defaultSessionTitle => $composableBuilder(
      column: $table.defaultSessionTitle,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get calendarColorId => $composableBuilder(
      column: $table.calendarColorId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get presetsJson => $composableBuilder(
      column: $table.presetsJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isGroup => $composableBuilder(
      column: $table.isGroup, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => ColumnFilters(column));
}

class $$HabitsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentId => $composableBuilder(
      column: $table.parentId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get purpose => $composableBuilder(
      column: $table.purpose, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get goal => $composableBuilder(
      column: $table.goal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get goalUnit => $composableBuilder(
      column: $table.goalUnit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get defaultSessionTitle => $composableBuilder(
      column: $table.defaultSessionTitle,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get calendarColorId => $composableBuilder(
      column: $table.calendarColorId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get presetsJson => $composableBuilder(
      column: $table.presetsJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isGroup => $composableBuilder(
      column: $table.isGroup, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => ColumnOrderings(column));
}

class $$HabitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get purpose =>
      $composableBuilder(column: $table.purpose, builder: (column) => column);

  GeneratedColumn<int> get goal =>
      $composableBuilder(column: $table.goal, builder: (column) => column);

  GeneratedColumn<String> get goalUnit =>
      $composableBuilder(column: $table.goalUnit, builder: (column) => column);

  GeneratedColumn<String> get defaultSessionTitle => $composableBuilder(
      column: $table.defaultSessionTitle, builder: (column) => column);

  GeneratedColumn<String> get calendarColorId => $composableBuilder(
      column: $table.calendarColorId, builder: (column) => column);

  GeneratedColumn<String> get presetsJson => $composableBuilder(
      column: $table.presetsJson, builder: (column) => column);

  GeneratedColumn<bool> get isGroup =>
      $composableBuilder(column: $table.isGroup, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
      column: $table.isArchived, builder: (column) => column);
}

class $$HabitsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $HabitsTable,
    Habit,
    $$HabitsTableFilterComposer,
    $$HabitsTableOrderingComposer,
    $$HabitsTableAnnotationComposer,
    $$HabitsTableCreateCompanionBuilder,
    $$HabitsTableUpdateCompanionBuilder,
    (Habit, BaseReferences<_$AppDatabase, $HabitsTable, Habit>),
    Habit,
    PrefetchHooks Function()> {
  $$HabitsTableTableManager(_$AppDatabase db, $HabitsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> parentId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> purpose = const Value.absent(),
            Value<int> goal = const Value.absent(),
            Value<String> goalUnit = const Value.absent(),
            Value<String> defaultSessionTitle = const Value.absent(),
            Value<String> calendarColorId = const Value.absent(),
            Value<String> presetsJson = const Value.absent(),
            Value<bool> isGroup = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
            Value<bool> isArchived = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HabitsCompanion(
            id: id,
            parentId: parentId,
            name: name,
            type: type,
            purpose: purpose,
            goal: goal,
            goalUnit: goalUnit,
            defaultSessionTitle: defaultSessionTitle,
            calendarColorId: calendarColorId,
            presetsJson: presetsJson,
            isGroup: isGroup,
            sortOrder: sortOrder,
            createdAt: createdAt,
            isArchived: isArchived,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> parentId = const Value.absent(),
            required String name,
            required String type,
            required String purpose,
            required int goal,
            Value<String> goalUnit = const Value.absent(),
            Value<String> defaultSessionTitle = const Value.absent(),
            Value<String> calendarColorId = const Value.absent(),
            Value<String> presetsJson = const Value.absent(),
            Value<bool> isGroup = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            required int createdAt,
            Value<bool> isArchived = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              HabitsCompanion.insert(
            id: id,
            parentId: parentId,
            name: name,
            type: type,
            purpose: purpose,
            goal: goal,
            goalUnit: goalUnit,
            defaultSessionTitle: defaultSessionTitle,
            calendarColorId: calendarColorId,
            presetsJson: presetsJson,
            isGroup: isGroup,
            sortOrder: sortOrder,
            createdAt: createdAt,
            isArchived: isArchived,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HabitsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $HabitsTable,
    Habit,
    $$HabitsTableFilterComposer,
    $$HabitsTableOrderingComposer,
    $$HabitsTableAnnotationComposer,
    $$HabitsTableCreateCompanionBuilder,
    $$HabitsTableUpdateCompanionBuilder,
    (Habit, BaseReferences<_$AppDatabase, $HabitsTable, Habit>),
    Habit,
    PrefetchHooks Function()>;
typedef $$SessionsTableCreateCompanionBuilder = SessionsCompanion Function({
  required String id,
  required String habitId,
  required String title,
  required int startedAt,
  Value<int?> endedAt,
  Value<int?> activeBlockEndAt,
  Value<bool> isStopwatch,
  required String status,
  Value<int> totalMinutes,
  Value<int> blockCount,
  Value<String?> calendarEventId,
  required String localDate,
  Value<String?> notes,
  Value<int> rowid,
});
typedef $$SessionsTableUpdateCompanionBuilder = SessionsCompanion Function({
  Value<String> id,
  Value<String> habitId,
  Value<String> title,
  Value<int> startedAt,
  Value<int?> endedAt,
  Value<int?> activeBlockEndAt,
  Value<bool> isStopwatch,
  Value<String> status,
  Value<int> totalMinutes,
  Value<int> blockCount,
  Value<String?> calendarEventId,
  Value<String> localDate,
  Value<String?> notes,
  Value<int> rowid,
});

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get activeBlockEndAt => $composableBuilder(
      column: $table.activeBlockEndAt,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get totalMinutes => $composableBuilder(
      column: $table.totalMinutes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get calendarEventId => $composableBuilder(
      column: $table.calendarEventId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get activeBlockEndAt => $composableBuilder(
      column: $table.activeBlockEndAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get totalMinutes => $composableBuilder(
      column: $table.totalMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get calendarEventId => $composableBuilder(
      column: $table.calendarEventId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get habitId =>
      $composableBuilder(column: $table.habitId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get activeBlockEndAt => $composableBuilder(
      column: $table.activeBlockEndAt, builder: (column) => column);

  GeneratedColumn<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get totalMinutes => $composableBuilder(
      column: $table.totalMinutes, builder: (column) => column);

  GeneratedColumn<int> get blockCount => $composableBuilder(
      column: $table.blockCount, builder: (column) => column);

  GeneratedColumn<String> get calendarEventId => $composableBuilder(
      column: $table.calendarEventId, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);
}

class $$SessionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SessionsTable,
    Session,
    $$SessionsTableFilterComposer,
    $$SessionsTableOrderingComposer,
    $$SessionsTableAnnotationComposer,
    $$SessionsTableCreateCompanionBuilder,
    $$SessionsTableUpdateCompanionBuilder,
    (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
    Session,
    PrefetchHooks Function()> {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> habitId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<int> startedAt = const Value.absent(),
            Value<int?> endedAt = const Value.absent(),
            Value<int?> activeBlockEndAt = const Value.absent(),
            Value<bool> isStopwatch = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> totalMinutes = const Value.absent(),
            Value<int> blockCount = const Value.absent(),
            Value<String?> calendarEventId = const Value.absent(),
            Value<String> localDate = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SessionsCompanion(
            id: id,
            habitId: habitId,
            title: title,
            startedAt: startedAt,
            endedAt: endedAt,
            activeBlockEndAt: activeBlockEndAt,
            isStopwatch: isStopwatch,
            status: status,
            totalMinutes: totalMinutes,
            blockCount: blockCount,
            calendarEventId: calendarEventId,
            localDate: localDate,
            notes: notes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String habitId,
            required String title,
            required int startedAt,
            Value<int?> endedAt = const Value.absent(),
            Value<int?> activeBlockEndAt = const Value.absent(),
            Value<bool> isStopwatch = const Value.absent(),
            required String status,
            Value<int> totalMinutes = const Value.absent(),
            Value<int> blockCount = const Value.absent(),
            Value<String?> calendarEventId = const Value.absent(),
            required String localDate,
            Value<String?> notes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SessionsCompanion.insert(
            id: id,
            habitId: habitId,
            title: title,
            startedAt: startedAt,
            endedAt: endedAt,
            activeBlockEndAt: activeBlockEndAt,
            isStopwatch: isStopwatch,
            status: status,
            totalMinutes: totalMinutes,
            blockCount: blockCount,
            calendarEventId: calendarEventId,
            localDate: localDate,
            notes: notes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SessionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SessionsTable,
    Session,
    $$SessionsTableFilterComposer,
    $$SessionsTableOrderingComposer,
    $$SessionsTableAnnotationComposer,
    $$SessionsTableCreateCompanionBuilder,
    $$SessionsTableUpdateCompanionBuilder,
    (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
    Session,
    PrefetchHooks Function()>;
typedef $$SessionBlocksTableCreateCompanionBuilder = SessionBlocksCompanion
    Function({
  required String id,
  required String sessionId,
  required String habitId,
  required int blockIndex,
  required int durationMinutes,
  Value<bool> isStopwatch,
  required int startedAt,
  required int targetEndAt,
  Value<int?> completedAt,
  required String localDate,
  Value<int> rowid,
});
typedef $$SessionBlocksTableUpdateCompanionBuilder = SessionBlocksCompanion
    Function({
  Value<String> id,
  Value<String> sessionId,
  Value<String> habitId,
  Value<int> blockIndex,
  Value<int> durationMinutes,
  Value<bool> isStopwatch,
  Value<int> startedAt,
  Value<int> targetEndAt,
  Value<int?> completedAt,
  Value<String> localDate,
  Value<int> rowid,
});

class $$SessionBlocksTableFilterComposer
    extends Composer<_$AppDatabase, $SessionBlocksTable> {
  $$SessionBlocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get targetEndAt => $composableBuilder(
      column: $table.targetEndAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnFilters(column));
}

class $$SessionBlocksTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionBlocksTable> {
  $$SessionBlocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get targetEndAt => $composableBuilder(
      column: $table.targetEndAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnOrderings(column));
}

class $$SessionBlocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionBlocksTable> {
  $$SessionBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get habitId =>
      $composableBuilder(column: $table.habitId, builder: (column) => column);

  GeneratedColumn<int> get blockIndex => $composableBuilder(
      column: $table.blockIndex, builder: (column) => column);

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes, builder: (column) => column);

  GeneratedColumn<bool> get isStopwatch => $composableBuilder(
      column: $table.isStopwatch, builder: (column) => column);

  GeneratedColumn<int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get targetEndAt => $composableBuilder(
      column: $table.targetEndAt, builder: (column) => column);

  GeneratedColumn<int> get completedAt => $composableBuilder(
      column: $table.completedAt, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);
}

class $$SessionBlocksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SessionBlocksTable,
    SessionBlock,
    $$SessionBlocksTableFilterComposer,
    $$SessionBlocksTableOrderingComposer,
    $$SessionBlocksTableAnnotationComposer,
    $$SessionBlocksTableCreateCompanionBuilder,
    $$SessionBlocksTableUpdateCompanionBuilder,
    (
      SessionBlock,
      BaseReferences<_$AppDatabase, $SessionBlocksTable, SessionBlock>
    ),
    SessionBlock,
    PrefetchHooks Function()> {
  $$SessionBlocksTableTableManager(_$AppDatabase db, $SessionBlocksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionBlocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> sessionId = const Value.absent(),
            Value<String> habitId = const Value.absent(),
            Value<int> blockIndex = const Value.absent(),
            Value<int> durationMinutes = const Value.absent(),
            Value<bool> isStopwatch = const Value.absent(),
            Value<int> startedAt = const Value.absent(),
            Value<int> targetEndAt = const Value.absent(),
            Value<int?> completedAt = const Value.absent(),
            Value<String> localDate = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SessionBlocksCompanion(
            id: id,
            sessionId: sessionId,
            habitId: habitId,
            blockIndex: blockIndex,
            durationMinutes: durationMinutes,
            isStopwatch: isStopwatch,
            startedAt: startedAt,
            targetEndAt: targetEndAt,
            completedAt: completedAt,
            localDate: localDate,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String sessionId,
            required String habitId,
            required int blockIndex,
            required int durationMinutes,
            Value<bool> isStopwatch = const Value.absent(),
            required int startedAt,
            required int targetEndAt,
            Value<int?> completedAt = const Value.absent(),
            required String localDate,
            Value<int> rowid = const Value.absent(),
          }) =>
              SessionBlocksCompanion.insert(
            id: id,
            sessionId: sessionId,
            habitId: habitId,
            blockIndex: blockIndex,
            durationMinutes: durationMinutes,
            isStopwatch: isStopwatch,
            startedAt: startedAt,
            targetEndAt: targetEndAt,
            completedAt: completedAt,
            localDate: localDate,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SessionBlocksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SessionBlocksTable,
    SessionBlock,
    $$SessionBlocksTableFilterComposer,
    $$SessionBlocksTableOrderingComposer,
    $$SessionBlocksTableAnnotationComposer,
    $$SessionBlocksTableCreateCompanionBuilder,
    $$SessionBlocksTableUpdateCompanionBuilder,
    (
      SessionBlock,
      BaseReferences<_$AppDatabase, $SessionBlocksTable, SessionBlock>
    ),
    SessionBlock,
    PrefetchHooks Function()>;
typedef $$RepLogsTableCreateCompanionBuilder = RepLogsCompanion Function({
  required String id,
  required String habitId,
  Value<String?> parentHabitId,
  required int reps,
  required int loggedAt,
  required String localDate,
  Value<String?> notes,
  Value<int> rowid,
});
typedef $$RepLogsTableUpdateCompanionBuilder = RepLogsCompanion Function({
  Value<String> id,
  Value<String> habitId,
  Value<String?> parentHabitId,
  Value<int> reps,
  Value<int> loggedAt,
  Value<String> localDate,
  Value<String?> notes,
  Value<int> rowid,
});

class $$RepLogsTableFilterComposer
    extends Composer<_$AppDatabase, $RepLogsTable> {
  $$RepLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentHabitId => $composableBuilder(
      column: $table.parentHabitId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get loggedAt => $composableBuilder(
      column: $table.loggedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));
}

class $$RepLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $RepLogsTable> {
  $$RepLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentHabitId => $composableBuilder(
      column: $table.parentHabitId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reps => $composableBuilder(
      column: $table.reps, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get loggedAt => $composableBuilder(
      column: $table.loggedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));
}

class $$RepLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RepLogsTable> {
  $$RepLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get habitId =>
      $composableBuilder(column: $table.habitId, builder: (column) => column);

  GeneratedColumn<String> get parentHabitId => $composableBuilder(
      column: $table.parentHabitId, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<int> get loggedAt =>
      $composableBuilder(column: $table.loggedAt, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);
}

class $$RepLogsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $RepLogsTable,
    RepLog,
    $$RepLogsTableFilterComposer,
    $$RepLogsTableOrderingComposer,
    $$RepLogsTableAnnotationComposer,
    $$RepLogsTableCreateCompanionBuilder,
    $$RepLogsTableUpdateCompanionBuilder,
    (RepLog, BaseReferences<_$AppDatabase, $RepLogsTable, RepLog>),
    RepLog,
    PrefetchHooks Function()> {
  $$RepLogsTableTableManager(_$AppDatabase db, $RepLogsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RepLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RepLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RepLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> habitId = const Value.absent(),
            Value<String?> parentHabitId = const Value.absent(),
            Value<int> reps = const Value.absent(),
            Value<int> loggedAt = const Value.absent(),
            Value<String> localDate = const Value.absent(),
            Value<String?> notes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RepLogsCompanion(
            id: id,
            habitId: habitId,
            parentHabitId: parentHabitId,
            reps: reps,
            loggedAt: loggedAt,
            localDate: localDate,
            notes: notes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String habitId,
            Value<String?> parentHabitId = const Value.absent(),
            required int reps,
            required int loggedAt,
            required String localDate,
            Value<String?> notes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              RepLogsCompanion.insert(
            id: id,
            habitId: habitId,
            parentHabitId: parentHabitId,
            reps: reps,
            loggedAt: loggedAt,
            localDate: localDate,
            notes: notes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$RepLogsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $RepLogsTable,
    RepLog,
    $$RepLogsTableFilterComposer,
    $$RepLogsTableOrderingComposer,
    $$RepLogsTableAnnotationComposer,
    $$RepLogsTableCreateCompanionBuilder,
    $$RepLogsTableUpdateCompanionBuilder,
    (RepLog, BaseReferences<_$AppDatabase, $RepLogsTable, RepLog>),
    RepLog,
    PrefetchHooks Function()>;
typedef $$CalendarLinksTableCreateCompanionBuilder = CalendarLinksCompanion
    Function({
  required String id,
  required String entityType,
  required String entityId,
  required String habitId,
  required String localDate,
  Value<String?> googleEventId,
  Value<String?> calendarId,
  required String syncStatus,
  required String payloadJson,
  Value<int?> lastSyncedAt,
  Value<String?> lastError,
  required int updatedAt,
  Value<int?> retryCount,
  Value<int> rowid,
});
typedef $$CalendarLinksTableUpdateCompanionBuilder = CalendarLinksCompanion
    Function({
  Value<String> id,
  Value<String> entityType,
  Value<String> entityId,
  Value<String> habitId,
  Value<String> localDate,
  Value<String?> googleEventId,
  Value<String?> calendarId,
  Value<String> syncStatus,
  Value<String> payloadJson,
  Value<int?> lastSyncedAt,
  Value<String?> lastError,
  Value<int> updatedAt,
  Value<int?> retryCount,
  Value<int> rowid,
});

class $$CalendarLinksTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarLinksTable> {
  $$CalendarLinksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get googleEventId => $composableBuilder(
      column: $table.googleEventId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get calendarId => $composableBuilder(
      column: $table.calendarId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnFilters(column));
}

class $$CalendarLinksTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarLinksTable> {
  $$CalendarLinksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityId => $composableBuilder(
      column: $table.entityId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get habitId => $composableBuilder(
      column: $table.habitId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localDate => $composableBuilder(
      column: $table.localDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get googleEventId => $composableBuilder(
      column: $table.googleEventId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get calendarId => $composableBuilder(
      column: $table.calendarId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnOrderings(column));
}

class $$CalendarLinksTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarLinksTable> {
  $$CalendarLinksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
      column: $table.entityType, builder: (column) => column);

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get habitId =>
      $composableBuilder(column: $table.habitId, builder: (column) => column);

  GeneratedColumn<String> get localDate =>
      $composableBuilder(column: $table.localDate, builder: (column) => column);

  GeneratedColumn<String> get googleEventId => $composableBuilder(
      column: $table.googleEventId, builder: (column) => column);

  GeneratedColumn<String> get calendarId => $composableBuilder(
      column: $table.calendarId, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<int> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => column);
}

class $$CalendarLinksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CalendarLinksTable,
    CalendarLink,
    $$CalendarLinksTableFilterComposer,
    $$CalendarLinksTableOrderingComposer,
    $$CalendarLinksTableAnnotationComposer,
    $$CalendarLinksTableCreateCompanionBuilder,
    $$CalendarLinksTableUpdateCompanionBuilder,
    (
      CalendarLink,
      BaseReferences<_$AppDatabase, $CalendarLinksTable, CalendarLink>
    ),
    CalendarLink,
    PrefetchHooks Function()> {
  $$CalendarLinksTableTableManager(_$AppDatabase db, $CalendarLinksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarLinksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarLinksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarLinksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> entityType = const Value.absent(),
            Value<String> entityId = const Value.absent(),
            Value<String> habitId = const Value.absent(),
            Value<String> localDate = const Value.absent(),
            Value<String?> googleEventId = const Value.absent(),
            Value<String?> calendarId = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<int?> lastSyncedAt = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int?> retryCount = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CalendarLinksCompanion(
            id: id,
            entityType: entityType,
            entityId: entityId,
            habitId: habitId,
            localDate: localDate,
            googleEventId: googleEventId,
            calendarId: calendarId,
            syncStatus: syncStatus,
            payloadJson: payloadJson,
            lastSyncedAt: lastSyncedAt,
            lastError: lastError,
            updatedAt: updatedAt,
            retryCount: retryCount,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String entityType,
            required String entityId,
            required String habitId,
            required String localDate,
            Value<String?> googleEventId = const Value.absent(),
            Value<String?> calendarId = const Value.absent(),
            required String syncStatus,
            required String payloadJson,
            Value<int?> lastSyncedAt = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            required int updatedAt,
            Value<int?> retryCount = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CalendarLinksCompanion.insert(
            id: id,
            entityType: entityType,
            entityId: entityId,
            habitId: habitId,
            localDate: localDate,
            googleEventId: googleEventId,
            calendarId: calendarId,
            syncStatus: syncStatus,
            payloadJson: payloadJson,
            lastSyncedAt: lastSyncedAt,
            lastError: lastError,
            updatedAt: updatedAt,
            retryCount: retryCount,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CalendarLinksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CalendarLinksTable,
    CalendarLink,
    $$CalendarLinksTableFilterComposer,
    $$CalendarLinksTableOrderingComposer,
    $$CalendarLinksTableAnnotationComposer,
    $$CalendarLinksTableCreateCompanionBuilder,
    $$CalendarLinksTableUpdateCompanionBuilder,
    (
      CalendarLink,
      BaseReferences<_$AppDatabase, $CalendarLinksTable, CalendarLink>
    ),
    CalendarLink,
    PrefetchHooks Function()>;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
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

class $$SettingsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SettingsTable,
    Setting,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
    Setting,
    PrefetchHooks Function()> {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion(
            key: key,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              SettingsCompanion.insert(
            key: key,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SettingsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SettingsTable,
    Setting,
    $$SettingsTableFilterComposer,
    $$SettingsTableOrderingComposer,
    $$SettingsTableAnnotationComposer,
    $$SettingsTableCreateCompanionBuilder,
    $$SettingsTableUpdateCompanionBuilder,
    (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
    Setting,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db, _db.habits);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$SessionBlocksTableTableManager get sessionBlocks =>
      $$SessionBlocksTableTableManager(_db, _db.sessionBlocks);
  $$RepLogsTableTableManager get repLogs =>
      $$RepLogsTableTableManager(_db, _db.repLogs);
  $$CalendarLinksTableTableManager get calendarLinks =>
      $$CalendarLinksTableTableManager(_db, _db.calendarLinks);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
}
