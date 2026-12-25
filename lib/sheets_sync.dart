// ============================================================
// GOOGLE SHEETS SYNC: downloads the tabs straight from the Sheet and
// saves them as CSV files in the data folder, where the data layer already
// reads them. Refresh (↻) does it; no more manual downloads.
// ============================================================

import 'dart:convert';
import 'dart:io';

import 'package:googleapis_auth/auth_io.dart';
import 'package:intl/intl.dart';

import 'finance_data.dart';

/// The two files that turn sync on. Both live in the data folder, never in
/// the project (so never in Git):
/// - the key downloaded for the service account in Google Cloud
/// - the Sheet's ID, copied from its link: docs.google.com/spreadsheets/d/<ID>/edit
const serviceAccountFileName = 'service_account.json';
const sheetIdFileName = 'sheet_id.txt';

/// Read-only access: the app can never change the Sheet.
const _readOnlyScope = 'https://www.googleapis.com/auth/spreadsheets.readonly';

/// The outcome of a sync, shown to the user only when something went wrong.
class SyncResult {
  const SyncResult(this.message, {this.ok = true});

  final String message;
  final bool ok;
}

/// The first file in [folder] whose name starts like [fileName]. Forgiving
/// on purpose: Windows hides extensions, so a file renamed to
/// "service_account.json" is often really "service_account.json.json".
Future<File?> _findFile(String folder, String fileName) async {
  final stem = fileName.split('.').first.toLowerCase(); // "service_account"
  final directory = Directory(folder);
  if (!await directory.exists()) return null;
  await for (final entity in directory.list()) {
    final name = entity.path.split(Platform.pathSeparator).last.toLowerCase();
    if (entity is File && name.startsWith(stem)) return entity;
  }
  return null;
}

/// Downloads every tab of the Sheet into [folder] as CSV files.
/// Returns null when sync isn't set up (neither file is there), so the app
/// simply reads whatever CSV files are there, as before.
Future<SyncResult?> syncFromGoogleSheets(String folder) async {
  final sep = Platform.pathSeparator;
  final keyFile = await _findFile(folder, serviceAccountFileName);
  final idFile = await _findFile(folder, sheetIdFileName);
  if (keyFile == null && idFile == null) return null; // Sync is off
  if (keyFile == null || idFile == null) {
    final missing = keyFile == null ? serviceAccountFileName : sheetIdFileName;
    return SyncResult(
      'Google Sheets sync: $missing is missing from the data folder.',
      ok: false,
    );
  }

  final sheetId = (await idFile.readAsString()).trim();
  AutoRefreshingAuthClient? client;
  try {
    final credentials = ServiceAccountCredentials.fromJson(
      await keyFile.readAsString(),
    );
    client = await clientViaServiceAccount(credentials, [_readOnlyScope]);

    // One request for all the tabs: each range is a whole tab.
    Uri uriFor(List<String> tabs) => Uri.https(
      'sheets.googleapis.com',
      '/v4/spreadsheets/$sheetId/values:batchGet',
      {'ranges': tabs, 'valueRenderOption': 'FORMATTED_VALUE'},
    );
    const wait = Duration(seconds: 20);
    var tabs = [...financeTabs, ...optionalTabs];
    var response = await client.get(uriFor(tabs)).timeout(wait);
    if (response.statusCode == 400) {
      // A Sheet without the optional tabs: ask for the main ones only
      tabs = financeTabs;
      response = await client.get(uriFor(tabs)).timeout(wait);
    }
    if (response.statusCode != 200) {
      return SyncResult(
        'Google Sheets sync failed: ${_reasonFrom(response.body)} '
        'Showing the last synced files.',
        ok: false,
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final ranges = body['valueRanges'] as List<dynamic>;
    for (var i = 0; i < tabs.length; i++) {
      final range = ranges[i] as Map<String, dynamic>;
      final rows = [
        for (final row in (range['values'] as List<dynamic>? ?? const []))
          [for (final cell in row as List<dynamic>) '$cell'],
      ];
      // The same name Google Sheets gives a download, so it replaces it.
      final file = File('$folder${sep}LifeDevData - ${tabs[i]}.csv');
      await file.writeAsString(csvFrom(rows));
    }
    return SyncResult(
      'Synced ${DateFormat('h:mm a').format(DateTime.now())}',
    );
  } catch (e) {
    // Offline, a wrong key, or a Sheet not shared with the service account.
    return SyncResult(
      'Could not sync from Google Sheets ($e). Showing the last synced files.',
      ok: false,
    );
  } finally {
    client?.close();
  }
}

/// Google's error message from a failed response, or the raw text.
String _reasonFrom(String body) {
  try {
    final error = (jsonDecode(body) as Map<String, dynamic>)['error'];
    return '${(error as Map<String, dynamic>)['message']}';
  } catch (_) {
    return body;
  }
}

/// Turns rows of cells into CSV text: cells with a comma, quote, or line
/// break are wrapped in quotes, and quotes inside are doubled.
String csvFrom(List<List<String>> rows) {
  String cell(String text) =>
      text.contains(RegExp(r'[",\r\n]'))
          ? '"${text.replaceAll('"', '""')}"'
          : text;
  return rows.map((row) => row.map(cell).join(',')).join('\n');
}
