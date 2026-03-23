import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const String _themeColorKey = 'themeColorIndex';
  static const String _backgroundColorKey = 'backgroundColorIndex';
  int _selectedThemeIndex = 0;
  int _selectedBackgroundIndex = 0;

  static final List<ThemeColorOption> themeColors = [
    ThemeColorOption(
      name: 'Blue',
      primaryColor: Colors.blue,
      icon: '💙',
    ),
    ThemeColorOption(
      name: 'Purple',
      primaryColor: Colors.deepPurple,
      icon: '💜',
    ),
    ThemeColorOption(
      name: 'Green',
      primaryColor: Colors.green,
      icon: '💚',
    ),
    ThemeColorOption(
      name: 'Orange',
      primaryColor: Colors.deepOrange,
      icon: '🧡',
    ),
    ThemeColorOption(
      name: 'Pink',
      primaryColor: Colors.pink,
      icon: '💗',
    ),
    ThemeColorOption(
      name: 'Teal',
      primaryColor: Colors.teal,
      icon: '💎',
    ),
    ThemeColorOption(
      name: 'Indigo',
      primaryColor: Colors.indigo,
      icon: '🔵',
    ),
    ThemeColorOption(
      name: 'Red',
      primaryColor: Colors.red,
      icon: '❤️',
    ),
  ];

  static final List<BackgroundColorOption> backgroundColors = [
    BackgroundColorOption(name: 'Default', color: Colors.white),
    BackgroundColorOption(name: 'Blue', color: Colors.blue),
    BackgroundColorOption(name: 'Green', color: Colors.green),
    BackgroundColorOption(name: 'Purple', color: Colors.purple),
    BackgroundColorOption(name: 'Orange', color: Colors.orange),
    BackgroundColorOption(name: 'Pink', color: Colors.pink),
    BackgroundColorOption(name: 'Teal', color: Colors.teal),
    BackgroundColorOption(name: 'Amber', color: Colors.amber),
  ];

  int get selectedThemeIndex => _selectedThemeIndex;
  int get selectedBackgroundIndex => _selectedBackgroundIndex;
  Color get backgroundColor => backgroundColors[_selectedBackgroundIndex].color;

  ThemeData get currentTheme {
    final colorOption = themeColors[_selectedThemeIndex];
    return ThemeData(
      primaryColor: colorOption.primaryColor,
      colorScheme: ColorScheme.fromSeed(
        seedColor: colorOption.primaryColor,
        brightness: Brightness.light,
      ),
      useMaterial3: true,
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: colorOption.primaryColor,
        foregroundColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorOption.primaryColor,
        foregroundColor: Colors.white,
      ),
    );
  }

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_themeColorKey);
    final backgroundIndex = prefs.getInt(_backgroundColorKey);
    if (index != null && index >= 0 && index < themeColors.length) {
      _selectedThemeIndex = index;
    }
    if (backgroundIndex != null &&
        backgroundIndex >= 0 &&
        backgroundIndex < backgroundColors.length) {
      _selectedBackgroundIndex = backgroundIndex;
    }
    notifyListeners();
  }

  Future<void> setTheme(int index) async {
    if (index >= 0 && index < themeColors.length) {
      _selectedThemeIndex = index;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_themeColorKey, index);
      notifyListeners();
    }
  }

  Future<void> setBackgroundColor(int index) async {
    if (index >= 0 && index < backgroundColors.length) {
      _selectedBackgroundIndex = index;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_backgroundColorKey, index);
      notifyListeners();
    }
  }
}

class ThemeColorOption {
  final String name;
  final Color primaryColor;
  final String icon;

  ThemeColorOption({
    required this.name,
    required this.primaryColor,
    required this.icon,
  });
}

class BackgroundColorOption {
  final String name;
  final Color color;

  BackgroundColorOption({required this.name, required this.color});
}
