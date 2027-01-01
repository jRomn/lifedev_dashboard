// ============================================================
// STUDY LEGEND
// [SETUP]     App-wide settings
// [STATE]     Memory and behavior (what the app remembers, how it reacts)
// [STRUCTURE] The page skeleton
// [LAYOUT]    How space is divided and arranged
// [CONTENT]   What the user actually sees
// [STYLING]   How it looks (colors, fonts, sizes)
// ============================================================
// STYLE RULE: the look comes from Material 3 and the Flutter / Google
// libraries, not from custom styling. Use Material components (Card,
// SegmentedButton, DropdownMenu, IconButton…), the theme's type scale
// (textTheme.titleMedium…, no hand-set font weights or letter spacing), and
// the theme's color roles (colorScheme.primary…). Custom drawing is only for
// what Material doesn't provide, such as charts.
// Approved additions: the Inter typeface from Google Fonts (bundled in
// assets/fonts), and flex_color_scheme (Flutter Favorite) for polished
// Material 3 component themes. Add other packages only when approved, and
// name them here.
// Exceptions you chose: the compact month dropdown (AppDropdown), and
// neutral off-white surfaces (no seed-color tint; see appColorScheme).
// ============================================================

import 'dart:async' show Timer; // Typing counts after a short pause
import 'dart:math' as math; // max(), for the asset bar's widths
import 'dart:ui' show FontFeature; // Tabular figures for amounts

// Material widgets (Material Design 3), a separate package since Flutter 3.47
import 'package:material_ui/material_ui.dart';

// Polished Material 3 component themes (approved addition, see STYLE RULE)
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:fl_chart/fl_chart.dart'; // Charts
import 'package:intl/intl.dart' show NumberFormat, DateFormat; // Formatting
import 'package:material_symbols_icons/symbols.dart'; // Material Symbols icons

import 'finance_data.dart'; // Data layer: reads your CSV files
import 'models.dart'; // Data model: accounts, paychecks, months...
import 'sample_data.dart'; // Sample data, when no files are found
import 'sheets_sync.dart'; // Google Sheets sync: downloads the tabs on ↻

// Program entry point: creates the app object and starts drawing it.
void main() {
  runApp(const LifeDevApp(loadFromDisk: true));
}

// ============================================================
// DESIGN TOKENS: values defined once and shared across the app
// ============================================================

/// The app's color scheme: teal accents from Material's standard scheme,
/// and neutral surfaces (off-white page, gray cards and lines) from
/// Material's monochrome scheme, so backgrounds have no green tint.
ColorScheme appColorScheme() {
  final accents = ColorScheme.fromSeed(seedColor: Colors.teal);
  final neutral = ColorScheme.fromSeed(
    seedColor: Colors.teal,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  );
  return accents.copyWith(
    surface: neutral.surface, // Off-white
    onSurface: neutral.onSurface,
    onSurfaceVariant: neutral.onSurfaceVariant,
    surfaceDim: neutral.surfaceDim,
    surfaceBright: neutral.surfaceBright,
    surfaceContainerLowest: neutral.surfaceContainerLowest,
    surfaceContainerLow: neutral.surfaceContainerLow,
    surfaceContainer: neutral.surfaceContainer,
    surfaceContainerHigh: neutral.surfaceContainerHigh,
    surfaceContainerHighest: neutral.surfaceContainerHighest,
    outline: neutral.outline,
    outlineVariant: neutral.outlineVariant,
    inverseSurface: neutral.inverseSurface,
    onInverseSurface: neutral.onInverseSurface,
  );
}

/// Material 3 "custom colors": meanings the color scheme has no role for.
/// Generated the Material way, as a tonal palette from a source color.
class CustomColors extends ThemeExtension<CustomColors> {
  const CustomColors({
    required this.success,
    required this.onSuccess,
    required this.warning,
  });

  final Color success; // Green: money in, a change in the right direction
  final Color onSuccess; // Text on a success color
  final Color warning; // Amber: a vital sign to watch

  /// The palettes from green and amber sources, for light or dark mode.
  factory CustomColors.generate(Brightness brightness) {
    final green = ColorScheme.fromSeed(
      seedColor: Colors.green,
      brightness: brightness,
    );
    final amber = ColorScheme.fromSeed(
      seedColor: Colors.amber,
      brightness: brightness,
    );
    return CustomColors(
      success: green.primary,
      onSuccess: green.onPrimary,
      warning: amber.primary,
    );
  }

  @override
  CustomColors copyWith({Color? success, Color? onSuccess, Color? warning}) =>
      CustomColors(
        success: success ?? this.success,
        onSuccess: onSuccess ?? this.onSuccess,
        warning: warning ?? this.warning,
      );

  @override
  CustomColors lerp(CustomColors? other, double t) {
    if (other == null) return this;
    return CustomColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

/// What each meaning looks like, taken from the theme: Material 3 color
/// roles, plus the custom success color. Read it with AppColors.of(context).
class AppColors {
  AppColors._(ColorScheme c, CustomColors custom)
    : income = custom.success,
      expense = c.tertiary, // Also "Planned" (fixed expenses)
      spent = c.tertiaryFixedDim, // Variable expenses
      savings = c.secondary, // Net cash flow, savings goal
      available = c.primary, // Left to spend
      deficit = c.error, // Deficit, over budget
      balance = c.outline, // Account balances, transfers
      good = custom.success, // A change in the right direction
      bad = c.error, // A change in the wrong direction
      watch = custom.warning, // A vital sign between good and bad
      cash = c.primary, // Also "Available now"
      plan = c.tertiary, // The plan being tracked
      hsa = c.tertiary,
      retirement = c.secondaryFixedDim,
      otherAsset = c.outlineVariant,
      categories = [
        c.primary,
        c.tertiary,
        c.secondary,
        c.primaryFixedDim,
        c.tertiaryFixedDim,
      ],
      otherCategory = c.outlineVariant,
      flowBalance = c.primary,
      flowDeduction = c.outline,
      flowSaved = c.tertiary,
      flowSpending = c.error;

  factory AppColors.of(BuildContext context) {
    final theme = Theme.of(context);
    return AppColors._(
      theme.colorScheme,
      theme.extension<CustomColors>() ??
          CustomColors.generate(theme.brightness),
    );
  }

  /// A meaning's color as a light that's on: the same hue, bright and pure.
  static Color lit(Color color) =>
      HSLColor.fromColor(color).withSaturation(0.85).withLightness(0.48).toColor();

  final Color income, expense, spent, savings, available, deficit, balance;
  final Color good, bad, watch;
  final Color cash, hsa, retirement, otherAsset; // Asset groups
  final Color plan; // The plan being tracked
  final List<Color> categories; // Expense categories, in order
  final Color otherCategory;

  /// Money flow chart: balances anchor the story; then money in, required
  /// deductions (neutral: not your choice), money saved, and spending.
  final Color flowBalance, flowDeduction, flowSaved, flowSpending;
}

/// The type scale of a dense finance screen: Material's roles a step smaller,
/// with no extra space between letters (Inter doesn't need it).
/// 26 hero · 18 headline · 15 card title · 13 text · 12 detail · 11 marks
TextTheme compactText(TextTheme t) {
  TextStyle? sized(TextStyle? style, double size) =>
      style?.copyWith(fontSize: size, letterSpacing: 0);
  return t.copyWith(
    headlineMedium: sized(t.headlineMedium, 26),
    titleLarge: sized(t.titleLarge, 18),
    titleMedium: sized(t.titleMedium, 15),
    titleSmall: sized(t.titleSmall, 13),
    bodyLarge: sized(t.bodyLarge, 13),
    bodyMedium: sized(t.bodyMedium, 13),
    bodySmall: sized(t.bodySmall, 12),
    labelLarge: sized(t.labelLarge, 13),
    labelMedium: sized(t.labelMedium, 12),
    labelSmall: sized(t.labelSmall, 11),
  );
}

/// Chart tooltips the Material way: inverse surface, small body text.
TextStyle tooltipTextStyle(BuildContext context) =>
    (Theme.of(context).textTheme.bodySmall ?? const TextStyle()).copyWith(
      color: Theme.of(context).colorScheme.onInverseSurface,
    );

/// See-through enough to follow the line behind it, and still easy to read.
Color tooltipColor(BuildContext context) =>
    Theme.of(context).colorScheme.inverseSurface.withValues(alpha: 0.82);

// ============================================================
// HELPER FUNCTIONS
// ============================================================

/// Up to two capitalized initials: "User Name" → "UN".
String initialsOf(String name) {
  final words = name.trim().split(' ').where((word) => word.isNotEmpty);
  if (words.isEmpty) return '?';
  return words.take(2).map((word) => word[0].toUpperCase()).join();
}

/// A category group's icon, the same everywhere: "Food" → a restaurant.
IconData categoryIcon(String category) => switch (category) {
  'Housing' => Icons.home_outlined,
  'Food' => Icons.restaurant_outlined,
  'Clothing' => Icons.checkroom_outlined,
  'Loans' || 'Auto loan' => Icons.account_balance_outlined,
  'Healthcare' => Icons.favorite_outline,
  'Transportation' => Icons.directions_car_outlined,
  'Utilities' => Icons.bolt_outlined,
  'Bills' => Icons.receipt_long_outlined,
  'Personal Care' || 'Personal care' => Icons.spa_outlined,
  'Shopping' => Icons.shopping_bag_outlined,
  'Travel' => Icons.flight_outlined,
  'Financial' => Icons.savings_outlined,
  'Entertainment' => Icons.theaters_outlined,
  'Education' => Icons.school_outlined,
  'Gifts & Giving' => Icons.card_giftcard_outlined,
  'Caregiving' => Icons.volunteer_activism_outlined,
  'Pets' => Icons.pets_outlined,
  _ => Icons.category_outlined,
};

/// The icon for a category inside another: a cup for "Coffee Shops". The
/// top-level one's when there's nothing closer.
IconData spendIcon(String name, String group) {
  final words = name.toLowerCase();
  const icons = {
    'coffee': Icons.coffee_outlined,
    'breakfast': Icons.breakfast_dining_outlined,
    'lunch': Icons.lunch_dining_outlined,
    'dinner': Icons.dinner_dining_outlined,
    'grocer': Icons.local_grocery_store_outlined,
    'parking': Icons.local_parking_outlined,
    'ride': Icons.local_taxi_outlined,
    'fuel': Icons.local_gas_station_outlined,
    'gas': Icons.local_gas_station_outlined,
    'household': Icons.cleaning_services_outlined,
    'interest': Icons.percent_outlined,
    'alcohol': Icons.local_bar_outlined,
    'snack': Icons.cookie_outlined,
    'hair': Icons.content_cut_outlined,
    'repair': Icons.build_outlined,
    'transit': Icons.directions_transit_outlined,
    'principal': Icons.account_balance_outlined,
  };
  for (final e in icons.entries) {
    if (words.contains(e.key)) return e.value;
  }
  return categoryIcon(group);
}

/// A dollar amount with cents: 12000 → "$12,000.00".
String formatDollars(double amount) {
  return NumberFormat.simpleCurrency(
    locale: 'en_US',
    decimalDigits: 2,
  ).format(amount);
}

/// The part of a month up to a day: "Nov 1–10". All of it is just "Nov".
String formatDays(DateTime month, {int? through}) {
  final last = DateTime(month.year, month.month + 1, 0).day;
  return '${DateFormat('MMM').format(month)}'
      '${through == null || through >= last
          ? ''
          : through == 1
          ? ' 1'
          : ' 1–$through'}';
}

/// A balance with its sign: "−$608.84", and a plain "$0.00" for nothing.
String formatBalance(double amount) =>
    '${amount <= -0.005 ? '−' : ''}${formatDollars(amount.abs())}';

/// Whole dollars, for labels: 1085.99 → "$1,086".
String formatWholeDollars(double amount) => NumberFormat.simpleCurrency(
  locale: 'en_US',
  decimalDigits: 0,
).format(amount);

/// A short dollar amount: 11300 → "$11.3k", 925 → "$925".
String formatShortDollars(double amount) {
  final v = amount.abs();
  return v >= 1000 ? '\$${(v / 1000).toStringAsFixed(1)}k' : '\$${v.round()}';
}

/// A dollar change with a sign: 929.8 → "+$929.80", -750 → "-$750.00".
String formatSignedDollars(double amount) {
  return '${amount >= 0 ? '+' : '-'}${formatDollars(amount.abs())}';
}

/// Percent change from a previous value: (8000, 7611) → 5.11.
/// Returns null when there's no previous amount to compare with.
double? percentChange(double current, double previous) {
  if (previous == 0) return null;
  return (current - previous) / previous * 100;
}

/// A percent change with a sign: 5.11 → "+5.1%", -22.74 → "-22.7%".
String formatChange(double change) {
  final sign = change >= 0 ? '+' : '';
  return '$sign${change.toStringAsFixed(1)}%';
}

/// A percentage: 22.53 → "22.5%".
String formatPercent(double value) => '${value.toStringAsFixed(1)}%';

/// A change in percentage points: 2.14 → "+2.1 pts".
String formatPoints(double points) {
  final sign = points >= 0 ? '+' : '';
  return '$sign${points.toStringAsFixed(1)} pts';
}

/// Month name, adding the year only when it isn't the current year:
/// "November" (this year), "December 2025" (another year).
String formatMonthLabel(DateTime month, {DateTime? now}) {
  final today = now ?? DateTime.now();
  return month.year == today.year
      ? DateFormat('MMMM').format(month)
      : DateFormat('MMMM yyyy').format(month);
}

// ============================================================
// APP AND FRAME
// ============================================================

/// The root of the app: app-wide setup and theme.
class LifeDevApp extends StatelessWidget {
  const LifeDevApp({super.key, this.loadFromDisk = false});

  /// true = read your CSV files; false = sample data (used by the tests).
  final bool loadFromDisk;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LifeDev Dashboard', // [SETUP] Name shown in the Windows title bar
      debugShowCheckedModeBanner: false, // [SETUP] Hide the "DEBUG" ribbon
      // [STYLING] FlexColorScheme builds the Material 3 theme: our color
      // scheme (teal accents, neutral off-white surfaces), plus its polished
      // component themes (buttons, chips, menus, cards, tooltips…).
      theme: FlexThemeData.light(
        colorScheme: appColorScheme(),
        useMaterial3: true,
        fontFamily: 'Inter', // Google Font, bundled (see pubspec)
        subThemesData: const FlexSubThemesData(
          defaultRadius: 12, // Softer corners on every component
          interactionEffects: true, // Hover and press tints from the theme
          tintedDisabledControls: true,
          alignedDropdown: true,
        ),
        visualDensity: FlexColorScheme.comfortablePlatformDensity,
        extensions: [CustomColors.generate(Brightness.light)],
      ),
      home: HomeShell(loadFromDisk: loadFromDisk), // The app frame
    );
  }
}

/// The app frame. A StatefulWidget comes in two parts:
/// this class only creates its State (below), where the work happens.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.loadFromDisk = false});

  final bool loadFromDisk;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

/// The frame's memory and layout.
class _HomeShellState extends State<HomeShell> {
  int _selectedIndex =
      0; // [STATE] 0 = Dashboard, 1 = Cash Flow, 2 = Projection
  bool _sidebarOpen = false; // [STATE] The sidebar starts hidden
  DateTime? _planMonth; // [STATE] Cash Flow opens on this month's plan
  String? _goalToShow; // [STATE] Projection opens on this roadmap stop
  final String _userName = 'User Name'; // [STATE] Shown in the profile
  final String _userEmail = 'user.name@example.com'; // [STATE]
  FinanceSnapshot?
  _data; // [STATE] Everything the screens show; null while loading

  // Plans entered on the Projection screen: plans.csv in the data folder,
  // or kept in memory with sample data
  late final PlanStore _plans = widget.loadFromDisk
      ? FilePlanStore.inDataFolder()
      : MemoryPlanStore();

  @override
  void initState() {
    super.initState();
    if (widget.loadFromDisk) {
      _reload(); // Read the CSV files
    } else {
      _data = sampleSnapshot();
    }
  }

  /// Syncs from Google Sheets (when set up), then reads the CSV files again.
  /// Falls back to sample data if there are none.
  Future<void> _reload() async {
    final folder = defaultDataFolder();
    FinanceSnapshot? loaded;
    String? error;
    try {
      final sync = await syncFromGoogleSheets(folder);
      loaded = await loadFinanceData(
        folder,
        today: DateTime.now(),
        notices: [if (sync != null && !sync.ok) sync.message],
        syncStatus: sync == null
            ? null
            : sync.ok
            ? sync.message
            : 'Not synced',
      );
    } catch (e) {
      error = 'Could not read the data files: $e';
    }
    if (!mounted) return; // The app closed while reading
    setState(() {
      _data =
          loaded ??
          sampleSnapshot(
            notice:
                error ?? 'Showing sample data: no CSV files found in $folder',
          );
    });
  }

  /// Goes to a screen: Cash Flow on a month's plan with [plan], and
  /// Projection on a stop of the roadmap with [goal].
  void _open(int index, {DateTime? plan, String? goal}) => setState(() {
    _selectedIndex = index; // [STATE]
    _planMonth = plan;
    _goalToShow = goal;
  });

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      // Still reading the files
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final screens = [
      DashboardScreen(
        data: data,
        onReload: _reload,
        plans: _plans,
        onMonth: () => _open(1),
        onPlan: (month) => _open(1, plan: month),
        onGoal: (name) => _open(2, goal: name),
      ),
      CashFlowScreen(
        data: data,
        onReload: _reload,
        plans: _plans,
        planMonth: _planMonth,
        onOpenTarget: () => _open(2), // It's set in Projection's tracking
      ),
      ProjectionScreen(
        data: data,
        onReload: _reload,
        plans: _plans,
        goal: _goalToShow,
      ),
    ];

    return Scaffold(
      // [STYLING] A slightly tinted page, so the white cards stand out
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      // [STRUCTURE] The page skeleton
      body: Row(
        // [LAYOUT] Splits the window: sidebar (with its own edge) | main area
        children: [
          Sidebar(
            selectedIndex: _selectedIndex,
            open: _sidebarOpen,
            userName: _userName,
            userEmail: _userEmail,
            // [STATE] What to do when the sidebar reports a click:
            onToggleSidebar: () => setState(() => _sidebarOpen = !_sidebarOpen),
            onItemSelected: _open,
          ),
          Expanded(child: screens[_selectedIndex]), // [LAYOUT] Main area
        ],
      ),
    );
  }
}

/// The left sidebar. Closed: only the sidebar icon. Open: brand, menu items,
/// and user profile.
class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.open,
    required this.userName,
    required this.userEmail,
    required this.onToggleSidebar,
    required this.onItemSelected,
  });

  static const closedWidth = 64.0; // [LAYOUT] Just wide enough for the icon
  static const openWidth = 240.0; // [LAYOUT] Full sidebar

  final int selectedIndex; // Which menu item is highlighted
  final bool open; // Whether the sidebar is open
  final String userName; // Name shown in the profile
  final String userEmail; // Email shown in the profile
  final VoidCallback onToggleSidebar; // Runs when the sidebar icon is clicked
  final ValueChanged<int> onItemSelected; // Runs when a menu item is clicked

  // The menu: icon, label, screen index
  static const _items = [
    (Icons.home_outlined, 'Overview'),
    (Icons.waterfall_chart, 'Cash Flow'),
    (Icons.trending_up, 'Projection'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    return AnimatedContainer(
      // [STYLING] Animates any change in width
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      width: open ? openWidth : closedWidth,
      clipBehavior: Clip.hardEdge, // [LAYOUT] Hides content outside the width
      // [STYLING] A light sidebar with a hairline edge, like fintech web apps
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border(right: BorderSide(color: colors.outlineVariant)),
      ),
      child: open ? _openContent(context) : _rail(context),
    );
  }

  /// The panel icon that opens and closes the sidebar.
  Widget _sidebarButton(BuildContext context) {
    return IconButton(
      icon: Icon(
        // [STYLING] The icon shows what clicking will do
        open
            ? Symbols.left_panel_close_rounded
            : Symbols.left_panel_open_rounded,
      ),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      iconSize: 20,
      tooltip: open ? 'Close sidebar' : 'Open sidebar',
      onPressed: onToggleSidebar, // [STATE] Report the click to HomeShell
    );
  }

  /// One menu item. Selected: a soft brand-tinted pill, icon and label in
  /// the brand color, bolder. Others: quiet, with a light hover. On the
  /// rail ([label] false) only the icon shows, with a tooltip.
  Widget _item(BuildContext context, int index, {bool label = true}) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final (icon, name) = _items[index];
    final selected = selectedIndex == index;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    final item = Material(
      color: selected
          ? colors.primary.withValues(alpha: 0.10) // [STYLING] The pill
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onItemSelected(index),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: label ? 12 : 0,
            vertical: 10,
          ),
          child: Row(
            mainAxisAlignment: label
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              if (label) ...[
                const SizedBox(width: 12),
                Text(
                  name,
                  style: textTheme.bodyMedium?.copyWith(
                    color: selected ? colors.primary : colors.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: label
          ? item
          : Tooltip(message: name, preferBelow: false, child: item),
    );
  }

  /// Closed: an icon rail — the panel icon, the menu icons, the avatar.
  Widget _rail(BuildContext context) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        children: [
          _sidebarButton(context),
          const SizedBox(height: 12),
          for (var i = 0; i < _items.length; i++) _item(context, i, label: false),
          const Spacer(),
          Tooltip(
            message: userName,
            child: CircleAvatar(
              radius: 16,
              backgroundColor: colors.primary.withValues(alpha: 0.12),
              foregroundColor: colors.primary,
              child: Text(initialsOf(userName), style: const TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Open: brand, the menu, and the profile at the bottom.
  Widget _openContent(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return OverflowBox(
      // [LAYOUT] Lays out at full width while the sidebar slides
      alignment: Alignment.topLeft,
      minWidth: openWidth,
      maxWidth: openWidth,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // BRAND + SIDEBAR ICON
            Row(
              children: [
                Expanded(
                  child: Text(
                    'ROMN',
                    style: textTheme.titleLarge?.copyWith(
                      fontFamily: 'Michroma',
                      letterSpacing: 4,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                _sidebarButton(context),
              ],
            ),
            const SizedBox(height: 20),

            // THE MENU
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 6),
              child: Text('Menu', style: muted),
            ),
            for (var i = 0; i < _items.length; i++) _item(context, i),

            const Spacer(), // [LAYOUT] Pushes the profile to the bottom
            Divider(color: colors.outlineVariant),
            const SizedBox(height: 4),

            // THE PROFILE, compact
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: colors.primary.withValues(alpha: 0.12),
                  foregroundColor: colors.primary,
                  child: Text(
                    initialsOf(userName),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(userEmail, style: muted, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Icon(Icons.unfold_more, size: 18, color: colors.onSurfaceVariant),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// SCREENS
// ============================================================

/// Under the headline: how far the next goal is, and what [month] does for it.
/// "$1,950 to go. January brings you $1,290 closer".
String storyLine({
  required String month,
  required double adds, // What the month still adds to today's money
  required double today, // Accessible today
  required RoadStop next,
}) {
  final toGo = next.amount - today;
  final line = '${formatWholeDollars(toGo)} to go';
  if (adds >= toGo) return '$line. $month gets you there';
  if (adds >= 1) {
    return '$line. $month brings you ${formatWholeDollars(adds)} closer';
  }
  if (adds <= -1) {
    return '$line. $month takes ${formatWholeDollars(-adds)} from your savings';
  }
  return line;
}

const _fundName = '-month emergency fund'; // "3-month emergency fund"

/// Months of essentials with one decimal, rounded down: 2.95 is "2.9", so it
/// never reads as reached before it is.
String formatMonthsCovered(double months) =>
    ((months * 10 + 1e-6).floor() / 10).toStringAsFixed(1);

/// What the user saved, read once for the whole Overview.
typedef SavedPlans = ({
  List<PlannedExpense> expenses,
  Map<String, double> numbers,
  Tracking? tracking,
  List<Goal>? goals,
  List<Plan> plans,
});

/// The top of the Overview: this month → next month → the next goal. Each
/// has one number, what's behind it, and one way in. Next month is the one
/// to act on, so it's the only one that stands out. The columns are the ones
/// of the money split below (Accessible, Locked, Owed).
class StoryStrip extends StatelessWidget {
  const StoryStrip({
    super.key,
    required this.data,
    required this.saved,
    required this.path,
    required this.onMonth,
    required this.onPlan,
    required this.onGoal,
  });

  final FinanceSnapshot data;
  final SavedPlans? saved; // Null while it's being read
  final MoneyPath path; // The forecast and the next goal
  final VoidCallback onMonth; // Cash Flow, this month
  final ValueChanged<DateTime> onPlan; // Cash Flow, a month's plan
  final ValueChanged<String?> onGoal; // Projection, at this stop

  @override
  Widget build(BuildContext context) {
    final saved = this.saved;
    if (saved == null) return const AppCard(child: SizedBox(height: 200));

    final today = data.updatedOn;
    final thisMonth = DateTime(today.year, today.month);
    final nextMonth = data.monthToPlan;
    PlannedMonth plan(DateTime month) => PlannedMonth.of(
      data,
      month,
      expenses: saved.expenses,
      tracking: saved.tracking,
      numbers: saved.numbers,
    );
    // The month that just ended, until the user closes it: it comes first
    final lastMonth = DateTime(today.year, today.month - 1);
    final ended = data.months.containsKey(lastMonth) ? plan(lastMonth) : null;
    final toClose =
        ended != null &&
            ended.hasPlan &&
            !isMonthClosed(saved.numbers, lastMonth)
        ? ended
        : null;
    final coming = plan(nextMonth);
    // With nothing entered this month yet, last month is still the news
    final now = toClose != null
        ? _over(context, toClose, close: true)
        : ended != null && !data.months.containsKey(thisMonth)
        ? _over(context, ended, close: false)
        : _now(
            context,
            data.months.containsKey(thisMonth) ? plan(thisMonth) : null,
            thisMonth,
          );
    // One step stands out: the one to act on
    final next = _coming(context, coming, highlighted: toClose == null);
    // What gets the user closer to the goal: the month under way or, on its
    // last day, the next one
    final ahead =
        data.months.containsKey(thisMonth) && daysLeftIn(data.day) > 0
        ? (month: thisMonth, adds: restOfMonth(data, plan(thisMonth)))
        : (month: nextMonth, adds: coming.keep);
    final goal = _goal(context, ahead);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _headline(context, ahead),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth < 720
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final step in [now, next, goal])
                        IntrinsicHeight(child: step),
                    ],
                  )
                : Stack(
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          // [LAYOUT] Same height, so the actions line up
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: now),
                            const SizedBox(width: _storyGap),
                            Expanded(child: next),
                            const SizedBox(width: _storyGap),
                            Expanded(child: goal),
                          ],
                        ),
                      ),
                      // The arrows, over the edges of the tint
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: Row(
                            children: [
                              Spacer(),
                              _StoryArrow(),
                              Spacer(),
                              _StoryArrow(),
                              Spacer(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          NeedsAttention(
            data: data,
            cuts: data.months.containsKey(thisMonth)
                ? cutsAtRisk(plan(thisMonth), today)
                : const [],
            onPlan: () => onPlan(thisMonth),
          ),
        ],
      ),
    );
  }

  /// WHERE THE USER IS HEADING: the next goal as the badge it has in
  /// Projection, then how far it is.
  Widget _headline(
    BuildContext context,
    ({DateTime month, double adds}) ahead,
  ) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final style = textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600);
    final next = path.next;
    if (next == null) {
      return Text('Every goal on your path is reached', style: style);
    }
    final amount = next.amount > 0; // Otherwise it's one to confirm
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              !amount
                  ? 'Your next step is'
                  : next.stage == RoadStage.goals
                  ? "You're heading to"
                  : "You're heading to your",
              style: style,
            ),
            MilestoneBadge(
              next.name,
              icon: milestoneIcon(next),
              style: style?.copyWith(color: colors.primary),
              onTap: () => onGoal(next.name),
            ),
          ],
        ),
        if (amount) ...[
          const SizedBox(height: 4),
          Text(
            storyLine(
              month: DateFormat('MMMM').format(ahead.month),
              adds: ahead.adds,
              today: path.basis.startBalance,
              next: next,
            ),
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  /// This month: what was kept, or what's left of its target.
  Widget _now(BuildContext context, PlannedMonth? plan, DateTime month) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final label = '${DateFormat('MMMM').format(month)} so far';
    if (plan == null) {
      return _StoryStep(
        icon: Icons.waterfall_chart,
        label: label,
        words: 'No entries yet',
        action: 'See where it goes',
        onTap: onMonth,
      );
    }
    final flow = CashFlowSummary.of(plan.detail);
    final target = plan.target;
    if (target == null || target <= 0) {
      final kept = flow.net >= 0;
      return _StoryStep(
        icon: Icons.waterfall_chart,
        label: label,
        number: formatWholeDollars(flow.net.abs()),
        words: kept ? 'kept' : 'more went out',
        color: kept ? palette.good : palette.bad,
        parts: [
          if (flow.moneyIn > 0)
            (
              flow.moneyOut / flow.moneyIn,
              kept ? palette.flowDeduction : palette.bad,
            ),
        ],
        notes: [
          '${formatWholeDollars(flow.moneyIn)} in · '
              '${formatWholeDollars(flow.moneyOut)} out',
        ],
        action: 'See where it went',
        onTap: onMonth,
      );
    }
    final left = target - plan.total;
    final spent = plan.detail.discretionarySpendTotal;
    return _StoryStep(
      icon: Icons.waterfall_chart,
      label: label,
      number: formatWholeDollars(left.abs()),
      words: left >= 0 ? 'free to choose' : 'over your target',
      color: left >= 0 ? null : palette.bad,
      parts: [
        (spent / target, left >= 0 ? colors.primary : palette.bad),
        // Planned, not paid yet
        (
          (plan.total - spent) / target,
          colors.primary.withValues(alpha: 0.35),
        ),
      ],
      notes: [
        '${formatWholeDollars(spent)} spent of ${formatWholeDollars(target)}',
        flow.net >= 0
            ? '${formatWholeDollars(flow.net)} kept so far'
            : '${formatWholeDollars(-flow.net)} more went out so far',
      ],
      action: 'See where it went',
      onTap: onMonth,
    );
  }

  /// The month that ended: what it left, and the way to [close] it.
  Widget _over(
    BuildContext context,
    PlannedMonth plan, {
    required bool close,
  }) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final name = DateFormat('MMMM').format(plan.month);
    final kept = plan.keep >= 0;
    final target = plan.target ?? 0;
    final spent = plan.detail.discretionarySpendTotal;
    final pending = MonthClosing.of(plan).pending.length;
    return _StoryStep(
      icon: Icons.event_available_outlined,
      label: '$name is over',
      number: formatWholeDollars(plan.keep.abs()),
      words: kept ? 'kept' : 'more went out',
      color: kept ? palette.good : palette.bad,
      parts: [
        if (target > 0)
          (spent / target, spent <= target ? colors.primary : palette.bad),
      ],
      notes: [
        target > 0
            ? '${formatWholeDollars(spent)} spent of '
                  '${formatWholeDollars(target)}'
            : '${formatWholeDollars(spent)} spent',
        if (close && pending > 0)
          pending == 1 ? "1 item didn't happen" : "$pending items didn't happen",
      ],
      action: close ? 'Close $name' : 'See where it went',
      highlighted: close,
      first: true,
      onTap: close ? () => onPlan(plan.month) : onMonth,
    );
  }

  /// Next month: what's free to choose, and the tool to plan it.
  Widget _coming(
    BuildContext context,
    PlannedMonth plan, {
    required bool highlighted,
  }) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final name = DateFormat('MMMM').format(plan.month);
    final target = plan.target;
    final keeps = plan.keep >= 0;
    final items = switch (plan.items) {
      0 => 'nothing planned yet',
      1 => '1 item planned',
      final n => '$n items planned',
    };
    if (target == null || target <= 0) {
      return _StoryStep(
        icon: Icons.edit_calendar_outlined,
        label: name,
        number: formatWholeDollars(plan.keep.abs()),
        words: keeps ? "you'd keep" : "you'd take from savings",
        color: keeps ? null : palette.bad,
        notes: [
          '${items[0].toUpperCase()}${items.substring(1)}',
          "Set a target to see what's free to choose",
        ],
        action: 'Plan $name',
        highlighted: highlighted,
        onTap: () => onPlan(plan.month),
      );
    }
    final left = target - plan.total;
    return _StoryStep(
      icon: Icons.edit_calendar_outlined,
      label: name,
      number: formatWholeDollars(left.abs()),
      words: left >= 0 ? 'free to choose' : 'over your target',
      color: left >= 0 ? null : palette.bad,
      parts: [
        (plan.everyday / target, palette.flowDeduction),
        (
          (plan.total - plan.everyday) / target,
          left >= 0 ? colors.primary : palette.bad,
        ),
      ],
      notes: [
        'of ${formatWholeDollars(target)} · $items',
        keeps
            ? "You'd keep ${formatWholeDollars(plan.keep)}"
            : "You'd take ${formatWholeDollars(-plan.keep)} from savings",
      ],
      action: 'Plan $name',
      highlighted: highlighted,
      onTap: () => onPlan(plan.month),
    );
  }

  /// The next goal on the path, and what next month adds to it.
  Widget _goal(
    BuildContext context,
    ({DateTime month, double adds}) ahead,
  ) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final next = path.next;
    if (next == null || next.amount <= 0) {
      return _StoryStep(
        icon: Icons.flag_outlined,
        label: 'Next goal',
        words: next?.name ?? 'All reached',
        notes: [
          if (next != null)
            next.state == StopState.unknown
                ? 'To confirm on your path'
                : 'Not there yet',
        ],
        action: next == null ? 'Choose your next goal' : 'See your path',
        onTap: () => onGoal(next?.name),
      );
    }
    final today = path.basis.startBalance;
    final after = today + ahead.adds;
    final essentials = path.basis.essentials;
    final inMonths = next.name.endsWith(_fundName);
    final month = DateFormat('MMMM').format(ahead.month);
    String at(double amount) => inMonths
        ? formatMonthsCovered(math.max(0.0, amount) / essentials)
        : formatWholeDollars(amount);
    return _StoryStep(
      icon: Icons.flag_outlined,
      label: 'Next goal · ${inMonths ? 'Emergency fund' : next.name}',
      number: at(today),
      words: inMonths
          ? 'of ${(next.amount / essentials).round()} months'
          : 'of ${at(next.amount)}',
      parts: [
        (math.min(today, after) / next.amount, colors.primary),
        if (after > today)
          (ahead.adds / next.amount, colors.primary.withValues(alpha: 0.35)),
      ],
      notes: [
        after >= next.amount ? 'Reached with $month' : '${at(after)} after $month',
      ],
      action: 'See your path',
      onTap: () => onGoal(next.name),
    );
  }
}

/// The bottom of the header: what the user should look at today, worst first,
/// or that there's nothing. A cut that's slipping, a balance the entries
/// don't explain, or entries that stopped.
class NeedsAttention extends StatelessWidget {
  const NeedsAttention({
    super.key,
    required this.data,
    required this.cuts,
    required this.onPlan,
  });

  final FinanceSnapshot data;
  final List<CutAtRisk> cuts;
  final VoidCallback onPlan; // This month's Planned spending

  static const _quietDays = 7; // No entries for longer than this: say so

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final today = data.day;
    final left = daysLeftIn(today);
    final toGo = switch (left) {
      0 => 'last day of the month',
      1 => '1 day to go',
      _ => '$left days to go',
    };
    String day(DateTime d) => DateFormat('MMM d').format(d);

    final last = data.lastEntry;
    final items = <({Color color, String what, String why, bool plan})>[
      for (final c in cuts)
        (
          color: c.over ? palette.bad : palette.watch,
          what:
              '${c.name}: ${formatWholeDollars(c.spent)} of '
              '${formatWholeDollars(c.limit)}',
          why: c.over
              ? '${formatWholeDollars(c.spent - c.limit)} over, $toGo'
              : '$toGo. At this pace, ${formatWholeDollars(c.pace)}',
          plan: true,
        ),
      for (final g in data.gaps)
        (
          color: palette.watch,
          what:
              '${g.account} ${g.isLiability ? 'owes' : 'has'} '
              '${formatDollars(g.amount.abs())} '
              '${g.amount > 0 ? 'more' : 'less'} than your entries say',
          why: 'Look between ${day(g.from)} and ${day(g.to)}',
          plan: false,
        ),
      if (last != null && today.difference(last).inDays > _quietDays)
        (
          color: palette.watch,
          what: 'No entries since ${day(last)}',
          why: 'These numbers stop there',
          plan: false,
        ),
    ];

    Widget line({
      required IconData icon,
      required Color color,
      required String what,
      String? why,
      VoidCallback? onTap,
    }) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: what,
                      style: why == null
                          ? textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            )
                          : textTheme.titleSmall,
                    ),
                    if (why != null)
                      TextSpan(
                        text: '   $why',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.primary,
              ),
          ],
        ),
      ),
    );

    if (items.isEmpty) {
      return line(
        icon: Icons.check_circle_outline_rounded,
        color: palette.good,
        what: 'Nothing needs your attention',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Text('Needs attention', style: textTheme.titleMedium),
        for (final item in items)
          line(
            icon: Icons.error_outline_rounded,
            color: item.color,
            what: item.what,
            why: item.why,
            onTap: item.plan ? onPlan : null,
          ),
      ],
    );
  }
}

const _storyGap = 33.0; // [LAYOUT] As wide as the money split's dividers

/// From one step to the next: a small arrow between the columns.
class _StoryArrow extends StatelessWidget {
  const _StoryArrow();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    return SizedBox(
      width: _storyGap,
      child: Center(
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            shape: BoxShape.circle,
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: colors.primary,
          ),
        ),
      ),
    );
  }
}

/// One step of the story: what it is, one number, a slim bar, what's behind
/// the number, and the one way in. [highlighted] is the step to act on.
class _StoryStep extends StatelessWidget {
  const _StoryStep({
    required this.icon,
    required this.label,
    required this.words,
    required this.action,
    required this.onTap,
    this.number,
    this.color,
    this.parts = const [],
    this.notes = const [],
    this.highlighted = false,
    this.first = false,
  });

  final IconData icon; // Of the screen it leads to
  final String label; // "December so far"
  final String? number; // "$275", large
  final String words; // "kept", beside it
  final Color? color; // Of the number, when it has a meaning
  final List<(double share, Color color)> parts; // Of the bar, 0–1
  final List<String> notes; // A line each
  final String action;
  final bool highlighted;
  final bool first; // On the card's left edge: its tint stops short of it
  final VoidCallback onTap;

  // [LAYOUT] The tint goes past the column, so its text stays lined up. It
  // stops at the arrow's middle
  static const _bleed = 16.0;
  static const _actionHeight = 36.0;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(
      color: highlighted ? colors.onSecondaryContainer : colors.onSurfaceVariant,
    );

    // The bar's parts, in thousandths, never past the end
    var room = 1000;
    final slices = <(int, Color)>[];
    for (final (share, color) in parts) {
      final flex = math.min(room, math.max(0, (share * 1000).round()));
      if (flex > 0) slices.add((flex, color));
      room -= flex;
    }

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: muted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                if (number case final number?)
                  TextSpan(
                    text: '$number ',
                    style: textTheme.headlineMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                TextSpan(
                  text: words,
                  style: number == null
                      ? textTheme.titleLarge
                      : textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w400,
                        ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          if (slices.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: ColoredBox(
                  color: highlighted
                      ? colors.surfaceContainerLowest
                      : colors.surfaceContainerHighest,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (flex, color) in slices)
                        Expanded(flex: flex, child: ColoredBox(color: color)),
                      if (room > 0) Spacer(flex: room),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final note in notes) Text(note, style: muted),
          const SizedBox(height: 10),
          // [LAYOUT] At the bottom, so the three actions line up
          Expanded(
            child: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                height: _actionHeight,
                child: highlighted
                    ? FilledButton(onPressed: onTap, child: Text(action))
                    : TextButton.icon(
                        onPressed: onTap,
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                        label: Text(action),
                        style: TextButton.styleFrom(
                          // [LAYOUT] Starts where the text above does
                          padding: const EdgeInsets.only(right: 8),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
    if (!highlighted) return content;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: first ? -_bleed / 2 : -_bleed,
          right: -_bleed,
          top: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              // [STYLING] The tint that makes the eye stop here
              color: colors.secondaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        content,
      ],
    );
  }
}

/// The main Dashboard, from overview to detail:
/// the story → where I stand → how I'm trending → this month.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.data,
    required this.onReload,
    required this.plans,
    required this.onMonth,
    required this.onPlan,
    required this.onGoal,
  });

  final PlanStore plans; // What the user saved, for the story
  final VoidCallback onMonth; // Opens Cash Flow
  final ValueChanged<DateTime> onPlan; // Opens a month's Planned spending
  final ValueChanged<String?> onGoal; // Opens Projection at a stop

  final FinanceSnapshot data; // Everything to display
  final VoidCallback onReload; // Reads the CSV files again

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  SavedPlans? _saved; // [STATE] What the user saved; null while reading

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = widget.plans;
    final saved = (
      expenses: await store.loadExpenses(),
      numbers: await store.loadNumbers(),
      tracking: await store.loadTracking(),
      goals: await store.loadGoals(),
      plans: await store.load(),
    );
    if (mounted) setState(() => _saved = saved); // [STATE]
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final saved = _saved;
    // The forecast and the roadmap, as Projection sees them
    final path = MoneyPath.of(
      data,
      numbers: saved?.numbers ?? const {},
      savedGoals: saved?.goals,
      expenses: saved?.expenses ?? const [],
      tracking: saved?.tracking,
      plan: [
        for (final p in saved?.plans ?? const <Plan>[])
          if (p.on) ...p.items,
      ],
    );
    final signs = vitalSigns(
      data,
      essentials: path.basis.essentials > 0 ? path.basis.essentials : null,
    );

    final theme = Theme.of(context); // [STYLING]
    return Theme(
      data: theme.copyWith(textTheme: compactText(theme.textTheme)),
      child: SingleChildScrollView(
        // [LAYOUT] Scrolls if the window is too short
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(title: 'Overview', data: data, onReload: widget.onReload),
            const SizedBox(height: 16),

            // THE STORY: this month → next month's plan → the next goal
            StoryStrip(
              data: data,
              saved: saved,
              path: path,
              onMonth: widget.onMonth,
              onPlan: widget.onPlan,
              onGoal: widget.onGoal,
            ),
            const SizedBox(height: 32),

            // SECTION 1: Where I stand
            const SectionHeader('Where I stand'),
            // AM I OKAY? A small health badge, from the vital signs
            Align(
              alignment: Alignment.centerLeft,
              child: HealthBadge(status: healthStatus(signs)),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: NetWorthSummary(
                accounts: data.accounts,
                history: data.netWorthHistory,
                historyDates: data.netWorthHistoryDates,
                trend: data.trend,
                dailyTrend: data.dailyTrend,
                asOf: data.updatedOn,
              ),
            ),
            const SizedBox(height: 16),
            AppCard(child: VitalSignsCard(signs: signs)),
            const SizedBox(height: 32),

            // SECTION 2: How I'm trending
            const SectionHeader("How I'm trending"),
            AppCard(
              child: CashFlowCard(months: data.monthlyTotals, days: data.days),
            ),
            const SizedBox(height: 32),

            // SECTION 3: This month
            const SectionHeader('This month'),
            ThisMonthSection(months: data.months, updatedOn: data.updatedOn),
          ],
        ),
      ),
    );
  }
}

/// Where the money came from, where it went, and what's left:
/// a waterfall chart and the statement table for one month.
class CashFlowScreen extends StatefulWidget {
  const CashFlowScreen({
    super.key,
    required this.data,
    required this.onReload,
    required this.plans,
    required this.onOpenTarget,
    this.planMonth,
  });

  final DateTime? planMonth; // Opens on this month's Planned spending
  final PlanStore plans; // Where planned expenses and the target are kept
  final VoidCallback onOpenTarget; // Goes to where the target is set

  final FinanceSnapshot data; // Everything to display
  final VoidCallback onReload; // Reads the CSV files again

  @override
  State<CashFlowScreen> createState() => _CashFlowScreenState();
}

class _CashFlowScreenState extends State<CashFlowScreen> {
  DateTime? _month; // [STATE] Selected month (null until there's data)
  List<PlannedExpense> _expenses = const []; // [STATE] Every month's
  Tracking? _tracking; // [STATE] The tracked plan, for its target
  // [STATE] The estimate's months, and the last month closed
  Map<String, double> _numbers = const {};
  final _planCard = GlobalKey(); // Planned spending, to scroll to it
  final _reference = GlobalKey(); // Last month's changes, above it
  String? _toPlan; // The category to plan, only while the plan opens
  DateTime? _opened; // The month whose plan was asked for: it shows, even empty

  DateTime get _thisMonth => widget.data.thisMonth;

  /// Opens a month, down to its Planned spending. With a [category], ready
  /// to plan it.
  void _plan(DateTime month, {String? category}) {
    setState(() {
      _month = month;
      _opened = month;
      _toPlan = category;
    }); // [STATE]
    _showPlan();
  }

  /// Changes what's remembered about the months, and saves it.
  Future<void> _remember(
    Map<String, double> Function(Map<String, double>) change,
  ) async {
    setState(() => _numbers = change(_numbers)); // [STATE]
    // The file also holds Projection's numbers: keep them
    await widget.plans.saveNumbers(change(await widget.plans.loadNumbers()));
  }

  /// Closes [month] and goes on to plan the one after it.
  void _close(DateTime month) {
    _remember((numbers) => withMonthClosed(numbers, month));
    _plan(DateTime(month.year, month.month + 1));
  }

  /// Scrolls to Planned spending, once it's drawn.
  void _showPlan() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final ready = _toPlan != null;
    if (ready) setState(() => _toPlan = null); // The card has it by now
    // Planning starts at the reference; its category is ready below it
    final card =
        (ready ? null : _reference.currentContext) ?? _planCard.currentContext;
    if (card == null) return;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Scrollable.ensureVisible(
      card,
      // [LAYOUT] Near the top, with some air. With a category to plan, near
      // the bottom, where its form is
      alignment: ready ? 0.9 : 0.1,
      duration: Duration(milliseconds: reduce ? 0 : 450),
      curve: Curves.easeOutCubic,
    );
  });

  @override
  void initState() {
    super.initState();
    _month = widget.planMonth;
    _load();
  }

  /// Reads what the user saved, then goes to the plan when asked for it: a
  /// month that ended only shows it once the plan is read.
  Future<void> _load() async {
    final expenses = await widget.plans.loadExpenses();
    final numbers = await widget.plans.loadNumbers();
    final tracking = await widget.plans.loadTracking();
    if (!mounted) return;
    setState(() {
      _expenses = expenses;
      _numbers = numbers;
      _tracking = tracking;
    }); // [STATE]
    if (widget.planMonth != null) _showPlan();
  }

  /// Changes the months the everyday estimate covers. The user's own amount
  /// for [month], if any, gives way to the estimate.
  void _setBasedOn(int months, DateTime month) {
    if (_expenses.any((e) => e.isEveryday && e.month == month)) {
      _update([
        for (final e in _expenses)
          if (!e.isEveryday || e.month != month) e,
      ]);
    }
    _remember(
      (numbers) =>
          withEverydayMonths(numbers, month, months, thisMonth: _thisMonth),
    );
  }

  /// Replaces the planned expenses and saves them.
  void _update(List<PlannedExpense> expenses) {
    setState(() => _expenses = expenses); // [STATE]
    widget.plans.saveExpenses(expenses);
  }

  /// Moves an expense to the month after, with a way back. The month that
  /// [ended] keeps it on its list, as something that didn't happen.
  void _postpone(PlannedExpense e, {bool ended = false}) {
    final next = DateTime(e.month.year, e.month.month + 1);
    _replaceItem(e, [
      if (ended) e.copyWith(on: false),
      e.copyWith(month: next),
    ], '${e.name} moved to ${DateFormat('MMMM').format(next)}');
  }

  /// Puts [now] in [e]'s place, says it, and offers a way back.
  void _replaceItem(PlannedExpense e, List<PlannedExpense> now, String said) {
    final before = _expenses;
    _update([
      for (final x in _expenses)
        if (identical(x, e)) ...now else x,
    ]);
    // The newest message takes the place of the one before
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(said),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (mounted) _update(before);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final thisMonth = _thisMonth;
    final nextMonth = DateTime(thisMonth.year, thisMonth.month + 1);
    final toPlan = data.monthToPlan;
    // The way back from the plan: the newest month with entries
    final newest = data.months.keys.firstOrNull;
    // Every month with records, and this one and the next as a forecast
    final keys = [
      if (data.months.isNotEmpty)
        for (final m in [nextMonth, thisMonth])
          if (!data.months.containsKey(m)) m,
      ...data.months.keys,
    ];

    // Start on the newest month, or reset if a reload removed the selection.
    if (_month == null || !keys.contains(_month)) {
      _month = data.months.isEmpty ? null : data.months.keys.first;
    }
    final month = _month;
    // The newest month may still be under way: show it "so far".
    final current = month == thisMonth;
    final ahead = month != null && !data.months.containsKey(month);

    // PLANNED SPENDING: this month's list, against the tracked target
    final plan = month == null
        ? null
        : PlannedMonth.of(
            data,
            month,
            expenses: _expenses,
            tracking: _tracking,
            numbers: _numbers,
          );
    // The last month that ended, until the user closes it
    final lastMonth = DateTime(thisMonth.year, thisMonth.month - 1);
    final closed = isMonthClosed(_numbers, lastMonth);

    // WHAT CHANGED since the month before, once both have purchases
    MonthChanges? changesIn(DateTime m) => switch (data.months[m]) {
      final detail? => monthChanges(
        detail,
        data.months[DateTime(m.year, m.month - 1)],
        throughDay: m == thisMonth ? data.updatedOn.day : null,
      ),
      null => null,
    };
    final changes = month == null ? null : changesIn(month);

    // The plan that follows this page: December's leads to January, also once
    // January has begun. A month that's over can't be planned
    final following = month == null
        ? null
        : DateTime(month.year, month.month + 1);
    final nextPlan =
        changes == null || following == null || following.isBefore(thisMonth)
        ? null
        : PlannedMonth.of(
            data,
            following,
            expenses: _expenses,
            tracking: _tracking,
            numbers: _numbers,
          );

    // The month before is the reference while planning. It stays for the first
    // week: one day against one day says nothing yet
    final planning =
        plan != null &&
        (ahead || current && (plan.hasPlan || closed || month == _opened));
    final before = month == null ? null : DateTime(month.year, month.month - 1);
    final earlier = before == null || !(ahead || planning && data.day.day <= 7)
        ? null
        : changesIn(before);
    final reference = earlier == null || earlier.notable.isEmpty
        ? null
        : earlier;

    // The months on each side, newest first
    final at = month == null ? -1 : keys.indexOf(month);
    final older = at >= 0 && at + 1 < keys.length ? keys[at + 1] : null;
    final newer = at > 0 ? keys[at - 1] : null;

    final theme = Theme.of(context); // [STYLING]
    return Theme(
      data: theme.copyWith(textTheme: compactText(theme.textTheme)),
      child: Builder(
        builder: (context) => CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                child: PageHeader(
                  title: 'Cash Flow',
                  data: data,
                  onReload: widget.onReload,
                ),
              ),
            ),
            if (month == null || plan == null)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: AppCard(
                    child: Text('No transactions or paychecks yet.'),
                  ),
                ),
              )
            else ...[
              // MONTH SELECTOR (left), with ‹ › to step: the months with
              // records, then the next one as a forecast. Right: the way to
              // plan the next month, and back. It stays on top while the page
              // scrolls, so the plan is one click away from any part of it
              PinnedHeaderSliver(
                child: Material(
                  // The page's color: the cards pass under it
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                    child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Transform.translate(
                      offset: const Offset(-12, 0), // [LAYOUT] ‹ on the edge
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Previous month',
                                icon: const Icon(Icons.chevron_left_rounded),
                                onPressed: older == null
                                    ? null
                                    : () => setState(() => _month = older),
                              ),
                              MonthPicker(
                                value: month,
                                available: keys.toSet(),
                                onChanged: (m) => setState(() => _month = m),
                              ),
                              IconButton(
                                tooltip: 'Next month',
                                icon: const Icon(Icons.chevron_right_rounded),
                                onPressed: newer == null
                                    ? null
                                    : () => setState(() => _month = newer),
                              ),
                            ],
                          ),
                          // Under way or not started: say so, under the month
                          if (current || ahead)
                            Padding(
                              padding: const EdgeInsets.only(left: 48, top: 2),
                              child: Text(
                                ahead
                                    ? 'Forecast'
                                    : 'Month to date · as of '
                                          '${DateFormat('MMM d').format(data.updatedOn)}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (month != toPlan)
                      FilledButton.icon(
                        onPressed: () => _plan(toPlan),
                        icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                        label: Text('Plan ${DateFormat('MMMM').format(toPlan)}'),
                      )
                    else if (newest != null)
                      TextButton(
                        onPressed: () => setState(() => _month = newest),
                        child: Text(
                          'Back to ${DateFormat('MMMM').format(newest)}',
                        ),
                      ),
                  ],
                ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                AppCard(
                  child: MoneyFlowCard(
                    detail: plan.detail,
                    month: month,
                    previous: ahead
                        ? null
                        : data.months[DateTime(month.year, month.month - 1)],
                    asOf: current ? data.updatedOn : null,
                    projected: ahead,
                  ),
                ),
                // BIGGEST CHANGES: what's behind the month's spending
                if (changes != null && reference == null) ...[
                  const SizedBox(height: 24),
                  AppCard(
                    child: BiggestChanges(
                      key: ValueKey(month),
                      changes: changes,
                      month: month,
                      asOf: current ? data.updatedOn : null,
                      planMonth: following!,
                      // An old month is a record: nothing to plan from it
                      onPlan: nextPlan == null
                          ? null
                          : (category) => _plan(following, category: category),
                      planned: (category) => nextPlan?.amountFor(category),
                    ),
                  ),
                ],
                // THE REFERENCE: what last month cost, beside this plan
                if (reference != null && before != null) ...[
                  const SizedBox(height: 24),
                  AppCard(
                    key: _reference,
                    child: PlanReference(
                      key: ValueKey(month),
                      changes: reference,
                      month: before,
                      plan: plan,
                      onPlan: (category) => _plan(month, category: category),
                    ),
                  ),
                ],
                // PLANNED SPENDING: to plan a month, follow it, and close it
                if (month.isBefore(thisMonth) && plan.hasPlan) ...[
                  const SizedBox(height: 24),
                  AppCard(
                    key: _planCard,
                    child: MonthClosingCard(
                      key: ValueKey(month),
                      plan: plan,
                      onMove: closed || month != lastMonth
                          ? null
                          : (e) => _postpone(e, ended: true),
                      onDrop: (e) => _replaceItem(e, [
                        e.copyWith(on: false),
                      ], '${e.name} dropped'),
                      onClose: () => _close(month),
                    ),
                  ),
                ] else if (planning) ...[
                  const SizedBox(height: 24),
                  AppCard(
                    key: _planCard,
                    child: PlannedSpendingCard(
                      key: ValueKey(month),
                      month: month,
                      expenses: plan.expenses,
                      estimate: plan.estimate,
                      basedOn: everydayMonths(_numbers, month),
                      latestMonth: latestCompleteMonth(data),
                      onBasedOn: (months) => _setBasedOn(months, month),
                      takeHome: plan.detail.income + plan.detail.otherIncomeTotal,
                      netChange: plan.keep,
                      categories: data.categories,
                      target: plan.target,
                      actual: current ? plan.detail : null,
                      onChanged: (list) => _update([
                        for (final e in _expenses)
                          if (e.month != month) e,
                        ...list,
                      ]),
                      onMove: _postpone,
                      onOpenTarget: widget.onOpenTarget,
                      planCategory: _toPlan,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                AppCard(
                  child: CashFlowStatement(
                    detail: plan.detail,
                    monthStart: month,
                    projected: ahead,
                    asOf: current || ahead ? data.updatedOn : null,
                  ),
                ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Projection: where Accessible money is heading (the forecast), and the
/// plans the user enters to see what they'd do to it. Plans are saved as
/// they change.
class ProjectionScreen extends StatefulWidget {
  const ProjectionScreen({
    super.key,
    required this.data,
    required this.onReload,
    required this.plans,
    this.goal,
  });

  final String? goal; // Opens on this stop of the roadmap
  final FinanceSnapshot data; // Everything to display
  final VoidCallback onReload; // Reads the CSV files again
  final PlanStore plans; // Where the plans are kept

  @override
  State<ProjectionScreen> createState() => _ProjectionScreenState();
}

class _ProjectionScreenState extends State<ProjectionScreen> {
  List<Plan> _plans = const []; // [STATE] The plans entered
  Map<String, double> _numbers = const {}; // [STATE] The user's own numbers
  Tracking? _tracking; // [STATE] The saved forecast being tracked
  List<Tracking> _history = const []; // [STATE] Past ones, newest first
  List<Goal>? _goals; // [STATE] Goals in priority order; null = never saved
  List<PlannedExpense> _expenses = const []; // [STATE] Every month's
  late final _jump = ValueNotifier<String?>(widget.goal); // A stop to show on the roadmap

  @override
  void initState() {
    super.initState();
    widget.plans.load().then((loaded) {
      if (mounted) setState(() => _plans = loaded); // [STATE]
    });
    widget.plans.loadNumbers().then((loaded) {
      if (mounted) setState(() => _numbers = loaded); // [STATE]
    });
    widget.plans.loadTracking().then((loaded) {
      if (mounted) setState(() => _tracking = loaded); // [STATE]
    });
    widget.plans.loadHistory().then((loaded) {
      if (mounted) setState(() => _history = loaded); // [STATE]
    });
    widget.plans.loadExpenses().then((loaded) {
      if (mounted) setState(() => _expenses = loaded); // [STATE]
    });
    widget.plans.loadGoals().then((loaded) {
      if (mounted && loaded != null) setState(() => _goals = loaded); // [STATE]
    });
  }

  /// Replaces the goals and saves them.
  void _updateGoals(List<Goal> goals) {
    setState(() => _goals = goals); // [STATE]
    widget.plans.saveGoals(goals);
  }

  /// Adds a goal to the list, a suggested one or from scratch, once it's
  /// confirmed. It joins the path only when the user says so. Returns its
  /// name, or null when cancelled.
  Future<String?> _addGoal(List<Goal> goals, Goal? suggestion) async {
    final today = widget.data.updatedOn;
    final added = await showDialog<Goal>(
      context: context,
      builder: (_) => GoalEditor(
        goal: suggestion,
        isNew: true,
        firstMonth: DateTime(today.year, today.month + 1),
      ),
    );
    if (added == null || !mounted) return null;
    _updateGoals([...goals, added.copyWith(onPath: false)]);
    return added.name;
  }

  /// Starts (a saved forecast) or stops (null) tracking, and saves it. The
  /// one it replaces goes to the history, unless it never got going.
  void _track(Tracking? tracking) {
    final old = _tracking;
    final today = widget.data.updatedOn;
    if (old != null && today.isAfter(old.started)) {
      _updateHistory([old.endedOn(today), ..._history]);
    }
    setState(() => _tracking = tracking); // [STATE]
    widget.plans.saveTracking(tracking);
  }

  /// Replaces the past trackings and saves them.
  void _updateHistory(List<Tracking> history) {
    setState(() => _history = history); // [STATE]
    widget.plans.saveHistory(history);
  }

  /// Replaces the user's numbers and saves them.
  void _updateNumbers(Map<String, double> numbers) {
    setState(() => _numbers = numbers); // [STATE]
    widget.plans.saveNumbers(numbers);
  }

  /// Replaces the plans and saves them.
  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  void _update(List<Plan> plans) {
    setState(() => _plans = plans); // [STATE]
    widget.plans.save(plans);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final basedOn = (_numbers['basedOn'] ?? 3).round(); // 1, 3 or 6 months
    final planItems = [
      for (final p in _plans)
        if (p.on) ...p.items,
    ];

    // The forecast, the goals and the roadmap, as the Overview sees them
    final path = MoneyPath.of(
      data,
      numbers: _numbers,
      plan: planItems,
      savedGoals: _goals,
      expenses: _expenses,
      tracking: _tracking,
    );
    final basis = path.basis;
    final goals = path.goals;
    final statuses = path.statuses;

    // This month's discretionary so far, and each month's, for the target
    final thisMonth = DateTime(data.updatedOn.year, data.updatedOn.month);
    final soFar = data.months[thisMonth]?.discretionarySpendTotal ?? 0;
    // Accessible at each month's end, from the data
    final actuals = {
      for (final p in data.trend)
        if (p.accessible != null &&
            p.date.day == DateTime(p.date.year, p.date.month + 1, 0).day)
          DateTime(p.date.year, p.date.month): p.accessible!,
    };

    final suggestions = suggestedGoals(goals, basis.essentials, data.updatedOn);

    // For the roadmap: what the cards charged in interest this month
    final interest = (data.months[thisMonth]?.categorySpends ?? const [])
        .where((c) => c.item == 'Interest Charges')
        .fold(0.0, (sum, c) => sum + c.amount);
    final firstMonth = DateTime(data.updatedOn.year, data.updatedOn.month + 1);

    final theme = Theme.of(context); // [STYLING]
    return Theme(
      data: theme.copyWith(textTheme: compactText(theme.textTheme)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(title: 'Projection', data: data, onReload: widget.onReload),
            const SizedBox(height: 16),

            // THE FORECAST, with its drivers
            AppCard(
              child: ForecastCard(
                basis: basis,
                fromData: path.fromData,
                numbers: _numbers,
                onNumbersChanged: (numbers) => _updateNumbers({
                  ...numbers,
                  'basedOn': basedOn.toDouble(),
                }),
                basedOn: basedOn,
                onBasedOnChanged: (months) => _updateNumbers({
                  ..._numbers,
                  'basedOn': months.toDouble(),
                }),
                plan: [
                  for (final p in _plans)
                    if (p.on) ...p.items,
                ],
                events: [
                  for (final p in _plans)
                    if (p.on) (p.start, YourPlanCard.markerOf(p)),
                ],
                goals: [
                  for (final g in statuses)
                    if (g.goal.counted) g,
                ],
                tracking: _tracking,
                actuals: actuals,
                // What's next, and the whole path
                roadmapSection: RoadmapSection(
                  jump: _jump,
                  stops: path.stops,
                  today: basis.startBalance,
                  contributing: path.contributing,
                  matchPercent: _numbers['matchPercent'],
                  interest: interest,
                  onConfirm: (key, value) =>
                      _updateNumbers({..._numbers, key: value}),
                  onAdd: (suggestion) => _addGoal(goals, suggestion),
                  suggestions: suggestions,
                  goals: statuses,
                  firstMonth: firstMonth,
                  onGoalsChanged: _updateGoals,
                ),
                // What the user is considering, and what it would do
                planSection: (impact) => YourPlanCard(
                  location: widget.plans.location,
                  plans: _plans,
                  firstMonth: firstMonth,
                  onChanged: _update,
                  impact: impact,
                  onMilestone: (name) => _jump.value = name,
                ),
                onMilestone: (name) => _jump.value = name,
                // Does reality follow the plan?
                trackingSection: TrackingCard(
                  tracking: _tracking,
                  history: _history,
                  onForget: (i) => _updateHistory([..._history]..removeAt(i)),
                  months: data.months,
                  soFar: soFar,
                  asOf: data.updatedOn,
                  actuals: actuals,
                  suggested: basis,
                  plans: [
                    for (final p in _plans)
                      if (p.on) p,
                  ],
                  // Saved apart from Drivers: changing those later doesn't
                  // touch the plan being tracked
                  onStart: (from, numbers) => _track(
                    Tracking.commit(
                      basis.withNumbers(numbers),
                      from: from,
                      plan: planItems,
                    ),
                  ),
                  onStop: () => _track(null),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dialog to change one forecast number. It owns its text field's
/// controller and disposes it only when the dialog is gone (after its
/// closing animation). Returns the number, NaN for "Use my data", or null.
class NumberDialog extends StatefulWidget {
  const NumberDialog({
    super.key,
    required this.label,
    required this.initial,
    required this.dataValue,
    required this.help,
  });

  final String label;
  final double initial; // The value shown when it opens
  final double dataValue; // The value from the data
  final String help; // Where the data's value comes from

  @override
  State<NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<NumberDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial.toStringAsFixed(2),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.label),
      content: SizedBox(
        width: 360,
        child: TextField(
          key: const ValueKey('number-field'),
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixText: '\$ ',
            helperText:
                'From your data: ${formatDollars(widget.dataValue)} · ${widget.help}',
            helperMaxLines: 2,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, double.nan), // Reset
          child: const Text('Use my data'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            double.tryParse(_controller.text.replaceAll(RegExp(r'[\$,\s]'), '')),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// Setting the plan to track, inside the tracking card: the numbers to
/// follow, suggested from Drivers and free to change, and the month to start.
/// Drivers stays a what-if; what's saved here is what gets tracked.
class PlanForm extends StatefulWidget {
  const PlanForm({
    super.key,
    required this.suggested,
    this.plans = const [],
    required this.onStart,
    required this.onCancel,
  });

  final ForecastBasis suggested; // Drivers' numbers now
  final List<Plan> plans; // The items switched on in Your plan
  final void Function(DateTime from, Map<String, double> numbers) onStart;
  final VoidCallback onCancel;

  @override
  State<PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<PlanForm> {
  // Key, label, the value shown, and shown ÷ saved (a month has 2 paychecks)
  late final List<(String, String, double, double)> _fields = [
    ('netPay', 'Take-home pay /mo', widget.suggested.monthlyPay, 2),
    ('essentials', 'Essential expenses /mo', widget.suggested.essentials, 1),
    (
      'otherSpending',
      'Discretionary spending /mo',
      widget.suggested.otherSpending,
      1,
    ),
  ];
  late final Map<String, TextEditingController> _text = {
    for (final (key, _, value, _) in _fields)
      key: TextEditingController(text: value.toStringAsFixed(2)),
  };
  // Next month on: a month already under way is mostly spent
  late final List<DateTime> _months = [
    for (var i = 1; i <= 12; i++)
      DateTime(widget.suggested.start.year, widget.suggested.start.month + i),
  ];
  late DateTime _from = _months.first; // [STATE] The first month tracked
  String? _error; // [STATE]

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The amount typed, or null when it isn't one.
  double? _amount(String key) {
    final v = double.tryParse(
      _text[key]!.text.replaceAll(RegExp(r'[\$,\s]'), ''),
    );
    return v == null || v < 0 ? null : v;
  }

  void _start() {
    final numbers = <String, double>{};
    for (final (key, label, _, scale) in _fields) {
      final value = _amount(key);
      if (value == null) {
        setState(() => _error = '$label: enter an amount'); // [STATE]
        return;
      }
      numbers[key] = value / scale;
    }
    widget.onStart(_from, numbers);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    // What a usual month leaves with these numbers
    final pay = _amount('netPay');
    final essentials = _amount('essentials');
    final other = _amount('otherSpending');
    final left = pay == null || essentials == null || other == null
        ? null
        : pay - essentials - other;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CardTitle('Plan to track'),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MonthPicker(
                key: const ValueKey('plan-from'),
                label: 'Start',
                value: _from,
                available: _months.toSet(),
                onChanged: (m) => setState(() => _from = m), // [STATE]
              ),
            ),
            for (final (key, label, _, _) in _fields) ...[
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  key: ValueKey('track-$key'),
                  controller: _text[key],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: label,
                    prefixText: '\$ ',
                  ),
                  // [STATE] Updates what's left, and clears the error
                  onChanged: (_) => setState(() => _error = null),
                ),
              ),
            ],
          ],
        ),
        if (left != null) ...[
          const SizedBox(height: 12),
          Text(
            '${left >= 0 ? '+' : '−'}${formatDollars(left.abs())} left over '
            'in a 2-paycheck month',
            style: textTheme.titleSmall?.copyWith(
              color: left >= 0 ? palette.good : palette.bad,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (widget.plans.isNotEmpty) ...[
          const SizedBox(height: 12),
          // Your plan's items, included as they are
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in widget.plans)
                Tooltip(
                  message: 'Included · ${YourPlanCard.summaryOf(p)}',
                  child: Chip(
                    avatar: Icon(YourPlanCard.iconOf(p.kind), size: 16),
                    label: Text(p.name),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ],
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          Text(error, style: TextStyle(color: colors.error)),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
            const SizedBox(width: 8),
            FilledButton(onPressed: _start, child: const Text('Start')),
          ],
        ),
      ],
    );
  }
}

/// The goals under the roadmap, in priority order: each with its amount and
/// date, how much of it Accessible covers today, what it needs a month, and
/// whether the forecast gets there in time. The switch puts it on the path;
/// a click shows its numbers; the menu edits it, moves it, or deletes it.
class GoalsList extends StatelessWidget {
  const GoalsList({
    super.key,
    required this.statuses,
    required this.firstMonth,
    required this.onChanged,
    this.selected,
    required this.onSelect,
  });

  final List<GoalStatus> statuses;
  final GoalStatus? selected; // The one whose stop is showing
  final ValueChanged<GoalStatus> onSelect;
  final DateTime firstMonth; // The earliest date a goal can have
  final ValueChanged<List<Goal>> onChanged; // The new list, to save

  List<Goal> get _goals => [for (final s in statuses) s.goal];

  Future<void> _edit(BuildContext context, int index) async {
    final edited = await showDialog<Goal>(
      context: context,
      builder: (_) => GoalEditor(
        goal: _goals[index],
        isNew: false,
        firstMonth: firstMonth,
      ),
    );
    if (edited == null) return;
    onChanged([
      for (final (i, g) in _goals.indexed)
        i == index ? edited.copyWith(onPath: g.onPath) : g,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final tabular = const [FontFeature.tabularFigures()];
    final monthFormat = DateFormat('MMM yyyy');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, st) in statuses.indexed) ...[
          if (i > 0) const Divider(height: 1),
          InkWell(
            key: ValueKey('goal-row-$i'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(st),
            child: Ink(
              decoration: BoxDecoration(
                color: identical(st, selected)
                    ? colors.primary.withValues(alpha: 0.07)
                    : null,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text('${i + 1}', style: muted),
                  ),
                  // Name, amount and date, progress
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(st.goal.name, style: textTheme.titleSmall),
                        Text(
                          '${formatDollars(st.goal.target)} by ${monthFormat.format(st.goal.by)}'
                          '${st.cumulative != st.goal.target ? ' · ${formatDollars(st.cumulative)} with the goals above' : ''}',
                          style: muted?.copyWith(fontFeatures: tabular),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: st.progress,
                            minHeight: 6,
                            backgroundColor: colors.surfaceContainerHigh,
                            color: !st.goal.counted
                                ? colors.outline
                                : st.onTrack
                                ? palette.good
                                : palette.watch,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // What it needs a month
                  SizedBox(
                    width: 120,
                    child: Text(
                      '${formatDollars(st.monthly)} a month',
                      style: muted?.copyWith(fontFeatures: tabular),
                      textAlign: TextAlign.right,
                    ),
                  ),
                  const SizedBox(width: 16),
                  // The verdict; when short, what closes the gap
                  SizedBox(
                    width: 170,
                    child: !st.goal.counted
                        // Only listed: what it would take
                        ? Text(
                            st.onTrack
                                ? 'Would be on track'
                                : 'Would need +${formatDollars(st.extra)} /mo',
                            style: muted?.copyWith(fontFeatures: tabular),
                            textAlign: TextAlign.right,
                          )
                        : st.onTrack
                        ? Text(
                            'On track · ${st.reached == null ? '' : monthFormat.format(st.reached!)}',
                            style: textTheme.labelLarge?.copyWith(
                              color: palette.good,
                            ),
                            textAlign: TextAlign.right,
                          )
                        : Tooltip(
                            message:
                                'Short by ${formatDollars(st.shortBy)} '
                                'in ${monthFormat.format(st.goal.by)}',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Add ${formatDollars(st.extra)} /mo',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: palette.watch,
                                    fontFeatures: tabular,
                                  ),
                                  textAlign: TextAlign.right,
                                ),
                                if (st.reached case final later?)
                                  Text(
                                    'or move to ${monthFormat.format(later)}',
                                    style: muted,
                                    textAlign: TextAlign.right,
                                  ),
                              ],
                            ),
                          ),
                  ),
                  // On the path or only listed. The emergency fund always is.
                  SizedBox(
                    width: 68,
                    child: Center(
                      child: isEmergencyGoal(st.goal)
                          ? Tooltip(
                              message: 'Always on the path',
                              child: Icon(
                                Icons.shield_outlined,
                                size: 18,
                                color: colors.primary,
                              ),
                            )
                          : Tooltip(
                              message: st.goal.onPath
                                  ? 'On the path'
                                  : 'Not on the path',
                              child: Switch(
                                value: st.goal.onPath,
                                onChanged: (on) => onChanged([
                                  for (final (k, g) in _goals.indexed)
                                    k == i ? g.copyWith(onPath: on) : g,
                                ]),
                              ),
                            ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    onSelected: (action) {
                      final list = [..._goals];
                      switch (action) {
                        case 'edit':
                          _edit(context, i);
                          return;
                        case 'up' when i > 0:
                          list.insert(i - 1, list.removeAt(i));
                        case 'down' when i < list.length - 1:
                          list.insert(i + 1, list.removeAt(i));
                        case 'delete':
                          list.removeAt(i);
                        default:
                          return;
                      }
                      onChanged(list);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (i > 0)
                        const PopupMenuItem(value: 'up', child: Text('Move up')),
                      if (i < statuses.length - 1)
                        const PopupMenuItem(value: 'down', child: Text('Move down')),
                      const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The form for one goal: name, amount, and by when.
class GoalEditor extends StatefulWidget {
  const GoalEditor({
    super.key,
    this.goal,
    this.isNew = true,
    required this.firstMonth,
  });

  final Goal? goal; // Pre-filled values: the goal to edit, or a suggestion
  final bool isNew; // Adding (a blank or suggested goal) or editing
  final DateTime firstMonth;

  @override
  State<GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<GoalEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.goal?.name ?? '',
  );
  late final TextEditingController _target = TextEditingController(
    text: widget.goal == null ? '' : widget.goal!.target.round().toString(),
  );
  late DateTime _by =
      widget.goal?.by ??
      DateTime(widget.firstMonth.year, widget.firstMonth.month + 11);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _save() {
    final target = double.tryParse(
      _target.text.replaceAll(RegExp(r'[\$,\s]'), ''),
    );
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Give the goal a name');
      return;
    }
    if (target == null || target <= 0) {
      setState(() => _error = 'Enter the amount');
      return;
    }
    Navigator.pop(
      context,
      Goal(name: _name.text.trim(), target: target, by: _by),
    );
  }

  @override
  Widget build(BuildContext context) {
    final months = [
      for (var i = 0; i < 120; i++)
        DateTime(widget.firstMonth.year, widget.firstMonth.month + i),
    ];
    if (!months.contains(_by)) months.insert(0, _by);

    return AlertDialog(
      title: Text(widget.isNew ? 'Add goal' : 'Edit goal'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('goal-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Down payment',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('goal-target'),
              controller: _target,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '\$ ',
                helperText: 'This goal alone; the ones above it are added',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DateTime>(
              initialValue: _by,
              decoration: const InputDecoration(labelText: 'By'),
              items: [
                for (final m in months)
                  DropdownMenuItem(
                    value: m,
                    child: Text(DateFormat('MMMM yyyy').format(m)),
                  ),
              ],
              onChanged: (m) => setState(() => _by = m ?? _by),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Expected vs. actual, above the forecast chart that draws both: how far
/// ahead of or behind the tracked plan you are and why, then each month's
/// discretionary against its target. Before tracking: a button, then the
/// plan's numbers to confirm, right here. Past plans fold below.
class TrackingCard extends StatefulWidget {
  const TrackingCard({
    super.key,
    required this.tracking,
    required this.actuals,
    required this.suggested,
    this.plans = const [],
    required this.onStart,
    required this.onStop,
    this.months = const {},
    this.history = const [],
    this.onForget,
    this.soFar = 0,
    this.asOf,
  });

  final Tracking? tracking;
  final Map<DateTime, double> actuals; // Month → Accessible at its end
  final ForecastBasis suggested; // Drivers' numbers, to start a plan from
  final List<Plan> plans; // The items switched on in Your plan
  final void Function(DateTime from, Map<String, double> numbers) onStart;
  final VoidCallback onStop; // Ends it
  final Map<DateTime, MonthDetail> months; // What happened, month by month
  final List<Tracking> history; // Past plans, newest first
  final ValueChanged<int>? onForget; // Removes one from the history
  final double soFar; // This month's discretionary so far
  final DateTime? asOf; // How far into this month

  @override
  State<TrackingCard> createState() => _TrackingCardState();
}

class _TrackingCardState extends State<TrackingCard> {
  bool _setting = false; // [STATE] The plan's numbers are being set

  /// Each finished month's discretionary spending.
  Map<DateTime, double> get _discretionary {
    final now = widget.asOf;
    return {
      for (final e in widget.months.entries)
        if (now == null || e.key.isBefore(DateTime(now.year, now.month)))
          e.key: e.value.discretionarySpendTotal,
    };
  }

  /// "Ahead by $640" or "Behind by $1,200".
  static String _verdict(double difference) =>
      '${difference >= 0 ? 'Ahead' : 'Behind'} by '
      '${formatDollars(difference.abs())}';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_setting)
          PlanForm(
            suggested: widget.suggested,
            plans: widget.plans,
            onCancel: () => setState(() => _setting = false), // [STATE]
            onStart: (from, numbers) {
              setState(() => _setting = false); // [STATE]
              widget.onStart(from, numbers);
            },
          )
        else
          _current(context),
        if (widget.history.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Divider(height: 1),
          _past(context),
        ],
      ],
    );
  }

  /// THE HISTORY: one row per past plan, how it went
  Widget _past(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final date = DateFormat('MMM d, yyyy');

    Widget row(int i, Tracking t) {
      final check = t.latestCheck(widget.actuals);
      final score = t.discretionaryScore(_discretionary);
      return Padding(
        padding: const EdgeInsets.only(left: 22),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${date.format(t.started)} – '
                    '${date.format(t.ended ?? t.started)}',
                    style: textTheme.bodyMedium,
                  ),
                  if (score.months > 0)
                    Text(
                      'Discretionary on target ${score.onTarget} of '
                      '${score.months} ${score.months == 1 ? 'month' : 'months'}',
                      style: muted,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              check == null
                  ? 'Ended before the first check'
                  : _verdict(check.difference),
              style: check == null
                  ? muted
                  : textTheme.titleSmall?.copyWith(
                      color: check.difference >= 0 ? palette.good : palette.bad,
                    ),
            ),
            if (widget.onForget case final forget?)
              IconButton(
                tooltip: 'Remove',
                iconSize: 16,
                icon: const Icon(Icons.close),
                onPressed: () => forget(i),
              ),
          ],
        ),
      );
    }

    return foldingTile(
      title: Text(
        'History (${widget.history.length})',
        style: textTheme.titleSmall,
      ),
      children: [for (final (i, t) in widget.history.indexed) row(i, t)],
    );
  }

  /// THE PLAN TRACKED NOW, or the invitation to start
  Widget _current(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final t = widget.tracking;
    final actuals = widget.actuals;
    void openForm() => setState(() => _setting = true); // [STATE]

    // NOT TRACKING: the button to begin
    if (t == null) {
      return Row(
        children: [
          Icon(Icons.flag_outlined, color: colors.primary),
          const SizedBox(width: 12),
          const Expanded(child: CardTitle('Expected vs. actual')),
          FilledButton.tonalIcon(
            onPressed: openForm,
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: const Text('Start tracking'),
          ),
        ],
      );
    }

    // TRACKING: the dates, the verdict
    final check = t.latestCheck(actuals);
    final reasons = check == null
        ? const <(String, double)>[]
        : t.reasons(check.month, check.difference, widget.months);
    final dateFormat = DateFormat('MMM d, yyyy');
    final asOf = widget.asOf;
    final waiting = asOf != null && asOf.isBefore(t.started); // Not begun yet

    final verdict = check == null
        ? 'First check at the end of ${DateFormat('MMMM').format(t.startMonth)}'
        : '${_verdict(check.difference)} in '
              '${DateFormat('MMM').format(check.month)}';
    final verdictColor = check == null
        ? colors.onSurfaceVariant
        : check.difference >= 0
        ? palette.good
        : palette.bad;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const CardTitle('Expected vs. actual'),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${waiting ? 'Starts' : 'Tracking since'} '
                '${dateFormat.format(t.started)}',
                style: muted,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              verdict,
              style: textTheme.titleSmall?.copyWith(
                color: verdictColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (action) =>
                  action == 'restart' ? openForm() : widget.onStop(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'restart', child: Text('Set a new plan')),
                PopupMenuItem(value: 'stop', child: Text('Stop tracking')),
              ],
            ),
          ],
        ),

        // WHY: what added to the difference and what took away, largest first
        if (reasons.isNotEmpty)
          Text(
            [
              for (final (name, amount) in reasons)
                '$name ${amount >= 0 ? '+' : '−'}${formatDollars(amount.abs())}',
            ].join(' · '),
            style: muted?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),

        // DISCRETIONARY VS. TARGET: each month since tracking started
        if (t.discretionaryTarget case final target?) ...[
          const SizedBox(height: 12),
          Text(
            'Discretionary vs. target · ${formatDollars(target)} /mo',
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            key: const ValueKey('target-months'),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in [
                for (final k in _discretionary.keys)
                  if (!k.isBefore(t.startMonth)) k,
              ]..sort())
                () {
                  final spent = _discretionary[m]!;
                  // The month's own target, with Your plan's items
                  final goal = t.discretionaryIn(m) ?? target;
                  final under = spent <= goal;
                  final color = under ? palette.good : palette.bad;
                  return DecoratedBox(
                    decoration: ShapeDecoration(
                      color: color.withValues(alpha: 0.12),
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        '${DateFormat('MMM').format(m)} ${formatDollars(spent)} '
                        '${under ? '✓' : '+${formatDollars(spent - goal)}'}',
                        style: textTheme.labelMedium?.copyWith(
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
          if (asOf != null && !waiting) ...[
            const SizedBox(height: 8),
            TargetProgress(
              target:
                  t.discretionaryIn(DateTime(asOf.year, asOf.month)) ?? target,
              spent: widget.soFar,
              asOf: asOf,
            ),
          ],
        ],
      ],
    );
  }
}

/// A milestone as something to reach: its icon from the roadmap and its name,
/// in a soft pill of the text's color. A click goes to it on the roadmap.
class MilestoneBadge extends StatelessWidget {
  const MilestoneBadge(
    this.name, {
    super.key,
    required this.icon,
    required this.style,
    this.onTap,
  });

  final String name;
  final IconData icon;
  final TextStyle? style; // Its color also tints the badge
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = style?.color ?? Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: 'See it on the roadmap',
      child: Material(
        color: color.withValues(alpha: 0.16), // [STYLING]
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 2, 10, 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 4),
                // "3-month Emergency fund": a name of its own here
                Flexible(
                  child: Text(
                    name.replaceFirst('emergency fund', 'Emergency fund'),
                    style: style,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A stop's own icon on the roadmap, and everywhere it's named.
IconData milestoneIcon(RoadStop s) {
  final name = s.name.toLowerCase();
  if (s.check == RoadCheck.match) return Icons.handshake_outlined;
  if (s.check == RoadCheck.debt) return Icons.credit_card_outlined;
  return switch (s.stage) {
    RoadStage.protect => Icons.shield_outlined,
    RoadStage.build => Icons.trending_up_rounded,
    RoadStage.goals =>
      name.contains('educ') || name.contains('class') || name.contains('degree')
          ? Icons.school_outlined
          : name.contains('home') || name.contains('house')
          ? Icons.home_outlined
          : name.contains('car')
          ? Icons.directions_car_outlined
          : Icons.flag_outlined,
  };
}

/// A sentence where the milestones stand out: "3-month emergency fund" is a
/// small badge with the roadmap's shield, so it reads as something to reach.
/// A click goes to its stop on the roadmap.
class MilestoneText extends StatelessWidget {
  const MilestoneText(this.text, {super.key, required this.style, this.onTap});

  final String text;
  final TextStyle? style; // Its color also tints the badge
  final ValueChanged<String>? onTap; // Gets the milestone's name

  static final _milestone = RegExp(r'\d+-month emergency fund');

  @override
  Widget build(BuildContext context) {
    final color = style?.color ?? Theme.of(context).colorScheme.onSurface;
    final parts = <InlineSpan>[];
    var end = 0;
    for (final match in _milestone.allMatches(text)) {
      final name = match.group(0)!;
      parts
        ..add(TextSpan(text: text.substring(end, match.start)))
        ..add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MilestoneBadge(
              name,
              icon: Icons.shield_outlined,
              style: style?.copyWith(color: color),
              onTap: onTap == null ? null : () => onTap!(name),
            ),
          ),
        );
      end = match.end;
    }
    parts.add(TextSpan(text: text.substring(end)));
    return Text.rich(TextSpan(style: style, children: parts));
  }
}

/// Your plan: the plans entered, as pills to switch on and off, and what the
/// ones switched on do to the forecast. "+ Add" starts one from a template.
class YourPlanCard extends StatelessWidget {
  const YourPlanCard({
    super.key,
    required this.plans,
    required this.firstMonth,
    required this.onChanged,
    this.location,
    this.impact,
    this.onMilestone,
  });

  final ValueChanged<String>? onMilestone; // A milestone in the impact

  final PlanImpact? impact; // Of the plans switched on; null = none is

  final String? location; // Where plans are saved; null = not saved
  final List<Plan> plans;
  final DateTime firstMonth; // The earliest month a plan can start
  final ValueChanged<List<Plan>> onChanged; // The new list, to save

  static IconData iconOf(PlanKind kind) => switch (kind) {
    PlanKind.education => Icons.school_outlined,
    PlanKind.home => Icons.home_outlined,
    PlanKind.car => Icons.directions_car_outlined,
    PlanKind.payChange => Icons.payments_outlined,
    PlanKind.monthly => Icons.event_repeat_outlined,
    PlanKind.oneTime => Icons.event_outlined,
  };

  /// One line on what a plan does: "$5,620 every 6 months from Jan 2027 ·
  /// 10 courses".
  static String summaryOf(Plan p) {
    final from = DateFormat('MMM yyyy').format(p.start);
    String money(double v) => formatDollars(v.abs());
    switch (p.kind) {
      case PlanKind.education:
        final perTerm = p.value('perTerm', 1).round();
        final every = 12 ~/ math.max(1, p.value('termsPerYear', 2).round());
        final total = p.value('total').round();
        return '${money(p.value('cost') * perTerm)} every $every months from '
            '$from · $perTerm ${perTerm == 1 ? 'course' : 'courses'} a term'
            '${total > 0 ? ', $total to finish' : ''}';
      case PlanKind.home:
        final change = p.value('monthly') - p.value('rent');
        return '${money(p.value('down'))} down in $from, then '
            '${change >= 0 ? '+' : '−'}${money(change)} a month vs. rent';
      case PlanKind.car:
        final months = p.value('months').round();
        return '${money(p.value('down'))} down in $from, then '
            '${money(p.value('monthly'))} a month'
            '${months > 0 ? ' for $months months' : ''}';
      case PlanKind.payChange:
        final amount = p.value('amount');
        final sign = amount < 0 ? '−' : '+';
        return p.value('unit', 1) == 1
            ? '$sign${amount.abs().toStringAsFixed(amount % 1 == 0 ? 0 : 1)}% take-home from $from'
            : '$sign${money(amount)} per paycheck from $from';
      case PlanKind.monthly:
        final months = p.value('months').round();
        final amount = p.value('amount');
        return '${amount < 0 ? 'Saves' : 'Costs'} ${money(amount)} a month '
            'from $from${months > 0 ? ' for $months months' : ''}';
      case PlanKind.oneTime:
        final amount = p.value('amount');
        return '${amount < 0 ? 'Brings in' : 'Costs'} ${money(amount)} in $from';
    }
  }

  /// A few characters for the chart, where the plan starts: "+8% pay".
  static String markerOf(Plan p) {
    String short(double v) => formatShortDollars(v.abs());
    final amount = p.value('amount');
    return switch (p.kind) {
      PlanKind.education => 'Class',
      PlanKind.home => 'Home',
      PlanKind.car => 'Car',
      PlanKind.payChange => p.value('unit', 1) == 1
          ? '${amount < 0 ? '−' : '+'}${amount.abs().round()}% pay'
          : '${amount < 0 ? '−' : '+'}${short(amount)} pay',
      PlanKind.monthly => '${amount < 0 ? '+' : '−'}${short(amount)}/mo',
      PlanKind.oneTime => '${amount < 0 ? '+' : '−'}${short(amount)}',
    };
  }

  Future<void> _edit(BuildContext context, PlanKind kind, {int? index}) async {
    final edited = await showDialog<Plan>(
      context: context,
      builder: (_) => PlanEditor(
        kind: kind,
        plan: index == null ? null : plans[index],
        firstMonth: firstMonth,
      ),
    );
    if (edited == null) return;
    onChanged([
      for (final (i, p) in plans.indexed) i == index ? edited : p,
      if (index == null) edited,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // THE STRIP: title | the plans as pills | + Add
        Row(
          children: [
            const CardTitle('Your plan'),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, p) in plans.indexed) _pill(context, i, p),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AddPlanMenu(onPick: (kind) => _edit(context, kind)),
          ],
        ),

        // THE IMPACT: the answer, then its numbers
        if (impact case final impact?) ...[
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          MilestoneText(
            impact.headline,
            onTap: onMilestone,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: switch (impact.tone) {
                ImpactTone.good => palette.good,
                ImpactTone.neutral => colors.onSurface,
                ImpactTone.watch => palette.watch,
                ImpactTone.bad => palette.bad,
              },
            ),
          ),
          if (impact.facts(formatDollars) case final facts
              when facts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 40,
              runSpacing: 8,
              children: [
                for (final (label, value) in facts)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: muted),
                      Text(
                        value,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],

        // Sample data: nothing is saved
        if (location == null && plans.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Sample data: plans are kept until the app closes.',
            style: muted,
          ),
        ],
      ],
    );
  }

  /// One plan: a click counts it or not; its menu edits or deletes it.
  Widget _pill(BuildContext context, int i, Plan p) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final color = p.on ? colors.primary : colors.onSurfaceVariant;

    return Material(
      color: p.on
          ? colors.primary.withValues(alpha: 0.12) // [STYLING] On: brand tint
          : colors.surfaceContainerLowest,
      shape: StadiumBorder(
        side: BorderSide(
          color: p.on ? Colors.transparent : colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: summaryOf(p),
            child: Semantics(
              button: true,
              toggled: p.on,
              child: InkWell(
                key: ValueKey('plan-pill-$i'),
                onTap: () => onChanged([
                  for (final (k, q) in plans.indexed)
                    k == i ? q.copyWith(on: !q.on) : q,
                ]),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(iconOf(p.kind), size: 18, color: color),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelLarge?.copyWith(color: color),
                        ),
                      ),
                      if (p.on) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.check_rounded, size: 16, color: color),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (action) => action == 'edit'
                ? _edit(context, p.kind, index: i)
                : onChanged([
                    for (final (k, q) in plans.indexed)
                      if (k != i) q,
                  ]),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 7, 8, 7),
              child: Icon(Icons.more_vert, size: 18, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// "+ Add" for a plan: the templates, and at the bottom of the menu what the
/// one under the pointer is for, so it never covers the next option.
class AddPlanMenu extends StatefulWidget {
  const AddPlanMenu({super.key, required this.onPick});

  final ValueChanged<PlanKind> onPick;

  @override
  State<AddPlanMenu> createState() => _AddPlanMenuState();
}

class _AddPlanMenuState extends State<AddPlanMenu> {
  PlanKind _hint = PlanKind.values.first; // [STATE] The one described

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    return MenuAnchor(
      menuChildren: [
        for (final kind in PlanKind.values)
          MenuItemButton(
            leadingIcon: Icon(YourPlanCard.iconOf(kind), size: 18),
            onHover: (over) {
              if (over) setState(() => _hint = kind); // [STATE]
            },
            onPressed: () => widget.onPick(kind),
            child: Text(kind.label),
          ),
        const Divider(height: 1),
        Container(
          key: const ValueKey('plan-hint'),
          width: 260, // [LAYOUT] Room for two lines, so it doesn't jump
          height: 52,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Text(
            _hint.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
      builder: (context, controller, _) => FilledButton.tonalIcon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add'),
      ),
    );
  }
}

/// The form for one plan, by template. Every field explains itself; amounts
/// are whole dollars. Returns the plan on Save, or null on Cancel.
class PlanEditor extends StatefulWidget {
  const PlanEditor({
    super.key,
    required this.kind,
    this.plan,
    required this.firstMonth,
  });

  final PlanKind kind;
  final Plan? plan; // Null for a new plan
  final DateTime firstMonth; // The earliest start month offered

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

/// One number field of the form: its key, label, helper and default.
typedef _Field = ({String key, String label, String help, double initial});

class _PlanEditorState extends State<PlanEditor> {
  late final TextEditingController _name;
  late DateTime _start;
  late bool _saves; // Money in (true): saves, money in, or a raise
  late bool _percent; // Pay change: % of take-home (true) or $ per paycheck
  final _numbers = <String, TextEditingController>{};
  String? _error;

  List<_Field> get _fields => switch (widget.kind) {
    PlanKind.education => const [
      (key: 'cost', label: 'Cost per course', help: 'Tuition, fees and books', initial: 0),
      (key: 'perTerm', label: 'Courses per term', help: '1 for part-time', initial: 1),
      (key: 'termsPerYear', label: 'Terms per year', help: '2 = spring and fall; 3 adds summer', initial: 2),
      (key: 'total', label: 'Courses to finish the degree', help: 'All the courses the program needs; 0 for no end', initial: 0),
    ],
    PlanKind.home => const [
      (key: 'down', label: 'Down payment and closing costs', help: 'Paid in the start month', initial: 0),
      (key: 'monthly', label: 'New monthly housing cost', help: 'Mortgage, tax, insurance, HOA', initial: 0),
      (key: 'rent', label: 'Rent it replaces', help: "Today's rent", initial: 0),
    ],
    PlanKind.car => const [
      (key: 'down', label: 'Down payment', help: 'Paid in the start month', initial: 0),
      (key: 'monthly', label: 'Monthly payment', help: 'Loan payment', initial: 0),
      (key: 'months', label: 'Loan term in months', help: 'Leave 0 for no end', initial: 60),
    ],
    PlanKind.payChange => const [
      (key: 'amount', label: 'Change', help: 'From the start month on', initial: 0),
    ],
    PlanKind.monthly => const [
      (key: 'amount', label: 'Amount a month', help: 'A change to your spending', initial: 0),
      (key: 'months', label: 'For how many months', help: 'Leave 0 for no end', initial: 0),
    ],
    PlanKind.oneTime => const [
      (key: 'amount', label: 'Amount', help: 'Once, in the start month', initial: 0),
    ],
  };

  bool get _hasDirection =>
      widget.kind == PlanKind.monthly ||
      widget.kind == PlanKind.oneTime ||
      widget.kind == PlanKind.payChange;

  bool get _isPay => widget.kind == PlanKind.payChange;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _name = TextEditingController(
      text: plan?.name ?? switch (widget.kind) {
        PlanKind.education => 'Education',
        PlanKind.home => 'Buy a home',
        PlanKind.car => 'Car',
        PlanKind.payChange => 'Raise',
        PlanKind.monthly => 'Recurring expense',
        PlanKind.oneTime => 'One-time expense',
      },
    );
    _start = plan?.start ?? widget.firstMonth;
    _saves = _isPay
        ? (plan?.value('amount') ?? 1) >= 0 // A raise is positive
        : (plan?.value('amount') ?? 0) < 0; // A cost, unless said otherwise
    _percent = (plan?.value('unit', 1) ?? 1) == 1;
    for (final f in _fields) {
      final v = plan?.values[f.key] ?? f.initial;
      final shown = _hasDirection && f.key == 'amount' ? v.abs() : v;
      _numbers[f.key] = TextEditingController(
        text: shown == 0 && f.initial == 0 ? '' : shown.round().toString(),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final c in _numbers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = <String, double>{};
    for (final f in _fields) {
      final text = _numbers[f.key]!.text.replaceAll(RegExp(r'[\$,\s]'), '');
      final v = text.isEmpty ? 0.0 : double.tryParse(text);
      if (v == null || v < 0) {
        setState(() => _error = '${f.label}: enter a positive number');
        return;
      }
      values[f.key] = v;
    }
    final main = values[_fields.first.key] ?? 0;
    if (main == 0) {
      setState(() => _error = 'Enter the ${_fields.first.label.toLowerCase()}');
      return;
    }
    if (_isPay) {
      // A raise is positive, a cut negative; the unit is saved with it
      if (!_saves) values['amount'] = -values['amount']!;
      values['unit'] = _percent ? 1 : 0;
    } else if (_hasDirection && _saves) {
      values['amount'] = -values['amount']!;
    }
    Navigator.pop(
      context,
      Plan(
        name: _name.text.trim().isEmpty ? widget.kind.label : _name.text.trim(),
        kind: widget.kind,
        start: _start,
        values: values,
        on: widget.plan?.on ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final months = [
      for (var i = 0; i < 61; i++)
        DateTime(widget.firstMonth.year, widget.firstMonth.month + i),
    ];
    if (!months.contains(_start)) months.insert(0, _start);

    return AlertDialog(
      title: Row(
        children: [
          Icon(YourPlanCard.iconOf(widget.kind)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              widget.plan == null ? 'Add: ${widget.kind.label}' : 'Edit plan',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('plan-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<DateTime>(
                key: const ValueKey('plan-start'),
                initialValue: _start,
                decoration: InputDecoration(
                  labelText: widget.kind == PlanKind.oneTime
                      ? 'Month'
                      : 'Starts in',
                ),
                items: [
                  for (final m in months)
                    DropdownMenuItem(
                      value: m,
                      child: Text(DateFormat('MMMM yyyy').format(m)),
                    ),
                ],
                onChanged: (m) => setState(() => _start = m ?? _start),
              ),
              if (_hasDirection) ...[
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: true,
                      label: Text(switch (widget.kind) {
                        PlanKind.monthly => 'Saves',
                        PlanKind.payChange => 'Raise',
                        _ => 'Money in',
                      }),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text(switch (widget.kind) {
                        PlanKind.monthly => 'Costs more',
                        PlanKind.payChange => 'Pay cut',
                        _ => 'Costs',
                      }),
                    ),
                  ],
                  selected: {_saves},
                  onSelectionChanged: (v) => setState(() => _saves = v.first),
                ),
                if (_isPay) ...[
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    key: const ValueKey('pay-unit'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: true, label: Text('% of take-home')),
                      ButtonSegment(value: false, label: Text('\$ per paycheck')),
                    ],
                    selected: {_percent},
                    onSelectionChanged: (v) =>
                        setState(() => _percent = v.first),
                  ),
                ],
              ],
              for (final f in _fields) ...[
                const SizedBox(height: 12),
                TextField(
                  key: ValueKey('plan-${f.key}'),
                  controller: _numbers[f.key],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: f.label,
                    helperText: f.help,
                    prefixText: f.key == 'perTerm' ||
                            f.key == 'termsPerYear' ||
                            f.key == 'total' ||
                            f.key == 'months' ||
                            (_isPay && _percent)
                        ? null
                        : '\$ ',
                    suffixText: _isPay && _percent ? '%' : null,
                  ),
                  onChanged: (_) => setState(() => _error = null),
                ),
              ],
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// The forecast ranges, with their standard short labels.
enum ForecastRange {
  oneYear('1Y', 12),
  twoYears('2Y', 24),
  fiveYears('5Y', 60);

  const ForecastRange(this.label, this.months);
  final String label;
  final int months;
}

/// The Forecast card, answer first. From the top: the hero ("At this pace
/// you'll …" with the outlook pill), Your plan and its impact, the tracking
/// section, the chart with
/// the Drivers panel beside it, and the roadmap.
class ForecastCard extends StatefulWidget {
  const ForecastCard({
    super.key,
    required this.basis,
    required this.fromData,
    required this.numbers,
    required this.onNumbersChanged,
    required this.basedOn,
    required this.onBasedOnChanged,
    this.plan = const [],
    this.events = const [],
    this.goals = const [],
    this.tracking,
    this.actuals = const {},
    this.onMilestone,
    this.planSection,
    this.trackingSection,
    this.roadmapSection,
  });

  final ValueChanged<String>? onMilestone; // A milestone in the headline
  // Under the hero; it gets what the plans do over the range shown
  final Widget Function(PlanImpact? impact)? planSection;

  final Tracking? tracking; // The plan being tracked, on the chart
  final Map<DateTime, double> actuals; // Month → Accessible at its end
  final Widget? trackingSection; // Between the hero and the chart
  final Widget? roadmapSection; // Under the chart
  final List<(DateTime, String)> events; // Where each plan starts: "+8% pay"
  final List<GoalStatus> goals; // Flagged on the chart at their date
  final ForecastBasis basis; // What the forecast runs on (with your numbers)
  final ForecastBasis fromData; // The same, from your data only
  final Map<String, double> numbers; // Your own numbers, by key
  final ValueChanged<Map<String, double>> onNumbersChanged;
  final int basedOn; // Months the averages cover: 1, 3 or 6
  final ValueChanged<int> onBasedOnChanged;
  final List<PlanItem> plan; // The plan's items that are switched on

  @override
  State<ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends State<ForecastCard> {
  ForecastRange _range = ForecastRange.oneYear; // [STATE] The range picked
  final Map<ForecastLine, bool> _picked = {}; // [STATE] Lines shown or hidden
  double _chartHeight = 330; // [STATE] Matches the Drivers panel's height

  // [LAYOUT] The chart column ends level with the Drivers panel: after each
  // layout, the chart takes the panel's height minus the pills row.
  final _panelKey = GlobalKey();
  final _pillsKey = GlobalKey();

  void _matchPanelHeight() {
    final panel = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    final pills = _pillsKey.currentContext?.findRenderObject() as RenderBox?;
    if (panel == null || pills == null || !panel.hasSize || !pills.hasSize) {
      return;
    }
    final height = math.max(240.0, panel.size.height - pills.size.height - 8);
    if ((height - _chartHeight).abs() > 1 && mounted) {
      setState(() => _chartHeight = height); // [STATE]
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _matchPanelHeight());
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    final basis = widget.basis;
    final asIs = forecast(basis, months: _range.months);
    final withPlan = widget.plan.isEmpty
        ? null
        : forecast(basis, plan: widget.plan, months: _range.months);
    final shown = withPlan ?? asIs;
    final summary = ForecastSummary.of(shown);
    final impact = withPlan == null
        ? null
        : PlanImpact.of(basis, widget.plan, months: _range.months);
    final within = switch (_range) {
      ForecastRange.oneYear => 'the next year',
      ForecastRange.twoYears => 'the next 2 years',
      ForecastRange.fiveYears => 'the next 5 years',
    };

    final outlookColor = switch (summary.outlook) {
      Outlook.realistic => palette.good,
      Outlook.tight => palette.watch,
      Outlook.risky || Outlook.notPossible => palette.bad,
    };

    // The chart's lines: the ones that apply, and the ones shown. While
    // tracking, "Without your plan" starts hidden to keep the chart clear.
    final lines = [
      ForecastLine.actual,
      ForecastLine.forecast,
      if (widget.tracking != null) ForecastLine.tracked,
      if (withPlan != null) ForecastLine.withoutPlan,
    ];
    final shownLines = {
      for (final l in lines)
        if (_picked[l] ??
            (l != ForecastLine.withoutPlan || widget.tracking == null))
          l,
    };

    final endLabel = switch (_range) {
      ForecastRange.oneYear => 'in 12 months',
      ForecastRange.twoYears => 'in 2 years',
      ForecastRange.fiveYears => 'in 5 years',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // THE HERO: the answer, the end value, the outlook, on the brand color
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: colors.primary, // [STYLING] The hero: brand color
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MilestoneText(
                      forecastHeadline(shown, basis, within: within),
                      onTap: widget.onMilestone,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Today → where it's heading
                    Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      children: [
                        for (final (k, (value, label)) in [
                          (basis.startBalance, 'Accessible today'),
                          (
                            shown.last.balance,
                            '$endLabel${withPlan == null ? '' : ' with your plan'}',
                          ),
                        ].indexed) ...[
                          if (k == 1)
                            Padding(
                              // [LAYOUT] Level with the numbers
                              padding: const EdgeInsets.only(top: 5),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                color: colors.onPrimary.withValues(alpha: 0.7),
                              ),
                            ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatDollars(value),
                                style: textTheme.headlineMedium?.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                label,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.onPrimary.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                              ),
                              // Under the number it compares with
                              if (k == 1 && withPlan != null)
                                Text(
                                  'Without your plan: ${formatDollars(asIs.last.balance)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.onPrimary.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // The outlook: a light pill with a colored dot
              Tooltip(
                message: switch (summary.outlook) {
                  Outlook.realistic => 'Never below 3 months of essentials',
                  Outlook.tight =>
                    'Dips below 3 months of essentials, never below 1',
                  Outlook.risky => 'Dips below 1 month of essentials',
                  Outlook.notPossible => 'Runs out of money',
                },
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colors.onPrimary.withValues(alpha: 0.16),
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: outlookColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.onPrimary,
                              width: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          summary.outlook.label,
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // YOUR PLAN, THEN THE TRACKING: try it, then commit to it. A soft
        // strip each.
        for (final section in [
          ?widget.planSection?.call(impact),
          ?widget.trackingSection,
        ]) ...[
          const SizedBox(height: 12),
          Material(
            color: colors.surfaceContainerLow, // [STYLING]
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Padding(padding: const EdgeInsets.all(16), child: section),
          ),
        ],
        const SizedBox(height: 20),

        // THE CHART | THE DRIVERS
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ForecastChart(
                    height: _chartHeight,
                    basis: basis,
                    asIs: asIs,
                    withPlan: withPlan,
                    impact: impact,
                    events: widget.events,
                    goals: widget.goals,
                    lowest: summary.lowest,
                    threeMonths: summary.threeMonths,
                    sixMonths: summary.sixMonths,
                    tracking: widget.tracking,
                    actuals: widget.actuals,
                    shown: shownLines,
                    pastMonths: switch (_range) {
                      ForecastRange.oneYear => 6,
                      ForecastRange.twoYears => 12,
                      ForecastRange.fiveYears => 24,
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    key: _pillsKey,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        key: const ValueKey('forecast-range'),
                        spacing: 4,
                        children: [
                          for (final r in ForecastRange.values)
                            ChoiceChip(
                              label: Text(r.label),
                              selected: r == _range,
                              onSelected: (_) =>
                                  setState(() => _range = r), // [STATE]
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              labelStyle: textTheme.labelMedium,
                              side: BorderSide.none,
                              shape: const StadiumBorder(),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      // [LAYOUT] The legend gives way; the pills never do
                      Expanded(
                        child: ForecastLegend(
                          lines: lines,
                          shown: shownLines,
                          onToggle: (l) => setState(
                            () => _picked[l] = !shownLines.contains(l),
                          ), // [STATE]
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              key: _panelKey,
              width: 300, // [LAYOUT] Room for the three "Based on" pills
              child: DriversPanel(
                basis: basis,
                fromData: widget.fromData,
                numbers: widget.numbers,
                onChanged: widget.onNumbersChanged,
                basedOn: widget.basedOn,
                onBasedOnChanged: widget.onBasedOnChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 16),

        // THE ROADMAP: what's next, and the whole path
        ?widget.roadmapSection,
      ],
    );
  }
}

/// The months an average covers, as pills: the last one, 3 or 6.
class BasedOnPills extends StatelessWidget {
  const BasedOnPills({super.key, required this.value, required this.onChanged});

  final int? value; // Null = none: the user typed their own amount
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 2,
      children: [
        for (final (months, label) in const [
          (1, 'Last month'),
          (3, '3 months'),
          (6, '6 months'),
        ])
          ChoiceChip(
            label: Text(label),
            selected: months == value,
            onSelected: (_) => onChanged(months),
            showCheckmark: false,
            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            labelStyle: Theme.of(context).textTheme.labelMedium,
            side: BorderSide.none,
            shape: const StadiumBorder(),
          ),
      ],
    );
  }
}

/// The drivers: what the forecast runs on, beside the chart. "Based on"
/// picks the months the averages cover; take-home, essentials and
/// discretionary can be changed (your number), Accessible today can't.
class DriversPanel extends StatelessWidget {
  const DriversPanel({
    super.key,
    required this.basis,
    required this.fromData,
    required this.numbers,
    required this.onChanged,
    required this.basedOn,
    required this.onBasedOnChanged,
  });

  final ForecastBasis basis; // With your numbers
  final ForecastBasis fromData; // From your data only
  final Map<String, double> numbers;
  final ValueChanged<Map<String, double>> onChanged;
  final int basedOn;
  final ValueChanged<int> onBasedOnChanged;

  Future<void> _edit(
    BuildContext context,
    String key,
    String label,
    double dataValue,
    String help, {
    double scale = 1, // Shown = saved × scale (take-home: 2 paychecks)
  }) async {
    final result = await showDialog<double?>(
      context: context,
      builder: (_) => NumberDialog(
        label: label,
        initial: (numbers[key] ?? dataValue / scale) * scale,
        dataValue: dataValue,
        help: help,
      ),
    );
    if (result == null) return;
    onChanged({
      for (final e in numbers.entries)
        if (e.key != key) e.key: e.value,
      if (!result.isNaN) key: result / scale,
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final window = basedOn == 1 ? 'last month' : 'the last $basedOn months';
    final net = basis.monthlyNet;

    // One driver: label (and pencil when editable), value, where it's from
    Widget driver({
      required String label,
      required double value,
      required String source,
      String? key,
      double? dataValue,
      String? note,
      double scale = 1,
      String? tooltip, // Detail on hover: where the money goes
    }) {
      final mine = key != null && numbers.containsKey(key);
      final body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label left, amount right: a tight, aligned list
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(label, style: textTheme.bodyMedium)),
                Text(
                  formatDollars(value),
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: mine ? palette.cash : null,
                  ),
                ),
                if (key != null) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.edit_outlined, size: 14, color: colors.onSurfaceVariant),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              mine ? 'Your number · data says ${formatDollars(dataValue!)}' : source,
              style: mine ? muted?.copyWith(color: palette.cash) : muted,
            ),
            if (note != null) Text(note, style: muted),
          ],
        ),
      );
      final shown = tooltip == null
          ? body
          : Tooltip(
              message: tooltip,
              waitDuration: const Duration(milliseconds: 300),
              child: body,
            );
      return Column(
        children: [
          const Divider(height: 1),
          key == null
              ? shown
              : InkWell(
                  onTap: () => _edit(
                    context,
                    key,
                    label,
                    dataValue!,
                    source,
                    scale: scale,
                  ),
                  child: shown,
                ),
        ],
      );
    }

    // Where discretionary goes: the top categories, a month on average
    final top = fromData.discretionaryTop;
    final where = top.isEmpty
        ? null
        : 'Where it goes (average a month, $window):\n'
              '${[for (final (name, amount) in top.take(8)) '${formatDollars(amount)}   ${name.replaceAll(' > ', ' › ')}'].join('\n')}'
              '${top.length > 8 ? '\n…and ${top.length - 8} more' : ''}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Drivers', style: textTheme.titleSmall),
        const SizedBox(height: 8),
        Text('Based on', style: muted),
        const SizedBox(height: 4),
        BasedOnPills(
          key: const ValueKey('based-on'),
          value: basedOn,
          onChanged: onBasedOnChanged,
        ),
        const SizedBox(height: 8),
        driver(
          label: 'Accessible today',
          value: basis.startBalance,
          source: 'From your accounts',
        ),
        driver(
          label: 'Take-home pay /mo',
          value: basis.monthlyPay,
          key: 'netPay',
          dataValue: fromData.monthlyPay,
          scale: 2, // Saved per paycheck; a usual month has 2
          source: '2 paychecks, average over $window',
        ),
        driver(
          label: 'Essential expenses /mo',
          value: basis.essentials,
          key: 'essentials',
          dataValue: fromData.essentials,
          source: 'Average of $window',
        ),
        driver(
          label: 'Discretionary spending /mo',
          value: basis.otherSpending,
          key: 'otherSpending',
          dataValue: fromData.otherSpending,
          source: 'Average of $window · hover to see where',
          tooltip: where,
        ),
        const Divider(height: 1),
        const SizedBox(height: 8),
        // LEFT OVER: what a month keeps after essentials and discretionary,
        // by how many paychecks land in it (two months a year have 3)
        Text('Left over in a month', style: muted),
        const SizedBox(height: 4),
        // The usual month leads; the 3-paycheck month (twice a year) is quieter
        for (final (label, value, main) in [
          ('With 2 paychecks', net, true),
          ('With 3 paychecks · twice a year', net + basis.netPay, false),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: main ? textTheme.bodyMedium : muted,
                  ),
                ),
                Text(
                  '${value >= 0 ? '+' : '−'}${formatDollars(value.abs())}',
                  style: (main ? textTheme.bodyMedium : textTheme.bodySmall)
                      ?.copyWith(
                        color: value >= 0 ? palette.good : palette.bad,
                        fontWeight: main ? FontWeight.w700 : FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// This month against a spending target, like a budget category: a thin
/// bar (green under, amber on pace to go over, red over) and "So far $1,840
/// of $2,000 · on pace for $2,280".
class TargetProgress extends StatelessWidget {
  const TargetProgress({
    super.key,
    required this.target,
    required this.spent,
    required this.asOf,
  });

  final double target; // A month
  final double spent; // So far this month
  final DateTime asOf; // How far into the month

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final pace = paceFor(spent, asOf);
    final color = spent > target
        ? palette.bad
        : pace > target
        ? palette.watch
        : palette.good;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: target <= 0 ? 1 : (spent / target).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: colors.surfaceContainerHigh,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${DateFormat('MMM').format(asOf)} so far ${formatDollars(spent)} '
            'of ${formatDollars(target)} · on pace for ${formatDollars(pace)}',
            style: muted?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// The roadmap: Protect → Goals → Build as one path, with today on it, and
/// the goals listed below. The top says what's next; a click on a stop, or on
/// its goal in the list, shows that one's numbers instead.
class RoadmapSection extends StatefulWidget {
  const RoadmapSection({
    super.key,
    required this.stops,
    required this.today,
    required this.onAdd,
    this.suggestions = const [],
    required this.goals,
    required this.firstMonth,
    required this.onGoalsChanged,
    required this.onConfirm,
    this.contributing,
    this.matchPercent,
    this.interest = 0,
    this.jump,
  });

  final ValueNotifier<String?>? jump; // Set to a stop's name to go to it

  final List<RoadStop> stops;
  final double today; // Accessible today
  // Adds a suggested goal, or a new one, to the list; returns its name
  final Future<String?> Function(Goal? suggestion) onAdd;
  final List<Goal> suggestions; // Standard goals not added yet
  final List<GoalStatus> goals; // In priority order, listed below the path
  final DateTime firstMonth; // The earliest date a goal can have
  final ValueChanged<List<Goal>> onGoalsChanged; // The new list, to save
  final void Function(String key, double value) onConfirm; // Saves an answer
  final double? contributing; // % of pay going to the 401(k)
  final double? matchPercent; // % that earns the full match, once confirmed
  final double interest; // Card interest this month

  @override
  State<RoadmapSection> createState() => _RoadmapSectionState();
}

class _RoadmapSectionState extends State<RoadmapSection> {
  String? _picked; // [STATE] The stop clicked, by name; null = the next one
  String? _error; // [STATE] The match typed isn't a percentage
  late final _match = TextEditingController(
    text: widget.matchPercent == null ? '' : _percent(widget.matchPercent!),
  );
  final _scroll = ScrollController(); // For a path wider than the card

  @override
  void didUpdateWidget(RoadmapSection old) {
    super.didUpdateWidget(old);
    // The saved answer arrives after the first draw
    final saved = widget.matchPercent;
    if (saved != null && saved != old.matchPercent) {
      final text = _percent(saved);
      if (_match.text != text) _match.text = text;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.jump?.addListener(_goTo);
    // Asked for before this was drawn: go there once it is
    if (widget.jump?.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goTo());
    }
  }

  /// Shows the stop asked for from elsewhere on the screen, and scrolls to it.
  void _goTo() {
    final name = widget.jump?.value;
    if (name == null || !mounted) return;
    widget.jump!.value = null; // Ready for the next click, even on the same
    setState(() => _picked = name); // [STATE]
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Scrollable.ensureVisible(
      context,
      alignment: 0.1, // [LAYOUT] Near the top, with some air
      duration: Duration(milliseconds: reduce ? 0 : 450),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    widget.jump?.removeListener(_goTo);
    _match.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// 6 → "6", 4.5 → "4.5".
  static String _percent(double v) =>
      v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);

  void _saveMatch() {
    final v = double.tryParse(_match.text.replaceAll('%', '').trim());
    final valid = v != null && v >= 0 && v <= 100;
    setState(() => _error = valid ? null : '0 to 100'); // [STATE]
    if (valid) widget.onConfirm('matchPercent', v);
  }

  // [LAYOUT] From the top: stage name, today's pill, the track, the labels
  static const _height = 196.0;
  static const _pillTop = 40.0;
  static const _trackY = 94.0;
  static const _node = 32.0;

  IconData _iconOf(RoadStop s) =>
      s.state == StopState.done ? Icons.check_rounded : milestoneIcon(s);

  /// Late = the forecast misses it, or gets there after the goal's date.
  bool _late(RoadStop s) =>
      s.state == StopState.ahead &&
      s.check == null &&
      (s.reached == null || !(s.status?.onTrack ?? true));

  @override
  Widget build(BuildContext context) {
    final stops = widget.stops;
    final next = nextStop(stops);
    final picked = stops.indexWhere((s) => s.name == _picked);
    // A goal that's only listed has no stop, but shows its numbers too
    final listed = picked >= 0
        ? null
        : widget.goals
              .where((g) => !g.goal.counted && g.goal.name == _picked)
              .firstOrNull;
    final shown = picked >= 0
        ? picked
        : listed != null
        ? -1
        : next ?? stops.length - 1;
    final stop = listed == null
        ? stops[shown]
        : stopOf(listed, widget.today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _detail(context, stop, isNext: shown == next),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            // [LAYOUT] Every stop keeps its room; many of them scroll
            final needed = stops.length * 118.0;
            if (needed <= box.maxWidth) {
              return _path(context, box.maxWidth, shown, next);
            }
            return Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  width: needed,
                  child: _path(context, needed, shown, next),
                ),
              ),
            );
          },
        ),
        if (widget.goals.isNotEmpty) ...[
          const SizedBox(height: 12),
          GoalsList(
            statuses: widget.goals,
            firstMonth: widget.firstMonth,
            onChanged: widget.onGoalsChanged,
            selected: stop.status,
            onSelect: (g) {
              final i = stops.indexWhere((s) => identical(s.status, g));
              setState(
                () => _picked = i >= 0 ? stops[i].name : g.goal.name,
              ); // [STATE]
            },
          ),
        ],
      ],
    );
  }

  /// Adds a goal to the list and shows it, to decide about the path.
  Future<void> _add(Goal? suggestion) async {
    final name = await widget.onAdd(suggestion);
    if (name != null && mounted) setState(() => _picked = name); // [STATE]
  }

  /// THE ANSWER: the stop's name, whether it's on track, and its numbers
  Widget _detail(BuildContext context, RoadStop s, {required bool isNext}) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final month = DateFormat('MMM yyyy');
    final late = _late(s);

    final listed = s.status != null && !s.status!.goal.counted;
    final (String, Color)? verdict = switch (s.state) {
      _ when listed => ('Not on the path', colors.onSurfaceVariant),
      StopState.done => ('Done', palette.good),
      StopState.ahead when s.check != null => ('To do', palette.watch),
      StopState.unknown when s.check != null => ('To confirm', palette.watch),
      StopState.ahead when s.reached == null => ('Out of reach', palette.watch),
      StopState.ahead when late => ('Late', palette.watch),
      StopState.ahead => ('On track', palette.good),
      _ => null,
    };
    final facts = <(String, String)>[
      if (s.state == StopState.ahead && s.check == null) ...[
        ('To go', formatDollars(math.max(0, s.amount - widget.today))),
        if (s.reached case final date?) ('Expected', month.format(date)),
        if (s.status case final g?) ('Goal date', month.format(g.goal.by)),
        if (s.status case final g? when g.extra > 0)
          ('To make it', '+${formatDollars(g.extra)} /mo'),
      ],
      if (s.check == null && s.state == StopState.done)
        ('Amount', formatDollars(s.amount)),
      if (s.check == RoadCheck.match)
        if (widget.contributing case final share?)
          ('You contribute', '${share.toStringAsFixed(1)}%'),
      if (s.check == RoadCheck.debt && widget.interest > 0)
        ('Card interest this month', formatDollars(widget.interest)),
    ];

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 32,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isNext ? 'Next' : s.stage.label,
              style: textTheme.labelLarge?.copyWith(color: colors.primary),
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  s.name,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (verdict case (final text, final color))
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: color.withValues(alpha: 0.12),
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        text,
                        style: textTheme.labelMedium?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 32,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            for (final (label, value) in facts)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: muted),
                  Text(
                    value,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            if (s.state == StopState.unknown && s.check == null)
              Text('Needs your essential expenses', style: muted),
            // The answers, right here
            if (s.check == RoadCheck.match)
              SizedBox(
                width: 150,
                child: TextField(
                  key: const ValueKey('match-field'),
                  controller: _match,
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _saveMatch(),
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: 'Full match at',
                    suffixText: '%',
                    errorText: _error,
                    suffixIcon: IconButton(
                      tooltip: 'Save',
                      icon: const Icon(Icons.check_rounded, size: 18),
                      onPressed: _saveMatch,
                    ),
                  ),
                ),
              ),
            if (s.check == RoadCheck.debt)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Any debt above 8%?', style: muted),
                  const SizedBox(height: 4),
                  SegmentedButton<bool>(
                    key: const ValueKey('debt-answer'),
                    showSelectedIcon: false,
                    emptySelectionAllowed: true,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: const [
                      ButtonSegment(value: false, label: Text('No')),
                      ButtonSegment(value: true, label: Text('Yes')),
                    ],
                    selected: {
                      if (s.state != StopState.unknown)
                        s.state == StopState.ahead,
                    },
                    onSelectionChanged: (answer) {
                      if (answer.isEmpty) return;
                      widget.onConfirm('highInterestDebt', answer.first ? 1 : 0);
                    },
                  ),
                ],
              ),
            if (listed)
              FilledButton.icon(
                onPressed: () => widget.onGoalsChanged([
                  for (final g in widget.goals)
                    identical(g, s.status)
                        ? g.goal.copyWith(onPath: true)
                        : g.goal,
                ]),
                icon: const Icon(Icons.route_outlined, size: 18),
                label: const Text('Add to path'),
              ),
            // In the corner: the standard goals, or one of your own
            MenuAnchor(
              menuChildren: [
                for (final g in widget.suggestions)
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.add, size: 18),
                    onPressed: () => _add(g),
                    child: Text(g.name),
                  ),
                if (widget.suggestions.isNotEmpty) const Divider(height: 1),
                MenuItemButton(
                  leadingIcon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _add(null),
                  child: const Text('Custom goal'),
                ),
              ],
              builder: (context, controller, _) => FilledButton.tonalIcon(
                onPressed: () =>
                    controller.isOpen ? controller.close() : controller.open(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add goal'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// THE PATH: a lane for each stage, the track filled up to today, the stops
  Widget _path(BuildContext context, double width, int shown, int? next) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final month = DateFormat('MMM yyyy');
    final stops = widget.stops;
    final slot = width / stops.length;
    double centerOf(double i) => (i + 0.5) * slot;
    final here = centerOf(
      roadPosition(stops, widget.today),
    ).clamp(8.0, width).toDouble();
    final stageNow = stops[next ?? stops.length - 1].stage;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return SizedBox(
      height: _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // THE LANES: the current stage in the brand's tint
          Positioned.fill(
            child: Row(
              children: [
                for (final stage in RoadStage.values)
                  if (stops.where((s) => s.stage == stage).length case final n
                      when n > 0)
                    SizedBox(
                      width: slot * n,
                      child: Container(
                        margin: EdgeInsets.only(
                          right: stage == RoadStage.build ? 0 : 6,
                        ),
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                        alignment: Alignment.topLeft,
                        decoration: BoxDecoration(
                          color: stage == stageNow
                              ? colors.primary.withValues(alpha: 0.07)
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          stage.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelLarge?.copyWith(
                            color: stage == stageNow
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),

          // THE TRACK, filled up to today once when the screen opens
          Positioned(
            left: 14,
            right: slot / 2,
            top: _trackY - 3,
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: colors.outlineVariant,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: here),
              duration: Duration(milliseconds: reduce ? 0 : 900),
              curve: Curves.easeOutCubic,
              builder: (context, x, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: math.min(14, x),
                    top: _trackY - 3,
                    width: math.max(0, x - 14),
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  // Today: the stem down from its pill
                  Positioned(
                    left: x - 1,
                    top: _pillTop + 20,
                    child: Container(
                      width: 2,
                      height: _trackY - _pillTop - 20,
                      color: colors.primary,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _pillTop,
                    height: 40,
                    child: CustomSingleChildLayout(
                      delegate: _CenteredAt(x),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colors.primary,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          child: Text(
                            'You are here · ${formatDollars(widget.today)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.onPrimary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // THE STOPS: done is filled, the next one ringed, the rest quiet
          for (final (i, s) in stops.indexed) ...[
            Positioned(
              left: centerOf(i.toDouble()) - _node / 2,
              top: _trackY - _node / 2,
              child: Container(
                width: _node,
                height: _node,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.state == StopState.done
                      ? colors.primary
                      : colors.surfaceContainerLowest,
                  border: Border.all(
                    color: s.state == StopState.done || i == next
                        ? colors.primary
                        : colors.outlineVariant,
                    width: i == next ? 3 : 2,
                  ),
                ),
                child: Icon(
                  _iconOf(s),
                  size: 16,
                  color: s.state == StopState.done
                      ? colors.onPrimary
                      : i == next
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
              ),
            ),
            Positioned(
              left: i * slot + 4,
              top: _trackY + _node / 2 + 10,
              width: slot - 8,
              child: Column(
                children: [
                  Text(
                    s.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: i == shown ? FontWeight.w700 : null,
                    ),
                  ),
                  Text(
                    switch (s.state) {
                      StopState.done => 'Done',
                      StopState.ahead when s.check != null => 'To do',
                      StopState.ahead =>
                        s.reached == null
                            ? 'Out of reach'
                            : month.format(s.reached!),
                      StopState.suggested => '+ Add',
                      StopState.later => 'Later',
                      StopState.unknown => s.check == null ? '—' : 'Confirm',
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: s.state == StopState.done
                          ? palette.good
                          : _late(s) || s.check != null
                          ? palette.watch
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (s.amount > 0 && s.state != StopState.suggested)
                    Text(
                      formatShortDollars(s.amount),
                      style: muted,
                      maxLines: 1,
                    ),
                ],
              ),
            ),
          ],

          // On top: each stop's whole column can be clicked
          for (final (i, s) in stops.indexed)
            Positioned(
              left: i * slot,
              top: _trackY - _node / 2 - 6,
              width: slot - 6,
              bottom: 4,
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  button: true,
                  selected: i == shown,
                  label: s.name,
                  child: InkWell(
                    key: ValueKey('stop-$i'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _picked = s.name), // [STATE]
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centers its child on [x], kept inside the space it has.
class _CenteredAt extends SingleChildLayoutDelegate {
  const _CenteredAt(this.x);

  final double x;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (x - child.width / 2)
        .clamp(0.0, math.max(0.0, size.width - child.width))
        .toDouble(),
    0,
  );

  @override
  bool shouldRelayout(_CenteredAt old) => old.x != x;
}

/// The lines of the forecast chart. Each can be shown or hidden.
enum ForecastLine {
  actual('Actual'),
  forecast('Forecast'),
  tracked('Tracked plan'),
  withoutPlan('Without your plan');

  const ForecastLine(this.label);
  final String label;

  /// How it's drawn: solid = real or committed, dashed = not certain.
  (Color, bool dashed) styleOf(BuildContext context) {
    final palette = AppColors.of(context);
    return switch (this) {
      actual => (palette.cash, false),
      forecast => (palette.cash, true),
      tracked => (palette.plan, false),
      withoutPlan => (palette.balance, true),
    };
  }
}

/// The chart's legend, and its switches: a click hides or shows a line.
class ForecastLegend extends StatelessWidget {
  const ForecastLegend({
    super.key,
    required this.lines,
    required this.shown,
    required this.onToggle,
  });

  final List<ForecastLine> lines; // The ones that apply now
  final Set<ForecastLine> shown;
  final ValueChanged<ForecastLine> onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]

    Widget dash(Color color, double width) => Container(
      width: width,
      height: 3,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final line in lines)
          () {
            final (color, dashed) = line.styleOf(context);
            final on = shown.contains(line);
            return Tooltip(
              message: on ? 'Hide' : 'Show',
              child: InkWell(
                key: ValueKey('line-${line.name}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => onToggle(line),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Opacity(
                    opacity: on ? 1 : 0.4, // [STYLING] Dimmed when hidden
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dashed) ...[
                          dash(color, 6),
                          const SizedBox(width: 2),
                          dash(color, 6),
                        ] else
                          dash(color, 14),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            line.label,
                            style: textTheme.labelMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}

/// Accessible on one timeline: what happened (solid), today, and where it's
/// heading (dashed), with the tracked plan over both. The gap between actual
/// and plan is green when ahead, red when behind. Plus the 3- and 6-month
/// emergency fund lines, goals, and a crosshair with every value.
class ForecastChart extends StatefulWidget {
  const ForecastChart({
    super.key,
    required this.basis,
    required this.asIs,
    this.withPlan,
    this.impact,
    required this.lowest,
    this.threeMonths,
    this.sixMonths,
    this.events = const [],
    this.goals = const [],
    this.actuals = const {},
    this.tracking,
    this.shown = const {ForecastLine.actual, ForecastLine.forecast},
    this.pastMonths = 6,
    this.height = 330,
  });

  final double height; // Set to line up with the Drivers panel
  final List<(DateTime, String)> events; // Plan starts, marked on the line
  final List<GoalStatus> goals; // Flags: each goal's amount at its date
  final ForecastBasis basis;
  final List<ForecastMonth> asIs;
  final List<ForecastMonth>? withPlan;
  final PlanImpact? impact; // A drop is shaded and named
  final ForecastMonth lowest;
  final DateTime? threeMonths, sixMonths;
  final Map<DateTime, double> actuals; // Month → Accessible at its end
  final Tracking? tracking; // The plan being tracked
  final Set<ForecastLine> shown; // The lines to draw
  final int pastMonths; // How far back it goes

  @override
  State<ForecastChart> createState() => _ForecastChartState();
}

class _ForecastChartState extends State<ForecastChart> {
  int? _hover; // [STATE] The month under the pointer

  static const _scaleWidth = 64.0; // [LAYOUT] The dollar scale, at the right
  static const _monthsHeight = 24.0; // [LAYOUT] The months, at the bottom

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final basis = widget.basis;
    final main = widget.withPlan ?? widget.asIs;
    final last = main.length;

    // THE TIMELINE: 0 is today, −1 the end of last month, 1 the end of next
    DateTime monthAt(int i) => DateTime(basis.start.year, basis.start.month + i);
    int at(DateTime month) =>
        (month.year - basis.start.year) * 12 + month.month - basis.start.month;

    // What happened, up to today. It reaches back to the tracked plan's start.
    final t = widget.tracking;
    final planStart = t == null ? null : at(t.startMonth) - 1;
    final back = math.max(widget.pastMonths, -(planStart ?? 0));
    final actual = <int, double>{
      for (var i = -back; i < 0; i++)
        if (widget.actuals[monthAt(i)] case final v?) i: v,
      0: basis.startBalance,
    };
    Map<int, double> line(List<ForecastMonth> f) => {
      0: basis.startBalance,
      for (final (i, m) in f.indexed) i + 1: m.balance,
    };
    final ahead = line(main);
    final withoutPlan = widget.withPlan == null ? null : line(widget.asIs);

    // The tracked plan, from the balance of the day it began
    final shift = t?.startShift(widget.actuals) ?? 0;
    final tracked = <int, double>{
      if (t?.startBalance case final v? when planStart! <= last)
        planStart: v + shift,
      if (t != null)
        for (final e in t.expected.entries)
          if (at(e.key) <= last) at(e.key): e.value + shift,
    };

    final first = [...actual.keys, ...tracked.keys].reduce(math.min);
    final hover = _hover == null || _hover! < first || _hover! > last
        ? null
        : _hover;
    bool on(ForecastLine l) => widget.shown.contains(l);

    // Finished months under the tracked plan: the gap to fill, by verdict
    final judged = [
      for (final i in tracked.keys.toList()..sort())
        if (i < 0 && actual.containsKey(i)) i,
    ];
    final showGap =
        judged.length > 1 &&
        on(ForecastLine.actual) &&
        on(ForecastLine.tracked);
    final gapColor =
        showGap && actual[judged.last]! >= tracked[judged.last]!
        ? palette.good
        : palette.bad;

    // Goals within the range: a flag at their total amount on their date
    final flags = [
      for (final g in widget.goals)
        if (main.indexWhere((m) => m.month == g.goal.by) case final i
            when i >= 0)
          (i + 1, g),
    ];
    final three = basis.essentials * 3, six = basis.essentials * 6;
    final values = [
      0.0,
      six,
      if (on(ForecastLine.actual)) ...actual.values,
      if (on(ForecastLine.forecast)) ...ahead.values,
      if (on(ForecastLine.tracked)) ...tracked.values,
      if (on(ForecastLine.withoutPlan)) ...?withoutPlan?.values,
      for (final (_, g) in flags) g.cumulative,
    ];
    final low = values.reduce(math.min), high = values.reduce(math.max);
    final step = NetWorthTrend.niceStep(math.max(high - low, 1) / 4);
    final minY = (low / step).floor() * step.toDouble();
    final maxY = (high / step).ceil() * step.toDouble();

    int indexOf(DateTime? month) =>
        month == null ? -1 : main.indexWhere((m) => m.month == month) + 1;
    final marked =
        {
            indexOf(widget.lowest.month),
            indexOf(widget.threeMonths),
            indexOf(widget.sixMonths),
            indexOf(widget.impact?.drop),
          }
          ..remove(-1)
          ..remove(0);

    List<FlSpot> spotsOf(Map<int, double> v) => [
      for (final i in v.keys.toList()..sort()) FlSpot(i.toDouble(), v[i]!),
    ];

    LineChartBarData bar(
      ForecastLine which,
      Map<int, double> v, {
      double width = 2.4,
      double fade = 0, // [STYLING] The soft fade under it
      Set<int> dots = const {},
    }) {
      final (color, dashed) = which.styleOf(context);
      final show = on(which);
      return LineChartBarData(
        spots: spotsOf(v),
        show: show,
        color: color,
        barWidth: width,
        dashArray: dashed ? [6, 4] : null,
        isStrokeCapRound: !dashed,
        belowBarData: BarAreaData(
          show: fade > 0,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: fade), color.withValues(alpha: 0)],
          ),
        ),
        dotData: FlDotData(
          checkToShowDot: (spot, _) =>
              spot.x.round() == hover || dots.contains(spot.x.round()),
          getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
            radius: 4.5,
            color: color,
            strokeWidth: 2,
            strokeColor: colors.surfaceContainerLowest,
          ),
        ),
      );
    }

    // An invisible line: the crosshair follows it, and the gap fills between
    LineChartBarData unseenSpots(List<FlSpot> spots) => LineChartBarData(
      spots: spots,
      color: Colors.transparent,
      barWidth: 0,
      dotData: const FlDotData(show: false),
    );
    LineChartBarData unseen(Map<int, double> v) => unseenSpots(spotsOf(v));

    // The drops the plan causes: the area between the level and the line,
    // from where the line crosses it down to where it crosses back
    final level = widget.impact?.level;
    final floor = level == null ? 0.0 : basis.essentials * level;
    final dropColor = level != null && level <= 1 ? palette.bad : palette.watch;
    bool under(int i) =>
        level != null &&
        ahead[i]! < floor &&
        (withoutPlan?[i] ?? ahead[i]!) >= floor;
    // Where the line between months i and i + 1 meets the level
    double crossing(int i) =>
        i + (ahead[i]! - floor) / (ahead[i]! - ahead[i + 1]!);
    final drops = <List<FlSpot>>[];
    for (var i = 1; i <= last; i++) {
      if (!under(i)) continue;
      final area = [
        if (ahead[i - 1]! >= floor) FlSpot(crossing(i - 1), floor),
      ];
      while (i <= last && under(i)) {
        area.add(FlSpot(i.toDouble(), ahead[i]!));
        i++;
      }
      if (i <= last && ahead[i]! >= floor) {
        area.add(FlSpot(crossing(i - 1), floor));
      }
      if (area.length > 1) drops.add(area);
    }
    if (!on(ForecastLine.forecast)) drops.clear();
    final firstDrop = 1 + (showGap ? 2 : 0); // Their place among the lines

    final track = <int, double>{};
    for (var i = first; i <= last; i++) {
      track[i] = i > 0
          ? ahead[i]!
          : actual[i] ?? track[i - 1] ?? tracked[i] ?? basis.startBalance;
    }
    final trackBar = unseen(track);

    HorizontalLine safetyLine(double y, String label, Color color) =>
        HorizontalLine(
          y: y,
          color: color.withValues(alpha: 0.7),
          strokeWidth: 1,
          dashArray: [2, 4],
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.topRight,
            padding: const EdgeInsets.only(right: 4, bottom: 2),
            labelResolver: (_) => label,
            style: muted?.copyWith(
              color: color,
              background: Paint()..color = colors.surfaceContainerLowest,
            ),
          ),
        );

    VerticalLine mark(
      int i,
      String? label, {
      required Color color,
      List<int>? dashes,
      Alignment alignment = Alignment.topRight,
    }) => VerticalLine(
      x: i.toDouble(),
      color: color.withValues(alpha: 0.6),
      strokeWidth: 1,
      dashArray: dashes,
      label: VerticalLineLabel(
        show: label != null,
        alignment: alignment,
        padding: const EdgeInsets.only(left: 4, top: 2, bottom: 4),
        labelResolver: (_) => label ?? '',
        style: muted?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          background: Paint()..color = colors.surfaceContainerLowest,
        ),
      ),
    );

    /// The value card: the month, then every line's value there.
    LineTooltipItem card(int i) {
      final base = tooltipTextStyle(context).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      final quiet = base.copyWith(
        color: colors.onInverseSurface.withValues(alpha: 0.75),
      );
      final bold = base.copyWith(fontWeight: FontWeight.w700);
      final now = i > 0 ? ahead[i] : actual[i];
      final plan = tracked[i];
      final other = i > 0 ? withoutPlan : null;
      final month = i > 0 ? main[i - 1] : null;
      final goals = [
        for (final (k, g) in flags)
          if (k == i) g,
      ];
      TextSpan row(String label, double v) => TextSpan(
        children: [
          TextSpan(text: '\n$label  ', style: quiet),
          TextSpan(text: formatDollars(v), style: bold),
        ],
      );
      return LineTooltipItem(
        i == 0 ? 'Today' : DateFormat('MMMM yyyy').format(monthAt(i)),
        bold,
        textAlign: TextAlign.left,
        children: [
          if (now != null) row(i > 0 ? 'Forecast' : 'Actual', now),
          if (plan != null) row(ForecastLine.tracked.label, plan),
          // Today's month isn't over: nothing to compare yet
          if (now != null && plan != null && i != 0)
            TextSpan(
              text:
                  '\n${formatDollars((now - plan).abs())} '
                  '${now >= plan ? 'above' : 'below'} plan',
              style: bold,
            ),
          if (other != null) row(ForecastLine.withoutPlan.label, other[i]!),
          if (month?.monthsCovered case final m?)
            TextSpan(
              text: '\nCovers ${formatMonthsCovered(m)} months',
              style: quiet,
            ),
          if (month != null && month.paychecks >= 3)
            TextSpan(text: '\n3 paychecks', style: quiet),
          for (final g in goals)
            TextSpan(
              text:
                  '\n${g.goal.name}: ${formatDollars(g.cumulative)}'
                  '${g.onTrack ? ' · on track' : ' · short ${formatDollars(g.shortBy)}'}',
              style: quiet,
            ),
        ],
      );
    }

    /// Names for the marks: a drop, the goals, then the milestones. Each goes
    /// above or below its mark; one that would cover another is left to the
    /// value card. [size] is the whole chart's, scales included.
    List<Widget> markLabels(Size size) {
      final plotWidth = size.width - _scaleWidth;
      final plotHeight = size.height - _monthsHeight;
      double xOf(int i) => (i - first) / (last - first) * plotWidth;
      double yOf(double v) => (maxY - v) / (maxY - minY) * plotHeight;

      final names = <(int, double, String, Color, bool)>[
        if (on(ForecastLine.forecast) && level != null)
          if (indexOf(widget.impact?.drop) case final i when i > 0)
            (
              i,
              ahead[i]!,
              level == 0
                  ? 'Out of money'
                  : 'Below $level ${level == 1 ? 'month' : 'months'}',
              dropColor,
              true,
            ),
        for (final (i, g) in flags)
          (
            i,
            g.cumulative,
            g.goal.name,
            g.onTrack ? palette.good : palette.watch,
            true, // Below, clear of the lines
          ),
        if (on(ForecastLine.forecast))
          for (final (month, name) in [
            (widget.threeMonths, '3 months reached'),
            (widget.sixMonths, '6 months reached'),
            (widget.lowest.month, 'Tightest month'),
          ])
            if (indexOf(month) case final i when i > 0)
              (i, ahead[i]!, name, colors.onSurface, false),
      ];

      // The emergency fund lines' own labels, at the right, are already there
      final taken = <Rect>[
        if (basis.essentials > 0)
          for (final v in [three, six])
            Rect.fromLTWH(plotWidth - 72, yOf(v) - 20, 72, 20),
      ];
      final labels = <Widget>[];
      for (final (i, value, name, color, below) in names) {
        final style = textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        );
        final painter = TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final width = math.min(painter.width + 9, math.min(180.0, plotWidth));
        final height = painter.height + 2;
        painter.dispose();
        final left = (xOf(i) - width / 2)
            .clamp(0.0, plotWidth - width)
            .toDouble();
        Rect spot(bool under) => Rect.fromLTWH(
          left,
          under ? yOf(value) + 8 : yOf(value) - 8 - height,
          width,
          height,
        );
        for (final place in [spot(below), spot(!below)]) {
          if (place.top < 0 || place.bottom > plotHeight) continue;
          if (taken.any((t) => t.overlaps(place))) continue;
          taken.add(place);
          labels.add(
            Positioned.fromRect(
              rect: place,
              child: IgnorePointer(
                child: ColoredBox(
                  color: colors.surfaceContainerLowest.withValues(alpha: 0.85),
                  child: Center(
                    child: Text(
                      name,
                      style: style,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          );
          break;
        }
      }
      return labels;
    }

    final span = last - first;
    final every = span <= 18 ? 3 : span <= 36 ? 6 : 12; // Months per label

    return SizedBox(
      height: widget.height, // [LAYOUT] Ends level with the Drivers panel
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              child: LineChart(
                LineChartData(
                  minX: first.toDouble(),
                  maxX: last.toDouble(),
                  minY: minY,
                  maxY: maxY,
                  borderData: FlBorderData(show: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: step,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: colors.outlineVariant.withValues(alpha: 0.5),
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _scaleWidth,
                        interval: step,
                        getTitlesWidget: (v, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            '${v < 0 ? '−' : ''}${formatShortDollars(v)}',
                            style: muted,
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _monthsHeight,
                        interval: 1,
                        getTitlesWidget: (v, meta) {
                          final i = v.round();
                          if (v != i || i % every != 0) return const SizedBox.shrink();
                          return SideTitleWidget(
                            meta: meta,
                            fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                            child: Text(
                              i == 0
                                  ? 'Today'
                                  : DateFormat(every == 3 ? 'MMM' : 'MMM yy')
                                      .format(monthAt(i)),
                              style: i == 0
                                  ? muted?.copyWith(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w600,
                                    )
                                  : muted,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  extraLinesData: ExtraLinesData(
                    verticalLines: [
                      // Today, between what happened and what's ahead
                      if (first < 0) mark(0, null, color: colors.outline),
                      // Where the tracked plan begins
                      if (planStart != null &&
                          planStart >= first &&
                          planStart <= last &&
                          on(ForecastLine.tracked))
                        mark(
                          planStart,
                          'Plan starts',
                          color: palette.plan,
                          dashes: [3, 3],
                          alignment: Alignment.bottomRight,
                        ),
                      // Where each of Your plan's items starts
                      for (final (start, label) in widget.events)
                        if (indexOf(start) > 0)
                          mark(
                            indexOf(start),
                            label,
                            color: palette.cash,
                            dashes: [3, 3],
                          ),
                      // The crosshair
                      if (hover != null) mark(hover, null, color: colors.onSurface),
                    ],
                    horizontalLines: [
                      if (basis.essentials > 0) ...[
                        safetyLine(three, '3 months', palette.watch),
                        safetyLine(six, '6 months', palette.good),
                      ],
                      if (minY < 0) HorizontalLine(y: 0, color: colors.outline),
                    ],
                  ),
                  // The crosshair moves month by month; one card shows every value
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: false,
                    touchSpotThreshold: 1000, // Always the nearest month
                    touchCallback: (event, response) {
                      final spots = event.isInterestedForInteractions
                          ? response?.lineBarSpots
                          : null;
                      int? next;
                      for (final s in spots ?? const <LineBarSpot>[]) {
                        if (s.barIndex == 0) next = s.x.round();
                      }
                      if (next != _hover) setState(() => _hover = next); // [STATE]
                    },
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => tooltipColor(context),
                      maxContentWidth: 260,
                      fitInsideHorizontally: true, // [LAYOUT] Never cut at an edge
                      fitInsideVertically: true,
                      getTooltipItems: (touched) => [
                        for (final s in touched) card(s.x.round()),
                      ],
                    ),
                  ),
                  showingTooltipIndicators: [
                    if (hover != null)
                      ShowingTooltipIndicators([
                        LineBarSpot(trackBar, 0, trackBar.spots[hover - first]),
                      ]),
                  ],
                  betweenBarsData: [
                    if (showGap)
                      BetweenBarsData(
                        fromIndex: 1,
                        toIndex: 2,
                        color: gapColor.withValues(alpha: 0.16),
                      ),
                    for (var k = 0; k < drops.length; k++)
                      BetweenBarsData(
                        fromIndex: firstDrop + 2 * k,
                        toIndex: firstDrop + 2 * k + 1,
                        color: dropColor.withValues(alpha: 0.28),
                      ),
                  ],
                  lineBarsData: [
                    trackBar, // First: the crosshair counts on it
                    if (showGap) ...[
                      unseen({for (final i in judged) i: actual[i]!}),
                      unseen({for (final i in judged) i: tracked[i]!}),
                    ],
                    for (final area in drops) ...[
                      unseenSpots([for (final p in area) FlSpot(p.x, floor)]),
                      unseenSpots(area),
                    ],
                    if (withoutPlan != null)
                      bar(ForecastLine.withoutPlan, withoutPlan, width: 1.8),
                    if (tracked.isNotEmpty)
                      bar(ForecastLine.tracked, tracked, width: 2),
                    bar(ForecastLine.forecast, ahead, fade: 0.06, dots: marked),
                    bar(
                      ForecastLine.actual,
                      actual,
                      width: 2.8,
                      fade: 0.18,
                      dots: const {0}, // Today
                    ),
                    // The goal flags: dots only, green when on track, amber if short
                    if (flags.isNotEmpty)
                      LineChartBarData(
                        spots: [
                          for (final (i, g) in flags)
                            FlSpot(i.toDouble(), g.cumulative),
                        ],
                        barWidth: 0,
                        color: Colors.transparent,
                        dotData: FlDotData(
                          getDotPainter: (spot, percent, bar, index) =>
                              FlDotSquarePainter(
                                size: 10,
                                color: flags[index].$2.onTrack
                                    ? palette.good
                                    : palette.watch,
                                strokeWidth: 2,
                                strokeColor: colors.surfaceContainerLowest,
                              ),
                        ),
                      ),
                  ],
                ),
            ),
            ),
            // The value card says it all while the pointer is on the chart
            if (hover == null) ...markLabels(box.biggest),
          ],
        ),
      ),
    );
  }
}

/// What a waterfall step represents, which decides its color and direction.
enum FlowKind {
  total, // A balance: a full bar (Start, Available)
  inflow, // Money in: rises from the running balance
  outflow, // Money out: falls from the running balance
  saving, // Money out to savings (contributions): falls, in the savings color
  subtotal, // A result shown for reference (Take-home): from the start level
  change, // Net Change in Cash: from the start level up (or down)
}

/// One step of the waterfall: a balance, money in, money out, or a result.
class FlowStep {
  const FlowStep(
    this.label,
    this.amount,
    this.kind, {
    this.stage = 0,
    this.essentialPart = 0,
    this.essentialParts = const [],
    this.discretionaryParts = const [],
    this.parts = const [],
    this.allRequired = false,
  });

  final bool allRequired; // All of it must be paid: gray, like the deductions

  final List<CategoryTotal> parts; // What's inside; empty = a balance

  /// For Expenses: what's inside each of the bar's two parts.
  final List<CategoryTotal> essentialParts, discretionaryParts;

  final String label;
  final double amount; // Positive, except a change, which keeps its sign
  final FlowKind kind;
  final int stage; // The statement block: 0 none, 1 Pay, 2 Spending, 3 Result

  /// For Expenses: how much of [amount] is essential. The bar shows it as
  /// its own colored part, on top; the rest is discretionary.
  final double essentialPart;
}

/// The names of the statement's blocks, shown above their shaded bands.
const flowStageNames = {1: 'Pay', 2: 'Spending', 3: 'Result'};

/// A month's waterfall, in the same three blocks as the statement:
/// Start → Pay (gross, deductions) → Spending (take-home, where it went)
/// → Result (net change, available balance). Empty steps are left out.
List<FlowStep> cashFlowSteps(
  MonthDetail month, {
  bool projected = false,
  bool inProgress = false,
}) {
  final contributions =
      month.deductionsFor(PayGroup.retirement) +
      month.deductionsFor(PayGroup.hsa);
  final change = month.endingBalance - month.startingBalance;
  String payday(Paycheck p) => 'Paid ${DateFormat('MMM d').format(p.payDate)}';
  return [
    FlowStep(
      projected && !inProgress ? 'Available' : 'Start',
      month.startingBalance,
      FlowKind.total,
    ),
    // 1. PAY
    if (month.grossIncome > 0)
      FlowStep(
        'Gross',
        month.grossIncome,
        FlowKind.inflow,
        stage: 1,
        parts: [
          for (final p in month.paychecks) CategoryTotal(payday(p), p.gross),
        ],
      ),
    if (month.deductionsFor(PayGroup.taxes) > 0)
      FlowStep(
        'Taxes',
        month.deductionsFor(PayGroup.taxes),
        FlowKind.outflow,
        stage: 1,
        parts: month.deductionItems(PayGroup.taxes),
      ),
    if (month.deductionsFor(PayGroup.insurance) > 0)
      FlowStep(
        'Insurance',
        month.deductionsFor(PayGroup.insurance),
        FlowKind.outflow,
        stage: 1,
        parts: month.deductionItems(PayGroup.insurance),
      ),
    if (contributions > 0)
      FlowStep(
        'Savings',
        contributions,
        FlowKind.saving,
        stage: 1,
        parts: [
          ...month.deductionItems(PayGroup.retirement),
          ...month.deductionItems(PayGroup.hsa),
        ],
      ),
    // 2. SPENDING
    if (month.income > 0)
      FlowStep(
        'Take-home',
        month.income,
        FlowKind.subtotal,
        stage: 2,
        parts: [
          for (final p in month.paychecks) CategoryTotal(payday(p), p.netPay),
        ],
      ),
    if (month.otherIncomeTotal > 0)
      FlowStep(
        'Other',
        month.otherIncomeTotal,
        FlowKind.inflow,
        stage: 2,
        parts: month.otherIncome,
      ),
    if (month.loansTotal > 0)
      FlowStep(
        'Loans',
        month.loansTotal,
        FlowKind.outflow,
        stage: 2,
        allRequired: month.loans.every(
          (l) => l.extraPrincipal == 0 && (l.paymentEssential || l.payment == 0),
        ),
        parts: [
          for (final l in month.loans) ...[
            if (l.payment > 0) CategoryTotal('${l.name} payment', l.payment),
            if (l.extraPrincipal > 0)
              CategoryTotal('${l.name} extra principal', l.extraPrincipal),
          ],
        ],
      ),
    // Expenses: with essentials marked, the bar is split into its essential
    // part (top) and its discretionary part.
    if (month.categorySpendsTotal > 0)
      FlowStep(
        'Expenses',
        month.categorySpendsTotal,
        FlowKind.outflow,
        stage: 2,
        essentialPart: month.essentialSpendsTotal,
        essentialParts: [
          for (final g in groupExpenses([
            for (final s in month.categorySpends)
              if (s.essential) s,
          ]))
            // "Rent" says more than "Housing" when it's all there is
            CategoryTotal(
              g.items.length == 1 ? g.items.single.name : g.name,
              g.total,
            ),
        ],
        discretionaryParts: [
          for (final g in groupExpenses([
            for (final s in month.categorySpends)
              if (!s.essential) s,
          ]))
            CategoryTotal(g.name, g.total),
        ],
        parts: [
          for (final g in groupExpenses(month.categorySpends))
            CategoryTotal(g.name, g.total),
        ],
      ),
    if (month.transfersTotal != 0)
      FlowStep(
        'Transfers',
        month.transfersTotal.abs(),
        month.transfersTotal > 0 ? FlowKind.outflow : FlowKind.inflow,
        stage: 2,
        parts: [
          for (final t in month.transferEntries.isEmpty
              ? month.transfers
              : month.transferEntries)
            CategoryTotal(
              t.name,
              month.transfersTotal > 0 ? t.amount : -t.amount,
            ),
        ],
      ),
    // 3. RESULT
    FlowStep('Net change', change, FlowKind.change, stage: 3),
    FlowStep(
      projected ? 'Projected' : 'Available',
      month.endingBalance,
      FlowKind.total,
      stage: 3,
    ),
  ];
}

/// The expenses in mind for a month, told in four steps: what's left of the
/// target (big), what it leaves to keep, one bar with its parts named, and a
/// clean list. A row under the pointer lights its slice. Add and edit happen
/// in place.
class PlannedSpendingCard extends StatefulWidget {
  const PlannedSpendingCard({
    super.key,
    required this.month,
    required this.expenses,
    required this.estimate,
    required this.basedOn,
    required this.onBasedOn,
    required this.takeHome,
    required this.netChange,
    required this.categories,
    required this.onChanged,
    required this.onMove,
    required this.onOpenTarget,
    this.target,
    this.actual,
    this.planCategory,
    this.latestMonth,
  });

  final String? planCategory; // Opens ready to plan this category
  final DateTime? latestMonth; // The newest complete one: "Same as …"

  final DateTime month; // Its 1st day
  final List<PlannedExpense> expenses; // This month's, in priority order
  final EverydayEstimate estimate; // Everyday spending, from the data
  final int basedOn; // Months the estimate covers
  final ValueChanged<int> onBasedOn;
  final double takeHome; // The month's
  final double netChange; // The month's, with what's planned
  final List<String> categories; // The Sheet's discretionary categories
  final double? target; // The tracked discretionary target
  final MonthDetail? actual; // Given = the month is under way
  final ValueChanged<List<PlannedExpense>> onChanged; // The month's new list
  final ValueChanged<PlannedExpense> onMove; // To the next month
  final VoidCallback onOpenTarget; // Where the target is set

  @override
  State<PlannedSpendingCard> createState() => _PlannedSpendingCardState();
}

class _PlannedSpendingCardState extends State<PlannedSpendingCard> {
  bool _adding = false; // [STATE] The empty form is open
  String? _category; // [STATE] What the empty form starts with
  String? _typing; // [STATE] Everyday's category to type in, for a moment
  PlannedExpense? _editing; // [STATE] The expense being edited
  bool _everyday = false; // [STATE] Everyday's total is being edited
  bool _categories = false; // [STATE] Everyday is open, by category
  bool _how = false; // [STATE] How "You'd keep" is worked out is showing
  PlannedExpense? _hot; // [STATE] The row under the pointer

  @override
  void initState() {
    super.initState();
    if (widget.planCategory case final category?) _open(category);
  }

  @override
  void didUpdateWidget(PlannedSpendingCard old) {
    super.didUpdateWidget(old);
    final category = widget.planCategory;
    if (category != null && category != old.planCategory) _open(category);
  }

  /// Gets ready to plan [category], right where its amount lives: its own
  /// item, everyday spending, or a new expense.
  void _open(String category) {
    bool inside(String path) =>
        path == category || path.startsWith('$category > ');
    _adding = false;
    _editing = null;
    _everyday = false;
    final items = [
      for (final e in widget.expenses)
        if (e.isItem && e.on && inside(e.category)) e,
    ];
    final spends = [
      for (final s in widget.estimate.spends)
        if (inside(s.path.join(' > '))) s.path.join(' > '),
    ];
    if (items.length == 1) {
      _editing = items.single;
    } else if (items.isEmpty && spends.isEmpty) {
      _adding = true;
      _category = category;
    } else if (items.isEmpty) {
      _categories = true;
      _typing = spends.first;
      // Only to get there: after that, the user moves around freely
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _typing = null); // [STATE]
      });
    }
  }

  void _close() => setState(() {
    _adding = false;
    _category = null;
    _editing = null;
    _everyday = false;
    _hot = null;
  }); // [STATE]

  /// Replaces [old] with [now], in the same place. No [old] = a new one;
  /// no [now] = removed.
  void _replace(PlannedExpense? old, PlannedExpense? now) {
    _close();
    widget.onChanged([
      for (final e in widget.expenses)
        if (!identical(e, old)) e else ?now,
      if (old == null) ?now,
    ]);
  }

  /// Sets the user's amounts for some of everyday's categories; null goes
  /// back to the usual one. They take the place of an own total.
  void _limit(Map<String, double?> amounts) => widget.onChanged([
    for (final e in widget.expenses)
      if (!e.isEveryday && !(e.isLimit && amounts.containsKey(e.category))) e,
    for (final e in amounts.entries)
      if (e.value case final amount?)
        PlannedExpense(
          name: '',
          category: e.key,
          amount: amount,
          month: widget.month,
        ),
  ]);

  /// Drops [e] in [at]'s place: below it when it came from above.
  void _drop(PlannedExpense e, PlannedExpense at) {
    final list = [...widget.expenses];
    final from = list.indexWhere((x) => identical(x, e));
    final to = list.indexWhere((x) => identical(x, at));
    if (from < 0 || to < 0) return;
    list
      ..removeAt(from)
      ..insert(to, e);
    _close();
    widget.onChanged(list);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final target = widget.target;
    final underWay = widget.actual != null;
    final own = widget.expenses.where((e) => e.isEveryday).firstOrNull;
    final placed = placeExpenses(
      widget.expenses,
      everyday: own?.amount ?? widget.estimate.amount,
      target: target,
      actual: widget.actual,
    );
    final counted = placed.where((p) => p.counted);
    final total = counted.fold(0.0, (sum, p) => sum + p.amount);
    final left = (target ?? 0) - total;
    final everyday = placed.first.amount;
    final keep = widget.netChange;

    // The bar: what was bought first, so its color runs without gaps
    final slices = <_PlannedSlice>[];
    var end = 0.0;
    for (final p in [
      for (final p in counted)
        if (p.expense == null) p,
      for (final p in counted)
        if (p.bought) p,
      for (final p in counted)
        if (p.expense != null && !p.bought) p,
    ]) {
      slices.add((
        from: end,
        to: end + p.amount,
        // Under way, what isn't paid yet is lighter
        paid: end + (underWay ? p.spent : p.amount),
        color: p.expense == null ? palette.flowDeduction : colors.primary,
        dim: _hot != null && !identical(p.expense, _hot),
      ));
      end += p.amount;
    }
    final paid = counted.skip(1).fold(0.0, (sum, p) => sum + p.spent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: CardTitle('Planned spending')),
            if (target == null)
              FilledButton.tonal(
                onPressed: widget.onOpenTarget,
                child: const Text('Set target'),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // THE ANSWER: room to spend. Beside it, quieter, what it leaves.
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target == null
                        ? '${formatDollars(total)} planned'
                        : left >= 0
                        ? '${formatDollars(left)} left'
                        : '${formatDollars(-left)} over',
                    style: textTheme.headlineMedium?.copyWith(
                      color: target != null && left < 0 ? palette.bad : null,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  // A click goes to where the target is set
                  if (target != null)
                    Tooltip(
                      message: 'Change your target',
                      child: InkWell(
                        onTap: widget.onOpenTarget,
                        borderRadius: BorderRadius.circular(4),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'for your '),
                              TextSpan(
                                text: formatWholeDollars(target),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const TextSpan(text: ' target'),
                            ],
                          ),
                          style: muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            InkWell(
              key: const ValueKey('keep'),
              borderRadius: BorderRadius.circular(8),
              // Under way, the statement below already has the real numbers
              onTap: underWay
                  ? null
                  : () => setState(() => _how = !_how), // [STATE]
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 0, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(underWay ? 'Kept so far' : "You'd keep", style: muted),
                    Text(
                      '${keep < 0 ? '−' : ''}${formatDollars(keep.abs())}',
                      style: textTheme.titleLarge?.copyWith(
                        color: keep >= 0 ? palette.good : palette.bad,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${underWay ? 'in' : 'for'} '
                          '${DateFormat('MMMM').format(widget.month)}',
                          style: muted,
                        ),
                        if (!underWay)
                          Icon(
                            _how
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_how && !underWay) ...[
          const SizedBox(height: 12),
          _keepDetails(context, total),
        ],
        const SizedBox(height: 16),

        // Under way, each color has two strengths: say what they mean
        if (underWay) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              for (final (label, strength) in const [
                ('Paid', 1.0),
                ('Not yet', 0.45),
              ]) ...[
                const SizedBox(width: 16),
                Icon(
                  Icons.circle,
                  size: 10,
                  color: colors.primary.withValues(alpha: strength),
                ),
                const SizedBox(width: 6),
                Text(label, style: textTheme.labelSmall),
              ],
            ],
          ),
          const SizedBox(height: 6),
        ],

        // THE BAR: the whole width is the target, and its parts are named
        SizedBox(
          height: 28,
          child: CustomPaint(
            size: Size.infinite,
            painter: _PlannedBarPainter(
              slices: slices,
              target: target,
              leftColor: palette.good.withValues(alpha: 0.22),
              overColor: palette.bad,
              gapColor: colors.surfaceContainerLowest, // The card's
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 18,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final share = everyday / math.max(1.0, math.max(target ?? 0, total));
              final strong = textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              );
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    child: Text(
                      'Everyday ${formatWholeDollars(everyday)}',
                      style: muted,
                    ),
                  ),
                  if (total > everyday)
                    Positioned(
                      // [LAYOUT] Under its part, clear of its neighbors
                      left: (share * width)
                          .clamp(math.min(120.0, width * 0.3), width * 0.65)
                          .toDouble(),
                      child: Text(
                        'Your items ${formatWholeDollars(total - everyday)}'
                        '${paid > 0 ? ' · ${formatWholeDollars(paid)} paid' : ''}',
                        style: strong?.copyWith(color: colors.primary),
                      ),
                    ),
                  if (target != null)
                    Positioned(
                      right: 0,
                      child: Text(
                        '${left >= 0 ? 'Left' : 'Over'} '
                        '${formatWholeDollars(left.abs())}',
                        style: strong?.copyWith(
                          color: left >= 0 ? palette.good : palette.bad,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // THE LIST, like a bank's transactions
        if (target != null)
          Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final heading in const ['Left after', 'Amount'])
                  SizedBox(
                    width: 100,
                    child: Text(
                      heading,
                      style: muted,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const SizedBox(width: 84), // [LAYOUT] Over switch and handle
              ],
          ),
        for (final p in placed)
          if (p.expense == null && _everyday)
            _EverydayForm(
              amount: own?.amount ?? widget.estimate.amount,
              onCancel: _close,
              onReset: own == null ? null : () => _replace(own, null),
              onSave: (amount) {
                _close();
                widget.onChanged([
                  // One total in place of the categories' own amounts
                  for (final e in widget.expenses)
                    if (e.isItem) e,
                  PlannedExpense(
                    name: 'Everyday spending',
                    category: '',
                    amount: amount,
                    month: widget.month,
                  ),
                ]);
              },
            )
          else if (p.expense != null && identical(p.expense, _editing))
            _ExpenseForm(
              key: ValueKey(_editing),
              expense: _editing,
              month: widget.month,
              categories: widget.categories,
              onCancel: _close,
              onSave: (e) => _replace(p.expense, e),
              onRemove: () => _replace(p.expense, null),
            )
          else if (p.expense case final e?)
            // Another item of the same priority can be dropped here
            DragTarget<PlannedExpense>(
              onWillAcceptWithDetails: (d) =>
                  !identical(d.data, e) && d.data.must == e.must,
              onAcceptWithDetails: (d) => _drop(d.data, e),
              builder: (context, coming, _) =>
                  _row(context, p, lit: coming.isNotEmpty),
            )
          else ...[
            _row(context, p),
            if (_categories && widget.estimate.spends.isNotEmpty)
              _EverydayCategories(
                estimate: widget.estimate,
                actual: widget.actual,
                onLimit: _limit,
                typing: _typing,
              ),
          ],
        const SizedBox(height: 4),
        if (_adding)
          _ExpenseForm(
            key: ValueKey(_category), // Another category starts it over
            month: widget.month,
            category: _category,
            categories: widget.categories,
            onCancel: _close,
            onSave: (e) => _replace(null, e),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _adding = true;
                _category = null;
                _editing = null;
                _everyday = false;
              }), // [STATE]
              // [LAYOUT] Under the icons and the names above it
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(right: 12),
              ),
              icon: const SizedBox(
                width: 32,
                child: Icon(Icons.add_rounded, size: 18),
              ),
              label: const Text('Add expense'),
            ),
          ),
      ],
    );
  }

  /// How "You'd keep" is worked out, like a receipt.
  Widget _keepDetails(BuildContext context, double total) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final keep = widget.netChange;
    final essentials = widget.takeHome - total - keep;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            StatementRow(label: 'Take-home', amount: widget.takeHome),
            StatementRow(label: 'Essentials', amount: essentials, sign: '−'),
            StatementRow(label: 'Discretionary', amount: total, sign: '−'),
            const Divider(height: 8),
            StatementRow(label: "You'd keep", amount: keep, bold: true),
          ],
        ),
      ),
    );
  }

  /// Everyday spending's small menu: the months behind it, or your number.
  Widget _basedOnMenu(BuildContext context, {required String label}) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final planned = widget.estimate.planned;
    return PopupMenuButton<int>(
      key: const ValueKey('everyday-based-on'),
      tooltip: planned > 0
          ? 'Purchases under ${formatShortDollars(everydayLimit)}, without '
                '${formatDollars(planned)} in your items'
          : 'Purchases under ${formatShortDollars(everydayLimit)}',
      onSelected: (months) {
        if (months > 0) {
          widget.onBasedOn(months);
        } else {
          setState(() {
            _everyday = true;
            _adding = false;
            _editing = null;
          }); // [STATE]
        }
      },
      itemBuilder: (_) => [
        for (final months in const [1, 3, 6])
          PopupMenuItem(value: months, child: Text(_basis(months))),
        const PopupMenuItem(value: 0, child: Text('Your number…')),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Icon(
            Icons.expand_more_rounded,
            size: 16,
            color: colors.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  /// The months behind the estimate. A single one goes by its name: "last
  /// month" could be read as the one under way.
  String _basis(int months) => months > 1
      ? 'Average of $months months'
      : switch (widget.latestMonth ?? widget.estimate.latest) {
          final latest? => 'Same as ${DateFormat('MMMM').format(latest)}',
          null => 'Last month',
        };

  /// One line: icon, name and category, then its flag, what's left to the
  /// target after it, its amount, and its switch. [lit] = an item is about
  /// to drop here.
  Widget _row(BuildContext context, PlacedExpense p, {bool lit = false}) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final e = p.expense;
    final underWay = widget.actual != null;
    final own = widget.expenses.where((x) => x.isEveryday).firstOrNull;
    final planned = e?.amount ?? own?.amount ?? widget.estimate.amount;
    final cut = widget.estimate.cut;
    final target = widget.target;
    final after = (target ?? 0) - p.start - p.amount;
    final ink = p.counted ? null : colors.outline; // Off: everything quiet

    // Once the month is under way: what was paid, next to the plan
    final over = underWay && p.spent > planned + 0.005;
    final progress = !underWay || p.spent <= 0
        ? null
        : '${p.bought ? 'Paid ' : ''}${formatDollars(p.spent)}'
              '${p.bought ? '' : ' spent'}'
              '${over ? ', ${formatDollars(p.spent - planned)} over plan' : ''}';
    final note = [
      if (e == null) ?progress,
      e?.category ?? (own != null ? 'Your number' : _basis(widget.basedOn)),
      // What the user changed in its categories
      if (e == null && own == null && cut.abs() >= 0.5)
        '${formatWholeDollars(cut.abs())} ${cut > 0 ? 'less' : 'more'}',
    ].join(' · ');
    final next = DateFormat('MMMM').format(
      DateTime(widget.month.year, widget.month.month + 1),
    );

    return MouseRegion(
      // The row under the pointer lights its slice in the bar
      onEnter: (_) {
        if (e != null && p.counted) setState(() => _hot = e); // [STATE]
      },
      onExit: (_) {
        if (identical(_hot, e)) setState(() => _hot = null); // [STATE]
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // [LAYOUT] The row sits on the card's edges; its highlight goes 8
          // past them, so nothing touches it
          Positioned(
            left: -8,
            right: -8,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: lit
                    ? colors.secondaryContainer
                    : e != null && identical(_hot, e)
                    ? colors.surfaceContainerHighest.withValues(alpha: 0.5)
                    : null,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          if (e != null)
            const Positioned(
              left: 44, // Under the names, like a bank's list
              right: 0,
              top: 0,
              child: Divider(height: 1),
            ),
          Material(
            type: MaterialType.transparency,
            child: SizedBox(
            height: 52,
            child: Row(
              children: [
                // Bought: checked off, like on a shopping list
                CircleAvatar(
                  radius: 16,
                  backgroundColor: p.bought
                      ? colors.primary
                      : e == null || !p.counted
                      ? colors.surfaceContainerHighest
                      : colors.secondaryContainer,
                  foregroundColor: p.bought
                      ? colors.onPrimary
                      : e == null || !p.counted
                      ? colors.onSurfaceVariant
                      : colors.onSecondaryContainer,
                  child: Icon(
                    p.bought
                        ? Icons.check_rounded
                        : e == null
                        ? Icons.local_cafe_outlined
                        : categoryIcon(e.category.split(' > ').first),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),

                // NAME: a click edits it
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() {
                      if (e != null) {
                        _adding = false;
                        _everyday = false;
                        _editing = e;
                      } else if (widget.estimate.spends.isEmpty) {
                        _everyday = true; // Nothing to open: just its total
                      } else {
                        _categories = !_categories;
                      }
                    }), // [STATE]
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          e?.name ?? 'Everyday spending',
                          style: textTheme.titleSmall?.copyWith(color: ink),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (e == null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _basedOnMenu(context, label: note),
                          )
                        else
                          Text.rich(
                            TextSpan(
                              children: [
                                if (progress != null)
                                  TextSpan(
                                    text: '$progress  ',
                                    style: TextStyle(
                                      color: over ? palette.bad : colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                TextSpan(text: note),
                              ],
                            ),
                            style: muted?.copyWith(color: ink),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ),

                // A WAY OUT, then its priority
                if (e != null && !p.fits && !p.bought)
                  TextButton(
                    onPressed: () => widget.onMove(e),
                    child: Text('Move to $next'),
                  ),
                if (e != null)
                  IconButton(
                    tooltip: e.must ? 'Must' : 'Can wait',
                    iconSize: 18,
                    isSelected: e.must,
                    color: colors.outline,
                    icon: const Icon(Icons.outlined_flag_rounded),
                    selectedIcon: Icon(
                      Icons.flag_rounded,
                      color: colors.primary,
                    ),
                    onPressed: () => _replace(e, e.copyWith(must: !e.must)),
                  ),
                if (target != null)
                  SizedBox(
                    width: 100,
                    child: Text(
                      p.counted
                          ? '${after < 0 ? '−' : ''}${formatDollars(after.abs())}'
                          : '',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: after < 0 ? palette.bad : colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                SizedBox(
                  width: 100, // [LAYOUT] Amounts line up on the right
                  child: Text(
                    formatDollars(p.amount),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // ON or OFF: see the month without it. Everyday opens instead
                SizedBox(
                  width: 40,
                  height: 28,
                  child: e == null
                      ? widget.estimate.spends.isEmpty
                            ? null
                            : IconButton(
                                key: const ValueKey('everyday-open'),
                                padding: EdgeInsets.zero,
                                tooltip: _categories
                                    ? 'Close'
                                    : 'Change its categories',
                                icon: Icon(
                                  _categories
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                ),
                                onPressed: () => setState(
                                  () => _categories = !_categories,
                                ), // [STATE]
                              )
                      : p.bought
                      ? null // Already paid: there's nothing to switch off
                      : Semantics(
                          label: 'Count ${e.name}',
                          child: FittedBox(
                            child: Switch(
                              value: e.on,
                              onChanged: (on) => _replace(e, e.copyWith(on: on)),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 4),

                // THE HANDLE: drag to put another one first
                SizedBox(
                  width: 24,
                  child: e == null
                      ? null
                      : Draggable<PlannedExpense>(
                          data: e,
                          axis: Axis.vertical,
                          feedback: Material(
                            elevation: 4,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(e.name, style: textTheme.titleSmall),
                            ),
                          ),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.grab,
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              size: 18,
                              color: colors.outline,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        ],
      ),
    );
  }
}

/// Planned spending once the month is over: what each part was planned at and
/// what it took. What wasn't bought waits for a decision, and closing the
/// month goes on to plan the next one. With no [onMove], it's a record.
class MonthClosingCard extends StatelessWidget {
  const MonthClosingCard({
    super.key,
    required this.plan,
    required this.onDrop,
    required this.onClose,
    this.onMove,
  });

  final PlannedMonth plan;
  final ValueChanged<PlannedExpense>? onMove; // To the next month; null = closed
  final ValueChanged<PlannedExpense> onDrop; // It stays listed, not counted
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final closing = MonthClosing.of(plan);
    final month = DateFormat('MMMM').format(plan.month);
    final next = DateFormat('MMMM').format(
      DateTime(plan.month.year, plan.month.month + 1),
    );
    final target = plan.target;
    final spent = plan.total;
    final left = (target ?? 0) - spent;
    final keep = plan.keep;

    // The bar's parts, one after the other; each line below has its color
    final bought = closing.items.fold(0.0, (sum, p) => sum + p.spent);
    final parts = [
      (closing.everyday, palette.flowDeduction),
      (bought, colors.primary),
      (closing.unplanned, palette.watch),
    ].where((p) => p.$1 > 0);
    var end = 0.0;
    final slices = <_PlannedSlice>[
      for (final (amount, color) in parts)
        (
          from: end,
          to: end += amount,
          paid: end,
          color: color,
          dim: false,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: CardTitle('Planned spending')),
            if (onMove == null) ...[
              Icon(Icons.check_rounded, size: 16, color: colors.primary),
              const SizedBox(width: 4),
              Text('Closed', style: muted),
            ],
          ],
        ),
        const SizedBox(height: 8),

        // THE ANSWER: what was left of the target. Beside it, what was kept
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target == null
                        ? '${formatDollars(spent)} spent'
                        : left >= 0
                        ? '${formatDollars(left)} left'
                        : '${formatDollars(-left)} over',
                    style: textTheme.headlineMedium?.copyWith(
                      color: target != null && left < 0 ? palette.bad : null,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    target == null
                        ? 'in $month'
                        : '${formatWholeDollars(spent)} spent of your '
                              '${formatWholeDollars(target)} for $month',
                    style: muted,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${keep < 0 ? '−' : ''}${formatDollars(keep.abs())}',
                  style: textTheme.titleLarge?.copyWith(
                    color: keep >= 0 ? palette.good : palette.bad,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(keep >= 0 ? 'Kept' : 'More went out', style: muted),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 28,
          child: CustomPaint(
            size: Size.infinite,
            painter: _PlannedBarPainter(
              slices: slices,
              target: target,
              leftColor: palette.good.withValues(alpha: 0.22),
              overColor: palette.bad,
              gapColor: colors.surfaceContainerLowest, // The card's
            ),
          ),
        ),
        const SizedBox(height: 12),

        // PLANNED | SPENT, line by line
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (final heading in const ['Planned', 'Spent'])
              SizedBox(
                width: _amountWidth,
                child: Text(
                  heading,
                  style: muted,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        _line(
          context,
          icon: Icons.local_cafe_outlined,
          mark: palette.flowDeduction,
          name: 'Everyday spending',
          planned: plan.everydayPlanned,
          spent: closing.everyday,
        ),
        for (final p in closing.items)
          _line(
            context,
            icon: categoryIcon(p.expense!.category.split(' > ').first),
            mark: colors.primary,
            name: p.expense!.name,
            note: p.spent > 0
                ? p.expense!.category
                : p.expense!.on && onMove != null
                ? null
                : "Didn't happen",
            planned: p.expense!.amount,
            spent: p.spent,
            quiet: p.spent <= 0 && (!p.expense!.on || onMove == null),
            actions: [
              if (onMove case final move?)
                if (p.spent <= 0 && p.expense!.on) ...[
                  FilledButton.tonal(
                    onPressed: () => move(p.expense!),
                    child: Text('Move to $next'),
                  ),
                  TextButton(
                    onPressed: () => onDrop(p.expense!),
                    child: const Text('Drop'),
                  ),
                ],
            ],
          ),
        if (closing.unplanned > 0)
          _line(
            context,
            icon: Icons.shopping_bag_outlined,
            mark: palette.watch,
            name: 'Not planned',
            note: [
              closing.unplannedNames.take(3).join(', '),
              if (closing.unplannedNames.length > 3)
                '${closing.unplannedNames.length - 3} more',
            ].join(' and '),
            spent: closing.unplanned,
          ),
        if (onMove != null) ...[
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight, // [LAYOUT] Under the amounts
            child: FilledButton(
              onPressed: onClose,
              child: Text('Close $month and plan $next'),
            ),
          ),
        ],
      ],
    );
  }

  static const _amountWidth = 100.0; // [LAYOUT] Amounts line up on the right

  /// One line: its color in the bar, name, what's left to decide, planned
  /// and spent (red when it took more). [quiet] = it didn't happen.
  Widget _line(
    BuildContext context, {
    required IconData icon,
    required Color mark,
    required String name,
    required double spent,
    double? planned,
    String? note,
    List<Widget> actions = const [],
    bool quiet = false,
  }) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final more = planned != null && spent > planned + 0.5; // Cents aren't news

    Widget amount(double? value, TextStyle? style) => SizedBox(
      width: _amountWidth,
      child: Text(
        value == null || value <= 0 ? '—' : formatDollars(value),
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            // The part's color in the bar
            Container(
              width: 4,
              height: 28,
              decoration: BoxDecoration(
                color: quiet || spent <= 0 ? colors.outlineVariant : mark,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Icon(icon, size: 18, color: colors.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: textTheme.titleSmall?.copyWith(
                      color: quiet ? colors.outline : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (note != null && note.isNotEmpty)
                    Text(
                      note,
                      style: muted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            ...actions,
            amount(planned, muted),
            amount(
              spent,
              textTheme.titleSmall?.copyWith(
                color: more
                    ? palette.bad
                    : spent <= 0
                    ? colors.outline
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A part of the planned bar, in dollars.
typedef _PlannedSlice = ({
  double from,
  double to,
  double paid, // Solid up to here; lighter after
  Color color,
  bool dim, // Another row is under the pointer
});

/// The month's discretionary spending in one bar: everyday, then a slice per
/// item, then what's left. The whole width is the target; past it, red.
class _PlannedBarPainter extends CustomPainter {
  const _PlannedBarPainter({
    required this.slices,
    required this.target,
    required this.leftColor,
    required this.overColor,
    required this.gapColor,
  });

  final List<_PlannedSlice> slices;
  final double? target;
  final Color leftColor, overColor, gapColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold(0.0, (end, s) => math.max(end, s.to));
    final limit = target ?? total;
    final end = math.max(1.0, math.max(limit, total));
    double x(double amount) => amount / end * size.width;
    void part(double from, double to, Color color) {
      if (to <= from) return;
      canvas.drawRect(
        Rect.fromLTRB(x(from), 0, x(to), size.height),
        Paint()..color = color,
      );
    }

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)),
    );
    for (final s in slices) {
      final strength = s.dim ? 0.35 : 1.0;
      // Within the target in its own color, past it in red
      for (final (from, to, color) in [
        (s.from, math.min(s.to, limit), s.color),
        (math.max(s.from, limit), s.to, overColor),
      ]) {
        final paid = s.paid
            .clamp(math.min(from, to), math.max(from, to))
            .toDouble();
        part(from, paid, color.withValues(alpha: strength));
        part(paid, to, color.withValues(alpha: strength * 0.45));
      }
    }
    part(total, limit, leftColor);
    canvas.restore();

    // Thin gaps between the slices
    final gap = Paint()
      ..color = gapColor
      ..strokeWidth = 2;
    for (final s in slices) {
      if (s.to <= s.from || s.to >= end) continue;
      canvas.drawLine(Offset(x(s.to), 0), Offset(x(s.to), size.height), gap);
    }
  }

  @override
  bool shouldRepaint(_PlannedBarPainter old) => true;
}

/// Adds or edits an expense, in its place on the card. The category comes
/// from the Sheet's list; typing filters it.
class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({
    super.key,
    this.expense,
    this.category,
    required this.month,
    required this.categories,
    required this.onCancel,
    required this.onSave,
    this.onRemove,
  });

  final PlannedExpense? expense; // Null = a new one
  final String? category; // What a new one starts with
  final DateTime month;
  final List<String> categories;
  final VoidCallback onCancel;
  final ValueChanged<PlannedExpense> onSave;
  final VoidCallback? onRemove;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  late final _name = TextEditingController(text: widget.expense?.name);
  late final _amount = TextEditingController(
    text: widget.expense?.amount.toStringAsFixed(2),
  );
  late String _category = widget.expense?.category ?? widget.category ?? '';
  late bool _must = widget.expense?.must ?? false; // [STATE]
  String? _nameError, _categoryError, _amountError; // [STATE]

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Iterable<String> _matching(String text) {
    final typed = text.trim().toLowerCase();
    return widget.categories.where((c) => c.toLowerCase().contains(typed));
  }

  void _save() {
    final amount = parseAmount(_amount.text);
    final name = _name.text.trim();
    // The exact category, or the only one that matches what was typed
    final matches = _matching(_category).toList();
    final category =
        widget.categories
            .where((c) => c.toLowerCase() == _category.trim().toLowerCase())
            .firstOrNull ??
        (_category.trim().isNotEmpty && matches.length == 1
            ? matches.first
            : null);
    setState(() {
      _nameError = name.isEmpty ? 'Enter a name' : null;
      _categoryError = category == null ? 'Pick one from the list' : null;
      _amountError = amount == null || amount <= 0 ? 'Enter an amount' : null;
    }); // [STATE]
    if (name.isEmpty || category == null || amount == null || amount <= 0) {
      return;
    }
    widget.onSave(
      PlannedExpense(
        name: name,
        category: category,
        amount: amount,
        month: widget.month,
        must: _must,
        on: widget.expense?.on ?? true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 200,
            child: TextField(
              key: const ValueKey('expense-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Name',
                errorText: _nameError,
              ),
            ),
          ),
          SizedBox(
            width: 300,
            child: Autocomplete<String>(
              initialValue: TextEditingValue(text: _category),
              optionsBuilder: (value) => _matching(value.text),
              onSelected: (value) => _category = value,
              fieldViewBuilder: (context, controller, focus, onSubmitted) =>
                  TextField(
                    key: const ValueKey('expense-category'),
                    controller: controller,
                    focusNode: focus,
                    onChanged: (value) => _category = value,
                    onSubmitted: (_) => onSubmitted(),
                    decoration: InputDecoration(
                      labelText: 'Category',
                      errorText: _categoryError,
                    ),
                  ),
            ),
          ),
          SizedBox(
            width: 140,
            child: TextField(
              key: const ValueKey('expense-amount'),
              controller: _amount,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '\$ ',
                errorText: _amountError,
              ),
            ),
          ),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Must')),
              ButtonSegment(value: false, label: Text('Can wait')),
            ],
            selected: {_must},
            onSelectionChanged: (s) => setState(() => _must = s.first), // [STATE]
          ),
          FilledButton(
            onPressed: _save,
            child: Text(widget.expense == null ? 'Add' : 'Save'),
          ),
          TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
          if (widget.onRemove case final remove?)
            IconButton(
              tooltip: 'Remove expense',
              iconSize: 18,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: remove,
            ),
        ],
      ),
    );
  }
}

/// Everyday spending: the user's own total instead of the estimate.
class _EverydayForm extends StatefulWidget {
  const _EverydayForm({
    required this.amount,
    required this.onCancel,
    required this.onSave,
    this.onReset,
  });

  final double amount;
  final VoidCallback onCancel;
  final ValueChanged<double> onSave;
  final VoidCallback? onReset; // Null = it already is the usual one

  @override
  State<_EverydayForm> createState() => _EverydayFormState();
}

class _EverydayFormState extends State<_EverydayForm> {
  late final _amount = TextEditingController(
    text: widget.amount.toStringAsFixed(2),
  );
  String? _error; // [STATE]

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final amount = parseAmount(_amount.text);
    if (amount == null || amount < 0) {
      setState(() => _error = 'Enter an amount'); // [STATE]
      return;
    }
    widget.onSave(amount);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 200,
            child: TextField(
              key: const ValueKey('everyday-amount'),
              controller: _amount,
              autofocus: true,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Everyday spending',
                prefixText: '\$ ',
                errorText: _error,
              ),
            ),
          ),
          FilledButton(onPressed: _save, child: const Text('Save')),
          TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
          if (widget.onReset case final reset?)
            TextButton(onPressed: reset, child: const Text('Use the estimate')),
        ],
      ),
    );
  }
}

/// Everyday spending opened: its groups, and the categories inside each. An
/// amount changes in place, and a group's switch leaves all of it out. While
/// the month is under way, each one also says what's been spent.
class _EverydayCategories extends StatelessWidget {
  const _EverydayCategories({
    required this.estimate,
    required this.onLimit,
    this.actual,
    this.typing,
  });

  final String? typing; // The category to start typing in
  final EverydayEstimate estimate; // With the user's amounts
  final MonthDetail? actual; // Given = the month is under way
  final ValueChanged<Map<String, double?>> onLimit; // Null = the usual one

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    String key(CategorySpend s) => s.path.join(' > ');
    double usual(CategorySpend s) =>
        estimate.usual.isEmpty ? s.amount : estimate.usual[key(s)] ?? 0;

    // Largest first by what's usual, so nothing moves while it's changed
    final groups = <String, List<CategorySpend>>{};
    for (final s in estimate.spends) {
      groups.putIfAbsent(s.path.first, () => []).add(s);
    }
    double usualOf(List<CategorySpend> list) =>
        list.fold(0.0, (sum, s) => sum + usual(s));
    final ordered = groups.entries.toList()
      ..sort((a, b) => usualOf(b.value).compareTo(usualOf(a.value)));
    for (final g in ordered) {
      g.value.sort((a, b) => usual(b).compareTo(usual(a)));
    }

    // What was spent this month, by category
    final spent = <String, double>{};
    for (final c in actual?.categorySpends ?? const <CategorySpend>[]) {
      spent[key(c)] = (spent[key(c)] ?? 0) + c.amount;
    }

    Widget line({
      required double indent,
      required Widget name,
      String? note,
      bool over = false,
      required Widget amount,
      Widget? end,
    }) => SizedBox(
      height: 40,
      child: Row(
        children: [
          SizedBox(width: indent),
          Expanded(child: name),
          if (note != null)
            Flexible(
              child: Text(
                note,
                style: over ? muted?.copyWith(color: palette.bad) : muted,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          const SizedBox(width: 16),
          SizedBox(width: 100, child: amount), // [LAYOUT] Under the amounts
          const SizedBox(width: 16),
          SizedBox(width: 40, height: 24, child: end),
          const SizedBox(width: 28), // [LAYOUT] Under the drag handles
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in ordered) ...[
            const Divider(height: 1, indent: 44),
            line(
              indent: 44, // Under the names
              name: Text(
                g.key,
                style: textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              amount: Text(
                formatDollars(g.value.fold(0.0, (sum, s) => sum + s.amount)),
                textAlign: TextAlign.right,
                style: textTheme.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              end: Semantics(
                label: 'Count ${g.key}',
                child: FittedBox(
                  child: Switch(
                    key: ValueKey('group-${g.key}'),
                    value: g.value.any((s) => s.amount > 0),
                    onChanged: (on) => onLimit({
                      for (final s in g.value) key(s): on ? null : 0.0,
                    }),
                  ),
                ),
              ),
            ),
            for (final s in g.value)
              line(
                indent: 60,
                name: Text(
                  s.path.length > 1 ? s.path.skip(1).join(' › ') : s.path.first,
                  style: textTheme.bodyMedium?.copyWith(
                    color: s.amount > 0 ? null : colors.outline,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                note: [
                  if (actual != null)
                    '${formatDollars(math.max(0.0, spent[key(s)] ?? 0))} spent',
                  if ((usual(s) - s.amount).abs() >= 0.005)
                    'usually ${formatDollars(usual(s))}',
                ].join(' · '),
                over: (spent[key(s)] ?? 0) > s.amount + 0.5,
                amount: _AmountField(
                  key: ValueKey('limit-${key(s)}'),
                  typing: typing == key(s),
                  amount: s.amount,
                  onChanged: (amount) => onLimit({
                    // The usual amount isn't a change
                    key(s): (amount - usual(s)).abs() < 0.005 ? null : amount,
                  }),
                ),
              ),
          ],
          if (estimate.usual.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 44, top: 4),
                child: TextButton(
                  onPressed: () => onLimit({
                    for (final s in estimate.spends) key(s): null,
                  }),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('Back to the usual amounts'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// An amount in a list, changed in place: it counts on Enter, or on leaving
/// it. Something that isn't an amount goes back to what it was.
class _AmountField extends StatefulWidget {
  const _AmountField({
    super.key,
    required this.amount,
    required this.onChanged,
    this.typing = false,
  });

  final bool typing; // true = ready to type in it

  final double amount;
  final ValueChanged<double> onChanged;

  @override
  State<_AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<_AmountField> {
  late final _text = TextEditingController(text: _shown);
  late final _focus = FocusNode()..addListener(_moved);

  Timer? _pause; // Runs out when the user stops typing for a moment

  String get _shown => widget.amount.toStringAsFixed(2);

  /// The rest of the screen follows while the user types, without waiting
  /// for Enter. Not while it's empty: a new amount is on its way.
  void _typed(String text) {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 350), () {
      final amount = parseAmount(text);
      if (!mounted || amount == null || amount < 0) return;
      if (amount.toStringAsFixed(2) != _shown) widget.onChanged(amount);
    });
  }

  @override
  void didUpdateWidget(_AmountField old) {
    super.didUpdateWidget(old);
    if (widget.typing && !old.typing) _focus.requestFocus();
    // Changed from outside: its group's switch, or back to the usual
    if (old.amount != widget.amount && !_focus.hasFocus) _text.text = _shown;
  }

  @override
  void dispose() {
    _pause?.cancel();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  void _moved() {
    if (_focus.hasFocus) {
      // Ready to type over it
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    } else {
      _commit();
    }
  }

  void _commit() {
    _pause?.cancel();
    // Emptied means nothing this month
    final typed = _text.text.trim();
    final amount = typed.isEmpty ? 0.0 : parseAmount(typed);
    if (amount == null || amount < 0 || amount == widget.amount) {
      _text.text = _shown;
      return;
    }
    if (amount.toStringAsFixed(2) == _shown) return; // Not touched
    _text.text = amount.toStringAsFixed(2);
    widget.onChanged(amount);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    return TextField(
      controller: _text,
      focusNode: _focus,
      autofocus: widget.typing,
      onChanged: _typed,
      onSubmitted: (_) => _focus.unfocus(), // Leaving it saves it
      textAlign: TextAlign.right,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: textTheme.bodyMedium?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: const InputDecoration(
        isDense: true,
        prefixText: '\$ ',
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
    );
  }
}

/// The Money flow card, answer first: whether more came in than went out,
/// the numbers behind it, and what changed since the month before. Below,
/// the waterfall; a click on one of its bars shows what's inside it on top.
class MoneyFlowCard extends StatefulWidget {
  const MoneyFlowCard({
    super.key,
    required this.detail,
    required this.month,
    this.previous,
    this.asOf,
    this.projected = false,
  });

  final bool projected; // true = the month hasn't started

  final MonthDetail detail; // The month shown
  final DateTime month; // Its 1st day
  final MonthDetail? previous; // The month before, to compare
  final DateTime? asOf; // Given = the month is still under way

  @override
  State<MoneyFlowCard> createState() => _MoneyFlowCardState();
}

class _MoneyFlowCardState extends State<MoneyFlowCard> {
  String? _picked; // [STATE] The bar clicked, by name; null = the month
  // [STATE] The part of Expenses clicked: essential, or not; null = all of it
  bool? _essential;

  void _pick(String? label, [bool? essential]) => setState(() {
    _picked = label;
    _essential = essential;
  }); // [STATE]

  @override
  Widget build(BuildContext context) {
    final steps = cashFlowSteps(
      widget.detail,
      projected: widget.projected,
      inProgress: widget.projected, // Its first bar is the start
    );
    final selected = steps.indexWhere(
      (s) => s.label == _picked && s.parts.isNotEmpty,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // THE ANSWER is the card's header; the chart has its own title below
        // [LAYOUT] A steady height, so the chart stays put on a click: with a
        // month to compare, room for its line
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: widget.previous == null ? 0 : 92,
          ),
          child: selected >= 0
              ? _step(context, steps[selected])
              : _month(context),
        ),
        const SizedBox(height: 20),
        const CardTitle('Money flow'),
        const SizedBox(height: 8),
        WaterfallChart(
          steps: steps,
          projected: widget.projected,
          selected: selected >= 0 ? selected : null,
          selectedEssential: _essential,
          // The same bar, or part, again: back to the month
          onSelect: (i, essential) => i == selected && essential == _essential
              ? _pick(null)
              : _pick(steps[i].label, essential),
        ),
      ],
    );
  }

  /// A headline, then its numbers in a row.
  Widget _answer(
    BuildContext context, {
    required String headline,
    required Color color,
    required List<(String, String)> facts,
    Map<String, String> hints = const {}, // Fact → what it means, on hover
    String? note, // A line under the numbers
    Widget? trailing,
  }) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                headline,
                style: textTheme.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 40,
          runSpacing: 8,
          children: [
            for (final (label, value) in facts)
              Tooltip(
                message: hints[label] ?? '',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: muted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        value,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: 8),
          Text(note, style: muted),
        ],
      ],
    );
  }

  /// THE MONTH: more in or more out, its tightest day, and what changed
  Widget _month(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final asOf = widget.asOf;
    final flow = CashFlowSummary.of(
      widget.detail,
      before: widget.previous,
      throughDay: asOf?.day,
    );
    final lowest = widget.detail.lowestDay;
    final before = DateTime(widget.month.year, widget.month.month - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _answer(
          context,
          headline: switch ((widget.projected, flow.net >= 0)) {
            (true, true) => "You'd keep ${formatDollars(flow.net)}",
            (true, false) =>
              "You'd spend ${formatDollars(-flow.net)} more than comes in",
            (false, true) =>
              'You kept ${formatDollars(flow.net)}'
                  '${asOf == null ? '' : ' so far'}',
            (false, false) =>
              'You spent ${formatDollars(-flow.net)} more than came in'
                  '${asOf == null ? '' : ' so far'}',
          },
          color: flow.net >= 0 ? palette.good : palette.bad,
          facts: [
            ('Money in', formatDollars(flow.moneyIn)),
            ('Money out', formatDollars(flow.moneyOut)),
            // The month's ends can't hide its tightest day
            if (lowest != null)
              (
                'The least you had',
                '${formatBalance(lowest.amount)} '
                    'on ${DateFormat('MMM d').format(lowest.date)}',
              ),
          ],
          hints: const {
            'The least you had':
                'Your checking and cash, less what you owed on the card,\n'
                'on the day of the month when it was lowest',
          },
        ),
        if (flow.changes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: muted,
              children: [
                TextSpan(text: 'vs. ${formatDays(before, through: asOf?.day)}'),
                for (final c in flow.changes) ...[
                  TextSpan(text: '  ·  ${c.name} '),
                  TextSpan(
                    text:
                        '${formatDollars(c.amount.abs())} '
                        '${c.amount > 0 ? 'more' : 'less'}',
                    style: TextStyle(
                      color: c.helped ? palette.good : palette.bad,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// ONE BAR: what's inside it, largest first
  Widget _step(BuildContext context, FlowStep step) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    const shown = 5;
    final split = step.essentialPart > 0;
    final essential = split ? _essential : null;
    final parts = [
      for (final p in switch (essential) {
        true => step.essentialParts,
        false => step.discretionaryParts,
        // All of Expenses: its two parts, as in the bar
        null when split => [
          CategoryTotal('Essential', step.essentialPart),
          CategoryTotal('Discretionary', step.amount - step.essentialPart),
        ],
        null => step.parts,
      })
        if (p.amount != 0) p,
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    final rest = parts.skip(shown).toList();
    return _answer(
      context,
      headline: switch (essential) {
        true => 'Essential expenses · ${formatDollars(step.essentialPart)}',
        false =>
          'Discretionary expenses · '
              '${formatDollars(step.amount - step.essentialPart)}',
        null =>
          '${step.label == 'Other' ? 'Other income' : step.label} · '
              '${formatDollars(step.amount)}',
      },
      // The statement counts the loan with the expenses: say where it is here
      note: split && widget.detail.loansTotal > 0
          ? 'Loans have their own bar'
          : null,
      color: colors.onSurface,
      facts: [
        for (final p in parts.take(shown)) (p.name, formatDollars(p.amount)),
        if (rest.isNotEmpty) ('${rest.length} more', formatDollars(sumOf(rest))),
      ],
      trailing: IconButton(
        tooltip: 'Back to the month',
        iconSize: 18,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 28, height: 24),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const Icon(Icons.close_rounded),
        onPressed: () => _pick(null),
      ),
    );
  }
}

/// What moved the month's discretionary spending since the month before, one
/// line per category on a shared dollar scale: a ring where it was, and its
/// icon where it is now. A click tells the why, and takes it to the plan.
class BiggestChanges extends StatefulWidget {
  const BiggestChanges({
    super.key,
    required this.changes,
    required this.month,
    required this.planMonth,
    required this.planned,
    this.asOf,
    this.onPlan,
  });

  final MonthChanges changes;
  final DateTime month; // Its 1st day
  final DateTime? asOf; // Given = the month is still under way
  final DateTime planMonth; // The next one to plan
  final double? Function(String category) planned; // Already in that plan
  final ValueChanged<String>? onPlan; // Null = nothing to plan from here

  @override
  State<BiggestChanges> createState() => _BiggestChangesState();
}

class _BiggestChangesState extends State<BiggestChanges> {
  String? _picked; // [STATE] The category clicked; null = the month
  bool _all = false; // [STATE] Every purchase of it is showing
  bool _more = false; // [STATE] Past the biggest ones

  void _pick(String? name) => setState(() {
    _picked = name;
    _all = false;
  }); // [STATE]

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final changes = widget.changes;
    final shown = _more ? changes.notable : changes.biggest;
    final hidden = changes.notable.length - changes.biggest.length;
    final rest = changes.restOf(shown);
    final before = DateTime(widget.month.year, widget.month.month - 1);
    final then = formatDays(before, through: widget.asOf?.day);
    final now = formatDays(widget.month, through: widget.asOf?.day);
    final selected = shown.where((c) => c.name == _picked).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CardTitle('Biggest changes'),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          Text(
            'Your spending is about the same as in $then',
            style: textTheme.bodyMedium,
          )
        else ...[
          // THE ANSWER: the month, or the category clicked
          if (selected == null)
            _month(context, then)
          else
            _category(context, selected, then),
          const SizedBox(height: 20),

          DumbbellChart(
            fromLabel: then,
            toLabel: now,
            picked: selected?.name,
            lines: [
              for (final c in shown)
                DumbbellLine(
                  name: c.name,
                  note: _times(c),
                  icon: spendIcon(c.name, c.group),
                  from: c.before,
                  to: c.now,
                  tone: DumbbellLine.toneOf(context, c.change, loan: c.isLoan),
                  value: formatBalance(c.now),
                  change:
                      '${c.change < 0 ? '−' : '+'}'
                      '${formatDollars(c.change.abs())}',
                  hint:
                      '$then: ${formatBalance(c.before)}\n'
                      '$now: ${formatBalance(c.now)}',
                  // The same line again: back to the month
                  onTap: () => _pick(c.name == _picked ? null : c.name),
                ),
            ],
          ),
          // THE OTHERS: what they add up to, and the way to see them
          if (rest.abs() >= 1 || hidden > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: rest.abs() < 1
                      ? const SizedBox()
                      : Text(
                          'Everything else: ${formatDollars(rest.abs())} '
                          '${rest > 0 ? 'more' : 'less'}',
                          style: muted,
                        ),
                ),
                if (hidden > 0)
                  TextButton(
                    style: _small,
                    onPressed: () => setState(() => _more = !_more), // [STATE]
                    child: Text(_more ? 'Show less' : 'See $hidden others'),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  /// A headline with its action, a line under it, then its numbers.
  Widget _answer(
    BuildContext context, {
    required String headline,
    required InlineSpan note,
    required List<(String, String)> facts,
    List<Widget> actions = const [],
  }) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // [LAYOUT] As tall with a button as without: the chart stays put
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
        Text.rich(note, style: muted),
        const SizedBox(height: 12),
        Wrap(
          spacing: 40,
          runSpacing: 8,
          children: [
            for (final (label, value) in facts)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    value,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  /// THE MONTH: the change as a whole, and its two sides
  Widget _month(BuildContext context, String then) {
    final changes = widget.changes;
    final total = changes.total;
    return _answer(
      context,
      headline: total.abs() < 1
          ? 'You spent the same, on different things'
          : 'You spent ${formatDollars(total.abs())} '
                '${total > 0 ? 'more' : 'less'}',
      note: TextSpan(text: 'on discretionary expenses than in $then'),
      facts: [
        ('Went up', formatDollars(changes.wentUp)),
        ('Went down', formatDollars(changes.wentDown)),
      ],
    );
  }

  /// ONE CATEGORY: how much, why, and its purchases
  Widget _category(BuildContext context, CategoryChange c, String then) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    // With nothing this month, the ones it had before
    final list = c.purchases.isEmpty ? c.earlier : c.purchases;
    const most = 3;
    final day = DateFormat('MMM d');
    String money(double v) => formatBalance(v);
    String average(double total, int times) =>
        times == 0 ? '—' : formatDollars(total / times);
    final category = c.category;
    final onPlan = widget.onPlan;
    final planned = category == null ? null : widget.planned(category);
    final planMonth = DateFormat('MMMM').format(widget.planMonth);

    return _answer(
      context,
      headline: '${c.name} · ${money(c.now)}',
      note: TextSpan(
        children: [
          TextSpan(
            text:
                '${formatDollars(c.change.abs())} '
                '${c.change > 0 ? 'more' : 'less'}',
            style: TextStyle(
              color: DumbbellLine.toneOf(context, c.change, loan: c.isLoan),
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text:
                ' than in $then'
                '${c.reason == null ? '' : ', mostly because ${c.reason}'}',
          ),
        ],
      ),
      facts: [
        if (!c.isLoan) ...[
          (
            c.noun == 'charge' ? 'Charges' : 'Purchases',
            '${c.times} vs. ${c.timesBefore} in $then',
          ),
          if (c.times > 0 && c.timesBefore > 0)
            (
              'Average',
              '${average(c.now + c.returned, c.times)} vs. '
                  '${average(c.before + _returnedBefore(c), c.timesBefore)} '
                  'in $then',
            ),
          if (c.returned > 0) ('Returned', formatDollars(c.returned)),
        ],
        for (final p in _all ? list : list.take(most))
          (
            p.label.isEmpty
                ? day.format(p.date)
                : '${day.format(p.date)} · ${_short(p.label)}',
            money(p.amount),
          ),
      ],
      actions: [
        if (list.length > most)
          TextButton(
            style: _small,
            onPressed: () => setState(() => _all = !_all), // [STATE]
            child: Text(_all ? 'Top $most' : 'All ${list.length}'),
          ),
        if (category != null && onPlan != null) ...[
          const SizedBox(width: 8),
          // Already planned: say it, and go there
          if (planned != null)
            TextButton.icon(
              style: _small,
              onPressed: () => onPlan(category),
              icon: Icon(
                Icons.event_available_outlined,
                size: 18,
                color: colors.primary,
              ),
              label: Text(
                "${formatWholeDollars(planned)} in $planMonth's plan",
              ),
            )
          else
            FilledButton.tonalIcon(
              style: _small,
              onPressed: () => onPlan(category),
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: Text('Plan it for $planMonth'),
            ),
        ],
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Back to all changes',
          iconSize: 18,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.close_rounded),
          onPressed: () => _pick(null),
        ),
      ],
    );
  }

  // [STYLING] Buttons as tall as the headline's row
  static const _small = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(0, 32)),
    maximumSize: WidgetStatePropertyAll(Size(double.infinity, 32)),
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  static double _returnedBefore(CategoryChange c) =>
      c.earlier.fold(0.0, (sum, p) => sum + math.max(0, -p.amount));

  /// A description that fits over its amount.
  static String _short(String label) =>
      label.length <= 24 ? label : '${label.substring(0, 23).trimRight()}…';

  /// How often, now and before: "22 purchases, 24 before".
  static String _times(CategoryChange c) {
    if (c.isLoan) return 'Paid to your loan';
    if (c.times == 0) return 'None, ${c.timesBefore} before';
    final now = '${c.times} ${c.noun}${c.times == 1 ? '' : 's'}';
    return c.timesBefore == 0
        ? '$now, none before'
        : '$now, ${c.timesBefore} before';
  }
}

/// Last month's biggest changes, beside the plan for the next one: the ring is
/// what each cost, the icon is what the plan has for it. It moves as the plan
/// changes. A click goes to its amount in the plan.
class PlanReference extends StatefulWidget {
  const PlanReference({
    super.key,
    required this.changes,
    required this.month,
    required this.plan,
    required this.onPlan,
  });

  final MonthChanges changes; // The month before's
  final DateTime month; // The month before
  final PlannedMonth plan; // The month being planned
  final ValueChanged<String> onPlan; // Opens a category in the plan

  @override
  State<PlanReference> createState() => _PlanReferenceState();
}

class _PlanReferenceState extends State<PlanReference> {
  bool _more = false; // [STATE] Past the biggest ones

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final changes = widget.changes;
    final last = DateFormat('MMMM').format(widget.month);
    final next = DateFormat('MMMM').format(widget.plan.month);
    double? planned(CategoryChange c) => switch (c.category) {
      final category? => widget.plan.amountFor(category),
      null => null,
    };
    // Nothing last month and nothing planned: nothing to decide
    final list = [
      for (final c in changes.notable)
        if (c.now > 0 || planned(c) != null) c,
    ];
    const most = 6;
    final shown = _more ? list : list.take(most).toList();
    final hidden = math.max(0, list.length - most);

    DumbbellLine line(CategoryChange c) {
      final amount = planned(c);
      final change = (amount ?? 0) - c.now;
      final same = change.abs() < 1;
      return DumbbellLine(
        name: c.name,
        note: '${formatBalance(c.now)} in $last',
        icon: spendIcon(c.name, c.group),
        from: c.now,
        to: amount,
        tone: DumbbellLine.toneOf(
          context,
          same ? 0 : change,
          loan: c.isLoan,
        ),
        value: amount == null ? '—' : formatBalance(amount),
        change: amount == null
            ? (c.category == null ? 'Not planned' : 'Plan it')
            : same
            ? 'The same'
            : '${change < 0 ? '−' : '+'}${formatDollars(change.abs())}',
        hint: amount == null
            ? 'Not in your $next plan'
            : 'Change it in your $next plan',
        onTap: switch (c.category) {
          final category? => () => widget.onPlan(category),
          null => null,
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardTitle("$last's biggest changes"),
        const SizedBox(height: 4),
        Text(
          'Click one to change it in your $next plan',
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        DumbbellChart(
          fromLabel: last,
          toLabel: "$next's plan",
          lines: [for (final c in shown) line(c)],
        ),
        if (hidden > 0) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: _BiggestChangesState._small,
              onPressed: () => setState(() => _more = !_more), // [STATE]
              child: Text(_more ? 'Show less' : 'See $hidden others'),
            ),
          ),
        ],
      ],
    );
  }
}

/// One line of a [DumbbellChart]: an amount before, and the one now.
class DumbbellLine {
  const DumbbellLine({
    required this.name,
    required this.note,
    required this.icon,
    required this.from,
    required this.to,
    required this.tone,
    required this.value,
    required this.change,
    required this.hint,
    this.onTap,
  });

  final String name, note;
  final IconData icon;
  final double from; // The ring
  final double? to; // The icon; null = there's no amount yet
  final Color tone; // Of the line, the icon, and the change
  final String value, change; // At the end of the line
  final String hint; // With the pointer on it
  final VoidCallback? onTap;

  /// Less spent is good news and more isn't. Extra principal is neither: it
  /// pays down a loan.
  static Color toneOf(
    BuildContext context,
    double change, {
    bool loan = false,
  }) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    return loan || change == 0
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : change > 0
        ? palette.bad
        : palette.good;
  }
}

/// Amounts that moved, each on its own line and all on the same dollar scale:
/// a ring where it was, its icon where it is now, and the distance between
/// them is the change. An icon travels when its amount changes.
class DumbbellChart extends StatefulWidget {
  const DumbbellChart({
    super.key,
    required this.lines,
    required this.fromLabel,
    required this.toLabel,
    this.picked,
  });

  final List<DumbbellLine> lines;
  final String fromLabel, toLabel; // What the ring and the icon stand for
  final String? picked; // The line clicked, by name; the others step back

  @override
  State<DumbbellChart> createState() => _DumbbellChartState();
}

class _DumbbellChartState extends State<DumbbellChart> {
  // [LAYOUT] The names, the amounts, and the icon at the end of each line
  static const _nameWidth = 188.0, _amountWidth = 104.0, _mark = 28.0;
  static const _rowHeight = 48.0;

  String? _hot; // [STATE] The line under the pointer

  /// Round steps for the scale: four or five of them reach [most].
  static double _stepFor(double most) {
    for (final step in const [10.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0]) {
      if (most <= step * 5) return step;
    }
    return (most / 5 / 1000).ceil() * 1000.0;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant);
    final most = widget.lines.fold(
      0.0,
      (m, l) => math.max(m, math.max(l.from, l.to ?? 0)),
    );
    final step = _stepFor(most);
    final steps = math.max(1, (most / step).ceil());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // WHAT THE MARKS MEAN
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final (icon, label) in [
              (Icons.circle_outlined, widget.fromLabel),
              (Icons.circle, widget.toLabel),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 10, color: colors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(label, style: textTheme.labelSmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            // [LAYOUT] The scale starts and ends half an icon in, so a mark at
            // either end stays clear of the names and the amounts
            final track = math.max(
              _mark * 2,
              constraints.maxWidth - _nameWidth - _amountWidth - 24,
            );
            final length = track - _mark;
            double at(double amount) =>
                _mark / 2 + (amount / (step * steps)).clamp(0.0, 1.0) * length;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                // THE SCALE
                for (var i = 0; i <= steps; i++) ...[
                  Positioned(
                    left: _nameWidth + at(step * i) - 0.5,
                    top: 0,
                    bottom: 20,
                    width: 1,
                    child: ColoredBox(
                      color: i == 0
                          ? colors.outlineVariant
                          : colors.surfaceContainerHigh,
                    ),
                  ),
                  Positioned(
                    left: _nameWidth + at(step * i) - 30,
                    bottom: 0,
                    width: 60,
                    child: Text(
                      formatWholeDollars(step * i),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: muted,
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final l in widget.lines) _row(context, l, track, at),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    DumbbellLine l,
    double track,
    double Function(double amount) at,
  ) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dim = widget.picked != null && l.name != widget.picked;
    final empty = l.to == null;
    const middle = _rowHeight / 2;
    const tabular = [FontFeature.tabularFigures()];

    return Tooltip(
      key: ValueKey(l.name),
      message: l.hint,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: l.onTap,
          onHover: (over) => setState(() {
            if (over) {
              _hot = l.name;
            } else if (_hot == l.name) {
              _hot = null;
            }
          }), // [STATE]
          // [STYLING] The line draws its own highlight, below
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // [LAYOUT] A little wider than the line, so the words have air
              if (l.name == _hot || l.name == widget.picked)
                Positioned(
                  left: -8,
                  right: -8,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              Opacity(
                opacity: dim ? 0.45 : 1, // [STYLING] The others step back
                child: SizedBox(
                  height: _rowHeight,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _nameWidth,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.name,
                                style: textTheme.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                l.note,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: track,
                        // The icon goes from where it was to where it is, and
                        // moves again when the amount does
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: l.from, end: l.to ?? 0),
                          duration: Duration(milliseconds: reduce ? 0 : 600),
                          curve: Curves.easeOutCubic,
                          builder: (context, amount, _) {
                            final from = at(l.from), to = at(amount);
                            return Stack(
                              children: [
                                // The distance between them is the change
                                Positioned(
                                  left: math.min(from, to),
                                  top: middle - (empty ? 1 : 2),
                                  width: (to - from).abs(),
                                  height: empty ? 2 : 4,
                                  child: ColoredBox(
                                    color: empty
                                        ? colors.outlineVariant
                                        : l.tone,
                                  ),
                                ),
                                Positioned(
                                  left: from - 6,
                                  top: middle - 6,
                                  child: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: colors.surfaceContainerLowest,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colors.onSurfaceVariant,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                                // No amount yet: an open mark, to be filled
                                Positioned(
                                  left: to - _mark / 2,
                                  top: middle - _mark / 2,
                                  child: Container(
                                    width: _mark,
                                    height: _mark,
                                    decoration: BoxDecoration(
                                      color: empty
                                          ? colors.surfaceContainerLowest
                                          : l.tone,
                                      shape: BoxShape.circle,
                                      border: empty
                                          ? Border.all(color: colors.outline)
                                          : null,
                                    ),
                                    child: Icon(
                                      l.icon,
                                      size: 16,
                                      color: empty
                                          ? colors.onSurfaceVariant
                                          : colors.surfaceContainerLowest,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: _amountWidth,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              l.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontFeatures: tabular,
                              ),
                            ),
                            Text(
                              l.change,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: empty && l.onTap != null
                                    ? colors.primary
                                    : l.tone,
                                fontWeight: FontWeight.w600,
                                fontFeatures: tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Waterfall chart: each bar starts where the previous step ended.
/// Balances are full bars; money in rises; money out falls. Take-home and
/// Net change are drawn from the start level (the dashed line), so you can
/// see how far each one moves you. Shaded bands match the statement's blocks.
class WaterfallChart extends StatelessWidget {
  const WaterfallChart({
    super.key,
    required this.steps,
    this.selected,
    this.selectedEssential,
    this.onSelect,
    this.projected = false,
  });

  final bool projected; // true = a forecast: see-through, dashed bars

  final List<FlowStep> steps;
  final int? selected; // The bar whose parts are showing; the others dim
  // With Expenses selected: its essential part, the other one, or both (null)
  final bool? selectedEssential;
  // A click on a bar or its name. In Expenses, also the part clicked: a click
  // on the name is for both
  final void Function(int step, bool? essential)? onSelect;

  /// "$11.3k", "$925": short enough to sit under a bar.
  static String _short(double value) => formatShortDollars(value);

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant);

    // Walk through the steps: each bar's bottom and top, and its color.
    final base = steps.first.amount; // The start level
    var running = base;
    final froms = <double>[];
    final tos = <double>[];
    final barColors = <Color>[];
    final signs = <String>[];
    for (final (i, step) in steps.indexed) {
      switch (step.kind) {
        case FlowKind.total:
          froms.add(i == 0 ? base : running);
          running = step.amount;
          tos.add(step.amount);
          barColors.add(palette.flowBalance);
          signs.add('');
        case FlowKind.inflow:
          froms.add(running);
          running += step.amount;
          tos.add(running);
          barColors.add(palette.income);
          signs.add('+');
        case FlowKind.outflow || FlowKind.saving:
          froms.add(running);
          running -= step.amount;
          tos.add(running);
          barColors.add(
            step.kind == FlowKind.saving
                ? palette.flowSaved
                : step.stage == 1 || step.allRequired
                ? palette.flowDeduction // Taxes, insurance, loan payments
                : palette.flowSpending, // Loans, expenses, transfers
          );
          signs.add('−');
        case FlowKind.subtotal:
          froms.add(base);
          tos.add(base + step.amount);
          barColors.add(palette.flowBalance); // Take-home: a balance too
          signs.add('');
        case FlowKind.change:
          froms.add(base);
          tos.add(base + step.amount);
          barColors.add(step.amount >= 0 ? palette.good : palette.bad);
          signs.add(step.amount >= 0 ? '+' : '−');
      }
    }

    void select(int i, [bool? essential]) {
      if (steps[i].parts.isNotEmpty) onSelect?.call(i, essential);
    }
    // [STYLING] With a bar selected, the others step back
    // [STYLING] So does the other part of Expenses
    Color shade(int i, Color color, {bool? essential}) {
      final lit =
          selected == null ||
          selected == i &&
              (essential == null ||
                  selectedEssential == null ||
                  essential == selectedEssential);
      return color.withValues(alpha: (projected ? 0.4 : 1.0) * (lit ? 1 : 0.3));
    }

    // What a bar's share is measured against: gross pay for the deductions,
    // take-home and other income for the spending
    double sumFor(Set<String> labels) => steps
        .where((s) => labels.contains(s.label) && s.kind != FlowKind.outflow)
        .fold(0.0, (sum, s) => sum + s.amount);
    final gross = sumFor(const {'Gross'});
    final available = sumFor(const {'Take-home', 'Other'});
    String? shareOf(FlowStep s) {
      if (s.kind != FlowKind.outflow && s.kind != FlowKind.saving) return null;
      final whole = s.stage == 1 ? gross : available;
      if (whole <= 0) return null;
      return '${formatPercent(s.amount / whole * 100)} of '
          '${s.stage == 1 ? 'gross pay' : 'the money in'}';
    }

    // Zoom the vertical axis to where the action is, in round thousands.
    // Balances are drawn from the bottom of the chart.
    final values = [...froms, ...tos];
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final minY = (low * 0.9 / 1000).floorToDouble() * 1000;
    final maxY = (high * 1.04 / 1000).ceilToDouble() * 1000;
    final interval = ((maxY - minY) / 4 / 1000).ceilToDouble() * 1000;

    // Each block's bars: first and last index, for its shaded band.
    final bands = <int, (int, int)>{}; // Stage → (first, last)
    for (final stage in flowStageNames.keys) {
      final indexes = [
        for (final (i, s) in steps.indexed)
          if (s.stage == stage) i,
      ];
      if (indexes.isNotEmpty) bands[stage] = (indexes.first, indexes.last);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // LEGEND: what each color means
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            LegendItem(color: palette.flowBalance, label: 'Balance'),
            LegendItem(color: palette.income, label: 'Money in'),
            // Gray: what must be paid (deductions, essential expenses)
            LegendItem(color: palette.flowDeduction, label: 'Required'),
            LegendItem(color: palette.flowSaved, label: 'Saved'),
            LegendItem(color: palette.flowSpending, label: 'Discretionary'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 280,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Every bar gets an equal slot; its bar sits in the middle.
              final slot = constraints.maxWidth / steps.length;
              return Stack(
                fit: StackFit.expand, // The chart fills the whole area
                children: [
                  // SHADED BANDS behind each block. Each starts a little
                  // below the top, so its name tag can sit on its top edge.
                  for (final MapEntry(key: stage, value: (first, last))
                      in bands.entries)
                    Positioned(
                      left: first * slot + 3,
                      width: (last - first + 1) * slot - 6,
                      top: 11, // Half the tag's height
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest.withValues(
                            alpha: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  // THE NAME TAGS: centered on each band's top edge
                  for (final MapEntry(key: stage, value: (first, last))
                      in bands.entries)
                    Positioned(
                      left: first * slot + 3,
                      width: (last - first + 1) * slot - 6,
                      top: 0,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            child: Text(
                              flowStageNames[stage]!,
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  BarChart(
                    BarChartData(
                      minY: minY,
                      maxY: maxY,
                      alignment: BarChartAlignment.spaceAround,
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: colors.outlineVariant.withValues(alpha: 0.35),
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        // Room at the top for the block names in the bands
                        topTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (value, meta) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                        // Each bar's name and amount underneath it
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= steps.length) {
                                return const SizedBox.shrink();
                              }
                              final step = steps[i];
                              final strong =
                                  step.kind == FlowKind.total ||
                                  step.kind == FlowKind.change;
                              return InkWell(
                                key: ValueKey('flow-${step.label}'),
                                borderRadius: BorderRadius.circular(8),
                                onTap: onSelect == null || step.parts.isEmpty
                                    ? null
                                    : () => select(i),
                                child: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  children: [
                                    Text(step.label, style: muted),
                                    Text(
                                      '${signs[i]}${_short(step.amount)}',
                                      style:
                                          (strong
                                                  ? textTheme.labelMedium
                                                  : textTheme.labelSmall)
                                              ?.copyWith(
                                        color: step.kind == FlowKind.change
                                            ? barColors[i]
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        // A click shows what's inside the bar, on top
                        touchCallback: (event, response) {
                          final i = response?.spot?.touchedBarGroupIndex;
                          if (event is! FlTapUpEvent || i == null) return;
                          // The parts, as listed in the bar below: 0 =
                          // discretionary, 1 = essential
                          select(
                            i,
                            steps[i].essentialPart <= 0
                                ? null
                                : switch (response?.spot?.touchedStackItemIndex) {
                                    0 => false,
                                    1 => true,
                                    _ => null,
                                  },
                          );
                        },
                        mouseCursorResolver: (event, response) {
                          final i = response?.spot?.touchedBarGroupIndex;
                          return i != null &&
                                  onSelect != null &&
                                  steps[i].parts.isNotEmpty
                              ? SystemMouseCursors.click
                              : MouseCursor.defer;
                        },
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => tooltipColor(context),
                          maxContentWidth: 260,
                          fitInsideHorizontally: true, // [LAYOUT] Never cut
                          fitInsideVertically: true,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final step = steps[group.x];
                            final essential = step.essentialPart;
                            final base = tooltipTextStyle(context).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            );
                            final bold = base.copyWith(
                              fontWeight: FontWeight.w700,
                            );
                            final quiet = base.copyWith(
                              color: colors.onInverseSurface.withValues(
                                alpha: 0.75,
                              ),
                            );
                            TextSpan row(String label, double v) => TextSpan(
                              children: [
                                TextSpan(text: '\n$label  ', style: quiet),
                                TextSpan(text: formatDollars(v), style: bold),
                              ],
                            );
                            return BarTooltipItem(
                              '${step.label}  '
                              '${signs[group.x]}${formatDollars(step.amount.abs())}',
                              bold,
                              textAlign: TextAlign.left,
                              children: [
                                if (shareOf(step) case final share?)
                                  TextSpan(text: '\n$share', style: quiet),
                                if (essential > 0) ...[
                                  row('Essential', essential),
                                  row('Discretionary', step.amount - essential),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < steps.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                // Balances stand on the bottom of the chart
                                fromY: steps[i].kind == FlowKind.total
                                    ? minY
                                    : (froms[i] < tos[i] ? froms[i] : tos[i]),
                                toY: steps[i].kind == FlowKind.total
                                    ? tos[i]
                                    : (froms[i] > tos[i] ? froms[i] : tos[i]),
                                color: shade(i, barColors[i]),
                                borderDashArray: projected ? const [4, 3] : null,
                                borderSide: projected
                                    ? BorderSide(color: barColors[i])
                                    : null,
                                width: (slot * 0.5).clamp(8.0, 40.0).toDouble(),
                                borderRadius: BorderRadius.circular(4),
                                // Expenses: essential part on top (gray,
                                // required), discretionary below (red)
                                rodStackItems: steps[i].essentialPart > 0
                                    ? [
                                        BarChartRodStackItem(
                                          tos[i],
                                          froms[i] - steps[i].essentialPart,
                                          shade(
                                            i,
                                            palette.flowSpending,
                                            essential: false,
                                          ),
                                        ),
                                        BarChartRodStackItem(
                                          froms[i] - steps[i].essentialPart,
                                          froms[i],
                                          shade(
                                            i,
                                            palette.flowDeduction,
                                            essential: true,
                                          ),
                                        ),
                                      ]
                                    : const [],
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  // CONNECTORS, the Expenses separator, and the start level
                  // in Result: drawn over the bars, ignoring the pointer
                  IgnorePointer(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _FlowOverlayPainter(
                        steps: steps,
                        froms: froms,
                        tos: tos,
                        minY: minY,
                        maxY: maxY,
                        slot: slot,
                        barWidth: (slot * 0.5).clamp(8.0, 40.0).toDouble(),
                        topSpace: 28, // The top titles' reserved size
                        bottomSpace: 40, // The bottom titles' reserved size
                        lineColor: colors.outline,
                        gapColor: colors.surfaceContainerLowest,
                        startLabel: 'Start ${formatShortDollars(base)}',
                        labelStyle: textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  // THE TAKEAWAY: a callout on the Net change bar, so the
                  // eye lands there first ("This month −$1.2k")
                  for (final (i, step) in steps.indexed)
                    if (step.kind == FlowKind.change)
                      Positioned(
                        left: i * slot - slot / 2,
                        width: slot * 2,
                        // Above the bar's top, below the block's name tag
                        top: math.max(
                          24.0,
                          28 +
                              (maxY - math.max(froms[i], tos[i])) /
                                  (maxY - minY) *
                                  (constraints.maxHeight - 68) -
                              30,
                        ),
                        child: IgnorePointer(
                          child: Center(
                          child: FlowCallout(
                            text:
                                '${projected ? 'Forecast' : 'This month'} ${step.amount >= 0 ? '+' : '−'}'
                                '${formatShortDollars(step.amount.abs())}',
                            color: step.amount >= 0 ? palette.good : palette.bad,
                            onColor: step.amount >= 0
                                ? (Theme.of(context).extension<CustomColors>()
                                          ?.onSuccess ??
                                      colors.onPrimary)
                                : colors.onError,
                          ),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A small callout tag with a pointer underneath, marking the chart's
/// takeaway. Same rounded-tag template as the block names, in the bar's
/// color.
class FlowCallout extends StatelessWidget {
  const FlowCallout({
    super.key,
    required this.text,
    required this.color,
    required this.onColor,
  });

  final String text; // "This month −$1.2k"
  final Color color; // The bar's color: green up, red down
  final Color onColor; // Text on that color (the theme's "on" role)

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            // [LAYOUT] In a narrow window it gets smaller: never without its
            // amount
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                style: textTheme.labelMedium?.copyWith(color: onColor),
              ),
            ),
          ),
        ),
        // The pointer: a small triangle down toward the bar
        CustomPaint(size: const Size(10, 5), painter: _PointerPainter(color)),
      ],
    );
  }
}

/// A small downward triangle, for a callout's pointer.
class _PointerPainter extends CustomPainter {
  const _PointerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}

/// The money flow's fine lines, the way financial waterfalls draw them:
/// - connectors: a thin line from where each bar ends to where the next one
///   starts, in the Pay and Spending blocks
/// - on Expenses, a thin gap between the essential and discretionary parts
/// - in Result only, a short dashed line at the starting level, labeled, to
///   compare the end of the month with its start
class _FlowOverlayPainter extends CustomPainter {
  const _FlowOverlayPainter({
    required this.steps,
    required this.froms,
    required this.tos,
    required this.minY,
    required this.maxY,
    required this.slot,
    required this.barWidth,
    required this.topSpace,
    required this.bottomSpace,
    required this.lineColor,
    required this.gapColor,
    required this.startLabel,
    this.labelStyle,
  });

  final List<FlowStep> steps;
  final List<double> froms, tos; // Each bar's start and end levels
  final double minY, maxY, slot, barWidth, topSpace, bottomSpace;
  final Color lineColor, gapColor;
  final String startLabel; // "Start $10.6k"
  final TextStyle? labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final plotHeight = size.height - topSpace - bottomSpace;
    if (plotHeight <= 0 || maxY <= minY) return;
    double y(double value) =>
        topSpace + (maxY - value) / (maxY - minY) * plotHeight;
    double center(int i) => (i + 0.5) * slot;
    bool same(double a, double b) => (a - b).abs() < 0.01;

    final thin = Paint()
      ..color = lineColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;

    // CONNECTORS between neighboring bars, outside the Result block
    for (var i = 0; i < steps.length - 1; i++) {
      if (steps[i].stage == 3 || steps[i + 1].stage == 3) continue;
      final level = tos[i];
      if (!same(level, froms[i + 1]) && !same(level, tos[i + 1])) continue;
      canvas.drawLine(
        Offset(center(i) + barWidth / 2, y(level)),
        Offset(center(i + 1) - barWidth / 2, y(level)),
        thin,
      );
    }

    // EXPENSES: a thin gap where essential meets discretionary
    for (final (i, step) in steps.indexed) {
      if (step.essentialPart <= 0 || step.essentialPart >= step.amount) {
        continue;
      }
      final split = y(froms[i] - step.essentialPart);
      canvas.drawLine(
        Offset(center(i) - barWidth / 2, split),
        Offset(center(i) + barWidth / 2, split),
        Paint()
          ..color = gapColor
          ..strokeWidth = 2,
      );
    }

    // RESULT: the start level, dashed and labeled, across the block only
    final result = [
      for (final (i, step) in steps.indexed)
        if (step.stage == 3) i,
    ];
    if (result.isEmpty) return;
    final left = result.first * slot + 6;
    final right = (result.last + 1) * slot - 6;
    final startY = y(froms.first == tos.first ? froms.first : tos.first);
    final dash = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    for (var x = left; x < right; x += 7) {
      canvas.drawLine(
        Offset(x, startY),
        Offset(math.min(x + 4, right), startY),
        dash,
      );
    }
    final label = TextPainter(
      text: TextSpan(text: startLabel, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    // The label on a chip in the card's color (a "halo"), so it stays
    // readable when a bar passes behind it
    // Between the block's two bars when it fits, so it covers neither
    final gap = slot - barWidth;
    final chipWidth = label.width + 12;
    final chipLeft = result.length > 1 && gap >= chipWidth + 8
        ? result.last * slot - chipWidth / 2
        : right - chipWidth;
    final chip = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        chipLeft,
        startY - label.height / 2 - 3,
        label.width + 12,
        label.height + 6,
      ),
      Radius.circular((label.height + 6) / 2),
    );
    canvas.drawRRect(chip, Paint()..color = gapColor);
    canvas.drawRRect(
      chip,
      Paint()
        ..color = lineColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    label.paint(
      canvas,
      Offset(chipLeft + 6, startY - label.height / 2),
    );
  }

  @override
  bool shouldRepaint(_FlowOverlayPainter old) => true;
}

/// The statement table: every line of the month's cash flow, with groups
/// that expand to show their items.
class CashFlowStatement extends StatelessWidget {
  // Constructor
  const CashFlowStatement({
    super.key,
    required this.detail,
    required this.monthStart,
    this.projected = false,
    this.inProgress = false,
    this.asOf,
  });

  // Member variables (fields)
  final MonthDetail detail; // The numbers
  final DateTime monthStart; // Which month they belong to (its 1st day)
  final bool projected; // true = a forecast starting from today
  final bool inProgress; // true = the current month: actual so far + expected
  final DateTime? asOf; // The newest record's date: paid on or before it

  /// A loan's gray note: what's still owed. Null when the loan has no account.
  /// The 50/30/20 tag, when the month has after-tax income.
  static Widget? _ruleBadge(
    MonthDetail month,
    double amount,
    double target, {
    required String bucket,
    required List<(String, double)> counted,
    bool atMost = true,
  }) {
    final share = month.shareOfAfterTax(amount);
    if (share == null) return null;
    // "Needs: 47.9% of after-tax income (goal: 50% or less)", then what
    // the bucket counts, with amounts
    final rule = [
      '$bucket: ${formatPercent(share)} of after-tax income '
          '(goal: ${target.round()}% or ${atMost ? 'less' : 'more'})',
      // "A $1 + B $2 − C $3": parts with a negative value are taken away
      [
        for (final (i, (name, value)) in counted
            .where((c) => c.$2 != 0)
            .indexed)
          '${i == 0 ? '' : value < 0 ? '− ' : '+ '}'
              '$name ${formatDollars(value.abs())}',
      ].join(' '),
    ].join('\n');
    return RuleBadge(
      share: share,
      target: target,
      atMost: atMost,
      bucket: bucket,
      rule: rule,
    );
  }

  String? _owedNote(LoanPayment loan) {
    final balance = loan.balance;
    final date = loan.balanceDate;
    if (balance == null || date == null) return null;
    return projected
        ? '${formatDollars(balance)} owed on ${DateFormat('MMM d').format(date)}'
        : '${formatDollars(balance)} left';
  }

  // Member function (method), inherited from StatelessWidget and replaced
  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final month = detail;
    final expenseGroups = groupExpenses(month.categorySpends);
    final gross = month.grossIncome;
    final change = month.endingBalance - month.startingBalance;
    // Day 0 of next month = the last day of this month
    final lastDay = DateTime(monthStart.year, monthStart.month + 1, 0);
    final asOf = this.asOf; // A local copy, so Dart knows it can't change
    String datesOf(Iterable<Paycheck> checks) =>
        checks.map((p) => DateFormat('MMM d').format(p.payDate)).join(' and ');
    final paid = [
      for (final p in month.paychecks)
        if (asOf == null || !p.payDate.isAfter(asOf)) p,
    ];
    final coming = [
      for (final p in month.paychecks)
        if (asOf != null && p.payDate.isAfter(asOf)) p,
    ];
    final incomeNote = month.paychecks.isEmpty
        ? 'None yet'
        : !projected
        ? 'Paid ${datesOf(month.paychecks)}'
        : [
            if (paid.isNotEmpty) 'Paid ${datesOf(paid)}',
            if (coming.isNotEmpty) 'Expected ${datesOf(coming)}',
          ].join(' · ');
    final dayBefore = DateTime(monthStart.year, monthStart.month, 0);
    final hasDeductions = PayGroup.values.any((g) => month.deductionsFor(g) > 0);
    String dayOf(DateTime d) => DateFormat('MMM d').format(d);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardTitle(
          !projected
              ? (asOf != null ? 'Statement · so far' : 'Statement')
              : inProgress
              ? 'Statement · in progress'
              : 'Statement · projected',
        ),
        const SizedBox(height: 12),

        // STARTING BALANCE: checking + cash − what's owed on cards
        StatementRow(
          label: 'Starting balance',
          note: dayOf(dayBefore),
          amount: month.startingBalance,
          bold: true,
          large: true,
        ),

        // 1. PAY: what the paychecks earned, and what came out before payday
        StatementSection(
          children: [
            // GROSS INCOME
            StatementRow(
              label: 'Gross Income',
              note: incomeNote,
              amount: gross,
              sign: '+',
              color: palette.income,
            ),

            // DEDUCTIONS: one folding line (percent of gross and total),
            // opening into a tree of taxes, insurance, and contributions
            if (hasDeductions)
              FoldingSection(
                label: 'Deductions',
                total: gross - month.income,
                percent: gross > 0
                    ? formatPercent((gross - month.income) / gross * 100)
                    : null,
                children: [
                // Taxes
                if (month.deductionsFor(PayGroup.taxes) > 0)
                  StatementGroup(
                    label: 'Taxes',
                    total: month.deductionsFor(PayGroup.taxes),
                    items: month.deductionItems(PayGroup.taxes),
                    gross: gross,
                  ),

                // Health Insurance
                if (month.deductionsFor(PayGroup.insurance) > 0)
                  StatementGroup(
                    label: 'Health insurance',
                    total: month.deductionsFor(PayGroup.insurance),
                    items: month.deductionItems(PayGroup.insurance),
                    gross: gross,
                  ),

                // Retirement
                if (month.deductionsFor(PayGroup.retirement) > 0)
                  StatementGroup(
                    label: 'Retirement contributions',
                    note: 'Builds net worth',
                    total: month.deductionsFor(PayGroup.retirement),
                    items: month.deductionItems(PayGroup.retirement),
                    gross: gross,
                    color: palette.savings,
                  ),

                // HSA
                if (month.deductionsFor(PayGroup.hsa) > 0)
                  StatementGroup(
                    label: 'HSA contributions',
                    note: 'Builds net worth',
                    total: month.deductionsFor(PayGroup.hsa),
                    items: month.deductionItems(PayGroup.hsa),
                    gross: gross,
                    color: palette.savings,
                  ),
                ],
              ),
          ],
        ),

        // 2. SPENDING: where the take-home pay went
        StatementSection(
          children: [
            // TAKE-HOME PAY (gross minus deductions)
            StatementRow(
              label: 'Take-home Pay',
              // note: 'After deductions',
              amount: month.income,
              // bold: true,
              color: palette.income,
            ),

            // OTHER INCOME (money in that isn't a paycheck)
            if (month.otherIncome.isNotEmpty)
              StatementGroup(
                label: 'Other income',
                total: month.otherIncomeTotal,
                items: month.otherIncome,
                sign: '+',
                color: palette.income,
              ),

            // WHERE IT WENT
            // With essentials marked, the same rows are grouped: essential
            // expenses, then what's left to decide about, then the rest.
            if (month.hasEssentials) ...[
              Padding(
                // [LAYOUT] The same left space as the tinted block below
                padding: const EdgeInsets.only(left: 8),
                child: FoldingSection(
                label: projected && !inProgress
                    ? 'Expected essential expenses'
                    : 'Essential expenses',
                total: month.essentialTotal,
                badge: _ruleBadge(
                  month,
                  month.needsTotal,
                  50,
                  bucket: 'Needs',
                  counted: [
                    ('Essential expenses', month.essentialTotal),
                    (
                      'Health insurance (from Deductions)',
                      month.payGroupTotal(PayGroup.insurance),
                    ),
                  ],
                ),
                children: [
                  for (final loan in month.loans)
                    if (loan.paymentEssential && loan.payment > 0)
                      StatementGroup(
                        label: loan.name,
                        note: _owedNote(loan),
                        total: loan.payment,
                        items: [CategoryTotal('Payment', loan.payment)],
                      ),
                  for (final group in groupExpenses([
                    for (final s in month.categorySpends)
                      if (s.essential) s,
                  ]))
                    StatementGroup(
                      label: group.name,
                      note: group.allPlanned ? 'Planned' : null,
                      total: group.total,
                      items: group.items,
                    ),
                ],
              ),
              ),

              // DISCRETIONARY SPENDING: tinted, so it stands apart as the
              // money that's yours to decide about
              TintedRow(
                child: Padding(
                  // [LAYOUT] In line with the essentials above
                  padding: const EdgeInsets.only(left: 16, right: 8),
                  child: FoldingSection(
                label: projected && !inProgress
                    ? 'Expected discretionary spending'
                    : 'Discretionary spending',
                total: month.discretionarySpendTotal,
                note:
                    '${formatDollars(month.discretionaryIncome)} left '
                    'after essentials',
                badge: _ruleBadge(
                  month,
                  month.wantsTotal,
                  30,
                  bucket: 'Wants',
                  counted: [
                    ('Discretionary spending', month.discretionarySpendTotal),
                    (
                      'extra principal (counts as savings)',
                      -month.loans.fold(0.0, (t, l) => t + l.extraPrincipal),
                    ),
                  ],
                ),
                children: [
                  for (final loan in month.loans)
                    if ((!loan.paymentEssential && loan.payment > 0) ||
                        loan.extraPrincipal > 0)
                      StatementGroup(
                        label: loan.name,
                        note: loan.paymentEssential ? null : _owedNote(loan),
                        total:
                            loan.extraPrincipal +
                            (loan.paymentEssential ? 0 : loan.payment),
                        items: [
                          if (!loan.paymentEssential && loan.payment > 0)
                            CategoryTotal('Payment', loan.payment),
                          if (loan.extraPrincipal > 0)
                            CategoryTotal(
                              'Extra principal',
                              loan.extraPrincipal,
                            ),
                        ],
                      ),
                  for (final group in groupExpenses([
                    for (final s in month.categorySpends)
                      if (!s.essential) s,
                  ]))
                    StatementGroup(
                      label: group.name,
                      note: group.allPlanned ? 'Planned' : null,
                      total: group.total,
                      items: group.items,
                    ),
                ],
              ),

                ),
              ),

              // SAVED: the 20% of the rule (only with income to compare to)
              if (month.afterTaxIncome > 0)
                StatementRow(
                  label: 'Saved',
                  note: '401(k), HSA, extra principal, cash kept',
                  amount: month.savingsTotal,
                  badge: _ruleBadge(
                    month,
                    month.savingsTotal,
                    20,
                    atMost: false,
                    bucket: 'Savings',
                    counted: [
                      (
                        '401(k)',
                        month.payGroupTotal(PayGroup.retirement),
                      ),
                      ('HSA', month.payGroupTotal(PayGroup.hsa)),
                      (
                        'extra principal',
                        month.loans.fold(0.0, (t, l) => t + l.extraPrincipal),
                      ),
                      (
                        'cash kept',
                        month.savingsTotal -
                            month.payGroupTotal(PayGroup.retirement) -
                            month.payGroupTotal(PayGroup.hsa) -
                            month.loans.fold(
                              0.0,
                              (t, l) => t + l.extraPrincipal,
                            ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
              // WHERE IT WENT
              // LOANS (only those paid this month)
              if (month.loans.isNotEmpty) ...[
                const StatementHeading('Loans'),
                for (final loan in month.loans)
                  StatementGroup(
                    label: loan.name,
                    note: _owedNote(loan),
                    total: loan.total,
                    items: [
                      if (loan.payment > 0) CategoryTotal('Payment', loan.payment),
                      if (loan.extraPrincipal > 0)
                        CategoryTotal('Extra principal', loan.extraPrincipal),
                    ],
                    indent: 16,
                  ),
              ],

              // EXPENSES (only categories with spending), in the Categories tab's order
              if (expenseGroups.isNotEmpty) ...[
                StatementHeading(
                  projected && !inProgress ? 'Expected expenses' : 'Expenses',
                ),
                for (final group in expenseGroups)
                  StatementGroup(
                    label: group.name,
                    note: group.allPlanned ? 'Planned' : null,
                    total: group.total,
                    items: group.items,
                    indent: 16,
                  ),
              ],
            ],

            // TRANSFERS: money moved out to (or in from) other accounts,
            // such as savings or a business. Paying the card or taking out cash
            // isn't here: that money is still yours.
            if (month.transfers.any((t) => t.amount != 0)) ...[
              const StatementHeading('Transfers'),
              for (final t in month.transfers)
                if (t.amount != 0)
                  StatementRow(
                    label: t.name,
                    note: t.amount > 0 ? 'Moved out' : 'Moved in',
                    amount: t.amount.abs(),
                    sign: t.amount > 0 ? '−' : '+',
                    indent: 16,
                  ),
            ],
          ],
        ),

        // 3. RESULT: what's left, and where it leaves the balance
        StatementSection(
          children: [
            // NET CHANGE IN CASH (take-home + other income − loans − expenses
            // − transfers out)
            StatementRow(
              label: 'Net Change in Cash',
              amount: change,
              sign: change >= 0 ? '+' : '',
              color: change >= 0 ? palette.good : palette.bad,
            ),

            // AVAILABLE BALANCE at the end (projected, as of today, or month-end)
            StatementRow(
              label: 'Available balance',
              note: projected
                  ? 'Projected, ${dayOf(lastDay)}'
                  : asOf != null
                  ? 'As of ${dayOf(asOf)}'
                  : dayOf(lastDay),
              amount: month.endingBalance,
              bold: true,
              large: true,
            ),
          ],
        ),
      ],
    );
  }
}

/// A tinted row of the statement, for the line that stands apart.
class TintedRow extends StatelessWidget {
  const TintedRow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(
        context,
      ).colorScheme.primaryContainer.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );
}

/// A shaded block of the statement: one stage the money passes through
/// (pay → spending → result).
class StatementSection extends StatelessWidget {
  const StatementSection({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    return Padding(
      padding: const EdgeInsets.only(top: 12), // [LAYOUT] Space between blocks
      // A Material (not a plain colored box) so the groups' hover and
      // click effects still show on the shading.
      child: Material(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // [LAYOUT] A tinted row is 8 wider on each side, so its text
              // stays in line and never touches its edge
              for (final child in children)
                child is TintedRow
                    ? child
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: child,
                      ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the statement: label (and note), percent of gross, amount.
class StatementRow extends StatelessWidget {
  // Constructor
  const StatementRow({
    super.key,
    required this.label,
    required this.amount,
    this.note,
    this.percent,
    this.sign = '',
    this.bold = false,
    this.large = false,
    this.indent = 0,
    this.color,
    this.badge,
  });

  final String label;
  final double amount;
  final Widget? badge; // A 50/30/20 tag, shown left of the amount
  final String? note; // Small gray text after the label
  final String? percent; // Share of gross pay, for paycheck lines
  final String sign; // '+', '−', or '' (formatDollars adds '-' for negatives)
  final bool bold; // For balances and subtotals
  final bool large; // For the headline balances: a bigger text size
  final double indent; // For items inside a group
  final Color? color; // For amounts with meaning, like income or savings

  @override
  Widget build(BuildContext context) {
    // Money out that's negative is money back: "+$299.47", never "−-$299.47"
    final refund = sign == '−' && amount < 0;
    final note = refund ? 'Refund' : this.note;
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final style = large
        ? textTheme.titleMedium // Headline balances
        : bold
        ? textTheme.titleSmall // Subtotals
        : textTheme.bodyMedium; // Regular lines
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Padding(
      padding: EdgeInsets.fromLTRB(indent, 6, 0, 6),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: label, style: style),
                  if (note != null) TextSpan(text: '   $note', style: muted),
                ],
              ),
            ),
          ),
          // The percent column; a 50/30/20 tag takes its place when given
          if (badge case final tag?)
            Padding(padding: const EdgeInsets.only(left: 8), child: tag)
          else
            SizedBox(
              width: 64, // [LAYOUT] Fixed width keeps the column aligned
              child: Text(
                percent ?? '',
                textAlign: TextAlign.right,
                style: muted,
              ),
            ),
          SizedBox(
            width: 120, // [LAYOUT] Fixed width keeps the amounts aligned
            child: Text(
              refund
                  ? '+${formatDollars(-amount)}'
                  : '$sign${formatDollars(amount)}',
              textAlign: TextAlign.right,
              style: style?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Height of a folding row's title, so the tree's branches meet its middle.
const _foldRowHeight = 36.0;

/// A folding row of the statement: a small arrow on the left, the [title]
/// row, and [children] shown when opened. Material's ExpansionTile, made
/// compact; starts folded.
Widget foldingTile({
  required Widget title,
  required List<Widget> children,
  double indent = 0,
}) {
  return ListTileTheme.merge(
    dense: true,
    minVerticalPadding: 0,
    minLeadingWidth: 16,
    horizontalTitleGap: 4,
    child: IconTheme.merge(
      data: const IconThemeData(size: 18), // [STYLING] A very small arrow
      child: ExpansionTile(
        tilePadding: EdgeInsets.only(left: indent),
        childrenPadding: EdgeInsets.zero,
        minTileHeight: _foldRowHeight,
        controlAffinity: ListTileControlAffinity.leading, // Arrow on the left
        shape: const Border(), // [STYLING] No lines when open
        collapsedShape: const Border(),
        title: title,
        children: children,
      ),
    ),
  );
}

/// What's inside an opened row, drawn as a tree: a thin vertical line under
/// the arrow, and a short branch to each child.
///
///   ⌄ Deductions
///     ├─ Taxes
///     ├─ Health insurance
///     └─ HSA contributions
class TreeBranches extends StatelessWidget {
  const TreeBranches({
    super.key,
    required this.children,
    this.indent = 0,
    this.branchAt = _foldRowHeight / 2,
  });

  final List<Widget> children;
  final double indent; // Where the parent row starts
  final double branchAt; // How far down each child's branch meets it

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant; // [STYLING]
    return Padding(
      // [LAYOUT] The line runs under the middle of the parent's arrow
      padding: EdgeInsets.only(left: indent + 8),
      child: Column(
        children: [
          for (final (i, child) in children.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 14,
                    child: CustomPaint(
                      painter: _BranchPainter(
                        color: color,
                        branchAt: branchAt,
                        last: i == children.length - 1,
                      ),
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One branch of the tree: the vertical line (stopping at the last child)
/// and a short line across to the child.
class _BranchPainter extends CustomPainter {
  const _BranchPainter({
    required this.color,
    required this.branchAt,
    required this.last,
  });

  final Color color;
  final double branchAt;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    final y = branchAt.clamp(0.0, size.height);
    canvas.drawLine(Offset(0.5, 0), Offset(0.5, last ? y : size.height), paint);
    canvas.drawLine(Offset(0.5, y), Offset(size.width - 2, y), paint);
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.color != color || old.branchAt != branchAt || old.last != last;
}

/// A section of the statement that folds open, like a group: its name and
/// total on one line, its groups inside. Starts folded, to keep it short.
class FoldingSection extends StatelessWidget {
  const FoldingSection({
    super.key,
    required this.label,
    required this.total,
    required this.children,
    this.percent,
    this.badge,
    this.note,
    this.sign = '−',
  });

  final String? note; // Small gray text after the label
  final String label; // "Essential expenses"
  final double total;
  final List<Widget> children; // The groups inside
  final String? percent; // Share of after-tax income
  final Widget? badge; // The 50/30/20 check
  final String sign;

  @override
  Widget build(BuildContext context) {
    return foldingTile(
      title: StatementRow(
        label: label,
        note: note,
        amount: total,
        percent: percent,
        sign: sign,
        bold: true,
        badge: badge,
      ),
      children: [TreeBranches(children: children)],
    );
  }
}

/// A small tag for a 50/30/20 target: the month's share against the goal,
/// "87.9% ≤ 50%", green when on target and red when not.
class RuleBadge extends StatelessWidget {
  const RuleBadge({
    super.key,
    required this.share,
    required this.target,
    required this.rule,
    required this.bucket,
    this.atMost = true,
  });

  final String bucket; // The rule's bucket: "Needs", "Wants", "Savings"
  final double share; // Percent of after-tax income
  final double target; // 50, 30, or 20
  final String rule; // The hover note: what's counted, and the goal
  final bool atMost; // true: stay at or under; false: reach at least

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final onTarget = atMost ? share <= target : share >= target;
    final color = onTarget ? palette.good : palette.bad;

    return Tooltip(
      message: rule,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 8, 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                onTarget
                    ? Icons.check_circle_outline_rounded
                    : Icons.error_outline_rounded,
                size: 14,
                color: color,
              ),
              const SizedBox(width: 4),
              Text(
                '$bucket ${formatPercent(share)} ${atMost ? '≤' : '≥'} '
                '${target.round()}%',
                style: textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A statement line that expands to show the items inside it.
class StatementGroup extends StatelessWidget {
  const StatementGroup({
    super.key,
    required this.label,
    required this.total,
    required this.items,
    this.gross,
    this.note,
    this.color,
    this.sign = '−',
    this.indent = 0,
  });

  final String label;
  final double total;
  final List<CategoryTotal> items;
  final double? gross; // When given, each line shows its percent of gross pay
  final String? note;
  final Color? color;
  final String sign; // '−' for money out (the default), '+' for money in
  final double
  indent; // Space on the left: shows the group belongs under a heading

  String? _percentOf(double amount) {
    final g = gross;
    if (g == null || g == 0) return null;
    return formatPercent(amount / g * 100);
  }

  @override
  Widget build(BuildContext context) {
    return foldingTile(
      indent: indent,
      title: StatementRow(
        label: label,
        note: note,
        amount: total,
        percent: _percentOf(total),
        sign: sign,
        color: color,
      ),
      children: [
        TreeBranches(
          indent: indent,
          branchAt: 16, // The middle of a plain line
          children: [
            for (final item in items)
              StatementRow(
                label: item.name,
                amount: item.amount,
                percent: _percentOf(item.amount),
                sign: sign,
                note: item.planned ? 'Planned' : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// A small heading that introduces a group of statement lines.
class StatementHeading extends StatelessWidget {
  const StatementHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    return Padding(
      padding: const EdgeInsets.only(
        top: 12,
        bottom: 2,
      ), // [LAYOUT] Space above
      child: Text(
        text, // "DEDUCTIONS"
        style: textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant, // [STYLING] Quiet gray
        ),
      ),
    );
  }
}

// ============================================================
// SHARED BUILDING BLOCKS
// ============================================================

/// The top of each screen: title, data freshness, a reload button, and any
/// notices about the data (sample data, or rows that couldn't be read).
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.data,
    required this.onReload,
  });

  final String title;
  final FinanceSnapshot data;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: textTheme.headlineSmall,
              ),
            ),
            if (data.isSample) ...[
              const Chip(label: Text('Sample data')),
              const SizedBox(width: 12),
            ],
            // Sync status: "Synced 10:42 AM", or "Not synced" (see notices)
            if (data.syncStatus case final status?) ...[
              Text(status, style: muted),
              Text('  ·  ', style: muted),
            ],
            Text(
              'Updated ${DateFormat('MMM d, yyyy').format(data.lastEntry ?? data.updatedOn)}',
              style: muted,
            ),
            IconButton(
              icon: const Icon(Icons.refresh, size: 20),
              tooltip: 'Reload data',
              onPressed: onReload, // [STATE] Sync, then read the files again
            ),
          ],
        ),
        if (data.notices.isNotEmpty) ...[
          const SizedBox(height: 8),
          DataNotices(notices: data.notices),
        ],
      ],
    );
  }
}

/// Problems found in the data files, as one quiet line. With more than one,
/// a click shows the list.
class DataNotices extends StatefulWidget {
  const DataNotices({super.key, required this.notices});

  final List<String> notices;

  @override
  State<DataNotices> createState() => _DataNoticesState();
}

class _DataNoticesState extends State<DataNotices> {
  bool _open = false; // [STATE] The list is showing

  static const _maxShown = 5;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final text = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final notices = widget.notices;
    final single = notices.length == 1;

    final line = Row(
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: palette.watch),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            single
                ? notices.single
                : '${notices.length} things to check in your data',
            style: text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (!single)
          Icon(
            _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
      ],
    );
    if (single) return Tooltip(message: notices.single, child: line);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _open = !_open), // [STATE]
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: line,
          ),
        ),
        if (_open) ...[
          for (final notice in notices.take(_maxShown))
            Padding(
              padding: const EdgeInsets.only(left: 24, top: 2, bottom: 2),
              child: Text(notice, style: text),
            ),
          if (notices.length > _maxShown)
            Padding(
              padding: const EdgeInsets.only(left: 24, top: 2),
              child: Text('and ${notices.length - _maxShown} more', style: text),
            ),
        ],
      ],
    );
  }
}

/// The header above each Dashboard section.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: textTheme.titleLarge?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// The title at the top of a card.
class CardTitle extends StatelessWidget {
  const CardTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium,
    );
  }
}

/// The container for every card on every screen: a Material 3 filled card
/// in the lightest surface (white on the off-white page), no outline, with
/// the standard 16 px of padding inside.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child});

  final Widget child; // The widget shown inside the card

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      margin: EdgeInsets.zero, // [LAYOUT] Spacing comes from the page
      color: Theme.of(context).colorScheme.surfaceContainerLowest, // [STYLING]
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

/// A month picker: a button with the selected month that opens a floating
/// panel (Material's MenuAnchor) with the year, ‹ › to change it, and a grid
/// of the twelve months. Months that aren't available can't be picked. With
/// a [label] it's a form field showing the month's first day.
class MonthPicker extends StatefulWidget {
  const MonthPicker({
    super.key,
    required this.value,
    required this.available,
    required this.onChanged,
    this.label,
  });

  final String? label; // Given = a form field, to sit beside text fields
  final DateTime value; // The selected month (its 1st day)
  final Set<DateTime> available; // Months that can be picked
  final ValueChanged<DateTime> onChanged;

  @override
  State<MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<MonthPicker> {
  late int _year = widget.value.year; // [STATE] The year shown in the panel
  final _menu = MenuController(); // Opens and closes the panel

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final years = widget.available.map((m) => m.year);
    final firstYear = years.isEmpty ? _year : years.reduce(math.min);
    final lastYear = years.isEmpty ? _year : years.reduce(math.max);

    return MenuAnchor(
      controller: _menu,
      onOpen: () => setState(() => _year = widget.value.year), // [STATE]
      style: const MenuStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.all(12)),
      ),
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (widget.label case final label?) {
          return InkWell(
            onTap: toggle,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              isFocused: controller.isOpen, // Highlighted while open
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
              ),
              child: Text(
                DateFormat('MMM d, yyyy').format(widget.value),
                style: textTheme.bodyLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }
        return FilledButton.tonalIcon(
          onPressed: toggle,
          icon: const Icon(Icons.calendar_month_outlined, size: 18),
          label: Text(DateFormat('MMMM yyyy').format(widget.value)),
        );
      },
      menuChildren: [
        SizedBox(
          width: 264,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // THE YEAR, with ‹ › to change it
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous year',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: _year > firstYear
                        ? () => setState(() => _year--) // [STATE]
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      '$_year',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next year',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _year < lastYear
                        ? () => setState(() => _year++) // [STATE]
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // THE TWELVE MONTHS: four rows of three. Plain rows, not a
              // GridView: the menu measures its content's width, which a
              // scrolling grid can't report.
              for (var row = 0; row < 4; row++)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var col = 1; col <= 3; col++)
                        SizedBox(
                          width: 84,
                          height: 36,
                          child: _monthButton(DateTime(_year, row * 3 + col)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// One month: filled when selected, plain when it has data, grayed out
  /// when it doesn't.
  Widget _monthButton(DateTime month) {
    final label = Text(DateFormat('MMM').format(month)); // "Oct"
    final hasData = widget.available.contains(month);
    void pick() {
      widget.onChanged(month);
      _menu.close();
    }

    if (month == widget.value) {
      return FilledButton(onPressed: pick, child: label);
    }
    return TextButton(onPressed: hasData ? pick : null, child: label);
  }
}

/// A compact list to pick one option from: Material's DropdownButton in a
/// soft rounded box. (Your choice over Material 3's larger DropdownMenu.)
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  final T value; // The selected option
  final List<T> options; // All options
  final String Function(T option) labelOf; // How to display each option
  final ValueChanged<T> onChanged; // Runs when a new option is chosen

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final radius = BorderRadius.circular(8); // [STYLING]

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: radius,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: colors.onSurfaceVariant,
          ),
          style: textTheme.labelMedium?.copyWith(color: colors.onSurface),
          borderRadius: radius,
          dropdownColor: colors.surfaceContainer,
          focusColor: Colors.transparent,
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(labelOf(option))),
          ],
          onChanged: (option) {
            if (option != null) onChanged(option);
          },
        ),
      ),
    );
  }
}

/// A colored dot with a label, used in chart legends.
class LegendItem extends StatelessWidget {
  const LegendItem({
    super.key,
    required this.color,
    required this.label,
    this.enabled = true,
  });

  final Color color;
  final String label;
  final bool enabled; // false = dimmed, for series that don't apply

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.35,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// An arrow and a short text showing a change, colored good or bad.
class ChangeLine extends StatelessWidget {
  const ChangeLine({
    super.key,
    required this.text,
    required this.up,
    required this.good,
  });

  final String text; // Such as "+5.1% vs prior period"
  final bool up; // Arrow direction
  final bool good; // Green when true, red when false

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final color = good ? palette.good : palette.bad; // [STYLING]

    return Row(
      children: [
        Icon(
          up ? Icons.trending_up : Icons.trending_down,
          size: 16,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// A summary figure: label, value, and an optional change line.
class StatBlock extends StatelessWidget {
  const StatBlock({
    super.key,
    required this.label,
    required this.value,
    this.change,
    this.note,
  });

  final String label;
  final String value; // Already formatted
  final ChangeLine? change; // Null when there's nothing to compare with
  final String? note; // Shown instead of a change line, when there's none

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        change ??
            Text(
              note ?? 'No earlier data to compare',
              style: textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
      ],
    );
  }
}

// ============================================================
// SECTION 1: WHERE I STAND
// ============================================================

/// Am I okay? A small health badge: a breathing dot, "Financial health" and
/// the level (Healthy, Coping, Vulnerable) in its color, plus the score once
/// enough signs are measured. Hover for how many signs it's based on.
class HealthBadge extends StatelessWidget {
  const HealthBadge({super.key, required this.status});

  final HealthStatus status;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final color = switch (status.level) {
      HealthLevel.healthy => palette.good,
      HealthLevel.coping => palette.watch,
      HealthLevel.vulnerable => palette.bad,
      HealthLevel.unknown => colors.outlineVariant,
    };

    return Tooltip(
      message:
          'Based on ${status.measured} of ${status.total} vital signs'
          '${status.score == null ? '. The score shows once ${HealthStatus.scoreFrom} are measured.' : ''}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BreathingDot(color: color),
          const SizedBox(width: 8),
          Text('Financial health', style: muted),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: color.withValues(alpha: 0.14), // [STYLING] A soft tint
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: Text(
                status.score == null
                    ? status.level.label
                    : '${status.level.label} · ${status.score!.round()}',
                style: textTheme.labelLarge?.copyWith(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A status light, like an LED: a bright core with a small reflection and a
/// glow around it. Off = a flat gray dot, for what isn't measured yet.
class StatusLight extends StatelessWidget {
  const StatusLight({
    super.key,
    required this.color,
    this.on = true,
    this.size = 9,
    this.pulse = 1,
  });

  final Color color; // The status color; it's brightened when on
  final bool on;
  final double size;
  final double pulse; // 0 → 1: a halo that grows and fades; 1 = still

  @override
  Widget build(BuildContext context) {
    final core = on ? AppColors.lit(color) : color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? null : core,
        gradient: on
            ? RadialGradient(
                // [STYLING] The reflection, up and to the left
                center: const Alignment(-0.35, -0.4),
                radius: 0.9,
                colors: [
                  Color.lerp(core, Colors.white, 0.7)!,
                  core,
                  Color.lerp(core, Colors.black, 0.12)!,
                ],
                stops: const [0, 0.5, 1],
              )
            : null,
        boxShadow: [
          if (on) ...[
            // [STYLING] The glow: tight and strong, then wide and faint
            BoxShadow(color: core.withValues(alpha: 0.55), blurRadius: 5),
            BoxShadow(
              color: core.withValues(alpha: 0.3),
              blurRadius: 10,
              spreadRadius: 1,
            ),
            if (pulse < 1)
              BoxShadow(
                color: core.withValues(alpha: 0.4 * (1 - pulse)),
                spreadRadius: 7 * pulse,
              ),
          ],
        ],
      ),
    );
  }
}

/// A status light that breathes slowly when the screen opens: three soft
/// pulses (under 5 seconds, as accessibility guidelines ask), then still.
/// No motion at all when the system asks for reduced motion.
class BreathingDot extends StatefulWidget {
  const BreathingDot({super.key, required this.color});

  final Color color;

  @override
  State<BreathingDot> createState() => _BreathingDotState();
}

class _BreathingDotState extends State<BreathingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4500), // Three pulses of 1.5 s
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduce && !_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // Where we are in the current pulse: 0 → 1, three times
        final t = _controller.value;
        final phase = t >= 1 ? 1.0 : (t * 3) % 1;
        return StatusLight(color: widget.color, size: 10, pulse: phase);
      },
    );
  }
}

/// The vital signs behind financial health: eight tiles in the four
/// pillars (Spend, Save, Borrow, Plan), each green, amber or red against
/// its benchmark, or gray with what it needs. Hover a tile for how it's
/// measured.
class VitalSignsCard extends StatelessWidget {
  const VitalSignsCard({super.key, required this.signs});

  final List<VitalSign> signs;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final measured = signs.where((s) => s.status != SignStatus.unknown).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const CardTitle('Vital signs'),
            const Spacer(),
            Text('$measured of ${signs.length} measured', style: muted),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, pillar) in Pillar.values.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pillar.label, style: textTheme.labelLarge),
                    const SizedBox(height: 6),
                    for (final sign in signs.where((s) => s.pillar == pillar))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: VitalSignTile(sign: sign),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// One vital sign: a status dot and its name, the value, and the benchmark
/// (or, in gray, what it needs to be measured).
class VitalSignTile extends StatelessWidget {
  const VitalSignTile({super.key, required this.sign});

  final VitalSign sign;

  /// The value as it's read: "2.9 months", "$119.58", "12.4%".
  static String format(VitalSign s) => switch ((s.value, s.unit)) {
    (null, _) => '—',
    (final v?, SignUnit.months) =>
      '${formatMonthsCovered(v)} '
          '${formatMonthsCovered(v) == '1.0' ? 'month' : 'months'}',
    (final v?, SignUnit.dollars) => formatDollars(v),
    (final v?, SignUnit.percent) => formatPercent(v),
    (final v?, SignUnit.points) => v.toStringAsFixed(0),
  };

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final dot = switch (sign.status) {
      SignStatus.good => palette.good,
      SignStatus.watch => palette.watch,
      SignStatus.act => palette.bad,
      SignStatus.unknown => colors.outlineVariant,
    };
    final unknown = sign.status == SignStatus.unknown;

    return Tooltip(
      message: sign.explain,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow, // [STYLING] A quiet tile
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusLight(color: dot, on: !unknown),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sign.name,
                    style: muted,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              format(sign),
              style: textTheme.titleMedium?.copyWith(
                color: unknown ? colors.onSurfaceVariant : null,
              ),
            ),
            Text(
              unknown ? (sign.needs ?? sign.benchmark) : sign.benchmark,
              style: muted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// The ranges of the net worth trend, with their standard short labels.
enum TrendRange {
  oneMonth('1M', 'past month'),
  threeMonths('3M', 'past 3 months'),
  yearToDate('YTD', 'year to date'),
  oneYear('1Y', 'past year'),
  all('All', 'all time');

  const TrendRange(this.label, this.period);
  final String label; // On the pill
  final String period; // After the change: "+$1,200 (1.5%) past year"
}

/// Which line the trend draws.
enum TrendMeasure {
  netWorth('Net worth'),
  accessible('Accessible');

  const TrendMeasure(this.label);
  final String label;

  double? of(TrendPoint p) => this == netWorth ? p.netWorth : p.accessible;
}

/// Where I stand: Net worth | Accessible side by side, each with its change
/// over the range picked; the trend (hover to scrub: both figures follow the
/// point under the cursor); small range and measure pills under the chart;
/// then net worth split into Accessible, Locked and Owed.
class NetWorthSummary extends StatefulWidget {
  const NetWorthSummary({
    super.key,
    required this.accounts,
    required this.history,
    this.historyDates = const [],
    this.trend = const [],
    this.dailyTrend = const [],
    this.asOf,
  });

  final List<AccountBalance> accounts; // Current balances
  final List<double> history; // Net worth at earlier month-ends (fallback)
  final List<DateTime> historyDates; // The month-end of each, if known
  final List<TrendPoint> trend; // Month-ends since the first balance, then today
  final List<TrendPoint> dailyTrend; // The last 92 days, ending today
  final DateTime? asOf; // The newest record: "today" on the trend

  @override
  State<NetWorthSummary> createState() => _NetWorthSummaryState();
}

class _NetWorthSummaryState extends State<NetWorthSummary> {
  TrendRange _range = TrendRange.oneYear; // [STATE] The range picked
  TrendMeasure _measure = TrendMeasure.netWorth; // [STATE] The line drawn
  int? _hover; // [STATE] The point under the cursor, while scrubbing

  /// Month-end points: the trend given, or the older history plus today.
  List<TrendPoint> get _monthly {
    if (widget.trend.isNotEmpty) return widget.trend;
    final today = widget.asOf ?? DateTime.now();
    final h = widget.history;
    return [
      for (final (i, v) in h.indexed)
        TrendPoint(
          widget.historyDates.length == h.length
              ? widget.historyDates[i]
              : DateTime(today.year, today.month - h.length + i + 1, 0),
          v,
        ),
      TrendPoint(
        today,
        netWorthOf(widget.accounts),
        accessible: accessibleOf(widget.accounts),
      ),
    ];
  }

  bool get _daily =>
      (_range == TrendRange.oneMonth || _range == TrendRange.threeMonths) &&
      widget.dailyTrend.isNotEmpty;

  /// The points in the range picked.
  List<TrendPoint> _pointsFor(TrendRange range) {
    final today = widget.asOf ?? DateTime.now();
    final daily = widget.dailyTrend;
    bool after(TrendPoint p, DateTime from) => !p.date.isBefore(from);
    return switch (range) {
      TrendRange.oneMonth when daily.isNotEmpty =>
        daily
            .where(
              (p) => after(p, DateTime(today.year, today.month - 1, today.day)),
            )
            .toList(),
      TrendRange.threeMonths when daily.isNotEmpty => daily,
      TrendRange.oneMonth =>
        _monthly.length < 2 ? _monthly : _monthly.sublist(_monthly.length - 2),
      TrendRange.threeMonths =>
        _monthly
            .where((p) => after(p, DateTime(today.year, today.month - 3, 0)))
            .toList(),
      // Year to date starts from last year's closing balance (Dec 31).
      TrendRange.yearToDate =>
        _monthly.where((p) => after(p, DateTime(today.year, 1, 0))).toList(),
      TrendRange.oneYear =>
        _monthly
            .where((p) => after(p, DateTime(today.year, today.month - 11, 0)))
            .toList(),
      TrendRange.all => _monthly,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final accounts = widget.accounts;
    final inRange = _pointsFor(_range);

    // The line: only points that have a value for the measure drawn
    final shown = [
      for (final p in inRange)
        if (_measure.of(p) != null) p,
    ];
    final hover = _hover != null && _hover! < shown.length ? _hover : null;
    final dateFormat = DateFormat(_daily ? 'MMM d, yyyy' : 'MMM yyyy');

    // One headline figure: today's value (or the hovered point's) and its
    // change since the start of the range.
    Widget figure(TrendMeasure m, double today, {Color? color}) {
      final series = [
        for (final p in inRange)
          if (m.of(p) != null) p,
      ];
      final at = hover == null ? null : shown[hover];
      final value = at == null ? today : (m.of(at) ?? today);
      final start = series.isEmpty ? null : m.of(series.first);
      final change = start == null || series.length < 2 ? null : value - start;
      final percent = change == null || start == 0
          ? null
          : change / start!.abs() * 100;
      final period = at != null
          ? 'on ${at == shown.last ? 'today' : DateFormat('MMM d, yyyy').format(at.date)}'
          : _range == TrendRange.all && series.isNotEmpty
          ? 'since ${dateFormat.format(series.first.date)}'
          : _range.period;

      // The figure the chart draws is marked: its label takes its color.
      // Click a figure to draw it.
      final selected = m == _measure;
      final accent = m == TrendMeasure.accessible
          ? palette.cash
          : colors.onSurface;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() {
          _measure = m; // [STATE]
          _hover = null;
        }),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tooltip(
                message: m == TrendMeasure.netWorth
                    ? 'Everything you own minus everything you owe'
                    : 'Money you can use today: checking, savings, cash and '
                          'taxable investments, minus credit card balances',
                child: Text(
                  m.label,
                  style: selected
                      ? textTheme.bodySmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        )
                      : muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                formatDollars(value),
                style: textTheme.headlineMedium?.copyWith(color: color),
              ),
              const SizedBox(height: 4),
              if (change != null)
                ChangeLine(
                  text:
                      '${change >= 0 ? '+' : '−'}${formatDollars(change.abs())}'
                      '${percent == null ? '' : ' (${formatPercent(percent.abs())})'}'
                      ' $period',
                  up: change >= 0,
                  good: change >= 0,
                )
              else
                Text('Not enough history yet', style: muted),
            ],
          ),
        ),
      );
    }

    final accessibleNow = accessibleOf(accounts);

    // A small pill, the way finance apps show chart controls
    Widget pill(String label, bool on, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: on,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: textTheme.labelMedium,
      side: BorderSide.none,
      shape: const StadiumBorder(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // NET WORTH | ACCESSIBLE
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: figure(TrendMeasure.netWorth, netWorthOf(accounts)),
            ),
            const SizedBox(
              height: 72,
              child: VerticalDivider(width: 33), // Between the two figures
            ),
            Expanded(
              child: figure(
                TrendMeasure.accessible,
                accessibleNow,
                color: accessibleNow >= 0 ? palette.cash : palette.bad,
              ),
            ),
          ],
        ),

        // THE TREND
        if (shown.length >= 2) ...[
          const SizedBox(height: 16),
          NetWorthTrend(
            points: shown,
            measure: _measure,
            daily: _daily,
            onHover: (i) {
              if (i != _hover) setState(() => _hover = i); // [STATE]
            },
          ),
        ],
        const SizedBox(height: 8),

        // THE CONTROLS: small pills under the chart
        Row(
          children: [
            Wrap(
              key: const ValueKey('trend-range'),
              spacing: 4,
              children: [
                for (final r in TrendRange.values)
                  Tooltip(
                    message: r.period,
                    child: pill(r.label, r == _range, () {
                      setState(() {
                        _range = r; // [STATE]
                        _hover = null;
                      });
                    }),
                  ),
              ],
            ),
            const Spacer(),
            Wrap(
              key: const ValueKey('trend-measure'),
              spacing: 4,
              children: [
                for (final m in TrendMeasure.values)
                  pill(m.label, m == _measure, () {
                    setState(() {
                      _measure = m; // [STATE]
                      _hover = null;
                    });
                  }),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),

        // ACCESSIBLE · LOCKED · OWED
        MoneySplit(accounts: accounts),
      ],
    );
  }
}

/// The trend the way Empower and Robinhood draw a balance: a dollar scale on
/// the right with light gridlines, dates along the bottom, a dashed line at
/// the start value (above it = a gain), estimated months dashed, and a
/// crosshair with a dot and a value card on hover.
class NetWorthTrend extends StatelessWidget {
  const NetWorthTrend({
    super.key,
    required this.points,
    required this.measure,
    this.daily = false,
    this.onHover,
  });

  final List<TrendPoint> points; // Oldest first; the last is today
  final TrendMeasure measure; // Which value of each point to draw
  final bool daily; // Day points (1M, 3M) or month-ends
  final ValueChanged<int?>? onHover; // The point under the cursor, or null

  /// A round step for the dollar scale: 1, 2 or 5 × a power of ten.
  static double niceStep(double rough) {
    if (rough <= 0) return 1;
    final power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
    final f = rough / power;
    return (f <= 1 ? 1.0 : f <= 2 ? 2.0 : f <= 5 ? 5.0 : 10.0) * power;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final values = [for (final p in points) measure.of(p)!];
    final last = values.length - 1;
    final up = values.last >= values.first;
    final color = up ? palette.good : palette.bad;

    // THE SCALE: three or four round steps around the line
    final low = values.reduce(math.min), high = values.reduce(math.max);
    final step = niceStep(math.max(high - low, 1) / 3);
    final minY = (low / step).floor() * step.toDouble();
    final maxY = math.max((high / step).ceil() * step, minY + step).toDouble();

    // Dates shown along the bottom: the first, two between, and today
    final labelled = {0, (last / 3).round(), (last * 2 / 3).round(), last};
    final dateFormat = DateFormat(daily ? 'MMM d' : 'MMM yyyy');
    String dateOf(int i) =>
        i == last ? 'Today' : DateFormat('MMM d, yyyy').format(points[i].date);

    // Estimated months dashed: up to the last estimated point, then solid
    final lastEstimated = points.lastIndexWhere((p) => p.estimated);
    List<FlSpot> spots(int from, int to) => [
      for (var i = from; i <= to; i++) FlSpot(i.toDouble(), values[i]),
    ];
    final fade = BarAreaData(
      show: true,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
      ),
    );
    LineChartBarData line(List<FlSpot> s, {bool dashed = false}) =>
        LineChartBarData(
          spots: s,
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 2,
          dashArray: dashed ? [5, 4] : null,
          dotData: const FlDotData(show: false),
          belowBarData: fade,
        );
    final bars = lastEstimated <= 0
        ? [line(spots(0, last))]
        : lastEstimated >= last
        ? [line(spots(0, last), dashed: true)]
        : [
            line(spots(0, lastEstimated), dashed: true),
            line(spots(lastEstimated, last)),
          ];

    final start = values.first;
    final startLabel =
        'Start ${start < 0 ? '−' : ''}${formatShortDollars(start)}';

    return SizedBox(
      height: 190,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: last.toDouble(),
          minY: minY,
          maxY: maxY,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: step,
            getDrawingHorizontalLine: (_) => FlLine(
              color: colors.outlineVariant.withValues(alpha: 0.6),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            rightTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 64, // Room for "$100.0k" on one line
                interval: step,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(
                    '${v < 0 ? '−' : ''}${formatShortDollars(v)}',
                    style: muted,
                    maxLines: 1,
                    softWrap: false, // [LAYOUT] "k" stays on the line
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if (v != i || !labelled.contains(i)) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                    child: Text(
                      i == last ? 'Today' : dateFormat.format(points[i].date),
                      style: muted,
                    ),
                  );
                },
              ),
            ),
          ),
          // The start of the period: above the dashes is a gain
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(
                y: start,
                color: colors.outline,
                strokeWidth: 1,
                dashArray: [4, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topLeft,
                  padding: const EdgeInsets.only(left: 2, bottom: 2),
                  labelResolver: (_) => startLabel,
                  style: muted?.copyWith(
                    background: Paint()..color = colors.surfaceContainerLowest,
                  ),
                ),
              ),
            ],
          ),
          lineTouchData: LineTouchData(
            touchCallback: (event, response) {
              final touched = response?.lineBarSpots;
              onHover?.call(
                !event.isInterestedForInteractions ||
                        touched == null ||
                        touched.isEmpty
                    ? null
                    : touched.first.x.round(),
              );
            },
            // The crosshair: a thin line and a dot with a ring
            getTouchedSpotIndicator: (bar, indexes) => [
              for (final _ in indexes)
                TouchedSpotIndicatorData(
                  FlLine(color: colors.outline, strokeWidth: 1),
                  FlDotData(
                    getDotPainter: (spot, percent, bar, index) =>
                        FlDotCirclePainter(
                          radius: 4.5,
                          color: color,
                          strokeWidth: 2,
                          strokeColor: colors.surfaceContainerLowest,
                        ),
                  ),
                ),
            ],
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => tooltipColor(context),
              fitInsideHorizontally: true, // [LAYOUT] Never cut at an edge
              fitInsideVertically: true,
              getTooltipItems: (touched) => [
                // Two lines meet where the estimate ends: one card only
                for (final (k, s) in touched.indexed)
                  k > 0
                      ? null
                      : LineTooltipItem(
                          '${dateOf(s.x.round())}\n${formatDollars(s.y)}'
                          '${points[s.x.round()].estimated ? '\nEstimated' : ''}',
                          tooltipTextStyle(context),
                        ),
              ],
            ),
          ),
          lineBarsData: bars,
        ),
      ),
    );
  }
}

/// Net worth split by how usable the money is: a bar of the assets
/// (Accessible | Locked), then three columns, each with a header (icon,
/// name, total), its accounts with amounts aligned right, and what the
/// money is for.
class MoneySplit extends StatelessWidget {
  const MoneySplit({super.key, required this.accounts});

  final List<AccountBalance> accounts;

  static const _meaning = {
    MoneyGroup.accessible: 'Usable today',
    MoneyGroup.locked: 'Retirement at 59½; HSA for medical',
    MoneyGroup.owed: 'Paid monthly from essentials',
  };

  static const _tooltip = {
    MoneyGroup.accessible:
        'Checking, savings, cash and taxable investments, minus credit card '
        'balances. This is what an emergency, a down payment or a degree '
        'can be paid from.',
    MoneyGroup.locked:
        'Retirement accounts and the HSA. They grow your net worth, but the '
        'money is meant for later or for medical costs.',
    MoneyGroup.owed:
        'Loans still to pay. Card balances are already taken from '
        'Accessible.',
  };

  static const _icons = {
    MoneyGroup.accessible: Icons.account_balance_wallet_outlined,
    MoneyGroup.locked: Icons.lock_outline,
    MoneyGroup.owed: Icons.receipt_long_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    Color colorOf(MoneyGroup g) => switch (g) {
      MoneyGroup.accessible => palette.cash,
      MoneyGroup.locked => palette.retirement,
      MoneyGroup.owed => palette.bad,
    };

    final accessible = moneyIn(MoneyGroup.accessible, accounts);
    final locked = moneyIn(MoneyGroup.locked, accounts);

    Widget column(MoneyGroup g) {
      final total = moneyIn(g, accounts);
      final members = [
        for (final a in accounts)
          if (moneyGroupOf(a) == g) a,
      ]..sort((a, b) => b.amount.compareTo(a.amount)); // Largest first

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // THE HEADER: icon, name, total
          Tooltip(
            message: _tooltip[g]!,
            child: Row(
              children: [
                Icon(_icons[g], size: 16, color: colorOf(g)),
                const SizedBox(width: 6),
                // [LAYOUT] The name gives way ("Accessi…"); the total never does
                Expanded(
                  child: Text(
                    g.label,
                    style: textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatBalance(g == MoneyGroup.owed ? -total : total),
                  style: textTheme.titleSmall?.copyWith(
                    color: g == MoneyGroup.locked ? null : colorOf(g),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 12),

          // ITS ACCOUNTS, amounts aligned right
          if (members.isEmpty) Text('None', style: muted),
          for (final a in members)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      a.name,
                      style: muted,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    // A card balance is taken from Accessible
                    formatBalance(
                      a.isLiability && g == MoneyGroup.accessible
                          ? -a.amount
                          : a.amount,
                    ),
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),

          // WHAT THE MONEY IS FOR
          Text(_meaning[g]!, style: muted),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // THE BAR: what the assets are made of
        if (accessible > 0 || locked > 0)
          ClipRRect(
            borderRadius: BorderRadius.circular(6), // [STYLING] Rounded ends
            child: SizedBox(
              height: 12,
              child: Row(
                // [LAYOUT] Stretch: an empty ColoredBox is otherwise 0 px tall
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (accessible > 0)
                    Expanded(
                      flex: math.max(1, (accessible * 100).round()),
                      child: ColoredBox(color: colorOf(MoneyGroup.accessible)),
                    ),
                  if (accessible > 0 && locked > 0) const SizedBox(width: 2),
                  if (locked > 0)
                    Expanded(
                      flex: math.max(1, (locked * 100).round()),
                      child: ColoredBox(color: colorOf(MoneyGroup.locked)),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),

        // THE THREE COLUMNS, with dividers between them
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, g) in MoneyGroup.values.indexed) ...[
                if (i > 0) const VerticalDivider(width: 33),
                Expanded(child: column(g)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================
// SECTION 2: HOW I'M TRENDING
// ============================================================

/// The ranges of the Cash flow card, with their standard short labels.
enum CashFlowRange {
  week('7D', 'Last 7 days'),
  monthToDate('MTD', 'Month to date'),
  threeMonths('3M', 'Last 3 months', months: 3),
  sixMonths('6M', 'Last 6 months', months: 6),
  oneYear('1Y', 'Last 12 months', months: 12),
  threeYears('3Y', 'Last 3 years', months: 36);

  const CashFlowRange(this.label, this.tooltip, {this.months = 0});
  final String label; // On the button: "MTD"
  final String tooltip; // On hover: "Month to date"
  final int months; // How many months; 0 for the daily ranges
}

/// Cash flow over a selectable range: four figures for that range, each
/// compared with the period just before it, and the chart that fits it.
class CashFlowCard extends StatefulWidget {
  const CashFlowCard({super.key, required this.months, required this.days});

  final List<PeriodTotals> months; // Oldest first
  final List<PeriodTotals> days; // Each day since the 1st of last month

  @override
  State<CashFlowCard> createState() => _CashFlowCardState();
}

class _CashFlowCardState extends State<CashFlowCard> {
  // [STATE] Selected range: the trend, once a month is complete. This month
  // is already in the header
  late CashFlowRange _range = _hasHistory
      ? CashFlowRange.sixMonths
      : CashFlowRange.monthToDate;

  bool get _hasHistory {
    final today = widget.days.isEmpty
        ? DateTime.now()
        : widget.days.last.start;
    final thisMonth = DateTime(today.year, today.month);
    return widget.months.any((m) => m.start.isBefore(thisMonth));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final days = widget.days;

    // WHAT TO SHOW: the periods in range, the periods to compare with, and
    // how to name both.
    late final List<PeriodTotals> shown;
    late final List<PeriodTotals> earlier;
    late final String rangeText; // "Dec 1 – 11"
    late final String priorText; // "Nov 1 – 11", "prior 7 days"
    late final Widget chart;
    // "Nov 1 – 27", "Nov 28 – Dec 4", "Oct – Dec 2026", "Jan 2024 – Dec 2026"
    String daySpan(List<PeriodTotals> p) {
      if (p.isEmpty) return '';
      final (a, b) = (p.first.start, p.last.start);
      final first = DateFormat('MMM d').format(a);
      if (p.length == 1) return first;
      return a.month == b.month
          ? '$first – ${b.day}'
          : '$first – ${DateFormat('MMM d').format(b)}';
    }

    String monthSpan(List<PeriodTotals> p) {
      if (p.isEmpty) return '';
      final (a, b) = (p.first.start, p.last.start);
      if (p.length == 1) return DateFormat('MMM yyyy').format(a);
      return a.year == b.year
          ? '${DateFormat('MMM').format(a)} – ${DateFormat('MMM yyyy').format(b)}'
          : '${DateFormat('MMM yyyy').format(a)} – '
                '${DateFormat('MMM yyyy').format(b)}';
    }

    // The newest day, and all of last month: a rate (a share of income) can
    // fairly be compared with a whole month, unlike dollar amounts.
    final today = days.isEmpty ? DateTime.now() : days.last.start;
    final thisMonthStart = DateTime(today.year, today.month);
    final lastMonthStart = DateTime(today.year, today.month - 1);
    final lastMonth = [
      for (final d in days)
        if (!d.start.isBefore(lastMonthStart) &&
            d.start.isBefore(thisMonthStart))
          d,
    ];
    final lastMonthName = DateFormat('MMMM').format(lastMonthStart);
    RangeSummary? rateFallback; // Used when the earlier range has no rate
    var rateAlwaysVsLastMonth = false;

    switch (_range) {
      case CashFlowRange.week:
        shown = lastN(days, 7);
        earlier = previousN(days, shown.length);
        rangeText = daySpan(shown);
        priorText = 'prior 7 days';
        // Biweekly pay: the prior 7 days may hold no paycheck, so no rate.
        rateFallback = lastMonth.isEmpty ? null : RangeSummary(lastMonth);
        chart = DailyCashFlowChart(days: shown);
      case CashFlowRange.monthToDate:
        shown = [
          for (final d in days)
            if (!d.start.isBefore(thisMonthStart)) d,
        ];
        // Amounts: the same days of last month, not all of it.
        earlier = lastMonth.take(shown.length).toList();
        // The rate: all of last month, whichever side of payday today is.
        rateFallback = lastMonth.isEmpty ? null : RangeSummary(lastMonth);
        rateAlwaysVsLastMonth = true;
        rangeText = daySpan(shown);
        priorText = daySpan(earlier);
        chart = PaceChart(thisMonth: shown, lastMonth: lastMonth, today: today);
      default:
        // Complete months only: this month is still under way (that's MTD).
        final complete = [
          for (final m in widget.months)
            if (m.start.isBefore(thisMonthStart)) m,
        ];
        shown = lastN(complete, _range.months);
        earlier = previousN(complete, shown.length);
        rangeText = monthSpan(shown);
        priorText = 'prior ${shown.length} months';
        chart = MirroredCashFlowChart(months: shown);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // HEADER: title, dates in range, range selector
        Row(
          children: [
            const Expanded(child: CardTitle('Cash flow')),
            Text(
              rangeText,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            SegmentedButton<CashFlowRange>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                for (final r in CashFlowRange.values)
                  ButtonSegment(
                    value: r,
                    label: Text(r.label),
                    tooltip: r.tooltip, // "Month to date"
                  ),
              ],
              selected: {_range},
              onSelectionChanged: (picked) =>
                  setState(() => _range = picked.first), // [STATE]
            ),
          ],
        ),
        const SizedBox(height: 16),

        // FIGURES | CHART
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 1,
              child: _figures(
                RangeSummary(shown),
                earlier.isEmpty ? null : RangeSummary(earlier),
                priorText,
                rateFallback: rateFallback,
                rateFallbackName: lastMonthName,
                rateAlwaysVsFallback: rateAlwaysVsLastMonth,
              ),
            ),
            const SizedBox(width: 32),
            Expanded(flex: 2, child: chart),
          ],
        ),
      ],
    );
  }

  /// The four figures for the shown range, compared with the range before it.
  /// [prior] names that earlier range: "Nov 1 – 11", "prior 3 months".
  /// The savings rate compares with [rateFallback] (a whole month, named
  /// [rateFallbackName]) always when [rateAlwaysVsFallback], or else when the
  /// earlier range had no income and so no rate.
  Widget _figures(
    RangeSummary now,
    RangeSummary? before,
    String prior, {
    RangeSummary? rateFallback,
    String rateFallbackName = '',
    bool rateAlwaysVsFallback = false,
  }) {
    final vs = 'vs $prior';

    /// A percent change; from $0 a percent can't be worked out, so the
    /// change is shown in dollars instead.
    ChangeLine? changeLine(
      double current,
      double? previous, {
      bool higherIsBetter = true,
    }) {
      if (previous == null) return null; // Nothing earlier to compare with
      final percent = percentChange(current, previous);
      final difference = current - previous;
      final up = difference >= 0;
      return ChangeLine(
        text: percent == null
            ? '${formatSignedDollars(difference)} $vs'
            : '${formatChange(percent)} $vs',
        up: up,
        good: up == higherIsBetter,
      );
    }

    final netChange = before == null
        ? null
        : now.netCashFlow - before.netCashFlow;
    // SAVINGS RATE: what to compare with, and its name.
    final rate = now.savingsRate;
    final useFallback =
        rateFallback != null &&
        (rateAlwaysVsFallback || before?.savingsRate == null);
    final (previousRate, rateVsName) = useFallback
        ? (rateFallback?.savingsRate, rateFallbackName)
        : (before?.savingsRate, prior);
    final rateChange = (rate != null && previousRate != null)
        ? rate - previousRate
        : null;
    final hasRateBase = useFallback || before != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatBlock(
          label: 'Total income',
          value: formatDollars(now.income),
          change: now.income == 0 && before?.income == 0
              ? null
              : changeLine(now.income, before?.income),
          note: before == null ? null : 'No income in either period',
        ),
        const SizedBox(height: 20),
        StatBlock(
          label: 'Total expenses',
          value: formatDollars(now.expense),
          change: now.expense == 0 && before?.expense == 0
              ? null
              : changeLine(now.expense, before?.expense, higherIsBetter: false),
          note: before == null ? null : 'No expenses in either period',
        ),
        const SizedBox(height: 20),
        Tooltip(
          message: now.movedOut.abs() < 0.005
              ? 'How much your Accessible money changed'
              : 'How much your Accessible money changed, with '
                    '${formatDollars(now.movedOut.abs())} moved '
                    '${now.movedOut > 0 ? 'out to' : 'in from'} other accounts',
          child: StatBlock(
            label: 'Net cash flow',
            value: formatDollars(now.netCashFlow),
            change: netChange == null
                ? null
                : ChangeLine(
                    text: '${formatSignedDollars(netChange)} $vs',
                    up: netChange >= 0,
                    good: netChange >= 0,
                  ),
          ),
        ),
        const SizedBox(height: 20),
        StatBlock(
          label: 'Savings rate',
          value: rate == null ? '–' : formatPercent(rate),
          // A rate needs income: say which period had none.
          note: !hasRateBase
              ? null
              : rate == null
              ? 'No income yet in this period'
              : 'No income in $rateVsName to compare',
          change: rateChange == null
              ? null
              : ChangeLine(
                  text: '${formatPoints(rateChange)} vs $rateVsName',
                  up: rateChange >= 0,
                  good: rateChange >= 0,
                ),
        ),
      ],
    );
  }
}

/// Shared look for the cash flow charts: labels under the bars, in muted text.
Widget _axisLabel(BuildContext context, String text) {
  final textTheme = Theme.of(context).textTheme; // [STYLING]
  final colors = Theme.of(context).colorScheme; // [STYLING]
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
    ),
  );
}

const _chartHeight = 220.0; // [LAYOUT] Same height for every range

/// 7D: income and expense bars side by side for each day.
class DailyCashFlowChart extends StatelessWidget {
  const DailyCashFlowChart({super.key, required this.days});

  final List<PeriodTotals> days; // Oldest first

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            LegendItem(color: palette.income, label: 'Income'),
            LegendItem(color: palette.expense, label: 'Expenses'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: _chartHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / math.max(1, days.length);
              final width = (slot * 0.3).clamp(3.0, 16.0).toDouble();
              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= days.length) {
                            return const SizedBox.shrink();
                          }
                          return _axisLabel(
                            context,
                            DateFormat('EEE').format(days[i].start),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => tooltipColor(context),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final day = days[group.x];
                        return BarTooltipItem(
                          [
                            DateFormat('EEE, MMM d').format(day.start),
                            'Income ${formatDollars(day.income)}',
                            'Expenses ${formatDollars(day.expense)}',
                          ].join('\n'),
                          tooltipTextStyle(context),
                        );
                      },
                    ),
                  ),
                  barGroups: [
                    for (final (i, day) in days.indexed)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 3,
                        barRods: [
                          BarChartRodData(
                            toY: day.income,
                            color: palette.income,
                            width: width,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          BarChartRodData(
                            toY: day.expense,
                            color: palette.expense,
                            width: width,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 3M to 3Y: income rises above the zero line, expenses drop below it, and
/// a line follows the net cash flow. Hovering a month shows its savings rate.
class MirroredCashFlowChart extends StatelessWidget {
  const MirroredCashFlowChart({super.key, required this.months});

  final List<PeriodTotals> months; // Oldest first

  /// The label under each bar. Long ranges label only each January.
  String _label(DateTime month) {
    if (months.length > 18) return month.month == 1 ? '${month.year}' : '';
    return DateFormat('MMM').format(month);
  }

  /// What hovering a month shows, savings rate included.
  String _tooltip(PeriodTotals m) {
    final rate = m.income > 0
        ? (m.income - m.expense) / m.income * 100
        : null;
    return [
      DateFormat('MMM yyyy').format(m.start),
      'Income ${formatDollars(m.income)}',
      'Expenses ${formatDollars(m.expense)}',
      'Net cash flow ${formatDollars(m.netCashFlow)}',
      'Savings rate ${rate == null ? '–' : formatPercent(rate)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final n = months.length;

    // One scale for the bars and the line, with room above and below.
    var top = 1.0, bottom = -1.0;
    for (final m in months) {
      top = math.max(top, math.max(m.income, m.netCashFlow));
      bottom = math.min(bottom, math.min(-m.expense, m.netCashFlow));
    }
    final maxY = top * 1.12, minY = bottom * 1.12;

    // Both charts leave the same 24 px for labels, so they line up.
    const noTitles = AxisTitles();
    final hiddenBottom = AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        getTitlesWidget: (value, meta) => const SizedBox.shrink(),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            LegendItem(color: palette.income, label: 'Income'),
            LegendItem(color: palette.expense, label: 'Expenses'),
            LegendItem(color: palette.savings, label: 'Net cash flow'),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: _chartHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / math.max(1, n);
              return Stack(
                fit: StackFit.expand, // [LAYOUT] Both charts fill the box
                children: [
                  // THE BARS: one per month, from −expenses up to +income
                  BarChart(
                    BarChartData(
                      minY: minY,
                      maxY: maxY,
                      alignment: BarChartAlignment.spaceAround,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: 0,
                            color: colors.outlineVariant,
                            strokeWidth: 1,
                          ),
                        ],
                      ),
                      titlesData: FlTitlesData(
                        topTitles: noTitles,
                        rightTitles: noTitles,
                        leftTitles: noTitles,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= n) {
                                return const SizedBox.shrink();
                              }
                              return _axisLabel(
                                context,
                                _label(months[i].start),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipColor: (_) => tooltipColor(context),
                          getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                              BarTooltipItem(
                                _tooltip(months[group.x]),
                                tooltipTextStyle(context),
                                textAlign: TextAlign.left,
                              ),
                        ),
                      ),
                      barGroups: [
                        for (final (i, m) in months.indexed)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                fromY: -m.expense,
                                toY: m.income,
                                width: (slot * 0.5).clamp(3.0, 28.0).toDouble(),
                                color: palette.income,
                                borderRadius: BorderRadius.circular(2),
                                rodStackItems: [
                                  BarChartRodStackItem(
                                    -m.expense,
                                    0,
                                    palette.expense,
                                  ),
                                  BarChartRodStackItem(
                                    0,
                                    m.income,
                                    palette.income,
                                  ),
                                ],
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),

                  // THE NET LINE, drawn on top. Month i sits at the middle of
                  // slot i, as the bars do. It ignores the pointer, so hovering
                  // reaches the bars below.
                  IgnorePointer(
                    child: LineChart(
                      LineChartData(
                        minX: -0.5,
                        maxX: n - 0.5,
                        minY: minY,
                        maxY: maxY,
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        lineTouchData: LineTouchData(enabled: false),
                        titlesData: FlTitlesData(
                          topTitles: noTitles,
                          rightTitles: noTitles,
                          leftTitles: noTitles,
                          bottomTitles: hiddenBottom,
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: [
                              for (final (i, m) in months.indexed)
                                FlSpot(i.toDouble(), m.netCashFlow),
                            ],
                            color: palette.savings,
                            barWidth: 2,
                            preventCurveOverShooting: true,
                            isCurved: n > 2,
                            dotData: FlDotData(show: n <= 18),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// MTD: running spending this month against last month on the same day,
/// with income so far and a marker on today.
class PaceChart extends StatelessWidget {
  const PaceChart({
    super.key,
    required this.thisMonth,
    required this.lastMonth,
    required this.today,
  });

  final List<PeriodTotals> thisMonth; // Day 1 to today
  final List<PeriodTotals> lastMonth; // All of last month
  final DateTime today;

  /// Running totals: [10, 5, 20] → spots at days 1, 2, 3 of 10, 15, 35.
  static List<FlSpot> _running(
    List<PeriodTotals> days,
    double Function(PeriodTotals) amountOf,
  ) {
    var total = 0.0;
    return [
      for (final d in days)
        FlSpot(d.start.day.toDouble(), total += amountOf(d)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;

    // Each series: its running totals, name, and color. Empty ones are left
    // out (no last month yet), so the tooltip names follow the lines drawn.
    final series = [
      (_running(thisMonth, (d) => d.expense), 'This month', palette.expense),
      (_running(lastMonth, (d) => d.expense), 'Last month', colors.outline),
      (_running(thisMonth, (d) => d.income), 'Income so far', palette.income),
    ].where((s) => s.$1.isNotEmpty).toList();

    var top = 1.0;
    for (final (spots, _, _) in series) {
      for (final spot in spots) {
        top = math.max(top, spot.y);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            for (final (_, name, color) in series)
              LegendItem(color: color, label: name),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: _chartHeight,
          child: LineChart(
            LineChartData(
              minX: 1,
              maxX: daysInMonth.toDouble(),
              minY: 0,
              maxY: top * 1.12,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              extraLinesData: ExtraLinesData(
                verticalLines: [
                  VerticalLine(
                    x: today.day.toDouble(),
                    color: colors.outline,
                    strokeWidth: 1,
                    dashArray: [2, 3],
                    label: VerticalLineLabel(
                      show: true,
                      // [LAYOUT] On the side with room for it
                      alignment: today.day > daysInMonth - 4
                          ? Alignment.topLeft
                          : Alignment.topRight,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      labelResolver: (_) => 'Today',
                    ),
                  ),
                ],
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final day = value.toInt();
                      // Label the 1st, each week, and the last day, unless
                      // the week's label would sit on the last day's.
                      final last = day == daysInMonth;
                      final week = day % 7 == 1 && daysInMonth - day > 3;
                      if (!last && !week) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        space: 0,
                        // [LAYOUT] Never cut at an edge
                        fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                        child: _axisLabel(
                          context,
                          DateFormat('MMM d').format(
                            DateTime(today.year, today.month, day),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => tooltipColor(context),
                  getTooltipItems: (touched) => [
                    for (final t in touched)
                      LineTooltipItem(
                        '${series[t.barIndex].$2} ${formatDollars(t.y)}',
                        tooltipTextStyle(context),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                for (final (spots, name, color) in series)
                  LineChartBarData(
                    spots: spots,
                    color: color,
                    // Last month: a thin dashed line, for reference.
                    barWidth: name == 'Last month' ? 1.5 : 2.5,
                    dashArray: name == 'Last month' ? [4, 3] : null,
                    // Income arrives on paydays, so it rises in steps.
                    isStepLineChart: name == 'Income so far',
                    dotData: const FlDotData(show: false),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// SECTION 3: THIS MONTH
// ============================================================

/// The month's spending plan, with its own month selector.
class ThisMonthSection extends StatefulWidget {
  const ThisMonthSection({
    super.key,
    required this.months,
    required this.updatedOn,
  });

  final Map<DateTime, MonthDetail> months; // Newest first
  final DateTime updatedOn; // The newest record: the month under way

  @override
  State<ThisMonthSection> createState() => _ThisMonthSectionState();
}

class _ThisMonthSectionState extends State<ThisMonthSection> {
  DateTime? _month; // [STATE] Selected month (null until there's data)

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]

    if (widget.months.isEmpty) {
      return const AppCard(child: Text('No transactions or paychecks yet.'));
    }
    // Start on the newest month, or reset if a reload removed the selection.
    if (_month == null || !widget.months.containsKey(_month)) {
      _month = widget.months.keys.first;
    }
    final month = _month!;
    final detail = widget.months[month]!;
    final keys = widget.months.keys.toList(); // Newest first
    final index = keys.indexOf(month);
    final newer = index > 0 ? keys[index - 1] : null;
    final older = index < keys.length - 1 ? keys[index + 1] : null;
    final inProgress =
        month == DateTime(widget.updatedOn.year, widget.updatedOn.month);

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start, // [LAYOUT] Selector on the left
      children: [
        // MONTH SELECTOR: step with the arrows, or jump with the list
        Transform.translate(
          offset: const Offset(-8, 0), // [LAYOUT] ‹ on the cards' edge
          child: Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: older == null
                  ? null
                  : () => setState(() => _month = older), // [STATE]
            ),
            AppDropdown<DateTime>(
              value: month,
              options: keys,
              labelOf: formatMonthLabel, // "November", or "December 2025"
              onChanged: (m) => setState(() => _month = m), // [STATE]
            ),
            IconButton(
              tooltip: 'Next month',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: newer == null
                  ? null
                  : () => setState(() => _month = newer), // [STATE]
            ),
          ],
        ),
        ),
        // Under way: say so, under the month
        if (inProgress)
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 2),
            child: Text(
              'As of ${DateFormat('MMM d').format(widget.updatedOn)}',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 12),
        AppCard(child: SpendingPlanView(detail: detail)),
      ],
    );
  }
}

/// The month's income, divided into Planned, Spent, Transfers, Savings goal,
/// and what's left to spend. Same pieces as the statement.
class SpendingPlanView extends StatelessWidget {
  const SpendingPlanView({super.key, required this.detail});

  final MonthDetail detail;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context); // [STYLING] Colors by meaning
    final textTheme = Theme.of(context).textTheme; // [STYLING]
    final colors = Theme.of(context).colorScheme; // [STYLING]
    final muted = textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);

    final left = detail.leftToSpend;
    final over = left < 0; // Spending went past the plan
    final transfers = detail.transfersTotal; // Positive = out, negative = in
    final other = detail.otherIncomeTotal;

    // With essentials marked, the same words and colors as the statement
    // and the money flow: Essentials (gray) and Discretionary (red).
    // Without them, the original Planned / Spent.
    final split = detail.hasEssentials;
    final (firstName, firstAmount, firstColor) = split
        ? ('Essentials', detail.essentialTotal, palette.flowDeduction)
        : ('Planned', detail.plannedTotal, palette.expense);
    final (secondName, secondAmount, secondColor) = split
        ? ('Discretionary', detail.discretionarySpendTotal, palette.flowSpending)
        : ('Spent', detail.spentTotal, palette.spent);

    final pieces = <PieChartSectionData>[
      if (firstAmount > 0) _piece(firstAmount, firstColor),
      if (secondAmount > 0) _piece(secondAmount, secondColor),
      if (transfers > 0) _piece(transfers, palette.balance),
      if (detail.savingsGoal > 0) _piece(detail.savingsGoal, palette.savings),
      if (left > 0) _piece(left, palette.available),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CardTitle('Spending plan'),
        const SizedBox(height: 4),
        Text(
          other > 0
              ? 'Income ${formatDollars(detail.totalIncome)} '
                    '(take-home + ${formatDollars(other)} other)'
              : 'Take-home income ${formatDollars(detail.income)}',
          style: muted,
        ),
        const SizedBox(height: 16),

        // [LAYOUT] The ring, and its parts beside it
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
        // RING with what's left in the center
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: 2,
                    centerSpaceRadius: 58,
                    sections: pieces,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatDollars(left.abs()),
                      style: textTheme.titleLarge?.copyWith(
                        color: over ? palette.deficit : null,
                      ),
                    ),
                    Text(
                      over ? 'over budget' : 'left to spend',
                      style: textTheme.labelSmall?.copyWith(
                        color: over
                            ? palette.deficit
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(width: 48),

        // BREAKDOWN: also serves as the legend
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
        _row(textTheme, firstName, firstAmount, firstColor),
        _row(textTheme, secondName, secondAmount, secondColor),
        if (transfers != 0)
          _row(
            textTheme,
            transfers > 0 ? 'Transfers out' : 'Transfers in',
            transfers.abs(),
            palette.balance,
          ),
        _row(textTheme, 'Savings goal', detail.savingsGoal, palette.savings),
        _row(
          textTheme,
          over ? 'Over budget' : 'Left to spend',
          left.abs(),
          over ? palette.deficit : palette.available,
        ),
              ],
            ),
          ),
        ),
            ],
          ),
        ),
      ],
    );
  }

  /// One section of the ring.
  PieChartSectionData _piece(double value, Color color) {
    return PieChartSectionData(
      value: value,
      color: color,
      radius: 14,
      showTitle: false,
    );
  }

  /// One line of the breakdown: marker, label, amount.
  Widget _row(TextTheme textTheme, String label, double amount, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: textTheme.bodyMedium)),
          Text(
            formatDollars(amount),
            style: textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
