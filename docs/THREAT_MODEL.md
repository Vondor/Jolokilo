# Threat model

| ID | Asset | Threat | Mitigation | Test or check |
|---|---|---|---|---|
| T-01 | Body data and training record | An AI or program reads them without the user knowing | AI access off by default, one switch per part (D-005) | with the AI step |
| T-02 | Plans | An AI changes a plan wrongly, or text in a note tells it to | Every change is shown and stored only after the user confirms; notes are data, never instructions | with the AI step |
| T-03 | Training record | Lost with the phone, or damaged by an update | Backup the user can turn on (M3); a checked copy before each migration, which goes back if it fails; a damaged or newer file is never opened for writing (D-025) | `test/data/`, `tools/emulator_database.py` |
| T-04 | Training record | The file gets damaged while the app runs. Android's SQLite then deletes it, and sqflite offers no way to stop that | Only a backup helps (M3); the check at every start finds damage before that happens in most cases | with M3 |

Untrusted input (downloaded files, text from outside, plugin or AI output) is listed here with how it is contained.
