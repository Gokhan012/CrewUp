import '../../../core/turkish_text.dart';
import 'task.dart';

sealed class TaskWarning {
  const TaskWarning();
}

final class UnclaimedCategory extends TaskWarning {
  const UnclaimedCategory(this.category);

  final TaskCategory category;

  @override
  bool operator ==(Object other) =>
      other is UnclaimedCategory && other.category == category;

  @override
  int get hashCode => category.hashCode;

  @override
  String toString() => 'UnclaimedCategory($category)';
}

final class DuplicateItem extends TaskWarning {
  const DuplicateItem(this.title, this.assigneeIds);

  final String title;

  final List<String> assigneeIds;

  @override
  bool operator ==(Object other) =>
      other is DuplicateItem &&
      other.title == title &&
      other.assigneeIds.join(',') == assigneeIds.join(',');

  @override
  int get hashCode => Object.hash(title, assigneeIds.join(','));

  @override
  String toString() => 'DuplicateItem($title, $assigneeIds)';
}

List<TaskWarning> taskWarnings(List<Task> tasks) {
  final sorted = [...tasks]
    ..sort((a, b) {
      final byTime = a.createdAt.compareTo(b.createdAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });

  final unclaimed = [
    for (final category in TaskCategory.values)
      if (sorted.any((t) => t.category == category) &&
          !sorted.any((t) => t.category == category && t.isClaimed))
        UnclaimedCategory(category),
  ];

  final byTitle = <String, List<Task>>{};
  for (final task in sorted) {
    byTitle.putIfAbsent(normalizeTitle(task.title), () => []).add(task);
  }
  final keys = byTitle.keys.toList()..sort();
  final duplicates = <DuplicateItem>[];
  for (final key in keys) {
    final group = byTitle[key]!;
    final assignees = <String>[];
    for (final task in group) {
      final id = task.assigneeId;
      if (id != null && !assignees.contains(id)) assignees.add(id);
    }
    if (assignees.length >= 2) {
      duplicates.add(DuplicateItem(group.first.title, assignees));
    }
  }

  return [...unclaimed, ...duplicates];
}
