import 'package:drift/drift.dart';
import 'package:drift/internal/versioned_schema.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:habit_chats/data/database/schema_versions.dart';

class _VersionedDb extends GeneratedDatabase {
  final int _version;
  late final VersionedSchema _schema;

  _VersionedDb(super.executor, this._version) {
    switch (_version) {
      case 1:
        _schema = Schema1(database: this);
        break;
      case 2:
        _schema = Schema2(database: this);
        break;
      case 3:
        _schema = Schema3(database: this);
        break;
      default:
        throw ArgumentError.value(_version, 'version', 'Unsupported version');
    }
  }

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables =>
      _schema.entities.whereType<TableInfo<Table, dynamic>>();

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => _schema.entities.toList();

  @override
  int get schemaVersion => _version;
}

class GeneratedHelper implements SchemaInstantiationHelper {
  @override
  GeneratedDatabase databaseForVersion(QueryExecutor db, int version) {
    switch (version) {
      case 1:
      case 2:
      case 3:
        return _VersionedDb(db, version);
      default:
        throw MissingSchemaException(version, const {1, 2, 3});
    }
  }
}
