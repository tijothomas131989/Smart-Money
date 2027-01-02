import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../finance/money.dart';
import '../logging/app_logger.dart';

/// Authoritative SQLite database lifecycle & versioned MigrationRunner.
/// Uses Android/iOS platform SQLite via `sqflite` (zero bundled `libsqlite3.so`).
/// Automated tests inject `databaseFactoryFfi` through [openWithFactory].
class AppDatabase {
  AppDatabase._(this.db, this.pathLabel, this.schemaVersion);

  static const int currentSchemaVersion = 3;
  static const String _dbFileName = 'smart_money.db';

  final Database db;
  final String pathLabel;
  final int schemaVersion;

  static Future<AppDatabase> openPersistent({required AppLogger logger}) async {
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, _dbFileName);

    final db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: currentSchemaVersion,
        onConfigure: _onConfigure,
        onCreate: (db, version) async {
          await _runMigrations(db, 0, version, logger);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          await _runMigrations(db, oldVersion, newVersion, logger);
        },
      ),
    );
    await _seedMetadataIfMissing(db);
    logger.info('database', 'Opened SQLite schema v$currentSchemaVersion.');
    return AppDatabase._(db, dbPath, currentSchemaVersion);
  }

  /// Opens an isolated SQLite database using an injected [DatabaseFactory]
  /// (used by automated tests and desktop runners without bundling FFI libs on Android).
  static Future<AppDatabase> openWithFactory({
    required DatabaseFactory factory,
    String? filePath,
    AppLogger? logger,
  }) async {
    final path = filePath ?? inMemoryDatabasePath;
    final log = logger ?? AppLogger();
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: currentSchemaVersion,
        onConfigure: _onConfigure,
        onCreate: (db, version) async {
          await _runMigrations(db, 0, version, log);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          await _runMigrations(db, oldVersion, newVersion, log);
        },
      ),
    );
    await _seedMetadataIfMissing(db);
    return AppDatabase._(db, path, currentSchemaVersion);
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    try {
      await db.execute('PRAGMA journal_mode = WAL');
    } catch (_) {
      // Some virtual/in-memory databases stay in default journal mode.
    }
  }

  static Future<void> _runMigrations(
    Database db,
    int oldVersion,
    int newVersion,
    AppLogger logger,
  ) async {
    for (var v = oldVersion + 1; v <= newVersion; v++) {
      logger.info('migration', 'Applying schema migration v$v.');
      switch (v) {
        case 1:
          await _createSchemaV1(db);
          break;
        case 2:
          await _migrateV1ToV2(db);
          break;
        case 3:
          await _migrateV2ToV3(db);
          break;
        default:
          throw StateError('Unknown database migration version: $v');
      }
    }
  }

  static Future<void> _migrateV1ToV2(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(loans)');
    final cols = {for (final r in info) r['name'] as String};
    Future<void> addCol(String name, String def) async {
      if (!cols.contains(name)) {
        await db.execute('ALTER TABLE loans ADD COLUMN $name $def');
      }
    }

    await addCol('account_number', 'TEXT');
    await addCol('country_name', 'TEXT');
    await addCol('rate_basis', "TEXT NOT NULL DEFAULT 'annual'");
    await addCol('stated_rate_bps', 'INTEGER');
    await addCol('collateral_json', 'TEXT');
  }

  static Future<void> _migrateV2ToV3(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(investments)');
    final cols = {for (final r in info) r['name'] as String};
    Future<void> addCol(String name, String def) async {
      if (!cols.contains(name)) {
        await db.execute('ALTER TABLE investments ADD COLUMN $name $def');
      }
    }

    await addCol('account_type', "TEXT NOT NULL DEFAULT 'other'");
    await addCol('institution', 'TEXT');
    await addCol('account_number', 'TEXT');
    await addCol('country_name', 'TEXT');
    await addCol('fees_minor', 'TEXT');
    await addCol('units', 'REAL');
    await addCol('unit_price_minor', 'TEXT');
    await addCol('start_date', 'TEXT');
    await addCol('tenure_months', 'INTEGER');
    await addCol('maturity_date', 'TEXT');
    await addCol('expected_rate_bps', 'INTEGER');
    await addCol('compounding_frequency', "TEXT NOT NULL DEFAULT 'quarterly'");
    await addCol('payout_frequency', "TEXT NOT NULL DEFAULT 'at_maturity'");
    await addCol('risk_level', "TEXT NOT NULL DEFAULT 'moderate'");
    await addCol('details_json', 'TEXT');
  }

  static Future<void> _createSchemaV1(Database db) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE IF NOT EXISTS currencies (
        code TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        symbol TEXT NOT NULL,
        precision INTEGER NOT NULL CHECK(precision >= 0 AND precision <= 8),
        is_common INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS people (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        initials TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        notes TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_self INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS households (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS household_memberships (
        id TEXT PRIMARY KEY,
        household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
        person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        role TEXT NOT NULL DEFAULT 'member',
        joined_at TEXT NOT NULL,
        left_at TEXT,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        institution TEXT,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        opening_balance_minor TEXT NOT NULL,
        credit_limit_minor TEXT,
        household_id TEXT REFERENCES households(id) ON DELETE SET NULL,
        status TEXT NOT NULL DEFAULT 'active',
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS account_owners (
        account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
        person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        ownership_share_bps INTEGER NOT NULL DEFAULT 10000,
        PRIMARY KEY (account_id, person_id)
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        icon_key TEXT NOT NULL DEFAULT 'category',
        is_system INTEGER NOT NULL DEFAULT 0,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        default_unit TEXT NOT NULL DEFAULT 'pcs',
        category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL CHECK(type IN ('income', 'expense', 'transfer')),
        amount_minor TEXT NOT NULL,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        occurred_at TEXT NOT NULL,
        category_id TEXT REFERENCES categories(id) ON DELETE SET NULL,
        source_account_id TEXT REFERENCES accounts(id) ON DELETE RESTRICT,
        destination_account_id TEXT REFERENCES accounts(id) ON DELETE RESTRICT,
        person_id TEXT REFERENCES people(id) ON DELETE SET NULL,
        household_id TEXT REFERENCES households(id) ON DELETE SET NULL,
        description TEXT NOT NULL,
        notes TEXT,
        idempotency_key TEXT UNIQUE,
        linked_batch_id TEXT,
        linked_loan_repayment_id TEXT,
        linked_investment_id TEXT,
        linked_settlement_id TEXT,
        is_reversed INTEGER NOT NULL DEFAULT 0,
        reversed_by_tx_id TEXT,
        reversal_reason TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS purchase_items (
        id TEXT PRIMARY KEY,
        transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        product_id TEXT REFERENCES products(id) ON DELETE SET NULL,
        name TEXT NOT NULL,
        quantity_scaled TEXT NOT NULL,
        unit TEXT NOT NULL,
        unit_price_minor TEXT NOT NULL,
        total_minor TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS shared_expense_periods (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        household_id TEXT REFERENCES households(id) ON DELETE SET NULL,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'open' CHECK(status IN ('open', 'closed')),
        closed_at TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS shared_purchase_batches (
        id TEXT PRIMARY KEY,
        period_id TEXT NOT NULL REFERENCES shared_expense_periods(id) ON DELETE RESTRICT,
        payer_person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        payment_account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
        linked_transaction_id TEXT NOT NULL REFERENCES transactions(id) ON DELETE RESTRICT,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        total_minor TEXT NOT NULL,
        occurred_at TEXT NOT NULL,
        description TEXT NOT NULL,
        notes TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS shared_purchase_items (
        id TEXT PRIMARY KEY,
        batch_id TEXT NOT NULL REFERENCES shared_purchase_batches(id) ON DELETE CASCADE,
        product_id TEXT REFERENCES products(id) ON DELETE SET NULL,
        name TEXT NOT NULL,
        quantity_scaled TEXT NOT NULL,
        unit_price_minor TEXT NOT NULL,
        total_minor TEXT NOT NULL,
        allocation_method TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS shared_item_participants (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL REFERENCES shared_purchase_items(id) ON DELETE CASCADE,
        person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        quantity_scaled TEXT,
        allocated_minor TEXT NOT NULL,
        rounding_adjustment_minor TEXT NOT NULL DEFAULT '0'
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS shared_allocations (
        id TEXT PRIMARY KEY,
        batch_id TEXT NOT NULL REFERENCES shared_purchase_batches(id) ON DELETE CASCADE,
        person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        allocated_minor TEXT NOT NULL,
        rounding_adjustment_minor TEXT NOT NULL DEFAULT '0',
        is_payer INTEGER NOT NULL DEFAULT 0
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS settlements (
        id TEXT PRIMARY KEY,
        period_id TEXT NOT NULL REFERENCES shared_expense_periods(id) ON DELETE RESTRICT,
        batch_id TEXT REFERENCES shared_purchase_batches(id) ON DELETE SET NULL,
        from_person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        to_person_id TEXT NOT NULL REFERENCES people(id) ON DELETE RESTRICT,
        amount_minor TEXT NOT NULL,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        destination_account_id TEXT REFERENCES accounts(id) ON DELETE SET NULL,
        linked_transaction_id TEXT REFERENCES transactions(id) ON DELETE SET NULL,
        settled_at TEXT NOT NULL,
        notes TEXT,
        status TEXT NOT NULL DEFAULT 'active'
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS investments (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        group_type TEXT NOT NULL,
        account_type TEXT NOT NULL DEFAULT 'other',
        institution TEXT,
        account_number TEXT,
        country_name TEXT,
        account_id TEXT REFERENCES accounts(id) ON DELETE SET NULL,
        person_id TEXT REFERENCES people(id) ON DELETE SET NULL,
        household_id TEXT REFERENCES households(id) ON DELETE SET NULL,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        invested_minor TEXT NOT NULL,
        fees_minor TEXT,
        units REAL,
        unit_price_minor TEXT,
        start_date TEXT,
        tenure_months INTEGER,
        maturity_date TEXT,
        expected_rate_bps INTEGER,
        compounding_frequency TEXT NOT NULL DEFAULT 'quarterly',
        payout_frequency TEXT NOT NULL DEFAULT 'at_maturity',
        risk_level TEXT NOT NULL DEFAULT 'moderate',
        details_json TEXT,
        notes TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS investment_valuations (
        id TEXT PRIMARY KEY,
        investment_id TEXT NOT NULL REFERENCES investments(id) ON DELETE CASCADE,
        value_minor TEXT NOT NULL,
        valued_at TEXT NOT NULL,
        source TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS loans (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        loan_type TEXT NOT NULL,
        institution TEXT,
        account_number TEXT,
        country_name TEXT,
        account_id TEXT REFERENCES accounts(id) ON DELETE SET NULL,
        person_id TEXT REFERENCES people(id) ON DELETE SET NULL,
        household_id TEXT REFERENCES households(id) ON DELETE SET NULL,
        currency_code TEXT NOT NULL REFERENCES currencies(code),
        principal_minor TEXT NOT NULL,
        annual_rate_bps INTEGER NOT NULL,
        rate_basis TEXT NOT NULL DEFAULT 'annual',
        stated_rate_bps INTEGER,
        method TEXT NOT NULL,
        accrual_frequency TEXT NOT NULL DEFAULT 'monthly',
        payment_frequency TEXT NOT NULL DEFAULT 'monthly',
        term_months INTEGER NOT NULL,
        emi_minor TEXT NOT NULL,
        start_date TEXT NOT NULL,
        end_date TEXT,
        next_due_date TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        collateral_json TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS loan_repayments (
        id TEXT PRIMARY KEY,
        loan_id TEXT NOT NULL REFERENCES loans(id) ON DELETE RESTRICT,
        payment_account_id TEXT REFERENCES accounts(id) ON DELETE SET NULL,
        linked_transaction_id TEXT REFERENCES transactions(id) ON DELETE SET NULL,
        paid_at TEXT NOT NULL,
        total_minor TEXT NOT NULL,
        principal_minor TEXT NOT NULL,
        interest_minor TEXT NOT NULL,
        penalty_minor TEXT NOT NULL,
        fee_minor TEXT NOT NULL,
        notes TEXT,
        status TEXT NOT NULL DEFAULT 'active'
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS exchange_rates (
        base_currency TEXT NOT NULL,
        quote_currency TEXT NOT NULL,
        rate_scaled TEXT NOT NULL,
        provider TEXT NOT NULL,
        fetched_at TEXT NOT NULL,
        source_type TEXT NOT NULL,
        PRIMARY KEY (base_currency, quote_currency)
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS change_history (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        action TEXT NOT NULL,
        summary TEXT NOT NULL,
        occurred_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS audit_runs (
        id TEXT PRIMARY KEY,
        ran_at TEXT NOT NULL,
        overall_status TEXT NOT NULL,
        pass_count INTEGER NOT NULL,
        warning_count INTEGER NOT NULL,
        fail_count INTEGER NOT NULL,
        unavailable_count INTEGER NOT NULL,
        duration_ms INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS audit_findings (
        id TEXT PRIMARY KEY,
        run_id TEXT NOT NULL REFERENCES audit_runs(id) ON DELETE CASCADE,
        check_key TEXT NOT NULL,
        check_name TEXT NOT NULL,
        status TEXT NOT NULL,
        summary TEXT NOT NULL,
        evidence_json TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS backup_records (
        id TEXT PRIMARY KEY,
        operation TEXT NOT NULL,
        file_name TEXT NOT NULL,
        schema_version INTEGER NOT NULL,
        checksum_sha256 TEXT NOT NULL,
        encrypted INTEGER NOT NULL,
        status TEXT NOT NULL,
        error_message TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS incident_logs (
        id TEXT PRIMARY KEY,
        severity TEXT NOT NULL,
        area TEXT NOT NULL,
        message TEXT NOT NULL,
        likely_cause TEXT,
        resolution_hint TEXT,
        is_resolved INTEGER NOT NULL DEFAULT 0,
        occurred_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS app_preferences (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Performance indexes
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_occurred ON transactions(occurred_at DESC)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_source ON transactions(source_account_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_dest ON transactions(destination_account_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_category ON transactions(category_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_shared_batch_period ON shared_purchase_batches(period_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_settlement_period ON settlements(period_id)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_inv_val_inv ON investment_valuations(investment_id, valued_at DESC)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_loan_rep_loan ON loan_repayments(loan_id, paid_at DESC)',
    );
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_change_entity ON change_history(entity_type, entity_id)',
    );

    await batch.commit(noResult: true);
  }

  /// Seeds ONLY immutable reference metadata (standard ISO currencies & base categories).
  /// ZERO fake accounts, people, balances, transactions, rates, or audit scores!
  static Future<void> _seedMetadataIfMissing(Database db) async {
    final batch = db.batch();
    for (final c in CurrencyCatalog.defaultCurrencies) {
      batch.insert('currencies', {
        'code': c.code,
        'name': c.name,
        'symbol': c.symbol,
        'precision': c.precision,
        'is_common': c.isCommon ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final existingCats =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM categories'),
        ) ??
        0;
    if (existingCats == 0) {
      final now = DateTime.now().toUtc().toIso8601String();
      const baseCategories = <(String, String, String, String)>[
        ('cat_salary', 'Salary', 'income', 'payments'),
        ('cat_business_inc', 'Business Income', 'income', 'storefront'),
        ('cat_freelance', 'Freelance', 'income', 'work'),
        ('cat_dividend', 'Interest / Dividend', 'income', 'trending_up'),
        ('cat_other_inc', 'Other Income', 'income', 'add_circle'),
        ('cat_groceries', 'Groceries', 'expense', 'shopping_cart'),
        ('cat_food', 'Food & Dining', 'expense', 'restaurant'),
        ('cat_housing', 'Rent & Housing', 'expense', 'home'),
        ('cat_utilities', 'Utilities & Bills', 'expense', 'bolt'),
        ('cat_transport', 'Transport & Fuel', 'expense', 'directions_car'),
        ('cat_health', 'Health & Medical', 'expense', 'local_hospital'),
        ('cat_shopping', 'Shopping', 'expense', 'shopping_bag'),
        ('cat_education', 'Education', 'expense', 'school'),
        ('cat_family', 'Family & Household', 'expense', 'groups'),
        ('cat_shared', 'Shared Purchases', 'expense', 'diversity_3'),
        ('cat_other_exp', 'Other Expense', 'expense', 'receipt_long'),
        ('cat_inv_equity', 'Equity / Shares', 'investment', 'show_chart'),
        (
          'cat_inv_venture',
          'Venture / Business',
          'investment',
          'business_center',
        ),
        (
          'cat_inv_crypto',
          'Crypto / Bitcoin',
          'investment',
          'currency_bitcoin',
        ),
        (
          'cat_inv_charity',
          'Charity / Donation',
          'investment',
          'volunteer_activism',
        ),
        ('cat_loan_emi', 'Loan Repayment', 'loan', 'account_balance'),
      ];
      for (final (id, name, kind, icon) in baseCategories) {
        batch.insert('categories', {
          'id': id,
          'name': name,
          'kind': kind,
          'icon_key': icon,
          'is_system': 1,
          'is_archived': 0,
          'created_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Runs real SQLite integrity check.
  Future<(bool ok, String message)> runIntegrityCheck() async {
    try {
      final rows = await db.rawQuery('PRAGMA integrity_check');
      if (rows.isNotEmpty) {
        final msg = rows.first.values.first?.toString() ?? 'unknown';
        return (msg.toLowerCase() == 'ok', msg);
      }
      return (false, 'Empty integrity_check response');
    } catch (e) {
      return (false, e.toString());
    }
  }

  Future<void> close() => db.close();
}
