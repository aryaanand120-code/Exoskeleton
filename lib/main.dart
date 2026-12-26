
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'firebase_options.dart';
import 'models/health_data.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'theme/app_theme.dart';

void main() async {
WidgetsFlutterBinding.ensureInitialized();

await Firebase.initializeApp(
options: DefaultFirebaseOptions.currentPlatform,
);

// Firebase App Check
// Android debug provider is used during development.
if (!kIsWeb &&
defaultTargetPlatform == TargetPlatform.android) {
await FirebaseAppCheck.instance.activate(
providerAndroid: const AndroidDebugProvider(),
);
}

runApp(const ExoskeletonApp());
}

class ExoskeletonApp extends StatelessWidget {
const ExoskeletonApp({super.key});

@override
Widget build(BuildContext context) {
return MaterialApp(
debugShowCheckedModeBanner: false,
title: 'Exoskeleton',
theme: AppTheme.lightTheme,
home: const MainNavigation(),
);
}
}

class MainNavigation extends StatefulWidget {
const MainNavigation({super.key});

@override
State<MainNavigation> createState() =>
_MainNavigationState();
}

class _MainNavigationState
extends State<MainNavigation> {
int _currentIndex = 0;

final HealthData _healthData =
HealthData.demo();

late final List<Widget> _screens;

@override
void initState() {
super.initState();

_screens = [
HomeScreen(
healthData: _healthData,
),
const HistoryScreen(),
];
}

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: const Color(0xFF05070D),

body: IndexedStack(
index: _currentIndex,
children: _screens,
),

bottomNavigationBar: Container(
decoration: const BoxDecoration(
color: Color(0xFF080C13),
border: Border(
top: BorderSide(
color: Color(0xFF182532),
width: 1,
),
),
),

child: NavigationBarTheme(
data: NavigationBarThemeData(
backgroundColor:
const Color(0xFF080C13),

indicatorColor:
const Color(0xFF07323C),

height: 70,

elevation: 0,

labelTextStyle:
WidgetStateProperty.resolveWith<
TextStyle>(
(states) {
if (states.contains(
WidgetState.selected,
)) {
return const TextStyle(
color: Color(0xFF00E5FF),
fontSize: 10,
fontWeight: FontWeight.bold,
letterSpacing: 0.5,
);
}

return TextStyle(
color: Colors.white
    .withValues(alpha: 0.38),
fontSize: 10,
fontWeight: FontWeight.w500,
letterSpacing: 0.5,
);
},
),

iconTheme:
WidgetStateProperty.resolveWith<
IconThemeData>(
(states) {
if (states.contains(
WidgetState.selected,
)) {
return const IconThemeData(
color: Color(0xFF00E5FF),
size: 23,
);
}

return IconThemeData(
color: Colors.white
    .withValues(alpha: 0.38),
size: 22,
);
},
),
),

child: NavigationBar(
selectedIndex: _currentIndex,

onDestinationSelected: (index) {
setState(() {
_currentIndex = index;
});
},

destinations: const [
NavigationDestination(
icon: Icon(
Icons.home_outlined,
),
selectedIcon: Icon(
Icons.home_rounded,
),
label: 'Home',
),

NavigationDestination(
icon: Icon(
Icons.timeline_outlined,
),
selectedIcon: Icon(
Icons.timeline_rounded,
),
label: 'History',
),


],
),
),
),
);
}
}

