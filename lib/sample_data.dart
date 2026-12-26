// ============================================================
// SAMPLE DATA: shown when no CSV files are found, and used by the tests.
// ============================================================

import 'models.dart';

/// When the figures below were last updated.
final sampleUpdatedOn = DateTime(2026, 11, 27);

/// Checking balance today: the starting point of the December projection.
const sampleAvailableBalance = 12097.53;

/// Real balances as of November 27, 2026 (credit card paid in full).
const sampleAccounts = [
  AccountBalance('Chase checking', sampleAvailableBalance, kind: 'checking'),
  AccountBalance('Cash', 145.00, kind: 'cash'),
  AccountBalance('HSA', 3844.75, kind: 'hsa'),
  AccountBalance('401(k)', 86668.56, kind: 'retirement'),
  AccountBalance('Subaru loan', 22815.10, isLiability: true, kind: 'loan'),
  AccountBalance(
    'Chase credit card',
    0.00,
    isLiability: true,
    kind: 'credit card',
  ),
];

/// Sample net worth at the end of each of the previous 11 months, oldest first.
final sampleNetWorthHistory = [
  for (var i = 0; i < 11; i++)
    netWorthOf(sampleAccounts) - (11 - i) * 900 + (i.isEven ? 150 : -150),
];

/// Sample trend: the month-ends above, then today, with an accessible line.
final sampleTrend = [
  for (var i = 0; i < 11; i++)
    TrendPoint(
      DateTime(sampleUpdatedOn.year, sampleUpdatedOn.month - 10 + i, 0),
      sampleNetWorthHistory[i],
      accessible: accessibleOf(sampleAccounts) - (11 - i) * 400 + (i.isEven ? 90 : -90),
    ),
  TrendPoint(
    sampleUpdatedOn,
    netWorthOf(sampleAccounts),
    accessible: accessibleOf(sampleAccounts),
  ),
];

/// Sample daily trend: the last 92 days, with paydays every two weeks.
final sampleDailyTrend = [
  for (var k = 91; k >= 0; k--)
    TrendPoint(
      DateTime(sampleUpdatedOn.year, sampleUpdatedOn.month, sampleUpdatedOn.day - k),
      netWorthOf(sampleAccounts) - k * 25 + (k % 14) * 60,
      accessible: accessibleOf(sampleAccounts) - k * 12 + (k % 14) * 80,
    ),
];

/// Fixed monthly expenses (real).
const _fixedExpenses = [
  CategoryTotal('Housing', 2463.90), // Rent
  CategoryTotal('Auto loan', 464.90), // Regular payment
  CategoryTotal('Bills', 86.95), // Mobile phone $78.95 + web domain $8.00
];

/// The same fixed plan, by category path, for the statement.
const _fixedSpends = [
  CategorySpend(['Housing', 'Rent'], 2463.90, planned: true),
  CategorySpend(['Bills', 'Mobile phone'], 78.95, planned: true),
  CategorySpend(['Bills', 'Domain'], 8.00, planned: true),
];

/// The auto loan: regular payment plus the same amount in extra principal.
final _sampleLoan = LoanPayment(
  'Auto loan',
  payment: 464.90,
  extraPrincipal: 464.90,
  balance: 22815.10,
  balanceDate: sampleUpdatedOn,
);

/// A sample month: the fixed plan and loan above, plus the month's own
/// paychecks, starting balance, and variable spending.
MonthDetail _sampleMonth({
  required List<Paycheck> paychecks,
  required double startingBalance,
  required List<CategoryTotal> spending,
}) => MonthDetail(
  paychecks: paychecks,
  startingBalance: startingBalance,
  fixedExpenses: _fixedExpenses,
  extraDebtPayment: 464.90,
  variableExpenses: spending,
  categorySpends: [
    ..._fixedSpends,
    for (final c in spending) CategorySpend([c.name], c.amount),
  ],
  loans: [_sampleLoan],
);

/// Deductions on each real pay statement (identical on both November checks).
const _sampleDeductions = [
  PayItem('Federal income tax', 799.70, PayGroup.taxes),
  PayItem('Social Security', 318.78, PayGroup.taxes),
  PayItem('Medicare', 74.55, PayGroup.taxes),
  PayItem('MA state income tax', 256.88, PayGroup.taxes),
  PayItem('Medical', 45.94, PayGroup.insurance),
  PayItem('Dental', 7.89, PayGroup.insurance),
  PayItem('HSA', 462.50, PayGroup.hsa), // Your own account: builds net worth
  PayItem('401(k)', 0, PayGroup.retirement),
];

/// November's real paychecks, from the earnings statements (paid every two weeks).
final _samplePaychecks = [
  Paycheck(payDate: DateTime(2026, 11, 12), gross: 5653.84, deductions: _sampleDeductions),
  Paycheck(payDate: DateTime(2026, 11, 25), gross: 5653.85, deductions: _sampleDeductions),
];

/// Month details, newest first. November's paychecks and spending are real;
/// October and September are samples. Starting balances are estimates.
final sampleMonthDetails = {
  DateTime(2026, 11): _sampleMonth(
    paychecks: _samplePaychecks,
    startingBalance: 24596.45,
    spending: [
      CategoryTotal('Food', 1008.40),
      CategoryTotal('Shopping', 697.58),
      CategoryTotal('Transportation', 248.74),
      CategoryTotal('Personal care', 160.40),
      CategoryTotal('Utilities', 62.79),
    ],
  ),
  DateTime(2026, 10): _sampleMonth(
    paychecks: [
      repeatPaycheck(_samplePaychecks.last, DateTime(2026, 10, 15)),
      repeatPaycheck(_samplePaychecks.last, DateTime(2026, 10, 29)),
    ],
    startingBalance: 25053.43,
    spending: [
      CategoryTotal('Food', 920.15),
      CategoryTotal('Shopping', 410.30),
      CategoryTotal('Transportation', 265.00),
      CategoryTotal('Personal care', 120.00),
      CategoryTotal('Utilities', 71.20),
    ],
  ),
  DateTime(2026, 9): _sampleMonth(
    paychecks: [
      repeatPaycheck(_samplePaychecks.last, DateTime(2026, 9, 17)),
      repeatPaycheck(_samplePaychecks.last, DateTime(2026, 9, 30)),
    ],
    startingBalance: 25803.36,
    spending: [
      CategoryTotal('Food', 1105.60),
      CategoryTotal('Shopping', 580.25),
      CategoryTotal('Transportation', 230.40),
      CategoryTotal('Personal care', 95.00),
      CategoryTotal('Utilities', 68.35),
    ],
  ),
};

/// The month being projected, and its projection: today's available balance,
/// two expected paychecks (copies of the latest), the fixed plan, and
/// expected spending (the average of the last three months).
final sampleProjectionMonth = DateTime(2026, 12);

final sampleProjection = _sampleMonth(
  paychecks: [
    repeatPaycheck(_samplePaychecks.last, DateTime(2026, 12, 10)),
    repeatPaycheck(_samplePaychecks.last, DateTime(2026, 12, 23)),
  ],
  startingBalance: sampleAvailableBalance,
  spending: averageCategories([
    for (final month in sampleMonthDetails.values) month.variableExpenses,
  ]),
);

/// 36 months of totals, December 2023 to November 2026, oldest first.
/// The first 33 are samples (June 2026 is a deficit month); the last three
/// come from [sampleMonthDetails], so every section shows the same numbers.
final sampleMonthlyTotals = [
  for (var i = 0; i < 33; i++)
    PeriodTotals(
      start: DateTime(2023, 12 + i), // Dart rolls month 13 into January
      income: 4700 + i * 4.0,
      expense: 4200.0 + (i * 37) % 700 + (i == 30 ? 1500 : 0),
    ),
  for (final entry in sampleMonthDetails.entries.toList().reversed)
    PeriodTotals(
      start: entry.key,
      income: entry.value.income,
      expense: entry.value.expensesTotal,
    ),
];

/// Sample daily totals from Oct 1 to Nov 27. Paydays: the 12th and the 26th.
final sampleDays = [
  for (
    var day = DateTime(2026, 10, 1);
    !day.isAfter(sampleUpdatedOn);
    day = DateTime(day.year, day.month, day.day + 1)
  )
    PeriodTotals(
      start: day,
      income: day.day == 12 || day.day == 26 ? 2405.16 : 0.0,
      expense: const [45.20, 120.00, 18.75, 310.40, 62.10, 0.0, 88.90][
          day.day % 7],
    ),
];

/// The sample data as one snapshot. [notice] explains why it's showing.
FinanceSnapshot sampleSnapshot({String? notice}) => FinanceSnapshot(
      accounts: sampleAccounts,
      netWorthHistory: sampleNetWorthHistory,
      trend: sampleTrend,
      dailyTrend: sampleDailyTrend,
      categories: const [
        'Housing > Household Supplies',
        'Transportation > Maintenance',
        'Clothing > Footwear',
        'Clothing > Tops',
        'Loans > Auto loan > Extra principal',
      ],
      months: sampleMonthDetails,
      monthlyTotals: sampleMonthlyTotals,
      days: sampleDays,
      projectionMonth: sampleProjectionMonth,
      projection: sampleProjection,
      updatedOn: sampleUpdatedOn,
      isSample: true,
      notices: [?notice],
    );