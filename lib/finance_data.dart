// ============================================================
// DATA LAYER: reads the CSV files from Google Sheets (synced or downloaded),
// checks them, and builds the FinanceSnapshot the screens display.
// ============================================================

import 'dart:io';

import 'package:intl/intl.dart';

import 'models.dart';

/// The six tabs of the Google Sheet, as the app expects them.
const financeTabs = [
  'Transactions',
  'Paychecks',
  'Balances',
  'Accounts',
  'Categories',
  'Settings',
];

/// Tabs the app uses when the Sheet has them, and does without when not.
const optionalTabs = ['Credit'];

/// Where the app looks for the CSV files:
/// C:\Users\<you>\Documents\PersonalDev\LifeDashboard\data
String defaultDataFolder() {
  final home =
      Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '.';
  return [
    home,
    'Documents',
    'PersonalDev',
    'LifeDashboard',
    'data',
  ].join(Platform.pathSeparator);
}

/// Reads the newest CSV file for each tab in [folder] and builds a snapshot.
/// Returns null when the folder doesn't exist or holds no transactions
/// or paychecks.
Future<FinanceSnapshot?> loadFinanceData(
  String folder, {
  DateTime? today,
  List<String> notices = const [], // Extra messages, such as a failed sync
  String? syncStatus, // Shown next to ↻
}) async {
  final directory = Directory(folder);
  if (!await directory.exists()) return null;

  final files = await directory
      .list()
      .where((e) => e is File)
      .cast<File>()
      .toList();
  final tables = <String, List<Map<String, String>>>{};
  final missing = <String>[];

  for (final tab in [...financeTabs, ...optionalTabs]) {
    // Google Sheets names downloads like "LifeDev Finance - Transactions.csv".
    // If there are several (repeated downloads), use the newest.
    final matches =
        files.where((file) {
          final name = file.path
              .split(Platform.pathSeparator)
              .last
              .toLowerCase();
          return name.endsWith('.csv') && name.contains(tab.toLowerCase());
        }).toList()..sort(
          (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
        );

    if (matches.isEmpty) {
      if (financeTabs.contains(tab)) missing.add(tab);
      tables[tab] = [];
    } else {
      tables[tab] = tableFrom(await matches.first.readAsString());
    }
  }

  if (tables['Transactions']!.isEmpty && tables['Paychecks']!.isEmpty) {
    return null;
  }

  return buildSnapshot(
    tables,
    today: today,
    syncStatus: syncStatus,
    notices: [
      ...notices,
      if (missing.isNotEmpty) 'Missing files: ${missing.join(', ')}',
    ],
  );
}

// ============================================================
// READING CSV TEXT
// ============================================================

/// Splits CSV text into rows of cells. Handles quoted cells, which may
/// contain commas, line breaks, and doubled quotes ("").
List<List<String>> parseCsv(String text) {
  if (text.startsWith('\uFEFF')) text = text.substring(1); // Byte-order mark

  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (inQuotes) {
      if (char == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"'); // "" inside quotes means one quote
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(char);
      }
    } else if (char == '"') {
      inQuotes = true;
    } else if (char == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (char == '\n' || char == '\r') {
      if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(char);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}

/// Turns CSV text into a list of rows, each a map from column name
/// (lowercase) to cell text. Blank rows are skipped. Each row also gets
/// '_row', its row number in the sheet, for error messages.
List<Map<String, String>> tableFrom(String csv) {
  final rows = parseCsv(csv);
  if (rows.isEmpty) return [];

  final headers = [for (final h in rows.first) h.trim().toLowerCase()];
  final table = <Map<String, String>>[];
  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];
    if (row.every((cell) => cell.trim().isEmpty)) continue;
    table.add({
      for (var c = 0; c < headers.length; c++)
        headers[c]: c < row.length ? row[c].trim() : '',
      '_row': '${i + 1}', // Row 1 is the header
    });
  }
  return table;
}

/// An amount from a cell: "2463.90", "$2,463.90", or "(25.00)" for negative.
double? parseAmount(String text) {
  var t = text.replaceAll(RegExp(r'[\$,\s]'), '');
  var negative = false;
  if (t.startsWith('(') && t.endsWith(')')) {
    negative = true;
    t = t.substring(1, t.length - 1);
  }
  final value = double.tryParse(t);
  if (value == null) return null;
  return negative ? -value : value;
}

/// A date from a cell: "2026-11-27" or "11/27/2026".
DateTime? parseDate(String text) {
  final t = text.trim();
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(t);
  if (iso != null) {
    return DateTime(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
  }
  final us = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(t);
  if (us != null) {
    return DateTime(int.parse(us[3]!), int.parse(us[1]!), int.parse(us[2]!));
  }
  return null;
}

/// "Food >Coffee " → "Food > Coffee": the same spacing everywhere.
String normalizePath(String path) => path
    .split('>')
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .join(' > ');

// ============================================================
// RECORDS: one row of a tab, checked and typed
// ============================================================

/// How a category's money counts (the Type column of the Categories tab).
/// income: money in that isn't a paycheck (the amount is what came in).
enum CategoryType { fixed, variable, loan, transfer, business, income }

/// Account kinds that make up the available balance: what you actually have.
const spendableKinds = {'checking', 'cash', 'credit card'};

/// One row of the Transactions tab.
class Transaction {
  const Transaction({
    required this.date,
    required this.amount,
    required this.path,
    required this.type,
    required this.description,
    required this.account,
    required this.tags,
  });

  final DateTime date;
  final double amount;
  final List<String> path; // ["Transportation", "Auto", "Fuel"]
  final CategoryType type;
  final String description;
  final String account;
  final List<String> tags; // Lowercase, such as ["friends"]

  String get top => path.first; // "Transportation"
  String get leaf => path.last; // "Fuel"
  String get pathLabel => path.join(' > ');

  /// For loans: the loan's name, the second level ("Auto loan").
  String get loanName => path.length > 1 ? path[1] : leaf;

  /// Extra loan principal: uses cash, but isn't an expense.
  bool get isExtraPrincipal =>
      type == CategoryType.loan && leaf.toLowerCase() == 'extra principal';
}

/// One row of the Balances tab.
class _BalanceRecord {
  const _BalanceRecord(
    this.date,
    this.account,
    this.balance, {
    this.estimated = false,
  });

  final DateTime date;
  final String account;
  final double balance;
  final bool estimated; // Its Note starts with "Estimated"
}

/// A change to one account's balance on one day: a purchase, a payment,
/// a deposit. Positive = the balance grew (more cash, or more owed).
class _Move {
  const _Move(this.date, this.account, this.change);

  final DateTime date;
  final String account;
  final double change;
}

// ============================================================
// BUILDING THE SNAPSHOT
// ============================================================

/// Builds everything the screens need from the tabs' rows.
/// Rows with problems are skipped and reported in [FinanceSnapshot.notices].
FinanceSnapshot buildSnapshot(
  Map<String, List<Map<String, String>>> tables, {
  DateTime? today,
  List<String> notices = const [],
  String? syncStatus,
}) {
  final problems = <String>[...notices];
  List<Map<String, String>> rowsOf(String tab) => tables[tab] ?? const [];

  // ACCOUNTS: name → liability?, and name → kind
  final isLiability = <String, bool>{};
  final kindOf = <String, String>{};
  for (final r in rowsOf('Accounts')) {
    final name = r['account'] ?? '';
    final type = (r['type'] ?? '').toLowerCase();
    if (name.isEmpty) continue;
    if (type != 'asset' && type != 'liability') {
      problems.add(
        'Accounts row ${r['_row']}: "$name" has type "$type" '
        '(use asset or liability)',
      );
      continue;
    }
    isLiability[name] = type == 'liability';
    kindOf[name] = (r['kind'] ?? '').toLowerCase();
  }

  // CATEGORIES: path → type, its position in the tab, and its account:
  // a loan's account, or where a transfer's money goes.
  final typeOf = <String, CategoryType>{};
  final orderOf = <String, int>{}; // Path → row position, for sorting
  final loanAccountOf = <String, String>{}; // "Auto loan" → "Chase Auto Loan"
  final transferToOf = <String, String>{}; // "Transfers > Cash withdrawal" → "Cash"
  final essential = <String>{}; // Paths marked "yes" in the Essential column
  for (final r in rowsOf('Categories')) {
    final path = normalizePath(r['category'] ?? '');
    final type = CategoryType.values
        .asNameMap()[(r['type'] ?? '').toLowerCase()];
    if (path.isEmpty) continue;
    if (type == null) {
      problems.add('Categories row ${r['_row']}: "$path" has an unknown type');
      continue;
    }
    typeOf[path] = type;
    orderOf[path] = orderOf.length; // 0, 1, 2… in the order of the tab
    if (const {'yes', 'y', 'true', 'x'}.contains(
      (r['essential'] ?? '').trim().toLowerCase(),
    )) {
      essential.add(path);
    }

    final account = r['account'] ?? '';
    final parts = path.split(' > ');
    if (account.isEmpty) continue;
    if (!isLiability.containsKey(account)) {
      problems.add('Categories row ${r['_row']}: unknown account "$account"');
    } else if (type == CategoryType.loan && parts.length > 1) {
      loanAccountOf[parts[1]] = account;
    } else if (type == CategoryType.transfer) {
      transferToOf[path] = account;
    }
  }

  // TRANSACTIONS
  final transactions = <Transaction>[];
  for (final r in rowsOf('Transactions')) {
    final where = 'Transactions row ${r['_row']}';
    final date = parseDate(r['date'] ?? '');
    final amount = parseAmount(r['amount'] ?? '');
    final path = normalizePath(r['category'] ?? '');
    final type = typeOf[path];
    final account = r['account'] ?? '';

    if (date == null) {
      problems.add('$where: date "${r['date']}" not recognized');
      continue;
    }
    if (amount == null) {
      problems.add('$where: amount "${r['amount']}" not recognized');
      continue;
    }
    if (type == null) {
      problems.add('$where: unknown category "$path"');
      continue;
    }
    if (account.isNotEmpty && !isLiability.containsKey(account)) {
      problems.add('$where: unknown account "$account"');
    }

    transactions.add(
      Transaction(
        date: date,
        amount: amount,
        path: path.split(' > '),
        type: type,
        description: r['description'] ?? '',
        account: account,
        tags: [
          for (final tag in (r['tags'] ?? '').split(','))
            if (tag.trim().isNotEmpty) tag.trim().toLowerCase(),
        ],
      ),
    );
  }

  // PAYCHECKS: lines grouped by pay date
  final grossOn = <DateTime, double>{};
  final deductionsOn = <DateTime, List<PayItem>>{};
  final rowOfItem = <String, String>{}; // "2026-12-10|gross pay" → its row
  for (final r in rowsOf('Paychecks')) {
    final where = 'Paychecks row ${r['_row']}';
    final date = parseDate(r['pay date'] ?? '');
    final amount = parseAmount(r['amount'] ?? '');
    final group = (r['group'] ?? '').toLowerCase();
    if (date == null || amount == null) {
      problems.add('$where: date or amount not recognized');
      continue;
    }
    // The same line twice on one paycheck is almost always a duplicate,
    // and it would count that money twice.
    final item = (r['item'] ?? '').trim();
    final key = '${date.toIso8601String()}|${item.toLowerCase()}';
    if (rowOfItem[key] case final firstRow?) {
      problems.add(
        '$where: "$item" is already on the '
        '${DateFormat('MMM d').format(date)} paycheck (row $firstRow). '
        'A duplicate?',
      );
    } else {
      rowOfItem[key] = '${r['_row']}';
    }
    if (group == 'gross') {
      grossOn[date] = (grossOn[date] ?? 0) + amount;
      continue;
    }
    final payGroup = PayGroup.values.asNameMap()[group];
    if (payGroup == null) {
      problems.add('$where: unknown group "$group"');
      continue;
    }
    (deductionsOn[date] ??= []).add(PayItem(r['item'] ?? '', amount, payGroup));
  }
  final payDates = {...grossOn.keys, ...deductionsOn.keys}.toList()..sort();
  final paychecks = [
    for (final date in payDates)
      Paycheck(
        payDate: date,
        gross: grossOn[date] ?? 0,
        deductions: deductionsOn[date] ?? const [],
      ),
  ];

  // CREDIT: the scores, oldest first
  final creditScores = <CreditScore>[];
  for (final r in rowsOf('Credit')) {
    final date = parseDate(r['date'] ?? '');
    final score = parseAmount(r['score'] ?? '');
    if (date == null || score == null || score < 300 || score > 850) {
      problems.add('Credit row ${r['_row']}: date or score not recognized');
      continue;
    }
    creditScores.add(
      CreditScore(
        date: date,
        score: score,
        model: (r['model'] ?? '').trim(),
        bureau: (r['bureau'] ?? '').trim(),
        source: (r['source'] ?? '').trim(),
      ),
    );
  }
  creditScores.sort((a, b) => a.date.compareTo(b.date));

  // BALANCES
  final balances = <_BalanceRecord>[];
  for (final r in rowsOf('Balances')) {
    final date = parseDate(r['date'] ?? '');
    final balance = parseAmount(r['balance'] ?? '');
    final account = r['account'] ?? '';
    if (date == null || balance == null) {
      problems.add('Balances row ${r['_row']}: date or balance not recognized');
      continue;
    }
    if (!isLiability.containsKey(account)) {
      problems.add('Balances row ${r['_row']}: unknown account "$account"');
      continue;
    }
    balances.add(
      _BalanceRecord(
        date,
        account,
        balance,
        estimated: (r['note'] ?? '').toLowerCase().startsWith('estimated'),
      ),
    );
  }

  // SETTINGS
  final settings = {
    for (final r in rowsOf('Settings'))
      (r['name'] ?? '').toLowerCase(): r['value'] ?? '',
  };
  final savingsGoal = parseAmount(settings['savings_goal'] ?? '') ?? 500;

  // Entries dated in a later month wait for it: that month is still a
  // forecast, and one entry can't stand for all of it
  if (today != null) {
    final nextMonth = DateTime(today.year, today.month + 1);
    bool later(DateTime d) => !d.isBefore(nextMonth);
    final waiting =
        transactions.where((t) => later(t.date)).length +
        paychecks.where((p) => later(p.payDate)).length +
        balances.where((b) => later(b.date)).length;
    transactions.removeWhere((t) => later(t.date));
    paychecks.removeWhere((p) => later(p.payDate));
    balances.removeWhere((b) => later(b.date));
    if (waiting > 0) {
      problems.add(
        waiting == 1
            ? '1 entry is dated in a later month: it counts from then'
            : '$waiting entries are dated in a later month: they count '
                  'from then',
      );
    }
  }

  // THE NEWEST DATE: "Updated ..." and the start of the projection
  final allDates = [
    ...transactions.map((t) => t.date),
    ...paychecks.map((p) => p.payDate),
    ...balances.map((b) => b.date),
  ];
  final newest = allDates.isEmpty
      ? null
      : allDates.reduce((a, b) => a.isAfter(b) ? a : b);
  // The calendar says which month it is, and the entries how far into it the
  // data goes. On the 1st, before anything is entered, it's a new month
  final updatedOn = switch ((newest, today)) {
    (final newest?, null) => newest,
    (final newest?, final today?)
        when newest.year == today.year && newest.month == today.month =>
      newest,
    (_, final today?) => DateTime(today.year, today.month, today.day),
    (null, null) => DateTime.now(),
  };

  /// An account's latest balance record on or before [date], or null if none.
  _BalanceRecord? latestBalance(String account, DateTime date) {
    _BalanceRecord? latest;
    for (final b in balances) {
      if (b.account != account || b.date.isAfter(date)) continue;
      if (latest == null || b.date.isAfter(latest.date)) latest = b;
    }
    return latest;
  }

  // MOVES: how each transaction and paycheck changes the balances of
  // checking, cash, and credit cards, so they can be followed day by day.
  bool isSpendable(String account) => spendableKinds.contains(kindOf[account]);
  String? depositAccount; // Where paychecks go: the first checking account
  for (final account in isLiability.keys) {
    if (kindOf[account] == 'checking') {
      depositAccount = account;
      break;
    }
  }
  final moves = <_Move>[];
  void move(DateTime date, String account, double moneyIn) {
    if (!isSpendable(account)) return;
    // Money in: an asset grows; a credit card owes less.
    moves.add(_Move(date, account, isLiability[account]! ? -moneyIn : moneyIn));
  }

  final deposit = depositAccount;
  if (deposit != null) {
    for (final p in paychecks) {
      move(p.payDate, deposit, p.netPay);
    }
  }
  for (final t in transactions) {
    if (t.account.isEmpty) continue;
    final moneyIn = t.type == CategoryType.income ? t.amount : -t.amount;
    move(t.date, t.account, moneyIn);
    final to = transferToOf[t.pathLabel]; // A card payment reaches the card
    if (t.type == CategoryType.transfer && to != null) {
      move(t.date, to, t.amount);
    }
  }

  /// The total of [account]'s moves after [from] and up to [to] (inclusive).
  double movesBetween(String account, DateTime from, DateTime to) => moves
      .where(
        (m) =>
            m.account == account && m.date.isAfter(from) && !m.date.isAfter(to),
      )
      .fold(0.0, (sum, m) => sum + m.change);

  /// A transfer between two accounts of the available balance (paying the
  /// card, taking cash out) changes nothing: the money is still yours.
  bool isInternal(Transaction t) {
    final to = transferToOf[t.pathLabel];
    return to != null && isSpendable(to) && isSpendable(t.account);
  }

  /// Money moved out of Accessible on the days in [when]: transfers, except
  /// between its own accounts (to savings, to the card, cash taken out).
  double movedOut(bool Function(DateTime) when) {
    bool accessible(String? account) =>
        accessibleKinds.contains(kindOf[account]) ||
        kindOf[account] == 'credit card';
    return transactions
        .where(
          (t) =>
              t.type == CategoryType.transfer &&
              when(t.date) &&
              !(accessible(transferToOf[t.pathLabel]) && accessible(t.account)),
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// An account's balance at the end of [date], or null if none recorded yet.
  /// Checking, cash, and credit cards start from their latest record and
  /// follow the transactions since; other accounts use their latest record.
  double? balanceOn(String account, DateTime date) {
    final record = latestBalance(account, date);
    if (record == null || !isSpendable(account)) return record?.balance;
    return record.balance + movesBetween(account, record.date, date);
  }

  /// The balances recorded this month that the entries don't explain: a
  /// missing entry, or a wrong amount, account or date.
  List<BalanceGap> gapsIn(DateTime month) {
    final gaps = <BalanceGap>[];
    for (final account in isLiability.keys.where(isSpendable)) {
      final records = [
        for (final b in balances)
          if (b.account == account && !b.date.isAfter(updatedOn)) b,
      ]..sort((a, b) => a.date.compareTo(b.date));
      var amount = 0.0;
      DateTime? from, to;
      for (var i = 1; i < records.length; i++) {
        final (before, now) = (records[i - 1], records[i]);
        if (now.date.isBefore(month) || before.estimated) continue;
        final gap =
            now.balance -
            before.balance -
            movesBetween(account, before.date, now.date);
        if (gap.abs() < 1) continue; // Cents aren't worth a look
        amount += gap;
        from ??= before.date;
        to = now.date;
      }
      // Two that cancel out: a purchase recorded a day late
      if (from == null || to == null || amount.abs() < 1) continue;
      gaps.add(
        BalanceGap(
          account: account,
          amount: amount,
          from: from,
          to: to,
          isLiability: isLiability[account]!,
        ),
      );
    }
    return gaps;
  }

  /// What you actually have at the end of [date]: checking + cash − what's
  /// owed on credit cards. Null when none of them has a balance yet.
  double? availableOn(DateTime date) {
    double? total;
    for (final account in isLiability.keys) {
      if (!isSpendable(account)) continue;
      final balance = balanceOn(account, date);
      if (balance == null) continue;
      total = (total ?? 0) + (isLiability[account]! ? -balance : balance);
    }
    return total;
  }

  /// Net worth on [date] from the accounts with a balance by then.
  double? netWorthOn(DateTime date) {
    final known = [
      for (final account in isLiability.keys)
        if (balanceOn(account, date) case final balance?)
          AccountBalance(account, balance, isLiability: isLiability[account]!),
    ];
    return known.isEmpty ? null : netWorthOf(known);
  }

  // The last estimated balance (a Note starting with "Estimated"): the trend
  // draws everything up to it dashed.
  final estimatedDates = [
    for (final b in balances)
      if (b.estimated) b.date,
  ];
  final estimatedUntil = estimatedDates.isEmpty
      ? null
      : estimatedDates.reduce((a, b) => a.isAfter(b) ? a : b);

  /// Both measures on [date], or null before the first balance.
  TrendPoint? trendPointOn(DateTime date) {
    final known = [
      for (final account in isLiability.keys)
        if (balanceOn(account, date) case final balance?)
          AccountBalance(
            account,
            balance,
            isLiability: isLiability[account]!,
            kind: kindOf[account] ?? '',
          ),
    ];
    if (known.isEmpty) return null;
    final hasAccessible = known.any(
      (a) => moneyGroupOf(a) == MoneyGroup.accessible && !a.isLiability,
    );
    return TrendPoint(
      date,
      netWorthOf(known),
      accessible: hasAccessible ? accessibleOf(known) : null,
      estimated: estimatedUntil != null && !date.isAfter(estimatedUntil),
    );
  }

  // ACCOUNTS NOW
  final accounts = <AccountBalance>[];
  final noBalance = <String>[];
  for (final account in isLiability.keys) {
    final balance = balanceOn(account, updatedOn);
    if (balance == null) {
      noBalance.add(account);
    } else {
      accounts.add(
        AccountBalance(
          account,
          balance,
          isLiability: isLiability[account]!,
          kind: kindOf[account] ?? '',
        ),
      );
    }
  }
  if (noBalance.isNotEmpty) {
    problems.add('No balance recorded yet for: ${noBalance.join(', ')}');
  }

  /// Expenses in the order of the Categories tab.
  List<CategorySpend> inSheetOrder(Iterable<CategorySpend> spends) =>
      spends.toList()..sort(
        (a, b) => (orderOf[a.path.join(' > ')] ?? 0).compareTo(
          orderOf[b.path.join(' > ')] ?? 0,
        ),
      );

  /// A loan's payments, with what's owed on [date] from its linked account.
  LoanPayment loanFor(
    String name, {
    double payment = 0,
    double extra = 0,
    required DateTime on,
  }) {
    final account = loanAccountOf[name];
    final record = account == null ? null : latestBalance(account, on);
    return LoanPayment(
      name,
      payment: payment,
      extraPrincipal: extra,
      balance: record?.balance,
      balanceDate: record?.date,
      paymentEssential: essential.contains('Loans > $name > Payment'),
    );
  }

  // MONTHS, newest first
  DateTime monthOf(DateTime d) => DateTime(d.year, d.month);
  final monthKeys = {
    ...transactions.map((t) => monthOf(t.date)),
    ...paychecks.map((p) => monthOf(p.payDate)),
  }.toList()..sort((a, b) => b.compareTo(a));

  List<CategoryTotal> totalsOf(Map<String, double> map) => [
    for (final entry in map.entries) CategoryTotal(entry.key, entry.value),
  ];

  /// A month built from its paychecks, expenses, and loans. Planned and Spent
  /// are worked out from them, so every total (statement, waterfall, Spending
  /// Plan, ending balance) agrees.
  MonthDetail monthFrom({
    required List<Paycheck> paychecks,
    required double startingBalance,
    required List<CategorySpend> spends,
    required List<LoanPayment> loans,
    List<CategoryTotal> otherIncome = const [],
    List<CategoryTotal> transfers = const [],
  }) {
    final fixed = <String, double>{};
    final variable = <String, double>{};
    final fixedDetail = <String, double>{};
    final variableDetail = <String, double>{};
    void add(Map<String, double> map, String key, double amount) =>
        map.update(key, (v) => v + amount, ifAbsent: () => amount);

    for (final s in spends) {
      add(s.planned ? fixed : variable, s.group, s.amount);
      add(s.planned ? fixedDetail : variableDetail, s.path.join(' > '), s.amount);
    }
    for (final l in loans) {
      if (l.payment > 0) {
        add(fixed, l.name, l.payment); // Loan payments count as Planned
        add(fixedDetail, 'Loans > ${l.name} > Payment', l.payment);
      }
    }

    return MonthDetail(
      paychecks: paychecks,
      startingBalance: startingBalance,
      fixedExpenses: totalsOf(fixed),
      variableExpenses: totalsOf(variable),
      fixedDetail: totalsOf(fixedDetail),
      variableDetail: totalsOf(variableDetail),
      extraDebtPayment: loans.fold(0.0, (sum, l) => sum + l.extraPrincipal),
      savingsGoal: savingsGoal,
      categorySpends: spends,
      loans: loans,
      otherIncome: otherIncome,
      transfers: transfers,
    );
  }

  final months = <DateTime, MonthDetail>{};
  for (final month in monthKeys) {
    bool inMonth(DateTime d) => d.year == month.year && d.month == month.month;

    final fixed = <String, double>{};
    final fixedDetail = <String, double>{};
    final variable = <String, double>{};
    final variableDetail = <String, double>{};
    var extra = 0.0;
    final spends = <String, CategorySpend>{}; // Path → this month's amount
    final loanPaid = <String, double>{}; // Loan → regular payments
    final loanExtra = <String, double>{}; // Loan → extra principal
    final otherIncome = <CategoryTotal>[]; // Each one, by day and description
    final moves = <CategoryTotal>[]; // Each transfer, the same way
    // "Dec 27 · Pay Yourself Back credit": where the money came from or went
    CategoryTotal entry(Transaction t) => CategoryTotal(
      '${DateFormat('MMM d').format(t.date)} · '
      '${t.description.isEmpty ? t.leaf : t.description}',
      t.amount,
    );
    final transfers = <String, double>{}; // "Savings" → amount out
    final oneTime = <OneTimePurchase>[]; // Big single purchases
    final purchases = <Purchase>[]; // Every one, for "where it goes"

    for (final t in transactions.where((t) => inMonth(t.date))) {
      if (t.type == CategoryType.income) {
        otherIncome.add(entry(t));
        continue;
      }
      if (t.type == CategoryType.transfer) {
        // Moving money, not spending. Only moves in or out of the available
        // balance (to savings, from another bank) show on the statement.
        if (!isInternal(t)) {
          transfers[t.leaf] = (transfers[t.leaf] ?? 0) + t.amount;
          moves.add(entry(t));
        }
        continue;
      }
      purchases.add(
        Purchase(
          t.date,
          t.path,
          t.amount,
          label: t.description.isEmpty ? t.leaf : t.description,
          essential: essential.contains(t.pathLabel),
        ),
      );
      if (t.type == CategoryType.loan) {
        final paid = t.isExtraPrincipal ? loanExtra : loanPaid;
        paid[t.loanName] = (paid[t.loanName] ?? 0) + t.amount;
      } else {
        if (t.amount >= oneTimeThreshold && !essential.contains(t.pathLabel)) {
          oneTime.add(
            OneTimePurchase(
              t.date,
              t.description.isEmpty ? t.leaf : t.description,
              t.amount,
            ),
          );
        }
        final before = spends[t.pathLabel]?.amount ?? 0;
        spends[t.pathLabel] = CategorySpend(
          t.path,
          before + t.amount,
          planned: t.type == CategoryType.fixed,
          essential: essential.contains(t.pathLabel),
        );
      }
      if (t.isExtraPrincipal) {
        extra += t.amount;
        continue;
      }
      final isFixed =
          t.type == CategoryType.fixed || t.type == CategoryType.loan;
      final group = t.type == CategoryType.loan
          ? t.loanName
          : t.top; // "Auto loan" or "Food"
      (isFixed ? fixed : variable).update(
        group,
        (v) => v + t.amount,
        ifAbsent: () => t.amount,
      );
      (isFixed ? fixedDetail : variableDetail).update(
        t.pathLabel,
        (v) => v + t.amount,
        ifAbsent: () => t.amount,
      );
    }

    // The available balance at the end of the day before the 1st
    // (day 0 of the month).
    final dayBefore = DateTime(month.year, month.month, 0);
    final start = availableOn(dayBefore);
    if (start == null && month == monthKeys.first) {
      final mm = dayBefore.month.toString().padLeft(2, '0');
      final dd = dayBefore.day.toString().padLeft(2, '0');
      problems.add(
        'For a starting balance this month, add a Balances row for '
        'your checking account dated ${dayBefore.year}-$mm-$dd',
      );
    }

    final lastDay = DateTime(month.year, month.month + 1, 0);

    // The tightest day, from real balances only. Each day is a new sum over
    // the records, so months built on estimates are left out.
    ({DateTime date, double amount})? lowestDay;
    if (estimatedUntil == null || dayBefore.isAfter(estimatedUntil)) {
      for (
        var day = month;
        !day.isAfter(lastDay) && !day.isAfter(updatedOn);
        day = DateTime(day.year, day.month, day.day + 1)
      ) {
        final balance = availableOn(day);
        if (balance != null &&
            (lowestDay == null || balance < lowestDay.amount)) {
          lowestDay = (date: day, amount: balance);
        }
      }
    }
    final loans = [
      for (final name in {...loanPaid.keys, ...loanExtra.keys})
        loanFor(
          name,
          payment: loanPaid[name] ?? 0,
          extra: loanExtra[name] ?? 0,
          on: lastDay,
        ),
    ];

    months[month] = MonthDetail(
      paychecks: [
        for (final p in paychecks)
          if (inMonth(p.payDate)) p,
      ],
      startingBalance: start ?? 0,
      fixedExpenses: totalsOf(fixed),
      variableExpenses: totalsOf(variable),
      fixedDetail: totalsOf(fixedDetail),
      variableDetail: totalsOf(variableDetail),
      extraDebtPayment: extra,
      savingsGoal: savingsGoal,
      categorySpends: inSheetOrder(spends.values),
      loans: loans,
      otherIncome: otherIncome,
      transferEntries: moves,
      transfers: totalsOf(transfers),
      oneTimePurchases: oneTime,
      purchases: purchases,
      lowestDay: start == null ? null : lowestDay,
    );
  }

  // PROJECTION: the month in progress (the newest record's month):
  // what has already happened, plus what's still expected by month-end.
  final projectionMonth = DateTime(updatedOn.year, updatedOn.month);
  final projectionEnd = DateTime(projectionMonth.year, projectionMonth.month + 1);
  final current = months[projectionMonth]; // Actual so far (null if nothing yet)
  final previous = [
    for (final entry in months.entries)
      if (entry.key.isBefore(projectionMonth)) entry.value,
  ]; // Completed months, newest first
  final lastMonth = previous.isEmpty ? null : previous.first;

  // Paychecks: those already paid, then the expected ones every two weeks.
  final pay = <Paycheck>[...?current?.paychecks];
  if (paychecks.isNotEmpty) {
    final last = paychecks.last;
    var date = DateTime(last.payDate.year, last.payDate.month, last.payDate.day + 14);
    while (date.isBefore(projectionEnd)) {
      if (date.isAfter(updatedOn)) {
        pay.add(repeatPaycheck(last, date)); // Still to come
      }
      date = DateTime(date.year, date.month, date.day + 14);
    }
  }

  // Expenses: start from what's actually been spent this month...
  final spends = <String, CategorySpend>{
    for (final s in current?.categorySpends ?? const <CategorySpend>[])
      s.path.join(' > '): s,
  };
  // ...add last month's planned items that haven't been paid yet...
  for (final s in lastMonth?.categorySpends ?? const <CategorySpend>[]) {
    if (s.planned) spends.putIfAbsent(s.path.join(' > '), () => s);
  }
  // ...and for variable items, the 3-month average, unless more was spent.
  final averages = averageSpends([
    for (final m in previous.take(3))
      [
        for (final s in m.categorySpends)
          if (!s.planned) s,
      ],
  ]);
  for (final a in averages) {
    final key = a.path.join(' > ');
    if (a.amount > (spends[key]?.amount ?? 0)) spends[key] = a;
  }

  // Loans: those already paid, plus last month's that are still to come.
  final loans = <String, LoanPayment>{
    for (final l in current?.loans ?? const <LoanPayment>[]) l.name: l,
  };
  for (final l in lastMonth?.loans ?? const <LoanPayment>[]) {
    loans.putIfAbsent(
      l.name,
      () => loanFor(l.name, payment: l.payment, extra: l.extraPrincipal, on: updatedOn),
    );
  }

  final projection = monthFrom(
    paychecks: pay,
    startingBalance:
        availableOn(DateTime(projectionMonth.year, projectionMonth.month, 0)) ??
        0,
    spends: inSheetOrder(spends.values),
    loans: loans.values.toList(),
    // Other income and transfers: only what has already happened.
    otherIncome: current?.otherIncome ?? const [],
    transfers: current?.transfers ?? const [],
  );

  // NET WORTH at each of the previous 11 month-ends, oldest first
  // (and the date of each, for the trend's hover)
  final history = <double>[];
  final historyDates = <DateTime>[];
  for (var k = 11; k >= 1; k--) {
    final monthEnd = DateTime(updatedOn.year, updatedOn.month - k + 1, 0);
    if (netWorthOn(monthEnd) case final value?) {
      history.add(value);
      historyDates.add(monthEnd);
    }
  }

  // THE TREND: every month-end since the first balance, then today
  final trend = <TrendPoint>[];
  final dailyTrend = <TrendPoint>[];
  if (balances.isNotEmpty) {
    final first = balances
        .map((b) => b.date)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    for (
      var monthEnd = DateTime(first.year, first.month + 1, 0);
      monthEnd.isBefore(updatedOn);
      monthEnd = DateTime(monthEnd.year, monthEnd.month + 2, 0)
    ) {
      if (trendPointOn(monthEnd) case final point?) trend.add(point);
    }
    if (trendPointOn(updatedOn) case final point?) trend.add(point);

    // Each of the last 92 days, for the short ranges
    for (var k = 91; k >= 0; k--) {
      final day = DateTime(updatedOn.year, updatedOn.month, updatedOn.day - k);
      if (trendPointOn(day) case final point?) dailyTrend.add(point);
    }
  }

  // EACH DAY from the 1st of last month to the newest record: enough for the
  // last 7 days, and for this month vs the same days of last month.
  final days = <PeriodTotals>[];
  for (
    var day = DateTime(updatedOn.year, updatedOn.month - 1, 1);
    !day.isAfter(updatedOn);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    bool sameDay(DateTime d) =>
        d.year == day.year && d.month == day.month && d.day == day.day;
    days.add(
      PeriodTotals(
        start: day,
        income:
            paychecks
                .where((p) => sameDay(p.payDate))
                .fold(0.0, (sum, p) => sum + p.netPay) +
            transactions
                .where((t) => sameDay(t.date) && t.type == CategoryType.income)
                .fold(0.0, (sum, t) => sum + t.amount),
        expense: transactions
            .where(
              (t) =>
                  sameDay(t.date) &&
                  t.type != CategoryType.transfer &&
                  t.type != CategoryType.income,
            )
            .fold(0.0, (sum, t) => sum + t.amount),
        movedOut: movedOut(sameDay),
      ),
    );
  }

  return FinanceSnapshot(
    accounts: accounts,
    netWorthHistory: history,
    netWorthHistoryDates: historyDates,
    trend: trend,
    dailyTrend: dailyTrend,
    creditScores: creditScores,
    categories: [
      for (final e in typeOf.entries)
        if (!essential.contains(e.key) &&
            const {
              CategoryType.fixed,
              CategoryType.variable,
              CategoryType.loan,
            }.contains(e.value))
          e.key,
    ],
    months: months,
    monthlyTotals: [
      for (final entry in months.entries.toList().reversed)
        PeriodTotals(
          start: entry.key,
          income: entry.value.totalIncome,
          expense: entry.value.expensesTotal,
          movedOut: movedOut(
            (d) => d.year == entry.key.year && d.month == entry.key.month,
          ),
        ),
    ],
    days: days,
    projectionMonth: projectionMonth,
    projection: projection,
    syncStatus: syncStatus,
    updatedOn: updatedOn,
    lastEntry: newest,
    today: today == null
        ? null
        : DateTime(today.year, today.month, today.day),
    gaps: gapsIn(DateTime(updatedOn.year, updatedOn.month)),
    notices: problems,
  );
}

/// Plans saved as plans.csv in the data folder: outside Git and private,
/// in the same shape a "Plans" tab in the Sheet would have.
class FilePlanStore implements PlanStore {
  FilePlanStore(this.path);

  /// plans.csv in the app's data folder.
  factory FilePlanStore.inDataFolder() => FilePlanStore(
    [defaultDataFolder(), 'plans.csv'].join(Platform.pathSeparator),
  );

  final String path;

  @override
  Future<List<Plan>> load() async {
    final file = File(path);
    if (!await file.exists()) return [];
    return plansFromCsv(await file.readAsString());
  }

  @override
  Future<void> save(List<Plan> plans) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(plansToCsv(plans));
  }

  /// The user's forecast numbers: forecast_numbers.csv, next to plans.csv.
  String get _numbersPath => [
    File(path).parent.path,
    'forecast_numbers.csv',
  ].join(Platform.pathSeparator);

  @override
  Future<Map<String, double>> loadNumbers() async {
    final file = File(_numbersPath);
    if (!await file.exists()) return {};
    return numbersFromCsv(await file.readAsString());
  }

  @override
  Future<void> saveNumbers(Map<String, double> numbers) async {
    final file = File(_numbersPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(numbersToCsv(numbers));
  }

  /// The tracked forecast: tracking.csv, next to plans.csv.
  String get _trackingPath =>
      [File(path).parent.path, 'tracking.csv'].join(Platform.pathSeparator);

  @override
  Future<Tracking?> loadTracking() async {
    final file = File(_trackingPath);
    if (!await file.exists()) return null;
    return trackingFromCsv(await file.readAsString());
  }

  @override
  Future<void> saveTracking(Tracking? tracking) async {
    final file = File(_trackingPath);
    if (tracking == null) {
      if (await file.exists()) await file.delete();
      return;
    }
    await file.parent.create(recursive: true);
    await file.writeAsString(trackingToCsv(tracking));
  }

  /// The trackings that ended: tracking_history.csv, next to plans.csv.
  String get _historyPath => [
    File(path).parent.path,
    'tracking_history.csv',
  ].join(Platform.pathSeparator);

  @override
  Future<List<Tracking>> loadHistory() async {
    final file = File(_historyPath);
    if (!await file.exists()) return [];
    return trackingHistoryFromCsv(await file.readAsString());
  }

  @override
  Future<void> saveHistory(List<Tracking> history) async {
    final file = File(_historyPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(trackingHistoryToCsv(history));
  }

  /// The goals: goals.csv, next to plans.csv.
  String get _goalsPath =>
      [File(path).parent.path, 'goals.csv'].join(Platform.pathSeparator);

  @override
  Future<List<Goal>?> loadGoals() async {
    final file = File(_goalsPath);
    if (!await file.exists()) return null;
    return goalsFromCsv(await file.readAsString());
  }

  @override
  Future<void> saveGoals(List<Goal> goals) async {
    final file = File(_goalsPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(goalsToCsv(goals));
  }

  /// The planned expenses: planned_expenses.csv, next to plans.csv.
  String get _expensesPath => [
    File(path).parent.path,
    'planned_expenses.csv',
  ].join(Platform.pathSeparator);

  @override
  Future<List<PlannedExpense>> loadExpenses() async {
    final file = File(_expensesPath);
    if (!await file.exists()) return [];
    return expensesFromCsv(await file.readAsString());
  }

  @override
  Future<void> saveExpenses(List<PlannedExpense> expenses) async {
    final file = File(_expensesPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(expensesToCsv(expenses));
  }

  @override
  String get location => path;
}
