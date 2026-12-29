// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../model/moment.dart';
import '../model/records.dart';

/// A plan as a line in a list.
final class PlanLine {
  const PlanLine(this.plan, {this.exercises = 0, this.sets = 0, this.lastDone});

  final Plan plan;
  final int exercises;
  final int sets;

  /// The day of its last workout as `2026-12-29`, or null if it was never done.
  final String? lastDone;

  /// The day that says how old the plan is: when it was last done, or made.
  String get lastDay => lastDone ?? Moment.here(plan.created).day;
}

/// The user's folders and plans, sorted as the pages show them.
///
/// Every plan that goes in comes out in exactly one place. A plan whose folder
/// is gone is in [withoutFolder], so none can ever become invisible.
final class PlanLibrary {
  /// [folders] and [plans] without those in the bin, in the stored order.
  factory PlanLibrary({
    required List<Folder> folders,
    required List<PlanLine> plans,
  }) {
    final byFolder = {for (final folder in folders) folder.id: <PlanLine>[]};
    final archived = {for (final folder in folders) folder.id: 0};
    final withoutFolder = <PlanLine>[];
    final archive = <PlanLine>[];
    for (final line in plans) {
      final folder = line.plan.folderId;
      if (line.plan.archived != null) {
        archive.add(line);
        if (archived.containsKey(folder)) {
          archived[folder!] = archived[folder]! + 1;
        }
      } else {
        (byFolder[folder] ?? withoutFolder).add(line);
      }
    }
    archive.sort((a, b) {
      final byDay = b.lastDay.compareTo(a.lastDay);
      return byDay != 0 ? byDay : a.plan.id.compareTo(b.plan.id);
    });
    return PlanLibrary._(
      folders: folders,
      withoutFolder: withoutFolder,
      archive: archive,
      byFolder: byFolder,
      archived: archived,
    );
  }

  const PlanLibrary._({
    required this.folders,
    required this.withoutFolder,
    required this.archive,
    required this._byFolder,
    required this._archived,
  });

  final List<Folder> folders;
  final Map<String, List<PlanLine>> _byFolder;
  final Map<String, int> _archived;

  /// Plans that are in no folder and not in the archive.
  final List<PlanLine> withoutFolder;

  /// The one that was done last comes first.
  final List<PlanLine> archive;

  /// The folder marked "Training now".
  Folder? get current => folders.where((it) => it.isCurrent).firstOrNull;

  /// The folders below the current one.
  List<Folder> get others => [
    for (final folder in folders)
      if (!folder.isCurrent) folder,
  ];

  Folder? folder(String id) => folders.where((it) => it.id == id).firstOrNull;

  /// The plan, wherever it is, or null if it is in the bin.
  PlanLine? plan(String id) => [
    ..._byFolder.values.expand((it) => it),
    ...withoutFolder,
    ...archive,
  ].where((it) => it.plan.id == id).firstOrNull;

  /// The plans in this folder, without those in the archive.
  List<PlanLine> plansIn(String folderId) => _byFolder[folderId] ?? const [];

  /// How many plans in the archive came from this folder.
  int archivedFrom(String folderId) => _archived[folderId] ?? 0;

  bool get isEmpty =>
      folders.isEmpty && withoutFolder.isEmpty && archive.isEmpty;

  /// The year in which the oldest plan in the archive was last done.
  int? get oldestYear =>
      archive.isEmpty ? null : DateTime.parse(archive.last.lastDay).year;
}

/// [ids] with [id] one place up or down. The same list if there is no such
/// place.
List<String> movedOnePlace(List<String> ids, String id, {required bool up}) {
  final from = ids.indexOf(id);
  final to = up ? from - 1 : from + 1;
  if (from < 0 || to < 0 || to >= ids.length) return ids;
  return [...ids]
    ..[from] = ids[to]
    ..[to] = id;
}
