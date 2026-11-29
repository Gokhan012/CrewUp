import 'package:material_ui/material_ui.dart';

import '../domain/task.dart';

extension TaskCategoryStyle on TaskCategory {
  IconData get icon => switch (this) {
    TaskCategory.food => Icons.restaurant_outlined,
    TaskCategory.drinks => Icons.local_drink_outlined,
    TaskCategory.equipment => Icons.backpack_outlined,
    TaskCategory.transport => Icons.directions_car_outlined,
    TaskCategory.other => Icons.category_outlined,
  };
}
