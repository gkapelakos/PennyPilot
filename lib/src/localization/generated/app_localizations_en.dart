// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get monthlyBudget => 'Monthly budget';

  @override
  String get suggestedCategory => 'Suggested category';

  @override
  String get welcomeHeading => 'Where does your money go?';

  @override
  String get welcomeBody =>
      'Track spending and recurring bills on this device. No account needed.';

  @override
  String get homeLabel => 'Home';

  @override
  String get activityLabel => 'Activity';

  @override
  String get billsLabel => 'Bills';

  @override
  String get monthlyNet => 'Monthly net';

  @override
  String get emptyMonth => 'No entries this month';

  @override
  String get startLedger =>
      'Add a purchase, payday or receipt to see your monthly totals here.';

  @override
  String get entryFailed => 'Couldn’t save. Your entry is still here.';

  @override
  String get keepCurrency => 'Saved in the selected currency';

  @override
  String get byDay => 'Daily spending';

  @override
  String get noSpending => 'No expenses this month';

  @override
  String get moreOptions => 'More options';

  @override
  String get nextBills => 'Next payments';

  @override
  String get lastMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get thisMonth => 'This month';

  @override
  String get safeToday => 'Safe to spend today';

  @override
  String get budgetLeft => 'Budget left';

  @override
  String get ledgerSearch => 'Merchant, category, notes or amount';

  @override
  String get appName => 'PennyPilot';

  @override
  String get demo => 'DEMO';

  @override
  String get scanEmails => 'Scan Emails';

  @override
  String errorScanning(String error) {
    return 'Error scanning: $error';
  }

  @override
  String get spendingByCategory => 'Spending by Category';

  @override
  String get spendingPulse => 'Spending Pulse';

  @override
  String get recentTransactions => 'Recent Transactions';

  @override
  String get viewAll => 'View All';

  @override
  String errorLoadingTransactions(String error) {
    return 'Error loading transactions: $error';
  }

  @override
  String get upcomingSubscriptions => 'Upcoming Subscriptions';

  @override
  String get noActiveSubscriptions => 'No active subscriptions detected.';

  @override
  String renewingInDays(int days) {
    return 'Renewing in $days days';
  }

  @override
  String errorLoadingSubscriptions(String error) {
    return 'Error loading subscriptions: $error';
  }

  @override
  String get noTransactionsYet => 'No Transactions Yet';

  @override
  String get connectEmailDescription =>
      'Connect your email to automatically scan for receipts and track your spending.';

  @override
  String get connectEmail => 'Connect Email';

  @override
  String get overview => 'Overview';

  @override
  String get transactions => 'Transactions';

  @override
  String get subs => 'Subs';

  @override
  String get insights => 'Insights';

  @override
  String get settings => 'Settings';

  @override
  String get appearance => 'Appearance';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get system => 'System';

  @override
  String get pitchBlackOled => 'Pitch Black OLED';

  @override
  String get oledDescription => 'Completely black background for OLED screens';

  @override
  String get accounts => 'Accounts';

  @override
  String get manageConnectedAccounts => 'Manage connected accounts';

  @override
  String get noAccountsConnected => 'No accounts connected';

  @override
  String accountsConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count accounts connected',
      one: '1 account connected',
    );
    return '$_temp0';
  }

  @override
  String get language => 'Language';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get general => 'General';

  @override
  String get primaryCurrency => 'Primary Currency';

  @override
  String get manageCategories => 'Manage Categories';

  @override
  String get privacySecurity => 'Privacy & Security';

  @override
  String get securitySection => 'Security';

  @override
  String get biometricLock => 'Biometric Lock';

  @override
  String get biometricLockAvailableSubtitle =>
      'Require authentication to open the app';

  @override
  String get biometricLockUnavailableSubtitle =>
      'Biometrics not available on this device';

  @override
  String get localOnlyMode => 'Local-Only Mode';

  @override
  String get localOnlyModeSubtitle =>
      'Pause email, exchange rates and update checks.';

  @override
  String get dataManagementSection => 'Data Management';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get exportCsvSubtitle =>
      'Open your transactions in Excel or Google Sheets';

  @override
  String get dangerZone => 'Danger Zone';

  @override
  String get nuclearWipe => 'Nuclear Wipe';

  @override
  String get nuclearWipeSubtitle =>
      'Delete all transactions, categories, and disconnect accounts.';

  @override
  String get wipeConfirmTitle => 'Are you absolutely sure?';

  @override
  String get wipeConfirmBody =>
      'This is the Nuclear Option. It will permanently delete all your local data and disconnect your email accounts.\n\nThis action cannot be undone.';

  @override
  String get wipeCancel => 'Cancel';

  @override
  String get wipeConfirmAction => 'WIPE EVERYTHING';

  @override
  String get wipeSuccessMessage => 'All data has been wiped.';

  @override
  String get privacyAudit => 'Privacy Audit';

  @override
  String get rescanEmails => 'Rescan Emails';

  @override
  String get scanningEmails => 'Scanning emails...';

  @override
  String get scanComplete => 'Scan complete';

  @override
  String scanFailed(String error) {
    return 'Scan failed: $error';
  }

  @override
  String get backups => 'Backups';

  @override
  String get aboutPennyPilot => 'About PennyPilot';

  @override
  String get selectCurrency => 'Select Currency';

  @override
  String get searchHint => 'Search merchant or notes...';

  @override
  String get closeSearch => 'Close Search';

  @override
  String get search => 'Search';

  @override
  String get scanReceipt => 'Scan Receipt';

  @override
  String get filterAndSort => 'Filter & Sort';

  @override
  String get noMatches => 'No Matches';

  @override
  String get tryAdjustingFilters => 'Try adjusting your filters';

  @override
  String get clearFilters => 'Clear Filters';

  @override
  String get loadingTransactions => 'Loading transactions...';

  @override
  String get failedToLoad => 'Failed to Load';

  @override
  String get addEntry => 'Add Entry';

  @override
  String get income => 'Income';

  @override
  String get expenses => 'Expenses';

  @override
  String get net => 'Net';

  @override
  String categoryFilter(String category) {
    return 'Category: $category';
  }

  @override
  String sortFilter(String sort) {
    return 'Sort: $sort';
  }

  @override
  String get date => 'Date';

  @override
  String get amount => 'Amount';

  @override
  String get merchant => 'Merchant';

  @override
  String get reset => 'Reset';

  @override
  String get apply => 'Apply';

  @override
  String get subscriptions => 'Subscriptions';

  @override
  String get addSubscription => 'Add Subscription';

  @override
  String get noSubscriptionsFound => 'No Subscriptions Found';

  @override
  String get noSubscriptionsDescription =>
      'We\'ll automatically detect subscriptions from your transactions, or you can add them manually.';

  @override
  String get addManually => 'Add Manually';

  @override
  String get monthlySpend => 'Monthly Spend';

  @override
  String get active => 'Active';

  @override
  String get trial => 'Trial';

  @override
  String get paused => 'Paused';

  @override
  String get ended => 'Ended';

  @override
  String get all => 'All';

  @override
  String noFilteredSubscriptions(Object filter) {
    return 'No $filter Subscriptions';
  }

  @override
  String get trySelectingDifferentFilter => 'Try selecting a different filter';

  @override
  String get showAll => 'Show All';

  @override
  String get loadingSubscriptions => 'Loading subscriptions...';

  @override
  String detailsFor(Object name) {
    return 'Details for $name';
  }

  @override
  String get spendingInsights => 'Spending Insights';

  @override
  String errorLoadingCategories(Object error) {
    return 'Error loading categories: $error';
  }

  @override
  String get notEnoughDataForInsights => 'Not enough data for insights yet.';

  @override
  String get connectEmailInsights =>
      'Connect your email to see your spending patterns.';

  @override
  String get monthlyTrend => 'Monthly Trend';

  @override
  String get topMerchants => 'Top Merchants';

  @override
  String get totalVolume => 'Total Volume';

  @override
  String get avgPerDay => 'Avg. / Day';

  @override
  String get other => 'Other';

  @override
  String get skip => 'Skip';

  @override
  String get getStarted => 'Get Started';

  @override
  String get continueText => 'Continue';

  @override
  String get onboardingTitle1 => 'Take Control of Your Spending';

  @override
  String get onboardingDesc1 =>
      'PennyPilot helps you navigate your finances with ease and precision.';

  @override
  String get onboardingTitle2 => 'Privacy is Our Priority';

  @override
  String get onboardingDesc2 =>
      'Your data never leaves your device. Everything is processed locally for maximum security.';

  @override
  String get onboardingTitle3 => 'AI-Powered Insights';

  @override
  String get onboardingDesc3 =>
      'On-device AI automatically identifies transactions and tracks subscriptions from your emails.';

  @override
  String get connectAccounts => 'Connect Accounts';

  @override
  String get linkEmailDescription =>
      'Link your email to automatically track expenses.';

  @override
  String get connectGmail => 'Connect Gmail';

  @override
  String connectedTo(String account) {
    return 'Connected to $account';
  }

  @override
  String failedToConnect(Object error) {
    return 'Failed to connect: $error';
  }

  @override
  String get connectOutlook => 'Connect Outlook';

  @override
  String get connectICloud => 'Connect iCloud';

  @override
  String get tryDemoMode => 'Try Demo Mode (Mock Data)';

  @override
  String get privacyDisclaimer =>
      'We only read emails related to receipts and subscriptions. No data leaves your device.';

  @override
  String get transactionRecorded => 'Transaction recorded';

  @override
  String error(Object error) {
    return 'Error: $error';
  }

  @override
  String get newEntry => 'New Entry';

  @override
  String get expense => 'Expense';

  @override
  String get incomeLabel => 'Income';

  @override
  String get pleaseEnterAmount => 'Please enter an amount';

  @override
  String get invalidAmount => 'Invalid amount';

  @override
  String get source => 'Source';

  @override
  String get merchantLabel => 'Merchant';

  @override
  String get pleaseEnterSource => 'Please enter source';

  @override
  String get pleaseEnterMerchant => 'Please enter merchant';

  @override
  String get category => 'Category';

  @override
  String get pleaseSelectCategory => 'Please select a category';

  @override
  String get recurring => 'Recurring';

  @override
  String get recurringIncomeDescription => 'Regular income like salary';

  @override
  String get recurringExpenseDescription =>
      'Repeating expense like subscription';

  @override
  String get saveTransaction => 'Save Transaction';

  @override
  String get subscriptionAdded => 'Subscription added successfully';

  @override
  String errorAddingSubscription(Object error) {
    return 'Error adding subscription: $error';
  }

  @override
  String get serviceName => 'Service Name';

  @override
  String get serviceNameHint => 'e.g. Netflix, Spotify';

  @override
  String get required => 'Required';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get invalid => 'Invalid';

  @override
  String get billingCycle => 'Billing Cycle';

  @override
  String get nextRenewalDate => 'Next Renewal Date';

  @override
  String get notesOptional => 'Notes (Optional)';

  @override
  String get tryAgain => 'Try Again';

  @override
  String get intelligence => 'Intelligence';

  @override
  String get monthlyBurn => 'Monthly Burn';

  @override
  String get totalSubscriptions => 'Total subscriptions';

  @override
  String get zombieSubs => 'Zombie Subs';

  @override
  String get potentialSavings => 'Potential savings';

  @override
  String get costTrend => 'Cost Trend';

  @override
  String get dailySubscriptionExpense => 'Daily subscription expense';

  @override
  String get activeSubscriptions => 'Active Subscriptions';

  @override
  String get noSubscriptionsDetected => 'No subscriptions detected yet.';

  @override
  String get nextRenewal => 'Next renewal';

  @override
  String get currencyConverter => 'Currency Converter';

  @override
  String get emailScannerControls => 'Email Scanner Controls';
}
