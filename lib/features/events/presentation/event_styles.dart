import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/event.dart';
import '../domain/event_member.dart';

extension EventCategoryStyle on EventCategory {
  IconData get icon => switch (this) {
    EventCategory.picnic => Icons.park_outlined,
    EventCategory.camp => Icons.cabin_outlined,
    EventCategory.birthday => Icons.cake_outlined,
    EventCategory.houseParty => Icons.celebration_outlined,
    EventCategory.movieNight => Icons.movie_outlined,
    EventCategory.other => Icons.event_outlined,
  };

  Color get color => switch (this) {
    EventCategory.picnic => AppColors.tileGreen,
    EventCategory.camp => AppColors.tileOrange,
    EventCategory.birthday => AppColors.tilePurple,
    EventCategory.houseParty => AppColors.tileBlue,
    EventCategory.movieNight => AppColors.tilePurple,
    EventCategory.other => AppColors.tileBlue,
  };
}

extension RsvpStyle on Rsvp {
  Color get color => switch (this) {
    Rsvp.yes => AppColors.tileGreen,
    Rsvp.maybe => AppColors.tileOrange,
    Rsvp.no => AppColors.error,
    Rsvp.pending => AppColors.textSecondary,
  };

  IconData get icon => switch (this) {
    Rsvp.yes => Icons.check_circle_outline_rounded,
    Rsvp.maybe => Icons.help_outline_rounded,
    Rsvp.no => Icons.cancel_outlined,
    Rsvp.pending => Icons.schedule_rounded,
  };
}
