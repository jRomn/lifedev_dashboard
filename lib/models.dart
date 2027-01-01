// ============================================================
// DATA MODEL: plain Dart classes and calculations, with no widgets.
// Screens display these; the data layer (finance_data.dart) builds them.
// ============================================================

import 'dart:math' as math; // max(), for plan counts

/// The last [count] items of a list, at least one: lastN([1,2,3,4], 2) → [3, 4].
List<T> lastN<T>(List<T> items, int count) {
  if (items.isEmpty) return [];
  final n = count.clamp(1, items.length).toInt();
  return items.sublist(items.length - n);
}

/// The [count] items just before the last [count] items, for comparisons:
/// previousN([1,2,3,4,5,6], 2) → [3, 4]. Empty if there aren't enough.
List<T> previousN<T>(List<T> items, int count) {
  final end = items.length - count;
  if (count <= 0 || end < count) return [];
  return items.sublist(end - count, end);
}


/// Income and expense totals for one period: a day or a month.
class PeriodTotals {
  const PeriodTotals({
    required this.start,
    required this.income,
    required this.expense,
    this.movedOut = 0,
  });

  final DateTime start; // First day of the period
  final double income;
  final double expense; // Extra loan principal included: it went out
  final double movedOut; // To accounts outside Accessible; negative = moved in

  /// The change in Accessible money. Negative means it went down.
  double get netCashFlow => income - expense - movedOut;
}

/// Totals for a group of periods, such as the months shown in the chart.
class RangeSummary {
  RangeSummary(List<PeriodTotals> periods)
      : income = periods.fold(0.0, (sum, p) => sum + p.income),
        expense = periods.fold(0.0, (sum, p) => sum + p.expense),
        movedOut = periods.fold(0.0, (sum, p) => sum + p.movedOut);

  final double income;
  final double expense;
  final double movedOut;

  /// The change in Accessible money.
  double get netCashFlow => income - expense - movedOut;

  /// Share of income not spent, in percent (money moved between accounts
  /// isn't spending). Null when there's no income.
  double? get savingsRate =>
      income == 0 ? null : (income - expense) / income * 100;
}

/// Total expenses for one category.
class CategoryTotal {
  const CategoryTotal(this.name, this.amount, {this.planned = false});

  final String name;
  final double amount;
  final bool planned; // A fixed expense: known in advance
}

/// Adds up a list of category totals.
double sumOf(List<CategoryTotal> items) =>
    items.fold(0.0, (sum, c) => sum + c.amount);

/// Orders categories for display: largest first, ties alphabetical, at most
/// [maxNamed] named categories, and everything else combined into "Other",
/// which is always last.
List<CategoryTotal> categoriesForDisplay(
  List<CategoryTotal> categories, {
  int maxNamed = 5,
}) {
  final withAmounts = categories.where((c) => c.amount > 0);

  final named = withAmounts.where((c) => c.name != 'Other').toList()
    ..sort((a, b) {
      final byAmount = b.amount.compareTo(a.amount); // Largest first
      return byAmount != 0 ? byAmount : a.name.compareTo(b.name); // Ties: A–Z
    });

  final shown = named.take(maxNamed).toList();

  final otherAmount = [
    ...withAmounts.where((c) => c.name == 'Other'),
    ...named.skip(maxNamed),
  ].fold(0.0, (sum, c) => sum + c.amount);

  if (otherAmount > 0) shown.add(CategoryTotal('Other', otherAmount));
  return shown;
}

/// Money paid in one category in a month, such as "Food > Coffee".
class CategorySpend {
  const CategorySpend(
    this.path,
    this.amount, {
    this.planned = false,
    this.essential = false,
  });

  final List<String> path; // ["Transportation", "Auto", "Fuel"]
  final double amount;
  final bool planned; // A fixed expense: known in advance
  final bool essential; // Must be paid each month (Essential column = yes)

  /// The statement's first level: "Transportation".
  String get group => path.first;

  /// The statement's second level: "Auto". Deeper levels roll up into it.
  /// A one-level category ("Personal care") is its own item.
  String get item => path.length > 1 ? path[1] : path.first;
}

/// One purchase or payment, for the "where it goes" detail.
class Purchase {
  const Purchase(
    this.date,
    this.path,
    this.amount, {
    this.label = '',
    this.essential = false,
  });

  final DateTime date;
  final List<String> path; // ["Clothing", "Tops"]
  final double amount; // Negative for a refund
  final String label; // What it was: the description
  final bool essential;
}

/// How one category's discretionary spending moved since the month before.
class CategoryChange {
  const CategoryChange({
    required this.name,
    required this.group,
    required this.purchases,
    required this.earlier,
    this.category,
  });

  final String name; // "Clothing", or "Lunch"
  final String group; // Its top-level category: "Food"
  final List<Purchase> purchases; // This month's, largest first
  final List<Purchase> earlier; // The month before's, largest first

  /// The category to plan it with, as in the Sheet. Null when it holds
  /// several loans.
  final String? category;

  /// Extra principal: it pays down a loan, so it isn't a purchase.
  bool get isLoan => group == 'Loans';

  static double _sum(List<Purchase> list) =>
      list.fold(0.0, (sum, p) => sum + p.amount);

  double get now => _sum(purchases);
  double get before => _sum(earlier);
  double get change => now - before;

  /// How many times, without returns.
  int get times => purchases.where((p) => p.amount > 0).length;
  int get timesBefore => earlier.where((p) => p.amount > 0).length;

  /// What came back this month.
  double get returned =>
      purchases.fold(0.0, (sum, p) => sum + math.max(0, -p.amount));

  /// What explains most of the change: how many purchases, or their size.
  String? get reason {
    if (isLoan || times == 0 || timesBefore == 0) return null;
    final byCount = (times - timesBefore) * before / timesBefore;
    if (byCount * change > 0 && byCount.abs() >= change.abs() / 2) {
      return 'there were ${times > timesBefore ? 'more' : 'fewer'} ${noun}s';
    }
    return 'each one cost ${change > 0 ? 'more' : 'less'}';
  }

  /// What one of them is called: interest isn't something you buy.
  String get noun => group == 'Financial' ? 'charge' : 'purchase';
}

/// What moved the month's discretionary spending, against the month before.
class MonthChanges {
  const MonthChanges(this.all);

  /// Every category that moved, the biggest change first.
  final List<CategoryChange> all;

  static const _worthShowing = 1.0; // Cents aren't news
  static const _most = 6;

  List<CategoryChange> get notable => [
    for (final c in all)
      if (c.change.abs() >= _worthShowing) c,
  ];

  /// The first ones to show.
  List<CategoryChange> get biggest => notable.take(_most).toList();

  List<CategoryChange> get _up => [
    for (final c in all)
      if (c.change > 0) c,
  ];

  double get total => all.fold(0.0, (sum, c) => sum + c.change);
  double get wentUp => _up.fold(0.0, (sum, c) => sum + c.change);
  double get wentDown => wentUp - total;

  /// What the categories not [shown] add up to.
  double restOf(List<CategoryChange> shown) =>
      total - shown.fold(0.0, (sum, c) => sum + c.change);
}

/// Compares [month]'s discretionary spending with the month [before], by
/// category. While the month is under way, only the days up to [throughDay]
/// count. Null when either month has no dated purchases.
///
/// A category made of small, frequent purchases (Food) splits into what's
/// inside it (Lunch, Coffee): they often move in opposite directions, and
/// the total would hide it.
MonthChanges? monthChanges(
  MonthDetail month,
  MonthDetail? before, {
  int? throughDay,
}) {
  if (before == null || month.purchases.isEmpty || before.purchases.isEmpty) {
    return null;
  }
  final now = [
    for (final p in month.purchases)
      if (!p.essential) p,
  ];
  final then = [
    for (final p in before.purchases)
      if (!p.essential && (throughDay == null || p.date.day <= throughDay)) p,
  ];

  final paid = <String, List<double>>{}; // Group → what each purchase cost
  for (final p in [...now, ...then]) {
    if (p.amount > 0) (paid[p.path.first] ??= []).add(p.amount);
  }
  bool splits(String group) {
    // Interest, taxes and fees have nothing to do with each other
    if (group == 'Financial') return true;
    final amounts = paid[group] ?? const [];
    return amounts.isNotEmpty &&
        amounts.fold(0.0, (sum, v) => sum + v) / amounts.length < everydayLimit;
  }

  String keyOf(Purchase p) => switch (p.path.first) {
    // Loans: extra principal, whichever loan it went to
    'Loans' => 'Loans > ${p.path.last}',
    final group => splits(group) ? p.path.join(' > ') : group,
  };
  final keys = {for (final p in now) keyOf(p), for (final p in then) keyOf(p)};
  final lastNames = [for (final k in keys) k.split(' > ').last];

  List<Purchase> of(List<Purchase> list, String key) => [
    for (final p in list)
      if (keyOf(p) == key) p,
  ]..sort((a, b) => b.amount.compareTo(a.amount));

  final changes = <CategoryChange>[];
  for (final key in keys) {
    final parts = key.split(' > ');
    final last = parts.last;
    // "Other" says nothing by itself, and a name can't be used twice
    final clear =
        last != 'Other' && lastNames.where((n) => n == last).length == 1;
    final purchases = of(now, key);
    final earlier = of(then, key);
    // With only one category inside, that's the one to plan
    final inside = {
      for (final p in [...purchases, ...earlier]) p.path.join(' > '),
    };
    changes.add(
      CategoryChange(
        name: clear || parts.length == 1 ? last : '${parts.first} · $last',
        group: parts.first,
        category: inside.length == 1
            ? inside.single
            : parts.first == 'Loans'
            ? null
            : key,
        purchases: purchases,
        earlier: earlier,
      ),
    );
  }
  return MonthChanges(
    [
      for (final c in changes)
        if (c.change.abs() >= 0.005) c,
    ]..sort((a, b) {
        final bySize = b.change.abs().compareTo(a.change.abs());
        return bySize != 0 ? bySize : a.name.compareTo(b.name);
      }),
  );
}

/// One group of the statement's Expenses section, such as "Utilities",
/// with its second-level items.
class ExpenseGroup {
  const ExpenseGroup(this.name, this.items);

  final String name;
  final List<CategoryTotal> items;

  double get total => sumOf(items);

  /// True when everything in the group is a fixed expense.
  bool get allPlanned => items.isNotEmpty && items.every((i) => i.planned);
}

/// Groups expenses for the statement: one group per top-level category,
/// items at the second level. Keeps the order of [spends], which the data
/// layer sorts to match the Categories tab.
List<ExpenseGroup> groupExpenses(List<CategorySpend> spends) {
  final amounts = <String, Map<String, double>>{}; // Group → item → amount
  final unplanned = <String>{}; // "Group > item" with any variable spending
  for (final s in spends) {
    final items = amounts.putIfAbsent(s.group, () => {});
    items[s.item] = (items[s.item] ?? 0) + s.amount;
    if (!s.planned) unplanned.add('${s.group} > ${s.item}');
  }
  return [
    for (final group in amounts.entries)
      ExpenseGroup(group.key, [
        for (final item in group.value.entries)
          CategoryTotal(
            item.key,
            item.value,
            planned: !unplanned.contains('${group.key} > ${item.key}'),
          ),
      ]),
  ];
}

/// Average spending per category path across several months. A category
/// missing from a month counts as $0 for that month.
List<CategorySpend> averageSpends(List<List<CategorySpend>> months) {
  if (months.isEmpty) return [];
  final totals = <String, CategorySpend>{}; // "Food > Coffee" → running total
  for (final month in months) {
    for (final s in month) {
      final key = s.path.join(' > ');
      final sum = (totals[key]?.amount ?? 0) + s.amount;
      totals[key] = CategorySpend(
        s.path,
        sum,
        planned: s.planned,
        essential: s.essential,
      );
    }
  }
  return [
    for (final s in totals.values)
      CategorySpend(
        s.path,
        s.amount / months.length,
        planned: s.planned,
        essential: s.essential,
      ),
  ];
}

/// One loan's payments in a month, and what's still owed.
class LoanPayment {
  const LoanPayment(
    this.name, {
    this.payment = 0,
    this.extraPrincipal = 0,
    this.balance,
    this.balanceDate,
    this.paymentEssential = false,
  });

  final String name; // "Auto loan"
  final double payment; // The regular payment
  final bool paymentEssential; // The payment is a must (Essential = yes)
  final double extraPrincipal; // Paid on top, straight to the principal
  final double? balance; // Still owed; null when the loan has no account yet
  final DateTime? balanceDate; // When that balance was recorded

  double get total => payment + extraPrincipal;
}

/// Groups of pay stub deductions.
enum PayGroup { taxes, insurance, retirement, hsa }

/// One deduction on a pay stub, such as "Federal income tax".
class PayItem {
  const PayItem(this.name, this.amount, this.group);

  final String name;
  final double amount; // Per paycheck, in dollars
  final PayGroup group;
}

/// One paycheck: pay date, gross pay, and its deductions.
class Paycheck {
  const Paycheck({
    required this.payDate,
    required this.gross,
    required this.deductions,
  });

  final DateTime payDate;
  final double gross; // Total pay before deductions
  final List<PayItem> deductions;

  /// Deductions in one group, skipping $0 items.
  List<PayItem> itemsIn(PayGroup group) =>
      deductions.where((d) => d.group == group && d.amount > 0).toList();

  double totalFor(PayGroup group) =>
      itemsIn(group).fold(0.0, (sum, d) => sum + d.amount);

  double get totalDeductions => deductions.fold(0.0, (sum, d) => sum + d.amount);

  /// Take-home pay: gross minus all deductions.
  double get netPay => gross - totalDeductions;
}

/// One month's paychecks, plan, and spending.
class MonthDetail {
  const MonthDetail({
    required this.paychecks,
    required this.startingBalance,
    required this.fixedExpenses,
    required this.variableExpenses,
    this.extraDebtPayment = 0,
    this.fixedDetail = const [],
    this.variableDetail = const [],
    this.categorySpends = const [],
    this.loans = const [],
    this.otherIncome = const [],
    this.transfers = const [],
    this.transferEntries = const [],
    this.oneTimePurchases = const [],
    this.purchases = const [],
    this.lowestDay,
  });

  /// The day the available balance was at its lowest. Null when the month's
  /// balances are estimates, or there are none.
  final ({DateTime date, double amount})? lowestDay;

  /// Every purchase and loan payment, for "where it goes". Empty when only
  /// category totals are known.
  final List<Purchase> purchases;

  final List<Paycheck> paychecks; // Each paycheck paid this month (usually 2)
  final double startingBalance; // Available balance at the start: checking + cash − cards
  final List<CategoryTotal> fixedExpenses; // Known in advance: rent, loan, bills
  final List<CategoryTotal> variableExpenses; // Change during the month
  final double extraDebtPayment; // Extra principal: money out, like any expense

  /// The same expenses by full category path ("Food > Coffee"), for the
  /// statement's detail. Empty when only top-level totals are known.
  final List<CategoryTotal> fixedDetail;
  final List<CategoryTotal> variableDetail;

  /// Every expense by category path, in the Categories tab's order.
  /// Loans aren't included; they're in [loans].
  final List<CategorySpend> categorySpends;

  /// Each loan paid this month.
  final List<LoanPayment> loans;

  /// Single non-essential purchases of [oneTimeThreshold] or more: left out
  /// of a typical month, so the forecast doesn't repeat them.
  final List<OneTimePurchase> oneTimePurchases;

  double get oneTimeTotal =>
      oneTimePurchases.fold(0.0, (sum, p) => sum + p.amount);

  /// Other spending in a typical month: discretionary spending without
  /// one-time purchases or extra principal (a choice, entered as a plan).
  double get typicalOtherSpending =>
      discretionarySpendTotal - extraDebtPayment - oneTimeTotal;

  /// Money in that isn't a paycheck, such as a relocation payment.
  final List<CategoryTotal> otherIncome;

  /// Money moved to or from accounts outside the available balance, such as
  /// savings or a business. Positive = moved out; negative = moved in.
  final List<CategoryTotal> transfers;

  /// The same transfers one by one, by day and description. Empty when only
  /// the totals are known.
  final List<CategoryTotal> transferEntries;

  double get categorySpendsTotal =>
      categorySpends.fold(0.0, (sum, s) => sum + s.amount);

  double get loansTotal => loans.fold(0.0, (sum, l) => sum + l.total);

  // ESSENTIAL vs DISCRETIONARY
  // Essential expenses must be paid each month (rent, utilities, the loan
  // payment…). Discretionary income is what's left of the pay after them:
  // the money that's yours to decide about. Extra principal is a choice.

  /// Whether any expense this month is marked essential. When none is, the
  /// statement and money flow keep their plain layout.
  bool get hasEssentials =>
      categorySpends.any((s) => s.essential && s.amount != 0) ||
      loans.any((l) => l.paymentEssential && l.payment != 0);

  /// Loan payments and category spending marked essential.
  double get essentialTotal =>
      loans.fold(0.0, (sum, l) => sum + (l.paymentEssential ? l.payment : 0)) +
      categorySpends.fold(0.0, (sum, s) => sum + (s.essential ? s.amount : 0));

  // THE 50/30/20 RULE: of after-tax income, about 50% to needs, 30% to
  // wants, and 20% or more to savings (including extra debt payments).

  /// One deduction group across the month's paychecks.
  double payGroupTotal(PayGroup group) => paychecks.fold(
    0.0,
    (sum, p) => sum + p.itemsIn(group).fold(0.0, (s, i) => s + i.amount),
  );

  /// After-tax income: gross pay − taxes, plus other income.
  double get afterTaxIncome =>
      grossIncome - payGroupTotal(PayGroup.taxes) + otherIncomeTotal;

  /// Needs: essential expenses, plus insurance taken from the paychecks.
  double get needsTotal => essentialTotal + payGroupTotal(PayGroup.insurance);

  /// Wants: discretionary spending, except extra principal (that's saving).
  double get wantsTotal =>
      discretionarySpendTotal -
      loans.fold(0.0, (sum, l) => sum + l.extraPrincipal);

  /// Savings: what's left of after-tax income: 401(k), HSA, extra
  /// principal, and the cash kept (transfers out aren't counted).
  double get savingsTotal =>
      afterTaxIncome - needsTotal - wantsTotal - transfersTotal;

  /// A share of after-tax income, in percent; null without income.
  double? shareOfAfterTax(double amount) =>
      afterTaxIncome > 0 ? amount / afterTaxIncome * 100 : null;

  /// Category spending marked essential (loans not included).
  double get essentialSpendsTotal =>
      categorySpends.fold(0.0, (sum, s) => sum + (s.essential ? s.amount : 0));

  /// Take-home pay + other income − essential expenses.
  double get discretionaryIncome => income + otherIncomeTotal - essentialTotal;

  /// Everything else spent: other categories, other loan payments, and
  /// extra principal.
  double get discretionarySpendTotal =>
      loansTotal + categorySpendsTotal - essentialTotal;

  double get otherIncomeTotal => sumOf(otherIncome);

  /// Net money moved out (negative when more came in than went out).
  double get transfersTotal => sumOf(transfers);

  /// Take-home pay plus other income.
  double get totalIncome => income + otherIncomeTotal;

  /// Gross pay for the month: the sum of every paycheck.
  double get grossIncome => paychecks.fold(0.0, (sum, p) => sum + p.gross);

  /// Take-home pay for the month: the sum of every paycheck's net pay.
  double get income => paychecks.fold(0.0, (sum, p) => sum + p.netPay);

  /// One group of deductions for the month.
  double deductionsFor(PayGroup group) =>
      paychecks.fold(0.0, (sum, p) => sum + p.totalFor(group));

  /// The items in one deduction group, added up across all paychecks.
  List<CategoryTotal> deductionItems(PayGroup group) {
    final totals = <String, double>{}; // Item name → monthly amount
    for (final check in paychecks) {
      for (final item in check.itemsIn(group)) {
        totals[item.name] = (totals[item.name] ?? 0) + item.amount;
      }
    }
    return [
      for (final entry in totals.entries) CategoryTotal(entry.key, entry.value),
    ];
  }

  /// Available balance at month's end:
  /// start + take-home + other income − planned − spent − transfers out.
  double get endingBalance =>
      startingBalance +
      totalIncome -
      plannedTotal -
      spentTotal -
      transfersTotal;

  double get fixedTotal => sumOf(fixedExpenses);
  double get spentTotal => sumOf(variableExpenses);

  /// Planned: fixed expenses plus the extra debt payment.
  double get plannedTotal => fixedTotal + extraDebtPayment;

  /// Everything that went out: fixed, variable, and the extra principal.
  double get expensesTotal => plannedTotal + spentTotal;

  List<CategoryTotal> get allExpenses => [...fixedExpenses, ...variableExpenses];
}

/// One account's balance. Liabilities (loans, credit cards) are amounts owed.
class AccountBalance {
  const AccountBalance(
    this.name,
    this.amount, {
    this.isLiability = false,
    this.kind = '',
  });

  final String name;
  final double amount; // Always positive: what you have, or what you owe
  final bool isLiability;
  final String kind; // From the Accounts tab: checking, cash, hsa, retirement…
}

/// How soon an asset's money can be used.
enum AssetGroup {
  cash('Cash'), // Checking, savings, cash: spend it today
  hsa('HSA'), // Medical expenses only
  retirement('Retirement'), // Locked until 59½
  other('Other'); // Any other kind of asset

  const AssetGroup(this.label);
  final String label;
}

/// The group an asset belongs to, from its kind.
AssetGroup assetGroupOf(String kind) => switch (kind.toLowerCase()) {
  'checking' || 'savings' || 'cash' => AssetGroup.cash,
  'hsa' => AssetGroup.hsa,
  'retirement' => AssetGroup.retirement,
  _ => AssetGroup.other,
};

/// Total assets in each group, in the enum's order. Groups at $0 are left out.
Map<AssetGroup, double> assetsByGroup(List<AccountBalance> accounts) {
  final totals = <AssetGroup, double>{};
  for (final a in accounts.where((a) => !a.isLiability)) {
    final group = assetGroupOf(a.kind);
    totals[group] = (totals[group] ?? 0) + a.amount;
  }
  return {
    for (final group in AssetGroup.values)
      if ((totals[group] ?? 0) > 0) group: totals[group]!,
  };
}

/// Available now: checking + cash − what's owed on credit cards.
/// The same definition as the Statement's Available balance.
double availableNow(List<AccountBalance> accounts) => accounts.fold(0.0, (
  sum,
  a,
) {
  return switch (a.kind.toLowerCase()) {
    'checking' || 'cash' => sum + a.amount,
    'credit card' => sum - a.amount,
    _ => sum,
  };
});

/// How usable money is: the Overview's split of net worth.
/// Accessible + Locked − Owed = Net worth.
enum MoneyGroup {
  accessible('Accessible'), // Cash, savings, taxable investments − card balances
  locked('Locked'), // Retirement, HSA, any other asset: not for everyday needs
  owed('Owed'); // Loans (card balances are already taken from Accessible)

  const MoneyGroup(this.label);
  final String label;
}

/// The asset kinds you can use today.
const accessibleKinds = {'checking', 'savings', 'cash', 'investment'};

/// The group an account belongs to. A credit card balance belongs to
/// Accessible: it's paid from the cash you have.
MoneyGroup moneyGroupOf(AccountBalance account) {
  final kind = account.kind.toLowerCase();
  if (account.isLiability) {
    return kind == 'credit card' ? MoneyGroup.accessible : MoneyGroup.owed;
  }
  return accessibleKinds.contains(kind)
      ? MoneyGroup.accessible
      : MoneyGroup.locked;
}

/// The total of one group. Accessible is net of card balances; Owed is
/// positive (what you owe).
double moneyIn(MoneyGroup group, List<AccountBalance> accounts) => accounts
    .where((a) => moneyGroupOf(a) == group)
    .fold(0.0, (sum, a) {
      if (group == MoneyGroup.owed) return sum + a.amount;
      return a.isLiability ? sum - a.amount : sum + a.amount;
    });

/// Accessible money: cash, savings, taxable investments − card balances.
double accessibleOf(List<AccountBalance> accounts) =>
    moneyIn(MoneyGroup.accessible, accounts);

/// One point of the net worth trend: both measures on one date.
class TrendPoint {
  const TrendPoint(
    this.date,
    this.netWorth, {
    this.accessible,
    this.estimated = false,
  });

  final DateTime date;
  final double netWorth;
  final double? accessible; // Null when no accessible account had a balance
  final bool estimated; // Built on estimated balances, not statements
}

/// Everything owned: the sum of all asset balances.
double totalAssets(List<AccountBalance> accounts) => accounts
    .where((a) => !a.isLiability)
    .fold(0.0, (sum, a) => sum + a.amount);

/// Everything owed: the sum of all liability balances.
double totalLiabilities(List<AccountBalance> accounts) => accounts
    .where((a) => a.isLiability)
    .fold(0.0, (sum, a) => sum + a.amount);

/// Net worth: assets − liabilities.
double netWorthOf(List<AccountBalance> accounts) =>
    totalAssets(accounts) - totalLiabilities(accounts);

/// Average spending per category across several months. A category missing
/// from a month counts as $0 for that month.
List<CategoryTotal> averageCategories(List<List<CategoryTotal>> months) {
  if (months.isEmpty) return [];
  final totals = <String, double>{}; // Category name → total across months
  for (final month in months) {
    for (final category in month) {
      totals[category.name] = (totals[category.name] ?? 0) + category.amount;
    }
  }
  return [
    for (final entry in totals.entries)
      CategoryTotal(entry.key, entry.value / months.length),
  ];
}

/// A copy of a paycheck with a new pay date, for projecting future pay.
Paycheck repeatPaycheck(Paycheck paycheck, DateTime payDate) => Paycheck(
      payDate: payDate,
      gross: paycheck.gross,
      deductions: paycheck.deductions,
    );

/// Everything the screens need, built once from the data files (or from the
/// sample data). Screens only read it; they never change it.
class FinanceSnapshot {
  const FinanceSnapshot({
    required this.accounts,
    required this.netWorthHistory,
    this.netWorthHistoryDates = const [],
    this.trend = const [],
    this.dailyTrend = const [],
    this.creditScores = const [],
    this.categories = const [],
    required this.months,
    required this.monthlyTotals,
    required this.days,
    required this.projectionMonth,
    required this.projection,
    required this.updatedOn,
    this.lastEntry,
    this.today,
    this.gaps = const [],
    this.isSample = false,
    this.notices = const [],
    this.syncStatus,
  });

  final List<AccountBalance> accounts; // Latest balance of each account
  final List<double> netWorthHistory; // Earlier month-ends, oldest first
  final List<DateTime> netWorthHistoryDates; // The month-end of each
  // Every month-end since the first balance, then today: for YTD, 1Y, All
  final List<TrendPoint> trend;
  // Each of the last 92 days, ending today: for 1M and 3M
  final List<TrendPoint> dailyTrend;
  final List<CreditScore> creditScores; // Oldest first
  final List<String> categories; // Discretionary ones, as in the Sheet
  final Map<DateTime, MonthDetail> months; // Actual months, newest first
  final List<PeriodTotals> monthlyTotals; // Actual months, oldest first
  final List<PeriodTotals> days; // Each day since the 1st of last month
  final DateTime projectionMonth; // The month being projected
  final MonthDetail projection; // Its projection, starting from today
  final DateTime updatedOn; // How far into this month the data goes
  final DateTime? lastEntry; // Date of the newest record
  final DateTime? today; // The calendar's date when the data was read
  final List<BalanceGap> gaps; // Balances the entries don't explain

  /// The calendar's month: the one under way.
  DateTime get thisMonth => DateTime(updatedOn.year, updatedOn.month);

  /// What day it is, to count the ones left: the calendar's, not the last
  /// entry's.
  DateTime get day => today ?? updatedOn;

  /// The month to plan: the next one, or this one while it has no entries.
  DateTime get monthToPlan => months.containsKey(thisMonth)
      ? DateTime(updatedOn.year, updatedOn.month + 1)
      : thisMonth;
  final bool isSample; // true = sample data, not your files
  final List<String> notices; // Problems found while reading the files
  final String? syncStatus; // "Synced 10:42 AM"; null when sync is off
}
/// A single purchase big enough to be one-time, not part of a usual month.
const oneTimeThreshold = 500.0;

/// One purchase left out of a typical month.
class OneTimePurchase {
  const OneTimePurchase(this.date, this.label, this.amount);

  final DateTime date;
  final String label; // The description, or the category when there's none
  final double amount;
}

/// Complete months (before the newest record's month), newest first; only the
/// ones before [before], when given.
List<MonthDetail> completeMonths(FinanceSnapshot data, {DateTime? before}) {
  final thisMonth = DateTime(data.updatedOn.year, data.updatedOn.month);
  final entries = [
    for (final e in data.months.entries)
      if (e.key.isBefore(thisMonth) &&
          (before == null || e.key.isBefore(before)))
        e,
  ]..sort((a, b) => b.key.compareTo(a.key));
  return [for (final e in entries) e.value];
}

/// The essential categories that repeat, as monthly averages over [months].
/// Paid in at least two of them: an occasional bill (registration) or a
/// one-time refund isn't part of a usual month.
List<CategorySpend> repeatingSpends(
  List<MonthDetail> months, {
  bool Function(CategorySpend)? where,
}) {
  final wanted = where ?? ((CategorySpend s) => s.essential);
  final times = <String, int>{}; // "Housing > Rent" → months it was paid in
  for (final m in months) {
    final paid = {
      for (final s in m.categorySpends)
        if (s.amount > 0) s.path.join(' > '),
    };
    for (final path in paid) {
      times[path] = (times[path] ?? 0) + 1;
    }
  }
  return [
    for (final s in averageSpends([
      for (final m in months) m.categorySpends.where(wanted).toList(),
    ]))
      if (s.amount > 0 &&
          (times[s.path.join(' > ')] ?? 0) >= math.min(2, months.length))
        s,
  ];
}

/// Essentials in a usual month: what repeats, and the loan payments.
double usualEssentials(List<MonthDetail> months) {
  if (months.isEmpty) return 0;
  final loans = months.fold(
    0.0,
    (sum, m) =>
        sum +
        m.loans.fold(
          0.0,
          (t, l) => t + (l.paymentEssential ? l.payment : 0.0),
        ),
  );
  return repeatingSpends(months).fold(0.0, (sum, s) => sum + s.amount) +
      loans / months.length;
}

/// Essentials in a typical month: the last 3 complete months that have
/// essentials marked. One figure for the whole app.
double? typicalEssentials(FinanceSnapshot data) {
  final recent = [
    for (final m in completeMonths(data).take(3))
      if (m.essentialTotal > 0) m,
  ];
  return recent.isEmpty ? null : usualEssentials(recent);
}

// ============================================================
// VITAL SIGNS: the indicators behind financial health, in the four
// pillars of the FinHealth framework (Spend, Save, Borrow, Plan).
// ============================================================

/// The four pillars of financial health.
enum Pillar {
  spend('Spend'),
  save('Save'),
  borrow('Borrow'),
  plan('Plan');

  const Pillar(this.label);
  final String label;
}

/// How a vital sign reads against its benchmark.
enum SignStatus { good, watch, act, unknown }

/// What a vital sign's value is measured in.
enum SignUnit { months, dollars, percent, points }

/// One credit score on a date. The model matters: lenders often use FICO,
/// while bank apps often show VantageScore, and the two can differ.
class CreditScore {
  const CreditScore({
    required this.date,
    required this.score,
    this.model = '',
    this.bureau = '',
    this.source = '',
  });

  final DateTime date;
  final double score; // 300–850
  final String model; // "VantageScore 3.0", "FICO 8"
  final String bureau; // "Experian"
  final String source; // Where it was seen: "Chase"

  bool get _vantage => model.toLowerCase().contains('vantage');

  /// Where the model's good range starts: VantageScore's prime or FICO's good.
  int get goodFrom => _vantage ? 661 : 670;

  /// Below this it's subprime (VantageScore) or poor (FICO).
  int get fairFrom => _vantage ? 601 : 580;
}

/// One vital sign: its value, benchmark and status, or what it needs.
class VitalSign {
  const VitalSign({
    required this.pillar,
    required this.name,
    required this.status,
    required this.benchmark,
    required this.explain,
    this.value,
    this.unit = SignUnit.percent,
    this.needs,
  });

  final Pillar pillar;
  final String name; // "Emergency fund"
  final SignStatus status;
  final String benchmark; // "Goal 3–6 months"
  final String explain; // How it's measured (the tooltip)
  final double? value; // Null when it can't be measured yet
  final SignUnit unit;
  final String? needs; // What would let it be measured: "Needs your age"
}

/// The median of [values]; null when there are none.
double? medianOf(List<double> values) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// The eight vital signs, from the snapshot. Months still under way are
/// left out of the averages, so a half month can't skew them.
List<VitalSign> vitalSigns(FinanceSnapshot data, {double? essentials}) {
  final today = data.updatedOn;
  final thisMonth = DateTime(today.year, today.month);

  // Complete months, newest first
  final complete = [
    for (final e in data.months.entries)
      if (e.key.isBefore(thisMonth)) e,
  ]..sort((a, b) => b.key.compareTo(a.key));
  final last3 = complete.take(3).map((e) => e.value).toList();
  final credit = data.creditScores.lastOrNull; // The latest one
  final creditDetail = credit == null
      ? ''
      : [
          credit.model,
          credit.bureau,
          '${_monthNames[credit.date.month - 1]} ${credit.date.day}, '
              '${credit.date.year}',
        ].where((t) => t.isNotEmpty).join(' · ');

  // SAVE: emergency fund = accessible money ÷ monthly essentials: the ones
  // Projection runs on when given, so every screen shows the same months
  final monthlyEssentials = essentials ?? typicalEssentials(data);
  final accessible = accessibleOf(data.accounts);
  final months = monthlyEssentials == null || monthlyEssentials <= 0
      ? null
      : accessible / monthlyEssentials;

  // SPEND: card interest over the last 12 months, this month included
  final yearAgo = DateTime(today.year, today.month - 11);
  final interest = data.months.entries
      .where((e) => !e.key.isBefore(yearAgo))
      .expand((e) => e.value.categorySpends)
      .where((s) => s.path.join(' > ') == 'Financial > Interest Charges')
      .fold(0.0, (sum, s) => sum + s.amount);
  final hasMonths = data.months.isNotEmpty;

  // SPEND: savings rate = what was kept of income, last 3 complete months
  // (the same figure as the Cash flow card's 3M savings rate)
  final income3 = last3.fold(0.0, (sum, m) => sum + m.totalIncome);
  final kept3 = last3.fold(
    0.0,
    (sum, m) => sum + m.totalIncome - m.expensesTotal,
  );
  final savingsRate = income3 > 0 ? kept3 / income3 * 100 : null;

  // BORROW: debt-to-income = regular loan payments ÷ gross pay,
  // last 3 complete months
  final gross3 = last3.fold(0.0, (sum, m) => sum + m.grossIncome);
  final payments3 = last3.fold(
    0.0,
    (sum, m) => sum + m.loans.fold(0.0, (s, l) => s + l.payment),
  );
  final dti = gross3 > 0 ? payments3 / gross3 * 100 : null;

  SignStatus grade(double? v, {required double good, required double watch, bool lowIsGood = false}) {
    if (v == null) return SignStatus.unknown;
    if (lowIsGood) {
      return v <= good ? SignStatus.good : v <= watch ? SignStatus.watch : SignStatus.act;
    }
    return v >= good ? SignStatus.good : v >= watch ? SignStatus.watch : SignStatus.act;
  }

  return [
    VitalSign(
      pillar: Pillar.spend,
      name: 'Savings rate',
      value: savingsRate,
      status: grade(savingsRate, good: 15, watch: 5),
      benchmark: 'Goal 15% or more',
      explain: 'What you kept of your income over the last 3 complete months '
          '(income − expenses) ÷ income',
      needs: savingsRate == null ? 'Needs income in the last 3 months' : null,
    ),
    VitalSign(
      pillar: Pillar.spend,
      name: 'Card interest',
      value: hasMonths ? interest : null,
      unit: SignUnit.dollars,
      status: !hasMonths
          ? SignStatus.unknown
          : interest <= 0
          ? SignStatus.good
          : SignStatus.act,
      benchmark: 'Last 12 months · goal \$0',
      explain: 'Interest charged on credit cards over the last 12 months. '
          'Paying the full statement balance every month keeps it at \$0.',
    ),
    VitalSign(
      pillar: Pillar.save,
      name: 'Emergency fund',
      value: months,
      unit: SignUnit.months,
      status: grade(months, good: 6, watch: 3),
      benchmark: 'Goal 3–6 months',
      explain: 'Accessible money ÷ monthly essentials, the same ones '
          'Projection uses. How long you could cover the must-pay '
          'bills with no income.',
      needs: months == null ? 'Mark essentials in Categories' : null,
    ),
    const VitalSign(
      pillar: Pillar.save,
      name: 'Retirement saving',
      status: SignStatus.unknown,
      benchmark: 'Goal 15% with match',
      explain: 'Your 401(k) and the employer match as a share of gross pay.',
      needs: 'Add your 401(k) data',
    ),
    VitalSign(
      pillar: Pillar.borrow,
      name: 'Debt-to-income',
      value: dti,
      status: grade(dti, good: 36, watch: 43, lowIsGood: true),
      benchmark: 'Goal 36% or less',
      explain: 'Regular loan payments ÷ gross pay, last 3 complete months. '
          'Lenders look for 36% or less; 43% is the usual limit for a mortgage.',
      needs: dti == null ? 'Needs paychecks in the last 3 months' : null,
    ),
    VitalSign(
      pillar: Pillar.borrow,
      name: 'Credit score',
      value: credit?.score,
      unit: SignUnit.points,
      status: credit == null
          ? SignStatus.unknown
          : grade(
              credit.score,
              good: credit.goodFrom.toDouble(),
              watch: credit.fairFrom.toDouble(),
            ),
      benchmark: 'Goal ${credit?.goodFrom ?? 670} or more',
      explain: credit == null
          ? 'Your latest credit score, from your card or bank app.'
          : '$creditDetail. A lender may use another model, with a '
                'different number.',
      needs: credit == null ? 'Add it to the Credit tab' : null,
    ),
    const VitalSign(
      pillar: Pillar.plan,
      name: 'Retirement on track',
      status: SignStatus.unknown,
      benchmark: 'Fidelity: 1× salary by 30',
      explain: 'Retirement savings as a multiple of salary, against '
          'Fidelity\'s milestones: 1× by 30, 3× by 40, 6× by 50, 8× by 60, '
          '10× by 67.',
      needs: 'Needs your age',
    ),
    const VitalSign(
      pillar: Pillar.plan,
      name: 'Insurance',
      status: SignStatus.unknown,
      benchmark: 'Health, auto, renter, life',
      explain: 'Whether the coverage you need is in place.',
      needs: 'You confirm it',
    ),
  ];
}

/// The overall level, as the FinHealth framework names it.
enum HealthLevel {
  healthy('Healthy'),
  coping('Coping'),
  vulnerable('Vulnerable'),
  unknown('Not enough data');

  const HealthLevel(this.label);
  final String label;
}

/// Am I okay? The level from the measured vital signs, a score once enough
/// are measured, and one sentence on what needs attention.
class HealthStatus {
  const HealthStatus({
    required this.level,
    required this.measured,
    required this.total,
    required this.verdict,
    this.score,
  });

  /// How many signs must be measured before a score is shown: with fewer,
  /// a number would look more certain than it is.
  static const scoreFrom = 6;

  final HealthLevel level;
  final int measured; // Signs with a value
  final int total; // All the signs
  final String verdict; // "Card interest needs attention; …"
  final double? score; // 0–100, null until [scoreFrom] signs are measured
}

/// The health status from the vital signs. Each measured sign counts
/// 100 (good), 50 (watch) or 0 (act); the average gives the level, on the
/// FinHealth scale: 80+ Healthy, 40–79 Coping, under 40 Vulnerable.
HealthStatus healthStatus(List<VitalSign> signs) {
  final measured = signs.where((s) => s.status != SignStatus.unknown).toList();
  if (measured.isEmpty) {
    return HealthStatus(
      level: HealthLevel.unknown,
      measured: 0,
      total: signs.length,
      verdict: 'Add your data to see how your finances are doing.',
    );
  }

  final points = measured.map(
    (s) => switch (s.status) {
      SignStatus.good => 100.0,
      SignStatus.watch => 50.0,
      _ => 0.0,
    },
  );
  final average = points.reduce((a, b) => a + b) / measured.length;
  final level = average >= 80
      ? HealthLevel.healthy
      : average >= 40
      ? HealthLevel.coping
      : HealthLevel.vulnerable;

  // "A, B and C"
  String names(List<VitalSign> list) {
    final n = [for (final s in list) s.name.toLowerCase()];
    return n.length == 1
        ? n.first
        : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
  }

  String plural(List<VitalSign> list, String one, String many) =>
      list.length == 1 ? one : many;

  final act = [for (final s in measured) if (s.status == SignStatus.act) s];
  final watch = [for (final s in measured) if (s.status == SignStatus.watch) s];
  final good = [for (final s in measured) if (s.status == SignStatus.good) s];
  final parts = [
    if (act.isNotEmpty) '${names(act)} ${plural(act, 'needs', 'need')} attention',
    if (watch.isNotEmpty) '${names(watch)} ${plural(watch, 'is', 'are')} worth watching',
    if (good.isNotEmpty) '${names(good)} ${plural(good, 'looks', 'look')} healthy',
  ];
  final sentence = '${parts.join('; ')}.';

  return HealthStatus(
    level: level,
    measured: measured.length,
    total: signs.length,
    verdict: sentence[0].toUpperCase() + sentence.substring(1),
    score: measured.length >= HealthStatus.scoreFrom ? average : null,
  );
}

// ============================================================
// FORECAST: where accessible money is heading, month by month, and what
// a plan (a class, a home, a car, a rent change) does to it.
// ============================================================

/// Which driver a plan item changes: it tells tracking where to expect it.
enum PlanArea { discretionary, essentials, pay, income }

/// One item of a plan. A positive amount is a cost (money out); a negative
/// amount is a saving or extra income (money in).
class PlanItem {
  const PlanItem({
    required this.label,
    required this.amount,
    required this.start,
    this.every = 0,
    this.times,
    this.payPercent,
    this.perPaycheck = false,
    this.area = PlanArea.discretionary,
  });

  final PlanArea area; // The driver it changes

  /// A pay change in percent of take-home (+8 = a raise of 8%), applied to
  /// every paycheck from [start]; [amount] is then unused.
  final double? payPercent;

  /// [amount] applies to each paycheck (so a 3-paycheck month counts it 3
  /// times), not once a month. Negative = more pay.
  final bool perPaycheck;

  final String label; // "Master's class"
  final double amount; // Per occurrence
  final DateTime start; // The first month it happens
  final int every; // 0 = once, 1 = monthly, 6 = every 6 months, …
  final int? times; // How many times; null = with no end

  /// Whether it happens in [month] (any day of it).
  bool activeIn(DateTime month) {
    final elapsed =
        (month.year - start.year) * 12 + (month.month - start.month);
    if (elapsed < 0) return false;
    if (every == 0) return elapsed == 0;
    if (elapsed % every != 0) return false;
    if (times case final n? when elapsed ~/ every >= n) return false;
    return true;
  }

  /// The amount in [month] (any day of it).
  double amountIn(DateTime month) => activeIn(month) ? amount : 0;

  /// What it takes from [month] (+ cost, − money in), given that month's
  /// paychecks and the take-home per paycheck.
  double costIn(DateTime month, {required int paychecks, required double netPay}) {
    if (!activeIn(month)) return 0;
    if (payPercent case final pct?) return -paychecks * netPay * pct / 100;
    if (perPaycheck) return paychecks * amount;
    return amount;
  }
}

/// What the forecast assumes, taken from the data. Shown under the chart,
/// so every number can be checked.
class ForecastBasis {
  const ForecastBasis({
    required this.start,
    required this.startBalance,
    required this.netPay,
    required this.lastPayDate,
    required this.essentials,
    required this.otherSpending,
    this.leftOut = const [],
    this.extraPrincipal = 0,
    this.latestNetPay,
    this.months = 3,
    this.discretionaryTop = const [],
    this.restOfMonth = 0,
    this.plannedKeeps = const {},
  });

  final DateTime start; // Today: the forecast begins after this
  final double startBalance; // Accessible money today
  final double restOfMonth; // What this month still adds to it, or takes

  /// The months with a plan of their own, and what each would keep: the same
  /// number Cash Flow and the Overview show. The others use the averages.
  final Map<DateTime, double> plannedKeeps;

  /// Accessible money when this month ends: where next month begins.
  double get endOfMonth => startBalance + restOfMonth;

  DateTime get thisMonth => DateTime(start.year, start.month);

  /// Whether this month gets to an [amount] not there yet.
  bool reachesThisMonth(double amount) =>
      startBalance < amount && endOfMonth >= amount;
  final double netPay; // Take-home per paycheck (the latest)
  final DateTime? lastPayDate; // Pay repeats every 14 days from here
  final double essentials; // Per month: median of the last 6 complete months
  final double otherSpending; // Per month: median of the last 3 complete months
  final List<OneTimePurchase> leftOut; // One-time purchases not repeated
  final double extraPrincipal; // Typical extra loan principal, not repeated
  final double? latestNetPay; // The newest paycheck, to compare with the average
  final int months; // How many complete months the averages cover
  final List<(String, double)> discretionaryTop; // Category → average a month

  /// The same basis with the user's own numbers where given (keys:
  /// startBalance, netPay, essentials, otherSpending).
  ForecastBasis withNumbers(
    Map<String, double> numbers, {
    double? restOfMonth,
    Map<DateTime, double>? plannedKeeps,
  }) => ForecastBasis(
    start: start,
    startBalance: numbers['startBalance'] ?? startBalance,
    netPay: numbers['netPay'] ?? netPay,
    lastPayDate: lastPayDate,
    essentials: numbers['essentials'] ?? essentials,
    otherSpending: numbers['otherSpending'] ?? otherSpending,
    leftOut: leftOut,
    extraPrincipal: extraPrincipal,
    latestNetPay: latestNetPay,
    months: this.months,
    discretionaryTop: discretionaryTop,
    restOfMonth: restOfMonth ?? this.restOfMonth,
    plannedKeeps: plannedKeeps ?? this.plannedKeeps,
  );

  /// Take-home in a usual month: two paychecks.
  double get monthlyPay => netPay * 2;

  /// What's left in a usual month before any plan: two paychecks minus
  /// essentials and other spending.
  double get monthlyNet => monthlyPay - essentials - otherSpending;

  /// The pay dates in [month], every 14 days after the last paycheck.
  int paychecksIn(DateTime month) {
    final last = lastPayDate;
    if (last == null) return 0;
    // Calendar days, not 14 × 24 hours: across a daylight-saving change a
    // Duration lands at 1 a.m. or 11 p.m. and can slip past a month's end.
    final next = DateTime(month.year, month.month + 1);
    var count = 0;
    for (var k = 1; ; k++) {
      final d = DateTime(last.year, last.month, last.day + 14 * k);
      if (!d.isBefore(next)) break;
      if (d.year == month.year && d.month == month.month) count++;
    }
    return count;
  }
}

/// One month of the forecast.
class ForecastMonth {
  const ForecastMonth({
    required this.month,
    required this.paychecks,
    required this.income,
    required this.planned,
    required this.balance,
    required this.monthsCovered,
  });

  final DateTime month;
  final int paychecks; // Usually 2; 3 in two months a year
  final double income; // Take-home pay
  final double planned; // The plan's items this month (+ cost, − saving)
  final double balance; // Accessible money at the month's end
  final double? monthsCovered; // Balance ÷ monthly essentials
}

/// The assumptions, from the snapshot: today's accessible money, the latest
/// paycheck repeated every 14 days, and typical monthly spending. One-time
/// income is left out of the future.
/// Where discretionary spending goes: each non-essential category (and
/// non-essential loan payments, extra principal), as a monthly average over
/// [months], largest first.
List<(String, double)> _discretionaryTop(List<MonthDetail> months) {
  if (months.isEmpty) return const [];
  final totals = <String, double>{};
  void add(String label, double amount) {
    if (amount != 0) totals[label] = (totals[label] ?? 0) + amount;
  }

  for (final m in months) {
    for (final c in m.categorySpends) {
      if (!c.essential) add(c.path.join(' > '), c.amount);
    }
    for (final l in m.loans) {
      if (!l.paymentEssential) add('Loans > ${l.name} > Payment', l.payment);
      add('Loans > ${l.name} > Extra principal', l.extraPrincipal);
    }
  }
  return [
    for (final e in totals.entries) (e.key, e.value / months.length),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
}

ForecastBasis forecastBasis(FinanceSnapshot data, {int months = 3}) {
  final recent = completeMonths(data).take(months).toList();
  final all = [
    for (final m in data.months.values) ...m.paychecks,
  ]..sort((a, b) => a.payDate.compareTo(b.payDate));
  final inWindow = [for (final m in recent) ...m.paychecks];
  double average(Iterable<double> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

  return ForecastBasis(
    start: data.updatedOn,
    startBalance: accessibleOf(data.accounts),
    // Take-home: the average paycheck in the window (the latest, if none)
    netPay: inWindow.isNotEmpty
        ? average(inWindow.map((p) => p.netPay))
        : (all.isEmpty ? 0 : all.last.netPay),
    latestNetPay: all.isEmpty ? null : all.last.netPay,
    discretionaryTop: _discretionaryTop(recent),
    lastPayDate: all.isEmpty ? null : all.last.payDate,
    // Essentials: what repeats. The rest: the average, everything included
    essentials: usualEssentials(recent),
    otherSpending: average(recent.map((m) => m.discretionarySpendTotal)),
    months: recent.length,
  );
}

/// The forecast for the [months] after this one, with the [plan]'s items. It
/// begins where this month will end, not with today's money.
List<ForecastMonth> forecast(
  ForecastBasis basis, {
  List<PlanItem> plan = const [],
  int months = 12,
}) {
  final result = <ForecastMonth>[];
  var balance = basis.endOfMonth;
  for (var i = 1; i <= months; i++) {
    final month = DateTime(basis.start.year, basis.start.month + i);
    final paychecks = basis.paychecksIn(month);
    final income = paychecks * basis.netPay;
    final planned = plan.fold(
      0.0,
      (sum, p) =>
          sum + p.costIn(month, paychecks: paychecks, netPay: basis.netPay),
    );
    final usual = income - basis.essentials - basis.otherSpending;
    balance += (basis.plannedKeeps[month] ?? usual) - planned;
    result.add(
      ForecastMonth(
        month: month,
        paychecks: paychecks,
        income: income,
        planned: planned,
        balance: balance,
        monthsCovered: basis.essentials > 0 ? balance / basis.essentials : null,
      ),
    );
  }
  return result;
}

/// The answer in one sentence, "At this pace you'll …": the next milestone
/// still ahead, or the risk when there is one. [range] is "1Y", "2Y" or "5Y".
String forecastHeadline(
  List<ForecastMonth> months,
  ForecastBasis basis, {
  String within = 'a year',
}) {
  String when(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';
  final s = ForecastSummary.of(months);
  final firstBelowZero = months.where((m) => m.balance < 0).firstOrNull;
  if (firstBelowZero != null) {
    return "At this pace you'll run out of money in ${when(firstBelowZero.month)}.";
  }
  final firstBelowOne = months
      .where((m) => (m.monthsCovered ?? 1) < 1)
      .firstOrNull;
  if (firstBelowOne != null) {
    return "At this pace you'll fall below 1 month of essentials in "
        '${when(firstBelowOne.month)}.';
  }
  final now = basis.essentials > 0 ? basis.startBalance / basis.essentials : null;
  if (now == null) {
    return months.last.balance >= basis.startBalance
        ? "At this pace you'll keep growing your Accessible money."
        : "At this pace you'll spend down your Accessible money.";
  }
  // This month may get there already
  for (final n in const [3, 6]) {
    if (now < n && basis.reachesThisMonth(basis.essentials * n)) {
      if (n == 3 && basis.reachesThisMonth(basis.essentials * 6)) continue;
      return "At this pace you'll reach a $n-month emergency fund in "
          '${when(basis.thisMonth)}.';
    }
  }
  if (now < 3) {
    return s.threeMonths == null
        ? "At this pace you'll stay below a 3-month emergency fund for $within."
        : "At this pace you'll reach a 3-month emergency fund in ${when(s.threeMonths!)}.";
  }
  if (now < 6) {
    return s.sixMonths == null
        ? "At this pace you'll stay below a 6-month emergency fund for $within."
        : "At this pace you'll reach a 6-month emergency fund in ${when(s.sixMonths!)}.";
  }
  return "At this pace you'll keep more than a 6-month emergency fund.";
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December',
];

/// How realistic a forecast is, from its lowest point and its emergency fund.
enum Outlook {
  realistic('Realistic'), // Never below 3 months of essentials
  tight('Tight'), // Dips below 3 months, never below 1
  risky('Risky'), // Dips below 1 month
  notPossible('Not possible'); // Runs out of money

  const Outlook(this.label);
  final String label;
}

/// What a forecast says: its lowest point, when the 3- and 6-month funds are
/// reached (null = not within the forecast), and the outlook.
class ForecastSummary {
  const ForecastSummary({
    required this.lowest,
    required this.outlook,
    this.threeMonths,
    this.sixMonths,
  });

  final ForecastMonth lowest;
  final Outlook outlook;
  final DateTime? threeMonths; // First month at 3 months of essentials
  final DateTime? sixMonths; // First month at 6 months of essentials

  factory ForecastSummary.of(List<ForecastMonth> months) {
    final lowest = months.reduce((a, b) => b.balance < a.balance ? b : a);
    DateTime? reached(double target) {
      for (final m in months) {
        if ((m.monthsCovered ?? 0) >= target) return m.month;
      }
      return null;
    }

    final low = lowest.monthsCovered;
    final outlook = lowest.balance < 0
        ? Outlook.notPossible
        : low != null && low < 1
        ? Outlook.risky
        : low != null && low < 3
        ? Outlook.tight
        : Outlook.realistic;
    return ForecastSummary(
      lowest: lowest,
      outlook: outlook,
      threeMonths: reached(3),
      sixMonths: reached(6),
    );
  }
}

// ============================================================
// PLANS: what the user enters on the Projection screen. Each plan comes
// from a template and becomes one or more forecast items. Saved one plan
// per row, the same shape a "Plans" tab in the Sheet would have.
// ============================================================

/// The templates a plan starts from.
enum PlanKind {
  education('Education', 'A degree, a course or a certificate, paid by term'),
  home('Home purchase', 'Down payment, then the new monthly cost instead of rent'),
  car('Car purchase', 'Down payment, then the loan payment'),
  payChange('Income change', 'A raise, a new job, a second income or a pay cut'),
  monthly(
    'Recurring expense',
    'A monthly cost that starts, ends or changes: rent, gym, insurance',
  ),
  oneTime(
    'One-time expense or income',
    'Happens once: a trip, a repair, a bonus or a tax refund',
  );

  const PlanKind(this.label, this.description);
  final String label;
  final String description; // What it's for, shown on hover

  static PlanKind? parse(String text) {
    for (final k in values) {
      if (k.name == text || k.label.toLowerCase() == text.toLowerCase()) {
        return k;
      }
    }
    // The names used before December 25, 2026
    return switch (text.toLowerCase()) {
      'home' => home,
      'car' => car,
      'pay change' => payChange,
      'monthly change' => monthly,
      'one-time' => oneTime,
      _ => null,
    };
  }
}

/// One plan: a template, its start month, and the numbers the user
/// entered. Its [items] are what the forecast uses.
///
/// Values by kind (amounts in dollars):
/// - education: cost (per course), perTerm (courses), termsPerYear, total
///   (courses in all)
/// - home: down (down payment and closing costs), monthly (new housing cost),
///   rent (today's rent, which it replaces)
/// - car: down, monthly (payment), months (loan term)
/// - payChange: amount (+ a raise, − a cut), unit (1 = percent of take-home,
///   0 = dollars per paycheck)
/// - monthly: amount (+ costs more, − saves), months (0 = with no end)
/// - oneTime: amount (+ a cost, − money in)
class Plan {
  const Plan({
    required this.name,
    required this.kind,
    required this.start,
    required this.values,
    this.on = true,
  });

  final String name; // "Master's class"
  final PlanKind kind;
  final DateTime start; // The first month
  final Map<String, double> values;
  final bool on; // Switched on: counted in the forecast

  double value(String key, [double fallback = 0]) => values[key] ?? fallback;

  Plan copyWith({
    String? name,
    DateTime? start,
    Map<String, double>? values,
    bool? on,
  }) => Plan(
    name: name ?? this.name,
    kind: kind,
    start: start ?? this.start,
    values: values ?? this.values,
    on: on ?? this.on,
  );

  /// What the plan does to the forecast.
  List<PlanItem> get items {
    switch (kind) {
      case PlanKind.education:
        final perTerm = math.max(1, value('perTerm', 1).round());
        final termsPerYear = math.max(1, value('termsPerYear', 2).round());
        final total = value('total');
        return [
          PlanItem(
            label: name,
            amount: value('cost') * perTerm,
            start: start,
            every: 12 ~/ termsPerYear,
            times: total > 0 ? (total / perTerm).ceil() : null,
          ),
        ];
      case PlanKind.home:
        return [
          if (value('down') != 0)
            PlanItem(label: '$name: down payment', amount: value('down'), start: start),
          if (value('monthly') - value('rent') != 0)
            PlanItem(
              label: '$name: monthly',
              amount: value('monthly') - value('rent'),
              start: start,
              every: 1,
              area: PlanArea.essentials,
            ),
        ];
      case PlanKind.car:
        final months = value('months').round();
        return [
          if (value('down') != 0)
            PlanItem(label: '$name: down payment', amount: value('down'), start: start),
          if (value('monthly') != 0)
            PlanItem(
              label: '$name: payment',
              amount: value('monthly'),
              start: start,
              every: 1,
              times: months > 0 ? months : null,
              area: PlanArea.essentials,
            ),
        ];
      case PlanKind.payChange:
        final percent = value('unit', 1) == 1;
        return [
          PlanItem(
            label: name,
            amount: percent ? 0 : -value('amount'), // A raise is money in
            payPercent: percent ? value('amount') : null,
            perPaycheck: !percent,
            start: start,
            every: 1,
            area: PlanArea.pay,
          ),
        ];
      case PlanKind.monthly:
        final months = value('months').round();
        return [
          PlanItem(
            label: name,
            amount: value('amount'),
            start: start,
            every: 1,
            times: months > 0 ? months : null,
          ),
        ];
      case PlanKind.oneTime:
        return [
          PlanItem(
            label: name,
            amount: value('amount'),
            start: start,
            area: value('amount') < 0
                ? PlanArea.income
                : PlanArea.discretionary,
          ),
        ];
    }
  }
}

/// The saved file's columns, in order.
const planColumns = ['Name', 'Kind', 'On', 'Start', 'Values'];

/// A CSV cell, quoted when it holds a comma, a quote or a line break.
String _csvCell(String s) =>
    s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;

/// One CSV line's cells; quotes keep commas inside a cell.
List<String> _csvCells(String line) {
  final cells = <String>[];
  final b = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c == '"' && i + 1 < line.length && line[i + 1] == '"') {
        b.write('"');
        i++;
      } else if (c == '"') {
        quoted = false;
      } else {
        b.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      cells.add(b.toString());
      b.clear();
    } else {
      b.write(c);
    }
  }
  cells.add(b.toString());
  return cells;
}

/// Plans as CSV text: a header, then one row per plan. Values are
/// "key=number" pairs separated by semicolons: cost=5620;perTerm=1.
String plansToCsv(List<Plan> plans) {
  final rows = [
    planColumns.join(','),
    for (final p in plans)
      [
        _csvCell(p.name),
        p.kind.name,
        p.on ? 'yes' : 'no',
        '${p.start.year}-${p.start.month.toString().padLeft(2, '0')}',
        _csvCell([for (final e in p.values.entries) '${e.key}=${e.value}'].join(';')),
      ].join(','),
  ];
  return '${rows.join('\n')}\n';
}

/// Plans from CSV text; rows that can't be read are skipped.
List<Plan> plansFromCsv(String text) {
  final plans = <Plan>[];
  final lines = text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty);
  for (final line in lines.skip(1)) {
    final c = _csvCells(line);
    if (c.length < 5) continue;
    final kind = PlanKind.parse(c[1].trim());
    final ym = c[3].trim().split('-');
    final year = ym.isNotEmpty ? int.tryParse(ym[0]) : null;
    final month = ym.length > 1 ? int.tryParse(ym[1]) : null;
    if (kind == null || year == null || month == null) continue;
    final values = <String, double>{
      for (final pair in c[4].split(';'))
        if (pair.contains('='))
          pair.split('=')[0].trim():
              double.tryParse(pair.split('=')[1].trim()) ?? 0,
    };
    plans.add(
      Plan(
        name: c[0].trim(),
        kind: kind,
        on: c[2].trim().toLowerCase() != 'no',
        start: DateTime(year, month),
        values: values,
      ),
    );
  }
  return plans;
}

/// What a month was committed to: take-home, essentials and discretionary,
/// with the plan's changes for that month already added.
class MonthTarget {
  const MonthTarget({
    required this.takeHome,
    required this.essentials,
    required this.discretionary,
  });

  final double takeHome;
  final double essentials;
  final double discretionary;
}

/// The plan being tracked: its numbers and the forecast they give, from the
/// 1st of a month, to compare with what actually happens. Only one is
/// tracked at a time; the ones that ended are kept as history.
class Tracking {
  const Tracking({
    required this.started,
    required this.expected,
    this.discretionaryTarget,
    this.startBalance,
    this.targets = const {},
    this.ended,
  });

  /// The plan given by [basis] and [plan], from the 1st of [from] (next month
  /// at the earliest): the expected Accessible for 12 months, and each
  /// month's targets.
  factory Tracking.commit(
    ForecastBasis basis, {
    required DateTime from,
    List<PlanItem> plan = const [],
  }) {
    final thisMonth = DateTime(basis.start.year, basis.start.month);
    final offset = math.max(
      1,
      (from.year - thisMonth.year) * 12 + from.month - thisMonth.month,
    );
    final first = DateTime(thisMonth.year, thisMonth.month + offset);
    // The plan to track is made of its own targets, not of a month's list
    final all = forecast(
      basis.withNumbers(const {}, plannedKeeps: const {}),
      plan: plan,
      months: offset + 11,
    );
    final kept = [
      for (final m in all)
        if (!m.month.isBefore(first)) m,
    ];

    // A month's plan changes in one area (+ cost, − money in)
    double planned(PlanArea area, DateTime month, int paychecks) => plan
        .where((p) => p.area == area)
        .fold(
          0.0,
          (sum, p) =>
              sum + p.costIn(month, paychecks: paychecks, netPay: basis.netPay),
        );
    MonthTarget targetIn(DateTime month, int paychecks) => MonthTarget(
          takeHome:
              paychecks * basis.netPay -
              planned(PlanArea.pay, month, paychecks),
          essentials:
              basis.essentials + planned(PlanArea.essentials, month, paychecks),
          discretionary:
              basis.otherSpending +
              planned(PlanArea.discretionary, month, paychecks),
        );

    return Tracking(
      started: first,
      // Where the expected line begins: the end of the month before
      startBalance: offset == 1 ? basis.endOfMonth : all[offset - 2].balance,
      discretionaryTarget: basis.otherSpending,
      expected: {for (final m in kept) m.month: m.balance},
      targets: {
        for (final m in kept) m.month: targetIn(m.month, m.paychecks),
      },
    );
  }

  final DateTime started; // The day it counts from
  final Map<DateTime, double> expected; // Month → expected Accessible at its end
  final double? discretionaryTarget; // Discretionary a month, before the plan
  final double? startBalance; // Accessible where the expected line begins
  final Map<DateTime, MonthTarget> targets; // Month → what was committed to
  final DateTime? ended; // Set when it's replaced or stopped

  DateTime get startMonth => DateTime(started.year, started.month);

  /// The discretionary target of [month], with that month's plan changes.
  double? discretionaryIn(DateTime month) =>
      targets[month]?.discretionary ?? discretionaryTarget;

  Tracking endedOn(DateTime date) => Tracking(
    started: started,
    expected: expected,
    discretionaryTarget: discretionaryTarget,
    startBalance: startBalance,
    targets: targets,
    ended: date,
  );

  /// Whether [month] finished while this was tracked.
  bool _covers(DateTime month) =>
      ended == null || !DateTime(month.year, month.month + 1, 0).isAfter(ended!);

  /// How far the real balance on the day the plan began was from the one
  /// assumed when it was saved. The expected line moves by this, so what
  /// happened before the start isn't judged. 0 until that day is known.
  double startShift(Map<DateTime, double> actuals) {
    final assumed = startBalance;
    final real = actuals[DateTime(started.year, started.month - 1)];
    return assumed == null || real == null ? 0 : real - assumed;
  }

  /// The latest month with both an expected and an actual value, and the
  /// difference (actual − expected; positive = ahead). Null before the first.
  ({DateTime month, double difference})? latestCheck(
    Map<DateTime, double> actuals,
  ) {
    final months = [
      for (final m in expected.keys)
        if (actuals.containsKey(m) && _covers(m)) m,
    ]..sort();
    if (months.isEmpty) return null;
    final m = months.last;
    return (
      month: m,
      difference: actuals[m]! - expected[m]! - startShift(actuals),
    );
  }

  /// Why the [difference] in [month]: what each part added (+) or took away
  /// (−) since the start, largest first. "Other" is the rest: other income,
  /// transfers. Empty when a month's numbers are missing.
  List<(String, double)> reasons(
    DateTime month,
    double difference,
    Map<DateTime, MonthDetail> actual,
  ) {
    var pay = 0.0, essentials = 0.0, discretionary = 0.0;
    for (final m in expected.keys.where((k) => !k.isAfter(month))) {
      final target = targets[m];
      final detail = actual[m];
      if (target == null || detail == null) return const [];
      pay += detail.income - target.takeHome;
      essentials += target.essentials - detail.essentialTotal;
      discretionary += target.discretionary - detail.discretionarySpendTotal;
    }
    return [
      ('Take-home', pay),
      ('Essentials', essentials),
      ('Discretionary', discretionary),
      ('Other', difference - pay - essentials - discretionary),
    ].where((r) => r.$2.abs() >= 1).toList()
      ..sort((a, b) => b.$2.abs().compareTo(a.$2.abs()));
  }

  /// Finished months on or under the discretionary target, and how many
  /// there were.
  ({int onTarget, int months}) discretionaryScore(
    Map<DateTime, double> discretionary,
  ) {
    final months = [
      for (final m in discretionary.keys)
        if (!m.isBefore(startMonth) && _covers(m) && discretionaryIn(m) != null)
          m,
    ];
    return (
      onTarget: months
          .where((m) => discretionary[m]! <= discretionaryIn(m)!)
          .length,
      months: months.length,
    );
  }
}

/// A tracking as CSV: "Name,Value" rows, then one row per month.
String trackingToCsv(Tracking t) {
  String ym(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  String ymd(DateTime d) => '${ym(d)}-${d.day.toString().padLeft(2, '0')}';
  final months = {...t.targets.keys, ...t.expected.keys}.toList()..sort();
  return [
    'Started,${ymd(t.started)}',
    if (t.ended case final ended?) 'Ended,${ymd(ended)}',
    if (t.discretionaryTarget case final target?) 'Target,$target',
    if (t.startBalance case final balance?) 'Balance,$balance',
    'Month,Expected,Take-home,Essentials,Discretionary',
    for (final m in months)
      [
        ym(m),
        t.expected[m] ?? '',
        t.targets[m]?.takeHome ?? '',
        t.targets[m]?.essentials ?? '',
        t.targets[m]?.discretionary ?? '',
      ].join(','),
  ].join('\n');
}

Tracking? trackingFromCsv(String text) {
  final lines = text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty);
  DateTime? started, ended;
  double? target, balance;
  final expected = <DateTime, double>{};
  final targets = <DateTime, MonthTarget>{};
  for (final line in lines) {
    final c = [for (final cell in line.split(',')) cell.trim()];
    if (c.length < 2) continue;
    double? number(int i) => i < c.length ? double.tryParse(c[i]) : null;
    switch (c[0]) {
      case 'Started':
        started = DateTime.tryParse(c[1]);
        continue;
      case 'Ended':
        ended = DateTime.tryParse(c[1]);
        continue;
      case 'Target':
        target = number(1);
        continue;
      case 'Balance':
        balance = number(1);
        continue;
    }
    final ym = c[0].split('-');
    if (ym.length < 2) continue;
    final y = int.tryParse(ym[0]), m = int.tryParse(ym[1]);
    if (y == null || m == null) continue;
    final month = DateTime(y, m);
    if (number(1) case final v?) expected[month] = v;
    final takeHome = number(2), essentials = number(3);
    final discretionary = number(4);
    if (takeHome != null && essentials != null && discretionary != null) {
      targets[month] = MonthTarget(
        takeHome: takeHome,
        essentials: essentials,
        discretionary: discretionary,
      );
    }
  }
  return started == null || expected.isEmpty
      ? null
      : Tracking(
          started: started,
          expected: expected,
          discretionaryTarget: target,
          startBalance: balance,
          targets: targets,
          ended: ended,
        );
}

/// Past trackings, newest first: one block each, starting at "Started".
String trackingHistoryToCsv(List<Tracking> history) =>
    history.map(trackingToCsv).join('\n\n');

List<Tracking> trackingHistoryFromCsv(String text) {
  final blocks = <List<String>>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    if (line.startsWith('Started,')) blocks.add([]);
    if (blocks.isNotEmpty) blocks.last.add(line);
  }
  return [
    for (final b in blocks)
      if (trackingFromCsv(b.join('\n')) case final t?) t,
  ];
}

// ============================================================
// PLANNED SPENDING: the expenses the user has in mind for a month, in
// priority order, and which ones fit in the discretionary target.
// ============================================================

/// One expense in mind for a month. With no [category] it's the user's own
/// amount for everyday spending, replacing the usual one; with no [name],
/// their own amount for one of its categories.
class PlannedExpense {
  const PlannedExpense({
    required this.name,
    required this.category,
    required this.amount,
    required this.month,
    this.must = false,
    this.on = true,
  });

  final String name; // "Oil change"
  final String category; // As in the Sheet: "Transportation > Maintenance"
  final double amount;
  final DateTime month; // Its 1st day
  final bool must; // false = it can wait
  final bool on; // false = kept on the list, but not counted

  bool get isEveryday => category.isEmpty;

  /// The user's number for one of everyday spending's categories: no name.
  bool get isLimit => name.isEmpty && category.isNotEmpty;

  bool get isItem => !isEveryday && !isLimit;

  PlannedExpense copyWith({bool? must, bool? on, DateTime? month}) => PlannedExpense(
    name: name,
    category: category,
    amount: amount,
    month: month ?? this.month,
    must: must ?? this.must,
    on: on ?? this.on,
  );
}

/// Discretionary purchases below this are everyday spending: coffee, lunch,
/// parking. Bigger ones are worth planning one by one.
const everydayLimit = 50.0;

/// What everyday spending usually comes to in a month.
class EverydayEstimate {
  const EverydayEstimate({
    this.amount = 0,
    this.planned = 0,
    this.spends = const [],
    this.latest,
    this.usual = const {},
  });

  final DateTime? latest; // A day of the newest month behind it

  /// Each category's amount from the data, when the user changed some.
  final Map<String, double> usual;

  /// The estimate with the user's own amounts, by category.
  EverydayEstimate withLimits(Map<String, double> limits) {
    if (limits.isEmpty) return this;
    final before = {for (final s in spends) s.path.join(' > '): s.amount};
    final now = {...before, ...limits};
    return EverydayEstimate(
      amount: now.values.fold(0.0, (sum, v) => sum + v),
      planned: planned,
      latest: latest,
      usual: before,
      spends: [
        for (final e in now.entries) CategorySpend(e.key.split(' > '), e.value),
      ],
    );
  }

  /// How much less than usual the user means to spend; negative = more.
  double get cut => usual.isEmpty
      ? 0
      : usual.values.fold(0.0, (sum, v) => sum + v) - amount;

  final double amount;
  final double planned; // Left out: its categories are planned one by one
  final List<CategorySpend> spends; // What [amount] is made of, by category

  /// The same, by group ("Food"), largest first.
  List<CategoryTotal> get groups => [
    for (final g in groupExpenses(spends)) CategoryTotal(g.name, g.total),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

/// Everyday spending, from the purchases under [everydayLimit]: the average
/// of the last [months] complete months. The categories [except] are planned
/// one by one, so they're left out and nothing counts twice. With [before],
/// it's the estimate as it was for that month.
EverydayEstimate everydaySpending(
  FinanceSnapshot data, {
  int months = 3,
  Set<String> except = const {},
  DateTime? before,
}) {
  final recent = [
    for (final m in completeMonths(data, before: before).take(months))
      if (m.purchases.isNotEmpty) m,
  ];
  final totals = <String, double>{}; // "Food > Lunch" → a month's average
  var planned = 0.0;
  for (final m in recent) {
    for (final p in m.purchases) {
      if (p.essential ||
          p.amount <= 0 ||
          p.amount >= everydayLimit ||
          p.path.first == 'Loans') {
        continue;
      }
      final share = p.amount / recent.length;
      final path = p.path.join(' > ');
      if (except.contains(path)) {
        planned += share;
      } else {
        totals[path] = (totals[path] ?? 0) + share;
      }
    }
  }
  return EverydayEstimate(
    amount: totals.values.fold(0.0, (sum, v) => sum + v),
    planned: planned,
    latest: recent.firstOrNull?.purchases.first.date,
    spends: [
      for (final e in totals.entries) CategorySpend(e.key.split(' > '), e.value),
    ],
  );
}

/// An expense in its place: it starts where the ones before it end.
class PlacedExpense {
  const PlacedExpense({
    required this.expense,
    required this.start,
    required this.amount,
    required this.spent,
    required this.over,
  });

  final PlannedExpense? expense; // Null = everyday spending
  final double start; // The total before it
  final double amount; // Planned, or what was spent when that's more
  final double spent; // Already paid
  final double over; // How far past the target it ends; 0 = it fits

  bool get fits => over <= 0;

  /// Whether it counts in the total: switched on, or already paid.
  bool get counted => expense?.on != false || spent > 0;

  /// An item that was bought. A small purchase in the same category doesn't
  /// count as the item: it takes at least half of its amount.
  bool get bought => expense != null && spent > 0 && spent >= amount / 2;
}

/// Everyday spending first, then the musts, then what can wait, each in the
/// list's order. With [actual] (the month under way), what was paid in an
/// expense's category counts toward it, and the rest toward everyday. Once
/// the month [ended], only what was paid counts.
List<PlacedExpense> placeExpenses(
  List<PlannedExpense> expenses, {
  required double everyday,
  double? target,
  MonthDetail? actual,
  bool ended = false,
}) {
  final ordered = [
    for (final e in expenses)
      if (e.isItem && e.must) e,
    for (final e in expenses)
      if (e.isItem && !e.must) e,
  ];

  // What was paid, by category
  final paid = <String, double>{};
  if (actual != null) {
    for (final c in actual.categorySpends) {
      if (c.essential) continue;
      final path = c.path.join(' > ');
      paid[path] = (paid[path] ?? 0) + c.amount;
    }
    for (final l in actual.loans) {
      paid['Loans > ${l.name} > Extra principal'] = l.extraPrincipal;
      if (!l.paymentEssential) paid['Loans > ${l.name} > Payment'] = l.payment;
    }
  }
  final spent = <double>[];
  for (final (i, e) in ordered.indexed) {
    final left = math.max(0.0, paid[e.category] ?? 0);
    // Two in one category: the first takes its amount, the last the rest
    final last = !ordered.skip(i + 1).any((o) => o.category == e.category);
    final mine = last ? left : math.min(left, e.amount);
    paid[e.category] = left - mine;
    spent.add(mine);
  }
  final other = math.max(
    0.0,
    (actual?.discretionarySpendTotal ?? 0) -
        spent.fold(0.0, (sum, s) => sum + s),
  );

  final placed = <PlacedExpense>[];
  var total = 0.0;
  void add(PlannedExpense? expense, double planned, double spent) {
    // Switched off, only what was already paid counts
    final off = expense?.on == false;
    final amount = ended || off && spent > 0
        ? spent
        : math.max(planned, spent);
    final counted = !off || spent > 0;
    placed.add(
      PlacedExpense(
        expense: expense,
        start: total,
        amount: amount,
        spent: spent,
        over: target == null || !counted
            ? 0
            : math.max(0.0, total + amount - target),
      ),
    );
    if (counted) total += amount;
  }

  add(null, everyday, other);
  for (final (i, e) in ordered.indexed) {
    add(e, e.amount, spent[i]);
  }
  return placed;
}

/// What's still to come in the month under way: the pay left, less the bills
/// and the planned spending not paid yet. A bill with nothing paid is owed in
/// full, whatever the day. What's bought little by little (groceries,
/// everyday spending) goes down with the days left. On the last day the month
/// is what it is.
double restOfMonth(FinanceSnapshot data, PlannedMonth plan) {
  final actual = data.months[plan.month];
  if (actual == null) return plan.keep; // Not started: all of it
  final usual = forecastMonthDetail(
    data,
    plan.month,
    plan.placed,
    everyday: plan.estimate.spends,
  );
  final left = daysLeftIn(data.day);
  if (left == 0) return usual.income;
  final days = DateTime(data.day.year, data.day.month + 1, 0).day;
  double littleByLittle(double amount, double paid) => math.min(
    math.max(0.0, amount - paid),
    amount * (left + 1) / days, // Today counts
  );

  final paid = <String, double>{};
  for (final s in actual.categorySpends) {
    final path = s.path.join(' > ');
    paid[path] = (paid[path] ?? 0) + s.amount;
  }
  final items = {for (final p in plan.placed) ?p.expense?.category};
  var toPay = 0.0;
  for (final s in usual.categorySpends) {
    final path = s.path.join(' > ');
    final isBill = usual.hasEssentials
        ? s.essential
        : s.planned && !items.contains(path);
    if (!isBill) continue;
    final before = paid[path] ?? 0;
    toPay += before <= 0
        ? s.amount
        : s.planned
        ? 0 // A fixed bill is paid once
        : littleByLittle(s.amount, before);
  }
  final loans = {for (final l in actual.loans) l.name: l.payment};
  for (final l in usual.loans) {
    if ((loans[l.name] ?? 0) <= 0) toPay += l.payment;
  }

  var toSpend = 0.0;
  for (final p in plan.placed) {
    if (!p.counted || p.bought) continue;
    toSpend += p.expense == null
        ? littleByLittle(p.amount, p.spent)
        : math.max(0.0, p.amount - p.spent);
  }
  return usual.income - toPay - toSpend;
}

/// The days after [day] in its month.
int daysLeftIn(DateTime day) =>
    DateTime(day.year, day.month + 1, 0).day - day.day;

/// Whether [month]'s plan is what to do now, on [day]: in the last week before
/// it, or once it has begun. Earlier, the month under way is the news.
bool timeToPlan(DateTime month, DateTime day) =>
    !DateTime(day.year, day.month, day.day + 7).isBefore(month);

/// A month that hasn't started, as a month: the latest paycheck on its pay
/// dates, the usual essentials, and the planned spending that's [placed].
/// [everyday] is what everyday spending is made of, so it's shown by
/// category. The Sheet isn't touched.
MonthDetail forecastMonthDetail(
  FinanceSnapshot data,
  DateTime month,
  List<PlacedExpense> placed, {
  List<CategorySpend> everyday = const [],
  double? start, // The balance it begins with, when it's known better
}) {
  final checks = [for (final m in data.months.values) ...m.paychecks]
    ..sort((a, b) => a.payDate.compareTo(b.payDate));
  final monthEnd = DateTime(month.year, month.month + 1, 0);
  final thisMonth = DateTime(data.updatedOn.year, data.updatedOn.month);

  // The balance today, plus the pay still to come before the month begins
  var balance =
      data.months[thisMonth]?.endingBalance ?? data.projection.startingBalance;
  final pay = <Paycheck>[];
  if (checks.isNotEmpty) {
    final last = checks.last;
    for (var k = 1; ; k++) {
      final d = last.payDate;
      final date = DateTime(d.year, d.month, d.day + 14 * k);
      if (date.isAfter(monthEnd)) break;
      if (!date.isBefore(month)) {
        pay.add(repeatPaycheck(last, date));
      } else if (date.isAfter(data.updatedOn)) {
        balance += last.netPay;
      }
    }
  }

  // The essentials: a 3-month average, and each loan's regular payment.
  // Only what repeats: an occasional bill or a refund isn't next month's.
  final recent = completeMonths(data).take(3).toList();
  final marked = recent.any((m) => m.hasEssentials);
  final spends = repeatingSpends(
    recent,
    where: marked ? null : (s) => s.planned,
  );
  final payments = <String, double>{};
  final extras = <String, double>{};
  final essentialLoans = <String>{};
  for (final m in recent) {
    for (final l in m.loans) {
      if (l.payment <= 0 || (marked && !l.paymentEssential)) continue;
      if (l.paymentEssential) essentialLoans.add(l.name);
      // The smallest one: a month can hold two payments
      payments[l.name] = math.min(payments[l.name] ?? l.payment, l.payment);
    }
  }

  // The plan, in the Categories tab's order. The items are "planned":
  // known in advance; everyday spending is shared among its categories.
  final chosen = <CategorySpend>[];
  final usual = everyday.fold(0.0, (sum, c) => sum + c.amount);
  for (final p in placed) {
    if (!p.counted || p.amount <= 0) continue;
    final e = p.expense;
    if (e == null) {
      if (usual <= 0) {
        chosen.add(CategorySpend(const ['Everyday'], p.amount));
      } else {
        for (final c in everyday) {
          if (c.amount <= 0) continue; // Cut to nothing
          chosen.add(CategorySpend(c.path, c.amount * p.amount / usual));
        }
      }
      continue;
    }
    final path = e.category.split(' > ');
    if (path.length == 3 && path.first == 'Loans') {
      final to = path.last == 'Payment' ? payments : extras;
      to[path[1]] = (to[path[1]] ?? 0) + p.amount;
    } else {
      chosen.add(CategorySpend(path, p.amount, planned: true));
    }
  }
  int order(CategorySpend c) {
    final at = data.categories.indexOf(c.path.join(' > '));
    return at < 0 ? data.categories.length : at;
  }

  chosen.sort((a, b) => order(a).compareTo(order(b)));
  spends.addAll(chosen);

  return MonthDetail(
    paychecks: pay,
    startingBalance: start ?? balance,
    fixedExpenses: [
      for (final e in payments.entries) CategoryTotal(e.key, e.value),
    ],
    variableExpenses: [for (final s in spends) CategoryTotal(s.group, s.amount)],
    extraDebtPayment: extras.values.fold(0.0, (sum, v) => sum + v),
    categorySpends: spends,
    loans: [
      for (final name in {...payments.keys, ...extras.keys})
        LoanPayment(
          name,
          payment: payments[name] ?? 0,
          extraPrincipal: extras[name] ?? 0,
          paymentEssential: essentialLoans.contains(name),
        ),
    ],
  );
}

/// Planned expenses as CSV, in priority order within each month.
String expensesToCsv(List<PlannedExpense> expenses) {
  final rows = [
    'Month,Name,Category,Amount,Must,On',
    for (final e in expenses)
      [
        '${e.month.year}-${e.month.month.toString().padLeft(2, '0')}',
        _csvCell(e.name),
        _csvCell(e.category),
        '${e.amount}',
        e.must ? 'yes' : 'no',
        e.on ? 'yes' : 'no',
      ].join(','),
  ];
  return '${rows.join('\n')}\n';
}

/// Rows that can't be read are skipped.
List<PlannedExpense> expensesFromCsv(String text) {
  final result = <PlannedExpense>[];
  for (final line in text.split(RegExp(r'\r?\n')).skip(1)) {
    final cells = _csvCells(line);
    if (cells.length < 5) continue;
    final month = DateTime.tryParse('${cells[0]}-01');
    final amount = double.tryParse(cells[3]);
    if (month == null || amount == null) continue;
    result.add(
      PlannedExpense(
        month: month,
        name: cells[1],
        category: cells[2],
        amount: amount,
        must: cells[4] == 'yes',
        on: cells.length < 6 || cells[5] != 'no', // Older files: all on
      ),
    );
  }
  return result;
}

/// Where plans are kept between visits.
abstract class PlanStore {
  Future<List<Plan>> load();
  Future<void> save(List<Plan> plans);

  /// The saved forecast being tracked, or null; saving null stops it.
  Future<Tracking?> loadTracking();
  Future<void> saveTracking(Tracking? tracking);

  /// The trackings that ended, newest first.
  Future<List<Tracking>> loadHistory();
  Future<void> saveHistory(List<Tracking> history);

  /// The goals in priority order; null when never saved (start with the
  /// emergency fund).
  Future<List<Goal>?> loadGoals();
  Future<void> saveGoals(List<Goal> goals);

  /// The user's own forecast numbers, replacing the ones from the data.
  Future<Map<String, double>> loadNumbers();
  Future<void> saveNumbers(Map<String, double> numbers);

  /// The planned expenses of every month, in priority order.
  Future<List<PlannedExpense>> loadExpenses();
  Future<void> saveExpenses(List<PlannedExpense> expenses);

  /// Where the plans are saved, to show the user; null when only in memory.
  String? get location;
}

/// Numbers as CSV: Name,Value per row, like the Sheet's Settings tab.
String numbersToCsv(Map<String, double> numbers) => [
  'Name,Value',
  for (final e in numbers.entries) '${e.key},${e.value}',
].join('\n');

Map<String, double> numbersFromCsv(String text) => {
  for (final line in text.split(RegExp(r'\r?\n')).skip(1))
    if (line.split(',').length >= 2 &&
        double.tryParse(line.split(',')[1].trim()) != null)
      line.split(',')[0].trim(): double.parse(line.split(',')[1].trim()),
};

/// Plans kept only while the app runs: for sample data and tests.
class MemoryPlanStore implements PlanStore {
  MemoryPlanStore([List<Plan>? plans]) : _plans = [...?plans];
  List<Plan> _plans;
  Map<String, double> _numbers = {};
  Tracking? _tracking;
  List<Tracking> _history = const [];

  @override
  Future<List<Tracking>> loadHistory() async => [..._history];

  @override
  Future<void> saveHistory(List<Tracking> history) async =>
      _history = [...history];
  List<Goal>? _goals;
  List<PlannedExpense> _expenses = const [];

  @override
  Future<List<PlannedExpense>> loadExpenses() async => [..._expenses];

  @override
  Future<void> saveExpenses(List<PlannedExpense> expenses) async =>
      _expenses = [...expenses];

  @override
  Future<List<Goal>?> loadGoals() async => _goals == null ? null : [..._goals!];

  @override
  Future<void> saveGoals(List<Goal> goals) async => _goals = [...goals];

  @override
  Future<Tracking?> loadTracking() async => _tracking;

  @override
  Future<void> saveTracking(Tracking? tracking) async => _tracking = tracking;

  @override
  Future<List<Plan>> load() async => [..._plans];

  @override
  Future<void> save(List<Plan> plans) async => _plans = [...plans];

  @override
  Future<Map<String, double>> loadNumbers() async => {..._numbers};

  @override
  Future<void> saveNumbers(Map<String, double> numbers) async =>
      _numbers = {...numbers};

  @override
  String? get location => null;
}

// ============================================================
// GOALS: a target amount by a date, in priority order. Accessible money
// fills the first goal, then the next (like sinking funds), so a goal is
// reached when the forecast passes its goal plus every goal before it.
// ============================================================

/// One goal: an amount to have set aside by a month.
class Goal {
  const Goal({
    required this.name,
    required this.target,
    required this.by,
    this.onPath = true,
  });

  final bool onPath; // On the roadmap; false = only listed, not counted
  final String name; // "Summer class"
  final double target; // This goal's own amount (its bucket)
  final DateTime by; // The month it's needed

  /// Whether it's on the path. The emergency fund always is.
  bool get counted => onPath || isEmergencyGoal(this);

  Goal copyWith({String? name, double? target, DateTime? by, bool? onPath}) =>
      Goal(
        name: name ?? this.name,
        target: target ?? this.target,
        by: by ?? this.by,
        onPath: onPath ?? this.onPath,
      );
}

/// How a goal stands against the forecast.
class GoalStatus {
  const GoalStatus({
    required this.goal,
    required this.cumulative,
    required this.progress,
    required this.monthly,
    required this.reached,
    required this.shortBy,
    this.extra = 0,
  });

  final Goal goal;
  final double cumulative; // This goal plus every goal before it
  final double progress; // 0–1: how much of it Accessible covers today
  final double monthly; // What it needs a month from now to its date
  final DateTime? reached; // First month the forecast covers it; null = not
  final double shortBy; // At its date: how much is missing (0 = on track)

  final double extra; // More a month, on top of the forecast, to make it

  bool get onTrack => shortBy <= 0;
}

/// Each goal against the forecast [months], in priority order. A goal that
/// is only listed gets the numbers it would have if it were added to the
/// path; it takes nothing from the goals after it.
List<GoalStatus> goalStatuses(
  List<Goal> goals,
  double startBalance,
  List<ForecastMonth> months, {
  ForecastBasis? basis, // For a goal that this month reaches
}) {
  final result = <GoalStatus>[];
  var before = 0.0;
  for (final g in goals) {
    final cumulative = before + g.target;
    final progress = g.target <= 0
        ? 1.0
        : ((startBalance - before) / g.target).clamp(0.0, 1.0).toDouble();
    DateTime? reached;
    if (startBalance >= cumulative) {
      reached = months.isEmpty ? g.by : months.first.month;
    } else if (basis != null && basis.reachesThisMonth(cumulative)) {
      reached = basis.thisMonth;
    } else {
      for (final m in months) {
        if (m.balance >= cumulative) {
          reached = m.month;
          break;
        }
      }
    }
    final atDate = months
        .where((m) => !m.month.isAfter(g.by))
        .lastOrNull;
    final balanceAtDate =
        atDate?.balance ?? basis?.endOfMonth ?? startBalance;
    final monthsLeft = months.where((m) => !m.month.isAfter(g.by)).length;
    final missing = math.max(0.0, cumulative - startBalance);
    final shortBy = math.max(0.0, cumulative - balanceAtDate);
    result.add(
      GoalStatus(
        goal: g,
        cumulative: cumulative,
        progress: progress,
        monthly: monthsLeft > 0 ? missing / monthsLeft : missing,
        reached: reached,
        shortBy: shortBy,
        extra: monthsLeft > 0 ? shortBy / monthsLeft : shortBy,
      ),
    );
    if (g.counted) before = cumulative;
  }
  return result;
}

/// The goals to start with: the emergency fund, as the agreement puts
/// Protect first. Goal 2 is the next 3 months on top of goal 1.
List<Goal> starterGoals(double essentials, DateTime today) => [
  Goal(
    name: 'Emergency fund: 3 months',
    target: (essentials * 3).roundToDouble(),
    by: DateTime(today.year, today.month + 6),
  ),
  Goal(
    name: 'Emergency fund: to 6 months',
    target: (essentials * 3).roundToDouble(),
    by: DateTime(today.year, today.month + 18),
  ),
];

/// The standard goals, in the order of the planning layers: the two
/// emergency-fund goals (Protect), then the usual sinking funds (Fund the goals):
/// irregular expenses, education, a home down payment. Starting amounts
/// and dates are suggestions to adjust; the emergency fund and irregular
/// expenses need essentials to size them.
List<Goal> standardGoals(double essentials, DateTime today) {
  DateTime inMonths(int n) => DateTime(today.year, today.month + n);
  return [
    if (essentials > 0) ...starterGoals(essentials, today),
    if (essentials > 0)
      Goal(
        name: 'Irregular expenses',
        target: essentials.roundToDouble(), // About a month, to start
        by: inMonths(12),
      ),
    Goal(name: 'Education fund', target: 5000, by: inMonths(24)),
    Goal(name: 'Home down payment', target: 30000, by: inMonths(60)),
  ];
}

/// The standard goals not in [goals] yet (by name), to suggest.
List<Goal> suggestedGoals(List<Goal> goals, double essentials, DateTime today) {
  final names = {for (final g in goals) g.name.toLowerCase()};
  return [
    for (final g in standardGoals(essentials, today))
      if (!names.contains(g.name.toLowerCase())) g,
  ];
}

/// A month's plan against its target: what's in mind, what fits, and what it
/// leaves. Every screen reads it here, so their numbers can't disagree.
class PlannedMonth {
  const PlannedMonth({
    required this.month,
    required this.expenses,
    required this.estimate,
    required this.placed,
    required this.detail,
    required this.everydayPlanned,
    this.target,
  });

  /// [expenses] is every month's list; [tracking] holds the target. A month
  /// without records is a forecast.
  factory PlannedMonth.of(
    FinanceSnapshot data,
    DateTime month, {
    List<PlannedExpense> expenses = const [],
    Tracking? tracking,
    Map<String, double> numbers = const {}, // What the user chose
  }) {
    final mine = [
      for (final e in expenses)
        if (e.month == month) e,
    ];
    final ended = month.isBefore(
      DateTime(data.updatedOn.year, data.updatedOn.month),
    );
    // Dropping an item once the month is over doesn't change the estimate
    final listed = {
      for (final e in mine)
        if (e.isItem && (e.on || ended)) e.category,
    };
    final estimate = everydaySpending(
      data,
      months: everydayMonths(numbers, month),
      except: listed,
      // The newest complete months: in January, "the same as December"
      before: month,
    ).withLimits({
      for (final e in mine)
        if (e.isLimit && !listed.contains(e.category)) e.category: e.amount,
    });
    final everyday =
        mine.where((e) => e.isEveryday).firstOrNull?.amount ?? estimate.amount;
    final target = tracking == null || month.isBefore(tracking.startMonth)
        ? null
        : tracking.discretionaryIn(month);
    final actual = data.months[month];
    final placed = placeExpenses(
      mine,
      everyday: everyday,
      target: target,
      actual: actual,
      ended: ended && actual != null,
    );
    // The next month begins where the one under way will end
    final now = data.thisMonth;
    final start =
        actual == null &&
            data.months.containsKey(now) &&
            month == DateTime(now.year, now.month + 1)
        ? data.months[now]!.endingBalance +
              restOfMonth(
                data,
                PlannedMonth.of(
                  data,
                  now,
                  expenses: expenses,
                  tracking: tracking,
                  numbers: numbers,
                ),
              )
        : null;
    return PlannedMonth(
      month: month,
      expenses: mine,
      estimate: estimate,
      placed: placed,
      everydayPlanned: everyday,
      target: target,
      detail:
          actual ??
          forecastMonthDetail(
            data,
            month,
            placed,
            everyday: estimate.spends,
            start: start,
          ),
    );
  }

  final DateTime month; // Its 1st day
  final List<PlannedExpense> expenses; // In priority order
  final EverydayEstimate estimate; // Everyday spending, from the data
  final List<PlacedExpense> placed; // Everyday first, then the list
  final double everydayPlanned; // The estimate, or the user's number
  final double? target; // The tracked discretionary target
  final MonthDetail detail; // The records, or the forecast

  /// Whether the user planned it: something listed, or a target.
  bool get hasPlan => target != null || expenses.isNotEmpty;

  double get everyday => placed.first.amount;

  /// Discretionary spending, everything counted.
  double get total => placed
      .where((p) => p.counted)
      .fold(0.0, (sum, p) => sum + p.amount);

  /// What the plan has for [category] and what's inside it: the items, and
  /// its share of everyday spending. Null when it has nothing for it; zero
  /// when the user cut it to nothing.
  double? amountFor(String category) {
    bool inside(String path) =>
        path == category || path.startsWith('$category > ');
    final usual = estimate.amount;
    final amounts = [
      for (final p in placed)
        if (p.expense case final e? when p.counted && inside(e.category))
          p.amount,
      for (final s in estimate.spends)
        if (inside(s.path.join(' > ')))
          // The user's own total is shared the way the forecast does
          usual > 0 ? s.amount * everydayPlanned / usual : s.amount,
    ];
    return amounts.isEmpty ? null : amounts.reduce((a, b) => a + b);
  }

  double? get left => target == null ? null : target! - total;
  double get keep => detail.endingBalance - detail.startingBalance;
  int get items => placed.skip(1).where((p) => p.counted).length;
}

/// How a month under way is going against its target.
enum MonthPace {
  started, // Too early to say
  onTrack,
  fast, // Ahead of the calendar
  over, // Past the target, counting what's planned
}

/// Is the month on its way? What was spent against what the target allows by
/// now. Planned items aren't judged by the day: one is allowed in full once
/// it's bought. The rest of the target is spread over the month's days.
class MonthProgress {
  const MonthProgress({
    required this.pace,
    required this.target,
    required this.spent,
    required this.left,
    required this.expected,
    required this.unplanned,
    this.cause,
  });

  /// [asOf] is how far into the month the entries go. Null without a target.
  static MonthProgress? of(PlannedMonth plan, DateTime asOf) {
    final target = plan.target;
    if (target == null || target <= 0) return null;
    final time =
        asOf.day / DateTime(asOf.year, asOf.month + 1, 0).day; // 0–1
    final spent = plan.detail.discretionarySpendTotal;
    final left = target - plan.total;

    var items = 0.0; // Set aside for the list
    var bought = 0.0; // What's paid of it, up to what was planned
    var unplanned = 0.0; // Paid past the plan, in any part of it
    final listed = <String, double>{}; // Category → its items' amount
    for (final p in plan.placed) {
      final e = p.expense;
      final amount = e == null ? plan.everydayPlanned : (e.on ? e.amount : 0.0);
      unplanned += math.max(0.0, p.spent - amount);
      if (e == null) continue;
      items += amount;
      bought += math.min(p.spent, amount);
      listed[e.category] = (listed[e.category] ?? 0) + amount;
    }
    final expected = bought + math.max(0.0, target - items) * time;
    final ahead = spent - expected;

    // What's behind it: the category furthest past its share
    final usual = {
      for (final s in plan.estimate.spends) s.path.join(' > '): s.amount,
    };
    final past = <String, double>{};
    void add(List<String> path, double amount) {
      final key = path.join(' > ');
      final daily = usual[key];
      final extra = amount - (listed[key] ?? (daily ?? 0) * time);
      if (extra <= 0) return;
      // "Coffee Shops" when it's a habit, "Clothing" when it isn't
      final name = daily != null || path.first == 'Loans'
          ? path.last
          : path.first;
      past[name] = (past[name] ?? 0) + extra;
    }

    for (final s in plan.detail.categorySpends) {
      if (!s.essential) add(s.path, s.amount);
    }
    for (final l in plan.detail.loans) {
      add(['Loans', l.name, 'Extra principal'], l.extraPrincipal);
    }
    final gap = left < -0.5 ? -left : ahead; // What it has to explain
    final most = past.entries.fold<MapEntry<String, double>?>(
      null,
      (a, e) => a == null || e.value > a.value ? e : a,
    );

    return MonthProgress(
      pace: left < -0.5
          ? MonthPace.over
          : asOf.day <= 3
          ? MonthPace.started
          // A little ahead isn't news
          : ahead > target * 0.05
          ? MonthPace.fast
          : MonthPace.onTrack,
      target: target,
      spent: spent,
      left: left,
      expected: expected,
      unplanned: unplanned,
      cause: most != null && most.value >= gap / 2 ? most.key : null,
    );
  }

  final MonthPace pace;
  final double target;
  final double spent;
  final double left; // Of the target, counting what's planned
  final double expected; // What the target allows by now
  final double unplanned; // Spent past the plan
  final String? cause; // The category behind most of it

  double get ahead => spent - expected;
}

/// A balance that the entries since the one before don't explain.
class BalanceGap {
  const BalanceGap({
    required this.account,
    required this.amount,
    required this.from,
    required this.to,
    this.isLiability = false,
  });

  final String account;
  final double amount; // Recorded − expected
  final DateTime from, to; // The entry to look for is between these
  final bool isLiability; // The balance is what's owed
}

/// A category the user means to spend less in, and how it's going.
class CutAtRisk {
  const CutAtRisk({
    required this.name,
    required this.spent,
    required this.limit,
    required this.pace,
  });

  final String name; // "Coffee Shops"
  final double spent;
  final double limit; // The user's amount
  final double pace; // The month's total if it goes on like this

  bool get over => spent > limit + 0.5; // Cents aren't news
}

/// The cuts in [plan] that won't hold at the current pace, the furthest off
/// first. [asOf] is how far into the month the entries go. A cut says nothing
/// until half of it is spent: one coffee on the 2nd isn't a trend.
List<CutAtRisk> cutsAtRisk(PlannedMonth plan, DateTime asOf) {
  final days = DateTime(asOf.year, asOf.month + 1, 0).day;
  final spent = <String, double>{};
  for (final c in plan.detail.categorySpends) {
    final path = c.path.join(' > ');
    spent[path] = (spent[path] ?? 0) + c.amount;
  }
  final result = <CutAtRisk>[];
  for (final s in plan.estimate.spends) {
    final path = s.path.join(' > ');
    final usual = plan.estimate.usual[path];
    if (usual == null || s.amount >= usual - 0.005) continue; // Not a cut
    final soFar = math.max(0.0, spent[path] ?? 0);
    final cut = CutAtRisk(
      name: s.path.last,
      spent: soFar,
      limit: s.amount,
      pace: soFar / asOf.day * days,
    );
    final slipping = soFar >= s.amount / 2 && cut.pace > s.amount * 1.1;
    if (soFar > 0.5 && (cut.over || slipping)) result.add(cut);
  }
  return result
    ..sort((a, b) => (b.pace - b.limit).compareTo(a.pace - a.limit));
}

/// How a finished month went against its plan: everyday spending, each item,
/// and the bigger purchases that weren't planned.
class MonthClosing {
  const MonthClosing({
    required this.everyday,
    required this.unplanned,
    required this.unplannedNames,
    required this.items,
  });

  factory MonthClosing.of(PlannedMonth plan) {
    final items = plan.placed.skip(1).toList();
    final listed = {for (final p in items) p.expense!.category};
    final other = plan.placed.first.spent;
    // Everyday is made of small purchases; a big one nobody listed isn't it
    final big = [
      for (final p in plan.detail.purchases)
        if (!p.essential &&
            p.amount.abs() >= everydayLimit &&
            !listed.contains(p.path.join(' > ')))
          p,
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final unplanned = big
        .fold(0.0, (sum, p) => sum + p.amount)
        .clamp(0.0, other)
        .toDouble();
    return MonthClosing(
      everyday: other - unplanned,
      unplanned: unplanned,
      unplannedNames: [
        for (final p in big)
          if (p.amount > 0) p.label.isEmpty ? p.path.last : p.label,
      ],
      items: items,
    );
  }

  final double everyday; // Spent
  final double unplanned; // Spent on purchases nobody listed
  final List<String> unplannedNames; // Largest first
  final List<PlacedExpense> items; // As listed; spent 0 = it didn't happen

  /// Listed, switched on, and not bought: the user decides about them.
  Iterable<PlacedExpense> get pending =>
      items.where((p) => p.spent <= 0 && p.expense!.on);
}

// What the app remembers about each month, among the user's numbers

String _monthKey(DateTime m) =>
    'everydayBasedOn ${m.year}-${m.month.toString().padLeft(2, '0')}';

/// The months behind [month]'s everyday estimate: its own once it was
/// settled, or the latest choice.
int everydayMonths(Map<String, double> numbers, DateTime month) =>
    (numbers[_monthKey(month)] ?? numbers['everydayBasedOn'] ?? 3).round();

/// The newest complete month: the one "Same as …" names, on every screen.
DateTime? latestCompleteMonth(FinanceSnapshot data) => data.months.keys
    .where((m) => m.isBefore(data.thisMonth))
    .fold<DateTime?>(null, (a, m) => a == null || m.isAfter(a) ? m : a);

/// [numbers] with [month]'s estimate based on [months]. Planning the next
/// month doesn't change what [thisMonth] was planned with.
Map<String, double> withEverydayMonths(
  Map<String, double> numbers,
  DateTime month,
  int months, {
  required DateTime thisMonth,
}) => month.isAfter(thisMonth)
    ? {
        ...numbers,
        _monthKey(thisMonth): everydayMonths(numbers, thisMonth).toDouble(),
        'everydayBasedOn': months.toDouble(),
      }
    : {...numbers, _monthKey(month): months.toDouble()};

/// Whether the user closed [month], or a later one.
bool isMonthClosed(Map<String, double> numbers, DateTime month) =>
    (numbers['closedMonth'] ?? 0) >= month.year * 100 + month.month;

/// [numbers] with [month] closed, and its plan settled as it was.
Map<String, double> withMonthClosed(
  Map<String, double> numbers,
  DateTime month,
) => {
  ...numbers,
  _monthKey(month): everydayMonths(numbers, month).toDouble(),
  'closedMonth': (month.year * 100 + month.month).toDouble(),
};

/// What changed in one part of a month's cash flow since the month before.
class FlowChange {
  const FlowChange(this.name, this.amount, {required this.helped});

  final String name; // "Take-home"
  final double amount; // Now − before
  final bool helped; // More in, or less out
}

/// A month's cash flow in short: money in, money out, what's left, and what
/// changed since the month before.
class CashFlowSummary {
  const CashFlowSummary({
    required this.moneyIn,
    required this.moneyOut,
    this.changes = const [],
  });

  /// With [throughDay] (a month under way), the month [before] counts only up
  /// to that day, and only what has a date: no comparison when it has none.
  factory CashFlowSummary.of(
    MonthDetail month, {
    MonthDetail? before,
    int? throughDay,
  }) {
    final net = month.endingBalance - month.startingBalance;
    final moneyIn = month.totalIncome + math.max(0, -month.transfersTotal);

    final changes = <FlowChange>[];
    void add(String name, double now, double then, {bool isIncome = false}) {
      final change = now - then;
      if (change.abs() < 1) return; // Cents aren't news
      changes.add(FlowChange(name, change, helped: isIncome == change > 0));
    }

    final dated = before != null && before.purchases.isNotEmpty;
    if (before != null && (throughDay == null || dated)) {
      bool counts(DateTime d) => throughDay == null || d.day <= throughDay;
      add(
        'Take-home',
        month.income,
        before.paychecks
            .where((p) => counts(p.payDate))
            .fold(0.0, (sum, p) => sum + p.netPay),
        isIncome: true,
      );
      if (throughDay == null) {
        add(
          'Other income',
          month.otherIncomeTotal,
          before.otherIncomeTotal,
          isIncome: true,
        );
      }
      double spent({required bool essential}) => throughDay == null
          ? (essential ? before.essentialTotal : before.discretionarySpendTotal)
          : before.purchases
                .where((p) => counts(p.date) && p.essential == essential)
                .fold(0.0, (sum, p) => sum + p.amount);
      if (month.hasEssentials || before.hasEssentials) {
        add('Essentials', month.essentialTotal, spent(essential: true));
        add(
          'Discretionary',
          month.discretionarySpendTotal,
          spent(essential: false),
        );
      } else {
        add(
          'Spending',
          month.discretionarySpendTotal,
          spent(essential: false),
        );
      }
      if (throughDay == null) {
        add('Transfers out', month.transfersTotal, before.transfersTotal);
      }
    }
    return CashFlowSummary(
      moneyIn: moneyIn,
      moneyOut: moneyIn - net,
      changes: changes,
    );
  }

  final double moneyIn; // Take-home, other income, and transfers in
  final double moneyOut; // Loans, expenses, and transfers out
  final List<FlowChange> changes; // In the order money moves: in, then out

  double get net => moneyIn - moneyOut; // The statement's Net Change in Cash
}

/// How a change reads: good news, worth a look, or trouble.
enum ImpactTone { good, neutral, watch, bad }

/// What the plans switched on do to the forecast, in words and numbers: the
/// same months with and without them, side by side.
class PlanImpact {
  const PlanImpact._({
    required this.months,
    required this.lowest,
    required this.end,
    required this.change,
    this.level,
    this.drop,
    this.back,
    this.next,
    this.toAvoid = 0,
    this.fund,
    this.fundBefore,
    this.fundAfter,
    this.starts,
  });

  /// Compares over [months] (the chart's range), and looks 5 years ahead for
  /// what comes after it.
  factory PlanImpact.of(
    ForecastBasis basis,
    List<PlanItem> plan, {
    required int months,
  }) {
    final horizon = math.max(months, 60);
    final without = forecast(basis, months: horizon);
    final after = forecast(basis, plan: plan, months: horizon);
    final essentials = basis.essentials;

    // The first month it changes anything
    var first = 0;
    while (first < horizon &&
        (after[first].balance - without[first].balance).abs() < 0.005) {
      first++;
    }
    if (first >= months) {
      return PlanImpact._(
        months: months,
        lowest: after[months - 1],
        end: after[months - 1].month,
        change: 0,
        starts: first < horizon ? after[first].month : null,
      );
    }

    final lowest = after
        .sublist(first, months)
        .reduce((a, b) => b.balance < a.balance ? b : a);
    final end = after[months - 1].month;
    final change = after[months - 1].balance - without[months - 1].balance;

    // THE DROP: falling below money already reached, because of the plan.
    // The most serious one first: zero, then 1, 3 and 6 months.
    for (final level in [0, if (essentials > 0) ...[1, 3, 6]]) {
      final floor = essentials * level;
      bool under(int i) =>
          after[i].balance < floor && without[i].balance >= floor;
      bool falls(int i) =>
          under(i) &&
          (i == 0 ? basis.endOfMonth : after[i - 1].balance) >= floor;
      int? firstFall(int from, int to) {
        for (var i = from; i < to; i++) {
          if (falls(i)) return i;
        }
        return null;
      }

      final drop = firstFall(first, months);
      if (drop == null) continue;
      var back = drop;
      while (back < horizon && after[back].balance < floor) {
        back++;
      }
      final next = back < horizon ? firstFall(back, horizon) : null;
      // The same amount every month from now, enough for every low month
      var toAvoid = 0.0;
      for (var i = drop; i < months; i++) {
        if (under(i)) {
          toAvoid = math.max(toAvoid, (floor - after[i].balance) / (i + 1));
        }
      }
      return PlanImpact._(
        months: months,
        lowest: lowest,
        end: end,
        change: change,
        level: level,
        drop: after[drop].month,
        back: back < horizon ? after[back].month : null,
        next: next == null ? null : after[next].month,
        toAvoid: toAvoid,
      );
    }

    // NO DROP: does the next step of the emergency fund move?
    DateTime? reached(List<ForecastMonth> f, double amount) =>
        f.where((m) => m.balance >= amount).firstOrNull?.month;
    if (essentials > 0) {
      for (final n in const [1, 3, 6]) {
        final amount = essentials * n;
        if (basis.endOfMonth >= amount) continue;
        final before = reached(without, amount), later = reached(after, amount);
        if (before == later) continue;
        return PlanImpact._(
          months: months,
          lowest: lowest,
          end: end,
          change: change,
          fund: n,
          fundBefore: before,
          fundAfter: later,
        );
      }
    }
    return PlanImpact._(
      months: months,
      lowest: lowest,
      end: end,
      change: change,
    );
  }

  final int months; // The range compared
  final ForecastMonth lowest; // The tightest month once it starts
  final DateTime end; // The range's last month
  final double change; // At the end: with − without
  final int? level; // Drops below this many months of essentials; 0 = zero
  final DateTime? drop, back; // The first drop, and the recovery
  final DateTime? next; // The drop after that one
  final double toAvoid; // More a month, from now, to never drop in the range
  final int? fund; // Without a drop: the emergency fund step that moves
  final DateTime? fundBefore, fundAfter; // Null = not within 5 years
  final DateTime? starts; // It starts after the range

  static String _month(DateTime m) =>
      '${_monthNames[m.month - 1].substring(0, 3)} ${m.year}';

  ImpactTone get tone {
    if (level case final l?) return l <= 1 ? ImpactTone.bad : ImpactTone.watch;
    if (fund != null) {
      if (fundAfter == null) return ImpactTone.watch;
      return fundBefore == null || fundAfter!.isBefore(fundBefore!)
          ? ImpactTone.good
          : ImpactTone.watch;
    }
    return change > 0 ? ImpactTone.good : ImpactTone.neutral;
  }

  /// The answer in one line.
  String get headline {
    if (drop case final month?) {
      return level == 0
          ? 'Runs out of money in ${_month(month)}'
          : 'Drops below your $level-month emergency fund in ${_month(month)}';
    }
    if (fund case final n?) {
      if (fundAfter == null) {
        return 'Your $n-month emergency fund isn\'t reached within 5 years';
      }
      if (fundBefore == null) {
        return 'Reaches your $n-month emergency fund in ${_month(fundAfter!)}';
      }
      final moved =
          (fundAfter!.year - fundBefore!.year) * 12 +
          fundAfter!.month -
          fundBefore!.month;
      return 'Your $n-month emergency fund comes ${moved.abs()} '
          '${moved.abs() == 1 ? 'month' : 'months'} '
          '${moved > 0 ? 'later' : 'sooner'}';
    }
    if (starts case final month?) return 'Starts in ${_month(month)}';
    if (change == 0) return 'No change in this range';
    return change > 0
        ? 'Adds to your Accessible money'
        : 'Your emergency fund stays on schedule';
  }

  /// The numbers behind it: (label, value), written with [money].
  List<(String, String)> facts(String Function(double) money) {
    if (change == 0 && drop == null && fund == null) return const [];
    return [
      (
        'Lowest point',
        '${lowest.balance < 0 ? '−' : ''}${money(lowest.balance.abs())}'
            '${lowest.monthsCovered == null || lowest.balance < 0 ? '' : ' · ${lowest.monthsCovered!.toStringAsFixed(1)} months'}',
      ),
      if (drop != null)
        (
          level == 0
              ? 'Back above zero'
              : 'Back above $level ${level == 1 ? 'month' : 'months'}',
          back == null ? 'Not within 5 years' : _month(back!),
        ),
      if (next != null) ('Next drop', _month(next!)),
      if (fund != null && fundBefore != null && fundAfter != null)
        (
          '$fund-month fund',
          '${_month(fundBefore!)} → ${_month(fundAfter!)}',
        ),
      (
        'By ${_month(end)}',
        '${change < 0 ? '−' : '+'}${money(change.abs())}',
      ),
      if (toAvoid > 0) ('To avoid the drop', '+${money(toAvoid)} /mo'),
    ];
  }
}

/// The stages of the roadmap, in order. The order is the usual one in
/// financial planning; the names are ours.
enum RoadStage {
  protect('Protect'), // Emergency fund, employer match, costly debt
  goals('Goals'), // What you're saving for
  build('Build'); // Growing what's left

  const RoadStage(this.label);
  final String label;
}

/// How a stop on the roadmap stands today.
enum StopState { done, ahead, suggested, later, unknown }

/// A stop that isn't an amount to save: the user confirms where it stands.
enum RoadCheck { match, debt }

/// One stop on the roadmap: an amount of Accessible money to reach, or a
/// [check] to confirm.
class RoadStop {
  const RoadStop({
    required this.stage,
    required this.name,
    required this.label,
    required this.state,
    this.amount = 0,
    this.reached,
    this.status,
    this.check,
  });

  final RoadCheck? check;
  final RoadStage stage;
  final String name; // "3-month emergency fund"
  final String label; // "3 months", under the stop
  final StopState state;
  final double amount; // Accessible needed, the stops before it included
  final DateTime? reached; // When the forecast gets there; null = it doesn't
  final GoalStatus? status; // The goal behind it, with its date
}

/// Whether a goal is the emergency fund, whatever its size.
bool isEmergencyGoal(Goal g) {
  final name = g.name.toLowerCase();
  return name.contains('emergency fund') || name.contains('safety net');
}

/// The stop of a goal, on the path or not.
RoadStop stopOf(
  GoalStatus g,
  double today, {
  RoadStage stage = RoadStage.goals,
}) => RoadStop(
  stage: stage,
  name: g.goal.name,
  label: g.goal.name,
  amount: g.cumulative,
  state: today >= g.cumulative ? StopState.done : StopState.ahead,
  reached: g.reached,
  status: g,
);

/// The path from today, in the usual order: a month of essentials, the full
/// employer match, high-interest debt, 3 then 6 months of essentials; then
/// the goals chosen for the path; then investing.
///
/// [contributing] is the share of pay going to the 401(k), and
/// [matchPercent] the share that earns the full match (0 = no match).
/// Null = not known yet.
List<RoadStop> roadmapOf(
  ForecastBasis basis,
  List<ForecastMonth> months,
  List<GoalStatus> goals, {
  double? contributing,
  double? matchPercent,
  bool? highInterestDebt,
}) {
  final today = basis.startBalance;
  final essentials = basis.essentials;
  final funds = [for (final g in goals) if (isEmergencyGoal(g.goal)) g];
  final chosen = [
    for (final g in goals)
      if (g.goal.onPath && !isEmergencyGoal(g.goal)) g,
  ];

  RoadStop goalStop(RoadStage stage, GoalStatus g) =>
      stopOf(g, today, stage: stage);

  // The emergency fund at [n] months, with the user's own goal for it when
  // the amounts match
  RoadStop fund(int n) {
    final amount = essentials * n;
    final own = n == 1
        ? null
        : funds
              .where((g) => (g.cumulative - amount).abs() <= essentials * 0.5)
              .firstOrNull;
    if (own != null) funds.remove(own);
    return RoadStop(
      stage: RoadStage.protect,
      name: '$n-month emergency fund',
      label: n == 1 ? '1 month' : '$n months',
      amount: amount,
      state: today >= amount ? StopState.done : StopState.ahead,
      reached: basis.reachesThisMonth(amount)
          ? basis.thisMonth
          : months.where((m) => m.balance >= amount).firstOrNull?.month,
      status: own,
    );
  }

  return [
    if (essentials > 0)
      fund(1)
    else
      const RoadStop(
        stage: RoadStage.protect,
        name: 'Emergency fund',
        label: 'Emergency fund',
        state: StopState.unknown, // No essentials to size it
      ),
    RoadStop(
      stage: RoadStage.protect,
      name: 'Full employer match',
      label: 'Employer match',
      check: RoadCheck.match,
      state: matchPercent == null
          ? StopState.unknown
          : (contributing ?? 0) >= matchPercent - 0.05 // Rounded pay stubs
          ? StopState.done
          : StopState.ahead,
    ),
    RoadStop(
      stage: RoadStage.protect,
      name: 'No high-interest debt',
      label: 'High-interest debt',
      check: RoadCheck.debt,
      state: highInterestDebt == null
          ? StopState.unknown
          : highInterestDebt
          ? StopState.ahead
          : StopState.done,
    ),
    if (essentials > 0) ...[fund(3), fund(6)],
    // Emergency goals of another size: every goal has its stop
    for (final g in funds) goalStop(RoadStage.protect, g),
    if (chosen.isEmpty)
      const RoadStop(
        stage: RoadStage.goals,
        name: 'Your goals',
        label: 'Your goals',
        state: StopState.suggested, // A place for the first one
      ),
    for (final g in chosen) goalStop(RoadStage.goals, g),
    const RoadStop(
      stage: RoadStage.build,
      name: 'Invest for the long term',
      label: 'Invest',
      state: StopState.later,
    ),
  ];
}

/// The next stop to reach: the first one known not to be done. One still to
/// confirm is next only when nothing else is. Null = all done.
int? nextStop(List<RoadStop> stops) {
  for (final state in const [StopState.ahead, StopState.unknown]) {
    final i = stops.indexWhere((s) => s.state == state);
    if (i >= 0) return i;
  }
  return null;
}

/// Where the money is heading: the forecast, the goals and the roadmap, from
/// the data and what the user saved. Projection draws it, and the Overview
/// takes the next goal from it.
class MoneyPath {
  const MoneyPath({
    required this.fromData,
    required this.basis,
    required this.ahead,
    required this.goals,
    required this.statuses,
    required this.contributing,
    required this.stops,
  });

  factory MoneyPath.of(
    FinanceSnapshot data, {
    Map<String, double> numbers = const {},
    List<PlanItem> plan = const [],
    List<Goal>? savedGoals,
    List<PlannedExpense> expenses = const [], // This month's plan
    Tracking? tracking,
  }) {
    final fromData = forecastBasis(
      data,
      months: (numbers['basedOn'] ?? 3).round(), // 1, 3 or 6 months
    );
    // This month first, as it's planned: the forecast goes on from its end.
    // Then the next one, when it has a plan
    PlannedMonth planOf(DateTime month) => PlannedMonth.of(
      data,
      month,
      expenses: expenses,
      tracking: tracking,
      numbers: numbers,
    );
    final coming = planOf(
      DateTime(data.thisMonth.year, data.thisMonth.month + 1),
    );
    final basis = fromData.withNumbers(
      numbers,
      restOfMonth: restOfMonth(data, planOf(data.thisMonth)),
      plannedKeeps: {if (coming.hasPlan) coming.month: coming.keep},
    );

    // Goals: saved, or the emergency fund to start with
    final today = data.updatedOn;
    final goals =
        savedGoals ??
        (basis.essentials > 0
            ? starterGoals(basis.essentials, today)
            : const <Goal>[]);
    final latestBy = goals.fold<DateTime>(
      today,
      (a, g) => g.by.isAfter(a) ? g.by : a,
    );
    final horizon = math.min(
      120,
      math.max(
        36, // Far enough for the roadmap
        // Two years past the last goal, to say when a late one gets there
        (latestBy.year - today.year) * 12 + latestBy.month - today.month + 24,
      ),
    );
    final ahead = forecast(basis, plan: plan, months: horizon);
    final statuses = goalStatuses(
      goals,
      basis.startBalance,
      ahead,
      basis: basis,
    );

    // The 401(k) share of the latest paycheck
    final paychecks = [for (final m in data.months.values) ...m.paychecks]
      ..sort((a, b) => a.payDate.compareTo(b.payDate));
    final latest = paychecks.lastOrNull;
    final contributing = latest == null || latest.gross <= 0
        ? null
        : latest.totalFor(PayGroup.retirement) / latest.gross * 100;

    return MoneyPath(
      fromData: fromData,
      basis: basis,
      ahead: ahead,
      goals: goals,
      statuses: statuses,
      contributing: contributing,
      stops: roadmapOf(
        basis,
        ahead,
        statuses,
        contributing: contributing,
        matchPercent: numbers['matchPercent'],
        highInterestDebt: switch (numbers['highInterestDebt']) {
          final v? => v > 0,
          null => null,
        },
      ),
    );
  }

  final ForecastBasis fromData; // Before the user's own numbers
  final ForecastBasis basis;
  final List<ForecastMonth> ahead;
  final List<Goal> goals; // In priority order
  final List<GoalStatus> statuses;
  final double? contributing; // % of pay going to the 401(k)
  final List<RoadStop> stops;

  /// The goal to reach next; null = every one is done.
  RoadStop? get next {
    final i = nextStop(stops);
    return i == null ? null : stops[i];
  }

  /// The month the next goal would be reached with [extra] more money: what
  /// was spent without a plan, to see whether it moved the date. Null = not
  /// within the forecast.
  DateTime? nextReachedWith(double extra) {
    final amount = next?.amount ?? 0;
    if (amount <= 0) return null;
    if (basis.endOfMonth + extra >= amount) return basis.thisMonth;
    return ahead.where((m) => m.balance + extra >= amount).firstOrNull?.month;
  }
}

/// What the month to plan does to the next goal.
enum GoalEffect {
  none, // No goal to reach, or it's reached before the month begins
  arrives, // The goal is reached in it
  delayed, // It would be, without everything that's planned
  closer, // It adds to it, and the goal is further on
  further, // It takes from it
}

/// The month to plan: what's free to choose, and how much of that can be used
/// without moving the next goal.
class MonthOutlook {
  const MonthOutlook({
    required this.left,
    required this.effect,
    this.amount = 0,
  });

  /// From the same forecast as Projection, so the goal has one date.
  factory MonthOutlook.of(PlannedMonth plan, MoneyPath path) {
    final now = path.basis.thisMonth;
    final basis = path.basis;
    // The month to plan can be the one that just began
    final before = plan.month == now ? basis.startBalance : basis.endOfMonth;
    final after = plan.month == now
        ? basis.endOfMonth
        : path.ahead.where((m) => m.month == plan.month).firstOrNull?.balance;
    return MonthOutlook.from(
      left: (plan.target ?? plan.total) - plan.total,
      items: plan.total - plan.everyday,
      before: before,
      after: after ?? before + plan.keep,
      goal: path.next?.amount ?? 0,
    );
  }

  /// [left] of the target, the list's [items], the money [before] and [after]
  /// the month, and the [goal] to reach (0 = none).
  factory MonthOutlook.from({
    required double left,
    required double items,
    required double before,
    required double after,
    required double goal,
  }) {
    final spare = after - goal; // Negative = short of it
    final (effect, amount) = goal <= 0 || before >= goal
        ? (GoalEffect.none, 0.0)
        : spare >= 0
        ? (GoalEffect.arrives, math.min(spare, math.max(0.0, left)))
        : spare + items >= 0
        ? (GoalEffect.delayed, -spare)
        : after > before
        ? (GoalEffect.closer, after - before)
        : (GoalEffect.further, before - after);
    return MonthOutlook(left: left, effect: effect, amount: amount);
  }

  final double left; // Of the target; negative = over it
  final GoalEffect effect;

  /// Arrives: how much of what's left can be used and it still does. Delayed:
  /// what to take off the list. Closer or further: by how much.
  final double amount;

  bool get over => left < -0.5;
  bool get hasRoom => left >= 1;

  /// The goal arrives whatever the user chooses within the target.
  bool get allFits => effect == GoalEffect.arrives && amount >= left;

  /// Something for the user to change.
  bool get warns => over || effect == GoalEffect.delayed;
}

/// Where today's money sits along [stops], in stops: 0.5 = halfway from the
/// first to the second. −1 = nothing saved yet. Only the stops that are an
/// amount count.
double roadPosition(List<RoadStop> stops, double today) {
  var from = -1; // The last amount reached
  var saved = 0.0;
  for (final (i, s) in stops.indexed) {
    if (s.amount <= 0) continue;
    if (s.state == StopState.done) {
      from = i;
      saved = s.amount;
    } else if (s.state == StopState.ahead) {
      final part = s.amount <= saved
          ? 0.0
          : ((today - saved) / (s.amount - saved)).clamp(0.0, 1.0).toDouble();
      return from + part * (i - from);
    }
  }
  return from.toDouble();
}

/// Goals as CSV: Name,Target,By (YYYY-MM),Path (on/off), in priority order.
String goalsToCsv(List<Goal> goals) {
  String cell(String s) =>
      s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  return [
    'Name,Target,By,Path',
    for (final g in goals)
      '${cell(g.name)},${g.target},${g.by.year}-${g.by.month.toString().padLeft(2, '0')},'
          '${g.onPath ? 'on' : 'off'}',
  ].join('\n');
}

List<Goal> goalsFromCsv(String text) {
  final goals = <Goal>[];
  for (final row in text.split(RegExp(r'\r?\n')).skip(1)) {
    if (row.trim().isEmpty) continue;
    // Files from before the Path column: every goal is on it
    final path = RegExp(r',\s*(on|off)\s*$').firstMatch(row);
    final line = path == null ? row : row.substring(0, path.start);
    // The name may be quoted; the last two cells are plain
    final lastComma = line.lastIndexOf(',');
    final midComma = line.lastIndexOf(',', lastComma - 1);
    if (midComma <= 0) continue;
    var name = line.substring(0, midComma).trim();
    if (name.startsWith('"') && name.endsWith('"')) {
      name = name.substring(1, name.length - 1).replaceAll('""', '"');
    }
    // Saved before the emergency fund had its standard name
    name = switch (name) {
      'Safety net: 3 months' => 'Emergency fund: 3 months',
      'Safety net: to 6 months' => 'Emergency fund: to 6 months',
      _ => name,
    };
    final target = double.tryParse(line.substring(midComma + 1, lastComma));
    final ym = line.substring(lastComma + 1).trim().split('-');
    final y = int.tryParse(ym[0]);
    final m = ym.length > 1 ? int.tryParse(ym[1]) : null;
    if (target == null || y == null || m == null) continue;
    goals.add(
      Goal(
        name: name,
        target: target,
        by: DateTime(y, m),
        onPath: path?.group(1) != 'off',
      ),
    );
  }
  return goals;
}

/// Where a month's spending is heading at its current rate: what's spent so
/// far ÷ days gone × days in the month.
double paceFor(double spent, DateTime asOf) {
  final days = DateTime(asOf.year, asOf.month + 1, 0).day;
  return asOf.day <= 0 ? spent : spent / asOf.day * days;
}
