import 'package:drift/drift.dart';

class Habits extends Table {
  @override
  String get tableName => 'habits';

  TextColumn get id => text()();
  TextColumn get parentId => text().nullable()();
  TextColumn get name => text()();
  // 'timed' or 'counted'
  TextColumn get type => text()();
  TextColumn get purpose => text()();
  IntColumn get goal => integer()();
  TextColumn get goalUnit =>
      text().withDefault(const Constant('min'))(); // 'min' or 'reps'
  TextColumn get defaultSessionTitle =>
      text().withDefault(const Constant(''))();
  // Google Calendar preset event colorId ('1' to '11')
  TextColumn get calendarColorId =>
      text().withDefault(const Constant('7'))();
  // JSON array of presets, e.g. '[10,20,30,40]' or '[3,5,10]' or '[30,40,-1]' (-1 = Stopwatch)
  TextColumn get presetsJson =>
      text().withDefault(const Constant('[]'))();
  BoolColumn get isGroup =>
      boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder =>
      integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  BoolColumn get isArchived =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Sessions extends Table {
  @override
  String get tableName => 'sessions';

  TextColumn get id => text()();
  TextColumn get habitId => text().references(Habits, #id)();
  TextColumn get title => text()();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer().nullable()();
  // Absolute epoch ms when the currently running block ends (null for Stopwatch or when not running)
  IntColumn get activeBlockEndAt => integer().nullable()();
  BoolColumn get isStopwatch =>
      boolean().withDefault(const Constant(false))();
  // 'running', 'awaiting_keep_going', 'completed'
  TextColumn get status => text()();
  IntColumn get totalMinutes =>
      integer().withDefault(const Constant(0))();
  IntColumn get blockCount =>
      integer().withDefault(const Constant(1))();
  TextColumn get calendarEventId => text().nullable()();
  // 'YYYY-MM-DD' in local time
  TextColumn get localDate => text()();
  // Added in schema v2
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SessionBlocks extends Table {
  @override
  String get tableName => 'session_blocks';

  TextColumn get id => text()();
  TextColumn get sessionId => text().references(Sessions, #id)();
  TextColumn get habitId => text().references(Habits, #id)();
  IntColumn get blockIndex => integer()();
  IntColumn get durationMinutes => integer()();
  BoolColumn get isStopwatch =>
      boolean().withDefault(const Constant(false))();
  IntColumn get startedAt => integer()();
  IntColumn get targetEndAt => integer()();
  IntColumn get completedAt => integer().nullable()();
  TextColumn get localDate => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class RepLogs extends Table {
  @override
  String get tableName => 'rep_logs';

  TextColumn get id => text()();
  TextColumn get habitId => text().references(Habits, #id)();
  TextColumn get parentHabitId => text().nullable()();
  IntColumn get reps => integer()();
  IntColumn get loggedAt => integer()();
  TextColumn get localDate => text()();
  // Added in schema v2
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class CalendarLinks extends Table {
  @override
  String get tableName => 'calendar_links';

  TextColumn get id => text()();
  // 'timed_session' or 'counted_daily'
  TextColumn get entityType => text()();
  // sessionId or '<habitId>:<localDate>'
  TextColumn get entityId => text()();
  TextColumn get habitId => text()();
  TextColumn get localDate => text()();
  TextColumn get googleEventId => text().nullable()();
  TextColumn get calendarId => text().nullable()();
  // 'pending_create', 'pending_update', 'synced', 'failed'
  TextColumn get syncStatus => text()();
  TextColumn get payloadJson => text()();
  IntColumn get lastSyncedAt => integer().nullable()();
  TextColumn get lastError => text().nullable()();
  IntColumn get updatedAt => integer()();
  // Added in schema v3
  IntColumn get retryCount =>
      integer().nullable().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Settings extends Table {
  @override
  String get tableName => 'settings';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
