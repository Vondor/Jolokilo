# Threat model

| ID | Asset | Threat | Mitigation | Test or check |
|---|---|---|---|---|
| T-01 | Body data and training record | An AI or program reads them without the user knowing | AI access off by default, one switch per part (D-005) | with the AI step |
| T-02 | Plans | An AI changes a plan wrongly, or text in a note tells it to | Every change is shown and stored only after the user confirms; notes are data, never instructions | with the AI step |
| T-03 | Training record | Lost with the phone, or damaged by an update | Backup the user can turn on (M3); a checked copy before each migration, which goes back if it fails; a damaged or newer file is never opened for writing (D-025) | `test/data/`, `tools/emulator_database.py` |
| T-04 | Training record | The file gets damaged while the app runs. Android's SQLite then deletes it, and sqflite offers no way to stop that | Only a backup helps (M3); the check at every start finds damage before that happens in most cases | with M3 |
| T-05 | Body data and training record | The saved file has no password; whoever gets it reads it | The screen says so before saving; the app writes only to the place the user picks and has no access to other files; its own copy is deleted at once | `test/export_page_test.dart` |
| T-06 | Training record | The user trusts a saved file that is empty or cut off | "Saved" only after reading it back and comparing; an unfinished file is removed, or named if that fails | `tools/emulator_save.py` |
| T-07 | Body data and training record | Somebody reads them on the lock screen or on a watch that repeats notifications | A notification names only the next set, never body data; if the user hides notifications on the lock screen, it says only that the rest is over. No other app can press its buttons (`exported="false"`) | `test/features/rest/`, `tools/emulator_rest.py` |

Untrusted input (downloaded files, text from outside, plugin or AI output) is listed here with how it is contained.
