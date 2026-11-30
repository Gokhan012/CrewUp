import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const primaryCyan = Color(0xFF00BEE5);
  static const primaryBlue = Color(0xFF0160AF);

  static const primaryCyanStrong = Color(0xFF00768E);
  static const accent = Color(0xFF008FFB);
  static const accentSoft = Color(0xFFE3F3FF);

  static const accentText = Color(0xFF0077D1);

  static const background = Color(0xFFF6F9FE);
  static const card = Colors.white;
  static const border = Color(0xFFDCE4F0);

  static const textPrimary = Color(0xFF0E1B3D);
  static const textSecondary = Color(0xFF5B6B85);
  static const error = Color(0xFFE5484D);

  static const errorText = Color(0xFFC0262C);

  static const tileBlue = Color(0xFF0ABAF7);
  static const tilePurple = Color(0xFF743FF4);
  static const tileGreen = Color(0xFF1EBB54);
  static const tileOrange = Color(0xFFFCA035);

  static const tileBlueStrong = Color(0xFF057EA8);
  static const tileGreenStrong = Color(0xFF16863C);
  static const tileOrangeStrong = Color(0xFFB16003);

  static const viewerBackground = Color(0xFF0F1921);

  static const shadow = Color(0x1A0160AF);

  static const skeleton = Color(0xFFE6ECF5);

  static const illustrationSun = Color(0xFF8FDDF7);
  static const illustrationFar = Color(0xFFB9DDF3);
  static const illustrationMid = Color(0xFF6FB3DE);
  static const illustrationNear = Color(0xFF2F7FB8);
  static const illustrationTrees = Color(0xFF1B5F93);
  static const illustrationGround = Color(0xFF0D4A7C);
}

abstract final class AppGradients {
  static const primary = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.primaryCyan, AppColors.primaryBlue],
  );

  static const primaryStrong = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.primaryCyanStrong, AppColors.primaryBlue],
  );

  static const memoryStories = [
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.tileBlue, AppColors.primaryBlue],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.tilePurple, Color(0xFF3B1C9E)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF6F7D), Color(0xFFC2306A)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.tileOrange, Color(0xFFD9481E)],
    ),
    LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [AppColors.primaryCyan, AppColors.accent],
    ),
  ];
}
