#!/bin/sh
# SPDX-FileCopyrightText: 2026 Jolokilo contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Says whether a pull request changes more than documentation, so that CI
# builds and starts the app only then:
#
#   sh tools/ci-app-changed.sh <base commit> <head commit>   -> app=true, rest=true, folder=true, bundle=true, update=true
#
# Every file counts as app code unless it is listed here. `rest` says the same
# for the rest between two sets and its signal, whose check on a sleeping phone
# takes longest: every file counts unless it belongs to another part of the app.
# `folder` says it for the folder for backups. Its check does not start the app
# but test/platform/backup/app_on_a_phone.dart, so pages, texts and the like are
# not even in there. Whatever has "backup" in its place counts all the same,
# also for the check that goes through the pages of the finished app.
# `bundle` is the other way round: the bundle for Google Play holds the same app
# as the APK, so it is only tried if one of the files here changes how it is made.
# `update` works like that, too: the app goes over the one before it only if the
# layout of the database, what brings it up to date or reads and writes its rows
# underneath (columns.dart, patience.dart), or this check itself changes.

set -eu

# Without --no-renames, code moved into docs/ would only show its new place.
changed=$(git diff --no-renames --name-only "$1...$2")
# Tests and the licence check read these. tools/test_ci_app_changed.py finds one
# that is missing here.
if echo "$changed" | grep -qxE 'docs/(DATA_FORMAT|EXERCISES|EXPORT_FORMAT|RESEARCH|SHARE_FORMAT|TEST_BUILD|THIRD_PARTY)\.md'; then
    echo app=true
elif echo "$changed" | grep -qvE '^docs/|\.md$|^\.github/ISSUE_TEMPLATE/|^CODEOWNERS$|^$'; then
    echo app=true
else
    echo app=false
fi
if echo "$changed" | grep -qvE '^docs/|\.md$|^\.github/ISSUE_TEMPLATE/|^CODEOWNERS$|^$|^test/|^lib/(l10n|pictures)/|^lib/features/(about|ai|backup|bin|body|calories|cardio|data|exercises|experts|history|home|more|muscles|plans|progress)/|^lib/domain/(bin|cardio|exercises|muscles|plans)/|^lib/data/(backup|bin|cardio|exercises|export|history|home|plans)/'; then
    echo rest=true
else
    echo rest=false
fi
if echo "$changed" | grep -qE '^(lib|test)/([a-z_]+/)*backup/|^lib/app/(backup_job|database_gate)\.dart$|^tools/.*backup'; then
    echo folder=true
elif echo "$changed" | grep -qvE '^docs/|\.md$|^\.github/ISSUE_TEMPLATE/|^CODEOWNERS$|^$|^test/|^lib/main\.dart$|^lib/(app|domain|features|l10n|pictures|widgets)/|^lib/data/(bin|cardio|exercises|export|history|home|plans|workouts)/|^lib/platform/rest/|^assets/exercises/|^tools/(exercises|pictures)/|^tools/(test_)?convert_'; then
    echo folder=true
else
    echo folder=false
fi
if echo "$changed" | grep -qE '^(android|\.github/workflows|tools/test-build)/|^pubspec\.|^tools/([a-z_-]*(play|apk|test_build|version|install-flutter)|ci-app-changed)'; then
    echo bundle=true
else
    echo bundle=false
fi
if echo "$changed" | grep -qE '^lib/data/((layout|database)[a-z0-9_]*|columns|patience)\.dart$|^pubspec\.lock$|^tools/(check_update\.py|emulator_database\.py|ci-sign-test-build\.sh|ci-app-changed\.sh)$|^\.github/workflows/ci\.yml$'; then
    echo update=true
else
    echo update=false
fi
