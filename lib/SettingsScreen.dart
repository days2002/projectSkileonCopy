import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_constants.dart';
import 'theme_provider.dart';
import 'AboutScreen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final backgroundColors = ThemeProvider.backgroundColors;
    final themeProvider = context.watch<ThemeProvider>();
    final isDarkBackground =
        ThemeData.estimateBrightnessForColor(themeProvider.backgroundColor) ==
            Brightness.dark;
    final sectionTextColor = isDarkBackground ? Colors.white : Colors.black;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context, true);
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.paddingMedium),
        children: [
          // Theme Color Section
          Padding(
            padding: const EdgeInsets.only(
              bottom: AppConstants.paddingSmall,
              top: AppConstants.paddingMedium,
            ),
            child: Row(
              children: [
                Icon(Icons.palette, size: 28, color: sectionTextColor),
                const SizedBox(width: 8),
                Text(
                  'Theme',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: sectionTextColor,
                  ),
                ),
              ],
            ),
          ),
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.paddingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'App Theme Color',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose your preferred color theme',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: AppConstants.paddingMedium),
                  Consumer<ThemeProvider>(
                    builder: (context, themeProvider, _) {
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.85,
                        ),
                        itemCount: ThemeProvider.themeColors.length,
                        itemBuilder: (context, index) {
                          final themeColor = ThemeProvider.themeColors[index];
                          final isSelected =
                              themeProvider.selectedThemeIndex == index;
                          return _buildThemeColorOption(
                            themeColor,
                            index,
                            isSelected,
                            themeProvider,
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Background Color Section
          Padding(
            padding: const EdgeInsets.only(
              bottom: AppConstants.paddingSmall,
            ),
            child: Row(
              children: [
                Icon(Icons.format_paint, size: 28, color: sectionTextColor),
                const SizedBox(width: 8),
                Text(
                  'Background',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: sectionTextColor,
                  ),
                ),
              ],
            ),
          ),
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.paddingMedium),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Background Color',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Customize your background appearance',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: AppConstants.paddingMedium),
                  Consumer<ThemeProvider>(
                    builder: (context, themeProvider, _) {
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: AppConstants.spacingMedium,
                          crossAxisSpacing: AppConstants.spacingMedium,
                          childAspectRatio: 0.75,
                        ),
                        itemCount: backgroundColors.length,
                        itemBuilder: (context, index) {
                          return _buildBackgroundColorOption(
                            backgroundColors[index],
                            index,
                            themeProvider.selectedBackgroundIndex == index,
                            themeProvider,
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          // About Section
          Padding(
            padding: const EdgeInsets.only(
              bottom: AppConstants.paddingSmall,
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 28, color: sectionTextColor),
                const SizedBox(width: 8),
                Text(
                  'About',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: sectionTextColor,
                  ),
                ),
              ],
            ),
          ),
          Card(
            elevation: 3,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AboutScreen(),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(AppConstants.paddingMedium),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.primaryColor.withOpacity(0.7),
                            theme.primaryColor,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Center(
                        child: Text('🎓', style: TextStyle(fontSize: 28)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'About Skileon',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'App information & credits',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.grey[400]),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildBackgroundColorOption(
    BackgroundColorOption option,
    int index,
    bool isSelected,
    ThemeProvider themeProvider,
  ) {
    return GestureDetector(
      onTap: () {
        themeProvider.setBackgroundColor(index);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: option.color,
              border: Border.all(
                color: isSelected ? Colors.black : Colors.grey,
                width: isSelected ? 3 : 1,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                isSelected
                    ? const Icon(Icons.check, color: Colors.black)
                    : null,
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 16,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                option.name,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeColorOption(
    ThemeColorOption themeColor,
    int index,
    bool isSelected,
    ThemeProvider themeProvider,
  ) {
    return GestureDetector(
      onTap: () {
        themeProvider.setTheme(index);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 55,
            height: 55,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  themeColor.primaryColor,
                  themeColor.primaryColor.withOpacity(0.7),
                ],
              ),
              border: Border.all(
                color: isSelected ? Colors.black : Colors.grey.shade300,
                width: isSelected ? 3 : 2,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: isSelected
                  ? [
                    BoxShadow(
                      color: themeColor.primaryColor.withOpacity(0.4),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ]
                  : [],
            ),
            child: Center(
              child: isSelected
                  ? const Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 28,
                  )
                  : Text(
                    themeColor.icon,
                    style: const TextStyle(fontSize: 24),
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            themeColor.name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

