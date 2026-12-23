
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as geo;

// ---------- Supabase Configuration ----------

const supabaseUrl = 'https://akwziwdvrbavtytsfolo.supabase.co';
const supabaseKey = 'sb_publishable_nu_USRWpxwoV4rO-trb4FA_FKwYwwy4';

const brand = Color(0xFF3D348B);
const accent = Color(0xFFF7B801);

const categories = [
  'Computer Science',
  'Engineering',
  'Mathematics',
  'English',
  'Other',
];

const conditions = ['New', 'Like New', 'Good', 'Used'];

const headerStyle = BoxDecoration(
  gradient: LinearGradient(
    colors: [brand, Color(0xFF7678ED)],
  ),
  borderRadius: BorderRadius.all(Radius.circular(24)),
);

final supabase = Supabase.instance.client;

// Book id of the chat screen that is open right now, so we don't
// pop up a notification for a chat the user is already reading.
String? openChatBookId;

String get myId {
  final user = supabase.auth.currentUser;
  if (user == null) {
    throw Exception('No user is logged in.');
  }
  return user.id;
}

// ---------- Models ----------

class Profile {
  final String id;
  final String fullName;
  final String email;

  const Profile({
    required this.id,
    required this.fullName,
    required this.email,
  });
}

class Book {
  final String id;
  final String sellerId;
  final String title;
  final String author;
  final String category;
  final String condition;
  final String status;
  final num price;
  final String? imageUrl;

  Book.fromMap(Map<String, dynamic> map)
      : id = '${map['id']}',
        sellerId = '${map['seller_id']}',
        title = '${map['title'] ?? ''}',
        author = '${map['author'] ?? ''}',
        category = '${map['category'] ?? 'Other'}',
        condition = '${map['condition'] ?? 'Used'}',
        status = '${map['status'] ?? 'available'}',
        price = numberValue(map['price']) ?? 0,
        imageUrl = map['image_url']?.toString();
}

class ChatMessage {
  final String senderId;
  final String receiverId;
  final String body;

  ChatMessage.fromMap(Map<String, dynamic> map)
      : senderId = '${map['sender_id']}',
        receiverId = '${map['receiver_id']}',
        body = '${map['body'] ?? ''}';
}

// ---------- General Helpers ----------

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(text)),
  );
}

Future<T?> go<T>(BuildContext context, Widget page) {
  return Navigator.push<T>(
    context,
    MaterialPageRoute(builder: (_) => page),
  );
}

double? numberValue(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

Widget cover(Map book, double height) {
  const colors = [
    brand,
    Color(0xFF00798C),
    Color(0xFFD1495B),
    Color(0xFF30638E),
  ];

  final title = '${book['title'] ?? 'Book'}';

  final fallback = Container(
    height: height,
    width: double.infinity,
    color: colors[title.length % colors.length],
    child: const Icon(
      Icons.menu_book,
      size: 56,
      color: Colors.white,
    ),
  );

  final url = book['image_url']?.toString();

  if (url == null || url.isEmpty) {
    return fallback;
  }

  return Image.network(
    url,
    height: height,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}

Widget chips(
  List<String> items,
  String selected,
  void Function(String) pick,
) {
  return Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      for (final item in items)
        ChoiceChip(
          label: Text(item),
          selected: item == selected,
          onSelected: (_) => pick(item),
        ),
    ],
  );
}

// ---------- Location Helpers ----------

Future<Position> getCurrentPosition() async {
  final enabled = await Geolocator.isLocationServiceEnabled();

  if (!enabled) {
    throw Exception('Please enable GPS on your phone.');
  }

  LocationPermission permission = await Geolocator.checkPermission();

  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw Exception('Location permission was not granted.');
  }

  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
    ),
  );
}

Future<String> getAreaName(double latitude, double longitude) async {
  try {
    final geocoding = geo.Geocoding();

    final places = await geocoding.placemarkFromCoordinates(
      latitude,
      longitude,
    );

    if (places.isEmpty) {
      return 'Location saved';
    }

    final place = places.first;

    final parts = [
      if (place.subLocality?.isNotEmpty == true) place.subLocality!,
      if (place.locality?.isNotEmpty == true) place.locality!,
      if (place.administrativeArea?.isNotEmpty == true)
        place.administrativeArea!,
    ];

    return parts.isNotEmpty ? parts.join(', ') : 'Location saved';
  } catch (_) {
    return 'Location saved';
  }
}

// ---------- Theme ----------

// State management with Provider: ThemeProvider holds the light/dark
// choice for the whole app. Widgets read it with context.watch (rebuild
// when it changes) or context.read (call a method without rebuilding).
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({bool startDark = false})
      : _mode = startDark ? ThemeMode.dark : ThemeMode.light;

  ThemeMode _mode;

  ThemeMode get mode => _mode;

  bool get isDark => _mode == ThemeMode.dark;

  Future<void> toggle() async {
    _mode = isDark ? ThemeMode.light : ThemeMode.dark;

    // Tell every listening widget to rebuild with the new theme.
    notifyListeners();

    // Remember the choice on the phone for the next app start.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bookloop_dark_mode', isDark);
  }
}

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;

  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: brand,
      brightness: brightness,
    ),
    scaffoldBackgroundColor:
        dark ? const Color(0xFF121212) : const Color(0xFFF6F5FB),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF252525) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
  );
}

// ---------- Main ----------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseKey,
  );

  final prefs = await SharedPreferences.getInstance();
  final startDark = prefs.getBool('bookloop_dark_mode') == true;

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(startDark: startDark),
      child: const BookLoopApp(),
    ),
  );
}

class BookLoopApp extends StatelessWidget {
  const BookLoopApp({super.key});

  @override
  Widget build(BuildContext context) {
    // watch: MaterialApp rebuilds whenever the theme is toggled.
    final themeProvider = context.watch<ThemeProvider>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BookLoop',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: themeProvider.mode,
      home: const SplashPage(),
    );
  }
}

// ---------- Auth Gate ----------

// Decides the first real screen: login if nobody is signed in,
// otherwise the role check (student home or admin dashboard).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (supabase.auth.currentSession == null) {
          return const LoginPage();
        }

        return const RoleGate();
      },
    );
  }
}

// ---------- Splash Screen ----------

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final Animation<double> logoScale;
  late final Animation<double> logoFade;
  late final Animation<double> textFade;
  late final Animation<Offset> textSlide;

  // Live line read from the books table while the splash animates.
  String? statsText;

  @override
  void initState() {
    super.initState();

    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    // Logo pops in first with a little bounce.
    logoScale = Tween<double>(begin: 0.4, end: 1).animate(
      CurvedAnimation(
        parent: controller,
        curve: const Interval(0, 0.6, curve: Curves.elasticOut),
      ),
    );
    logoFade = CurvedAnimation(
      parent: controller,
      curve: const Interval(0, 0.35, curve: Curves.easeIn),
    );

    // Then the name and tagline fade and slide up.
    textFade = CurvedAnimation(
      parent: controller,
      curve: const Interval(0.45, 1, curve: Curves.easeOut),
    );
    textSlide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(textFade);

    controller.forward();
    loadStats();
    openApp();
  }

  // Reads how many books are for sale right now (CRUD: Read).
  // The books table only lets signed-in users read it, so this runs
  // only when a session exists. If the query fails or is slow, the
  // line is simply left out and the splash keeps its normal timing.
  Future<void> loadStats() async {
    if (supabase.auth.currentSession == null) return;

    try {
      final rows = await supabase
          .from('books')
          .select('id')
          .eq('status', 'available')
          .timeout(const Duration(seconds: 2));

      final count = rows.length;
      if (!mounted) return;

      setState(() {
        statsText = count == 0
            ? 'Be the first to list a book'
            : count == 1
                ? '1 book available on campus'
                : '$count books available on campus';
      });
    } catch (_) {
      // Offline or blocked: skip the line.
    }
  }

  Future<void> openApp() async {
    await Future.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [brand, Color(0xFF7678ED)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              FadeTransition(
                opacity: logoFade,
                child: ScaleTransition(
                  scale: logoScale,
                  child: Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_stories,
                      size: 80,
                      color: accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FadeTransition(
                opacity: textFade,
                child: SlideTransition(
                  position: textSlide,
                  child: const Column(
                    children: [
                      Text(
                        'BookLoop',
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Buy and sell books on campus',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              AnimatedOpacity(
                opacity: statsText == null ? 0 : 1,
                duration: const Duration(milliseconds: 400),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.menu_book,
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        statsText ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FadeTransition(
                opacity: textFade,
                child: const Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Role Checking ----------

class RoleGate extends StatefulWidget {
  const RoleGate({super.key});

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Future<Map<String, dynamic>?> roleFuture;

  @override
  void initState() {
    super.initState();
    loadRole();
  }

  void loadRole() {
    final user = supabase.auth.currentUser;

    if (user == null) {
      roleFuture = Future.value(null);
      return;
    }

    roleFuture = supabase
        .from('user_roles')
        .select('role')
        .eq('user_id', user.id)
        .maybeSingle();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: roleFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 50,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Could not verify your account role.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(loadRole);
                      },
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: () async {
                        await supabase.auth.signOut();
                      },
                      child: const Text('Log out'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final role = snapshot.data?['role'];

        if (role == 'admin') {
          return const AdminDashboard();
        }

        return const HomePage();
      },
    );
  }
}

// ---------- Admin Dashboard: All 9 Tables ----------

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  bool loading = true;
  bool deleting = false;

  String selectedTable = 'books';
  String search = '';
  String? error;

  List<Map<String, dynamic>> records = [];

  final Map<String, String> tableNames = {
    'books': 'Books',
    'profiles': 'Users / Profiles',
    'user_roles': 'User Roles',
    'conversations': 'Conversations',
    'messages': 'Messages',
    'chat_messages': 'Chat Messages',
    'favorites': 'Favorites',
    'reports': 'Reports',
    'seller_reviews': 'Seller Reviews',
  };

  final Map<String, String> primaryKeys = {
    'books': 'id',
    'profiles': 'id',
    'user_roles': 'user_id',
    'conversations': 'id',
    'messages': 'id',
    'chat_messages': 'id',
    'favorites': 'id',
    'reports': 'id',
    'seller_reviews': 'id',
  };

  final Map<String, List<String>> displayFields = {
    'books': ['title', 'author', 'price', 'status'],
    'profiles': ['full_name', 'university_email', 'department'],
    'user_roles': ['user_id', 'role'],
    'conversations': ['book_id', 'buyer_id', 'seller_id'],
    'messages': ['conversation_id', 'sender_id', 'message'],
    'chat_messages': ['book_title', 'sender_id', 'body'],
    'favorites': ['user_id', 'book_id'],
    'reports': ['reason', 'reporter_id', 'book_id'],
    'seller_reviews': ['rating', 'review', 'seller_id'],
  };

  @override
  void initState() {
    super.initState();
    loadRecords();
  }

  Future<void> loadRecords() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final result = await supabase
          .from(selectedTable)
          .select()
          .limit(500);

      if (!mounted) return;

      setState(() {
        records = List<Map<String, dynamic>>.from(result);
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  Future<void> changeTable(String? value) async {
    if (value == null || value == selectedTable) return;

    setState(() {
      selectedTable = value;
      search = '';
    });

    await loadRecords();
  }

  List<Map<String, dynamic>> get filteredRecords {
    if (search.trim().isEmpty) return records;

    final query = search.toLowerCase();

    return records.where((record) {
      return record.values.any(
        (value) => '$value'.toLowerCase().contains(query),
      );
    }).toList();
  }

  String recordTitle(Map<String, dynamic> record) {
    final fields = displayFields[selectedTable] ?? [];

    for (final field in fields) {
      final value = record[field];

      if (value != null && '$value'.trim().isNotEmpty) {
        return '$value';
      }
    }

    return '${record[primaryKeys[selectedTable]] ?? 'Record'}';
  }

  String recordSubtitle(Map<String, dynamic> record) {
    final fields = displayFields[selectedTable] ?? [];

    return fields
        .where((field) => record[field] != null)
        .map((field) => '$field: ${record[field]}')
        .join('\n');
  }

  Widget statCard(String title, int value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: brand, size: 24),
            const SizedBox(height: 5),
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> logout() async {
    await supabase.auth.signOut();
  }

  Future<void> editRecord(Map<String, dynamic> record) async {
    final key = primaryKeys[selectedTable]!;
    final keyValue = record[key];

    final controllers = <String, TextEditingController>{};

    for (final entry in record.entries) {
      if (entry.key == key || entry.key == 'created_at') continue;

      controllers[entry.key] = TextEditingController(
        text: entry.value == null ? '' : '${entry.value}',
      );
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        bool saving = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Record'),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final entry in controllers.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextField(
                            controller: entry.value,
                            maxLines: entry.key == 'description' ||
                                    entry.key == 'message' ||
                                    entry.key == 'body' ||
                                    entry.key == 'review'
                                ? 3
                                : 1,
                            decoration: InputDecoration(
                              labelText: entry.key,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setDialogState(() => saving = true);

                          try {
                            final updates = <String, dynamic>{};

                            for (final entry in controllers.entries) {
                              final field = entry.key;
                              final value = entry.value.text.trim();
                              final original = record[field];

                              if (value.isEmpty && original == null) {
                                updates[field] = null;
                              } else if (original is int) {
                                final parsed = int.tryParse(value);

                                if (parsed == null) {
                                  throw Exception(
                                    '$field must be a whole number.',
                                  );
                                }

                                updates[field] = parsed;
                              } else if (original is num) {
                                final parsed = num.tryParse(value);

                                if (parsed == null) {
                                  throw Exception(
                                    '$field must be a number.',
                                  );
                                }

                                updates[field] = parsed;
                              } else {
                                updates[field] =
                                    value.isEmpty ? null : value;
                              }
                            }

                            // Prevent removing your own admin role.
                            if (selectedTable == 'user_roles' &&
                                '$keyValue' == myId &&
                                updates['role'] != 'admin') {
                              throw Exception(
                                'You cannot change your own admin role.',
                              );
                            }

                            await supabase
                                .from(selectedTable)
                                .update(updates)
                                .eq(key, keyValue);

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (e) {
                                 if (dialogContext.mounted) {
                                setDialogState(() => saving = false);
                                message(dialogContext, 'Update failed: $e');
                              }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    for (final controller in controllers.values) {
      controller.dispose();
    }

    if (result == true && mounted) {
      message(context, 'Record updated successfully.');
      await loadRecords();
    }
  }

  Future<void> deleteRecord(Map<String, dynamic> record) async {
    if (selectedTable == 'profiles') {
      message(
        context,
        'Profile deletion is protected. Remove dependent records and the Auth account through a secure backend function.',
      );
      return;
    }

    if (selectedTable == 'user_roles' &&
        '${record['user_id']}' == myId) {
      message(
        context,
        'You cannot remove your own admin role here.',
      );
      return;
    }

    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete this record?'),
          content: Text(
            'Delete "${recordTitle(record)}"? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (yes != true) return;

    setState(() => deleting = true);

    try {
      final id = record[primaryKeys[selectedTable]!];

      // Remove dependent records before deleting a book.
      if (selectedTable == 'books') {
        final bookId = '$id';

        final conversations = await supabase
            .from('conversations')
            .select('id')
            .eq('book_id', id);

        final conversationIds = conversations
            .map((row) => row['id'])
            .toList();

        if (conversationIds.isNotEmpty) {
          await supabase
              .from('messages')
              .delete()
              .inFilter('conversation_id', conversationIds);

          await supabase
              .from('conversations')
              .delete()
              .inFilter('id', conversationIds);
        }

        await supabase
            .from('chat_messages')
            .delete()
            .eq('book_id', bookId);

        await supabase
            .from('favorites')
            .delete()
            .eq('book_id', id);

        await supabase
            .from('reports')
            .delete()
            .eq('book_id', id);

        await supabase
            .from('seller_reviews')
            .delete()
            .eq('book_id', id);
      }

      // Remove messages before deleting a conversation.
      if (selectedTable == 'conversations') {
        await supabase
            .from('messages')
            .delete()
            .eq('conversation_id', id);
      }

      final deleted = await supabase
          .from(selectedTable)
          .delete()
          .eq(primaryKeys[selectedTable]!, id)
          .select();

      if (deleted.isEmpty) {
        throw Exception(
          'No record was deleted. Check the admin policies.',
        );
      }

      if (mounted) {
        message(context, 'Record deleted successfully.');
      }

      await loadRecords();
    } catch (e) {
      if (mounted) {
        message(
          context,
          'Delete failed: $e. A related record or database constraint may be blocking deletion.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => deleting = false);
      }
    }
  }

  Widget recordCard(Map<String, dynamic> record) {
    final subtitle = recordSubtitle(record);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            ListTile(
              leading: CircleAvatar(
                backgroundColor: brand.withValues(alpha: 0.12),
                child: Icon(
                  selectedTable == 'books'
                      ? Icons.menu_book
                      : selectedTable == 'profiles'
                          ? Icons.person
                          : selectedTable == 'reports'
                              ? Icons.flag
                              : selectedTable == 'seller_reviews'
                                  ? Icons.star
                                  : selectedTable == 'user_roles'
                                      ? Icons.admin_panel_settings
                                      : Icons.storage,
                  color: brand,
                ),
              ),
              title: Text(
                recordTitle(record),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                subtitle,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: deleting ? null : () => editRecord(record),
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: deleting
                      ? null
                      : () => deleteRecord(record),
                  icon: const Icon(
                    Icons.delete,
                    color: Colors.red,
                  ),
                  label: const Text(
                    'Delete',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available =
        records.where((row) => row['status'] == 'available').length;

    final sold =
        records.where((row) => row['status'] == 'sold').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('BookLoop Admin'),
        actions: [
          IconButton(
            tooltip: 'Change theme',
            // read: call toggle() without rebuilding this widget.
            onPressed: () => context.read<ThemeProvider>().toggle(),
            icon: Icon(
              context.watch<ThemeProvider>().isDark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading || deleting ? null : loadRecords,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            padding: const EdgeInsets.all(20),
            decoration: headerStyle,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.admin_panel_settings,
                  color: accent,
                  size: 38,
                ),
                SizedBox(height: 8),
                Text(
                  'Welcome, Admin!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Manage all BookLoop database records',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButtonFormField<String>(
              initialValue: selectedTable,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select management section',
                prefixIcon: Icon(Icons.table_chart),
              ),
              items: tableNames.entries.map((entry) {
                return DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                );
              }).toList(),
              onChanged: loading || deleting ? null : changeTable,
            ),
          ),

          if (selectedTable == 'books') ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Expanded(
                    child: statCard(
                      'Total books',
                      records.length,
                      Icons.menu_book,
                    ),
                  ),
                  Expanded(
                    child: statCard(
                      'Available',
                      available,
                      Icons.check_circle,
                    ),
                  ),
                  Expanded(
                    child: statCard(
                      'Sold',
                      sold,
                      Icons.sell,
                    ),
                  ),
                ],
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.storage, color: brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${tableNames[selectedTable]}: ${records.length} records',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              onChanged: (value) {
                setState(() => search = value);
              },
              decoration: InputDecoration(
                hintText: 'Search records...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: search.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          setState(() => search = '');
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),

          if (deleting)
            const LinearProgressIndicator(),

          Expanded(
            child: loading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 45,
                                color: Colors.red,
                              ),
                              const SizedBox(height: 10),
                              const Text('Could not load records'),
                              const SizedBox(height: 8),
                              Text(
                                error!,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: loadRecords,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : filteredRecords.isEmpty
                        ? Center(
                            child: Text(
                              search.isEmpty
                                  ? 'No records found.'
                                  : 'No matching records.',
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: loadRecords,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: filteredRecords.length,
                              itemBuilder: (context, index) {
                                return recordCard(
                                  filteredRecords[index],
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

// ---------- Login ----------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();

  bool isLogin = true;
  bool loading = false;
  bool hide = true;

  Future<void> submit() async {
    final n = name.text.trim();
    final e = email.text.trim();
    final p = pass.text.trim();

    if (!e.contains('@') ||
        p.length < 6 ||
        (!isLogin && n.isEmpty)) {
      message(
        context,
        'Enter valid details (password 6+ characters)',
      );
      return;
    }

    setState(() => loading = true);

    try {
      final result = isLogin
          ? await supabase.auth.signInWithPassword(
              email: e,
              password: p,
            )
          : await supabase.auth.signUp(
              email: e,
              password: p,
              data: {'full_name': n},
            );

      if (result.session != null && result.user != null) {
        await supabase.from('profiles').upsert({
          'id': result.user!.id,
          'full_name':
              result.user!.userMetadata?['full_name'] ?? e.split('@').first,
          'university_email': e,
        });
      } else if (mounted) {
        message(
          context,
          'Confirm your email, then log in.',
        );
      }
    } on AuthException catch (e) {
      if (mounted) message(context, e.message);
    } catch (e) {
      if (mounted) message(context, 'Error: $e');
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  Widget input(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool secret = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        obscureText: secret && hide,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: secret
              ? IconButton(
                  icon: Icon(
                    hide ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() => hide = !hide);
                  },
                )
              : null,
        ),
      ),
    );
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: headerStyle,
              child: const Column(
                children: [
                  Icon(
                    Icons.auto_stories,
                    size: 64,
                    color: accent,
                  ),
                  Text(
                    'BookLoop',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Buy and sell books on campus',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (!isLogin)
              input(name, 'Full name', Icons.person),
            input(email, 'Email', Icons.email),
            input(pass, 'Password', Icons.lock, secret: true),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: loading ? null : submit,
              child: Text(
                loading
                    ? 'Please wait...'
                    : isLogin
                        ? 'Log in'
                        : 'Create account',
              ),
            ),
            TextButton(
              onPressed: loading
                  ? null
                  : () {
                      setState(() => isLogin = !isLogin);
                    },
              child: Text(
                isLogin
                    ? 'New student? Create account'
                    : 'Already have an account? Log in',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Home ----------

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Map<String, dynamic>> books = [];
  Set<String> favs = {};
  List<String> recentIds = [];

  bool loading = true;
  bool locationLoading = false;

  double? myLatitude;
  double? myLongitude;
  int? selectedRadius;

  int tab = 0;

  String search = '';
  String category = 'All';
  String sort = 'Newest';
  String minPrice = '';
  String maxPrice = '';

  // Live notifications: new chat messages for me, unread since the
  // inbox was last opened.
  RealtimeChannel? messageChannel;
  int unread = 0;

  @override
  void initState() {
    super.initState();
    load();
    loadRecentlyViewed();
    listenForMessages();
  }

  @override
  void dispose() {
    final channel = messageChannel;
    if (channel != null) supabase.removeChannel(channel);
    super.dispose();
  }

  // Supabase Realtime: listen for every new row in chat_messages
  // whose receiver is the logged-in user, while the app is open.
  void listenForMessages() {
    final me = myId;

    messageChannel = supabase
        .channel('new-messages-$me')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'receiver_id',
            value: me,
          ),
          callback: (payload) => showNewMessage(payload.newRecord),
        )
        .subscribe();
  }

  Future<void> showNewMessage(Map<String, dynamic> row) async {
    final senderId = '${row['sender_id'] ?? ''}';
    final bookId = '${row['book_id'] ?? ''}';
    final bookTitle = '${row['book_title'] ?? 'a book'}';
    final body = '${row['body'] ?? ''}';

    // No pop-up for my own messages or for the chat already on screen.
    if (senderId == myId || bookId == openChatBookId) return;

    if (!mounted) return;
    setState(() => unread++);

    // Find the sender's name for the pop-up.
    var senderName = 'a student';
    try {
      final profile = await supabase
          .from('profiles')
          .select('full_name')
          .eq('id', senderId)
          .maybeSingle();
      final name = '${profile?['full_name'] ?? ''}'.trim();
      if (name.isNotEmpty) senderName = name;
    } catch (_) {
      // Keep the default name if the lookup fails.
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          'New message from $senderName about "$bookTitle"\n$body',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () {
            if (!mounted) return;
            setState(() => unread = 0);
            go(
              context,
              ChatPage(
                bookId: bookId,
                title: bookTitle,
                otherId: senderId,
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) message(context, 'Error: $e');
    }
  }

  Future<void> load() async {
    try {
      final bookRows = await supabase
          .from('books')
          .select()
          .order('created_at', ascending: false);

      final favoriteRows = await supabase
          .from('favorites')
          .select('book_id')
          .eq('user_id', myId);

      if (!mounted) return;

      setState(() {
        books = List<Map<String, dynamic>>.from(bookRows);
        favs = favoriteRows
            .map((row) => row['book_id'].toString())
            .toSet();
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => loading = false);
      message(context, 'Could not load books: $e');
    }
  }

  Future<void> detectMyLocation() async {
    setState(() => locationLoading = true);

    try {
      final position = await getCurrentPosition();

      if (!mounted) return;

      setState(() {
        myLatitude = position.latitude;
        myLongitude = position.longitude;
      });

      message(
        context,
        'Your location is ready for distance filtering.',
      );
    } catch (e) {
      if (mounted) message(context, 'Location error: $e');
    } finally {
      if (mounted) {
        setState(() => locationLoading = false);
      }
    }
  }

  double? distanceTo(Map book) {
    final latitude = numberValue(book['latitude']);
    final longitude = numberValue(book['longitude']);

    if (latitude == null ||
        longitude == null ||
        myLatitude == null ||
        myLongitude == null) {
      return null;
    }

    return Geolocator.distanceBetween(
          myLatitude!,
          myLongitude!,
          latitude,
          longitude,
        ) /
        1000;
  }

  Future<void> loadRecentlyViewed() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      recentIds = prefs.getStringList('bookloop_recent') ?? [];
    });
  }

  Future<void> markViewed(Map book) async {
    final id = '${book['id']}';

    recentIds.remove(id);
    recentIds.insert(0, id);

    if (recentIds.length > 10) {
      recentIds = recentIds.take(10).toList();
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      'bookloop_recent',
      recentIds,
    );

    if (mounted) setState(() {});
  }

  Future<void> clearRecentlyViewed() async {
    recentIds.clear();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bookloop_recent');

    if (mounted) setState(() {});
  }

  Future<void> toggleFav(String id) => run(() async {
        if (favs.contains(id)) {
          await supabase
              .from('favorites')
              .delete()
              .eq('user_id', myId)
              .eq('book_id', id);
        } else {
          await supabase.from('favorites').insert({
            'user_id': myId,
            'book_id': id,
          });
        }

        await load();
      });

  Future<void> setStatus(Map book, String status) =>
      run(() async {
        await supabase
            .from('books')
            .update({'status': status})
            .eq('id', book['id'])
            .eq('seller_id', myId);

        await load();
      });

  Future<void> sell([Map? book]) async {
    final result = await go<bool>(
      context,
      SellPage(book: book),
    );

    if (result == true) {
      await load();
    }
  }

  void details(Map book) {
    markViewed(book);

    final distance = distanceTo(book);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: cover(book, 220),
              ),
              const SizedBox(height: 16),
              Text(
                '${book['title']}',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text('by ${book['author']}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  Chip(
                    label: Text(
                      'Rs. ${book['price']}',
                      style: const TextStyle(color: Colors.black),
                    ),
                    backgroundColor: accent,
                  ),
                  Chip(
                    label: Text('${book['condition']}'),
                  ),
                  Chip(
                    label: Text('${book['category']}'),
                  ),
                ],
              ),
              if ('${book['location'] ?? ''}'.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.location_on),
                  title: Text('${book['location']}'),
                  subtitle: distance == null
                      ? null
                      : Text(
                          '${distance.toStringAsFixed(1)} km away',
                        ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('${book['description'] ?? ''}'),
              ),
              if (book['seller_id'] != myId)
                FilledButton.icon(
                  icon: const Icon(Icons.chat),
                  label: const Text('Contact seller'),
                  onPressed: () {
                    Navigator.pop(sheetContext);

                    go(
                      context,
                      ChatPage(
                        bookId: '${book['id']}',
                        title: '${book['title']}',
                        otherId: '${book['seller_id']}',
                        phone: book['phone']?.toString(),
                      ),
                    );
                  },
                )
              else ...[
                FilledButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);

                    setStatus(
                      book,
                      book['status'] == 'sold'
                          ? 'available'
                          : 'sold',
                    );
                  },
                  child: Text(
                    book['status'] == 'sold'
                        ? 'Mark available'
                        : 'Mark as sold',
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    sell(book);
                  },
                  child: const Text('Edit or delete'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget card(Map<String, dynamic> bookData) {
    final book = Book.fromMap(bookData);
    final liked = favs.contains(book.id);
    final distance = distanceTo(bookData);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => details(bookData),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                cover(bookData, 115),
                Positioned(
                  right: 4,
                  top: 4,
                  child: AnimatedScale(
                    scale: liked ? 1.2 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: IconButton.filledTonal(
                      onPressed: () => toggleFav(book.id),
                      icon: Icon(
                        liked
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: Colors.red,
                      ),
                    ),
                  ),
                ),
                if (book.status == 'sold')
                  const Positioned(
                    left: 8,
                    top: 8,
                    child: Badge(
                      label: Text('SOLD'),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Rs. ${book.price}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  Text(
                    book.condition,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                  if ('${bookData['location'] ?? ''}'.isNotEmpty)
                    Text(
                      distance == null
                          ? '${bookData['location']}'
                          : '${distance.toStringAsFixed(1)} km away',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget recentSection() {
    final recentBooks = recentIds
        .map(
          (id) => books.where(
            (book) => '${book['id']}' == id,
          ),
        )
        .where((items) => items.isNotEmpty)
        .map((items) => items.first)
        .toList();

    if (recentBooks.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recently viewed',
              style: TextStyle(
                fontSize: 17,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton(
              onPressed: clearRecentlyViewed,
              child: const Text(
                'Clear',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final book in recentBooks)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(
                      '${book['title']}',
                      style: const TextStyle(color: Colors.white),
                    ),
                    backgroundColor: brand,
                    onPressed: () => details(book),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget grid() {
    final list = books.where((book) {
      if (tab == 1) {
        return favs.contains(book['id'].toString());
      }

      if (tab == 2) {
        return book['seller_id'] == myId;
      }

      final price = numberValue(book['price']) ?? 0;
      final min = double.tryParse(minPrice.trim());
      final max = double.tryParse(maxPrice.trim());

      final distance = distanceTo(book);

      final withinRadius = selectedRadius == null ||
          (distance != null && distance <= selectedRadius!);

      final searchable =
          '${book['title']} ${book['author']} '
                  '${book['category']} ${book['location'] ?? ''}'
              .toLowerCase();

      return book['status'] == 'available' &&
          (category == 'All' || book['category'] == category) &&
          (min == null || price >= min) &&
          (max == null || price <= max) &&
          withinRadius &&
          searchable.contains(search.toLowerCase());
    }).toList();

    if (sort == 'Nearest' && myLatitude != null) {
      list.sort((a, b) {
        final distanceA = distanceTo(a) ?? double.infinity;
        final distanceB = distanceTo(b) ?? double.infinity;
        return distanceA.compareTo(distanceB);
      });
    } else if (sort != 'Newest') {
      final direction = sort == 'Cheapest' ? 1 : -1;

      list.sort(
        (a, b) =>
            direction *
            (numberValue(a['price']) ?? 0)
                .compareTo(numberValue(b['price']) ?? 0),
      );
    }

    return RefreshIndicator(
      onRefresh: load,
      child: CustomScrollView(
        slivers: [
          if (tab == 0)
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverList.list(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: headerStyle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Find your next book',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          initialValue: search,
                          onChanged: (value) {
                            setState(() => search = value);
                          },
                          decoration: const InputDecoration(
                            hintText: 'Title, author or subject',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.number,
                                onChanged: (value) {
                                  setState(() => minPrice = value);
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Minimum price',
                                  prefixText: 'Rs. ',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.number,
                                onChanged: (value) {
                                  setState(() => maxPrice = value);
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Maximum price',
                                  prefixText: 'Rs. ',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nearby books',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: locationLoading
                                      ? null
                                      : detectMyLocation,
                                  icon: locationLoading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.my_location),
                                  label: Text(
                                    locationLoading
                                        ? 'Getting location...'
                                        : myLatitude == null
                                            ? 'Use my current location'
                                            : 'Location detected',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Distance radius',
                                style: TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                children: [
                                  for (final km in [2, 5, 10, 25, 50])
                                    ChoiceChip(
                                      label: Text('$km km'),
                                      selected: selectedRadius == km,
                                      onSelected: (_) {
                                        if (myLatitude == null) {
                                          message(
                                            context,
                                            'First detect your current location.',
                                          );
                                          return;
                                        }

                                        setState(() {
                                          selectedRadius =
                                              selectedRadius == km ? null : km;
                                        });
                                      },
                                    ),
                                ],
                              ),
                              if (selectedRadius != null)
                                TextButton(
                                  onPressed: () {
                                    setState(() => selectedRadius = null);
                                  },
                                  child: const Text(
                                    'Clear distance filter',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        recentSection(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  chips(
                    ['All', ...categories],
                    category,
                    (value) {
                      setState(() => category = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  chips(
                    const [
                      'Newest',
                      'Cheapest',
                      'Costliest',
                      'Nearest',
                    ],
                    sort,
                    (value) {
                      if (value == 'Nearest' && myLatitude == null) {
                        message(
                          context,
                          'First detect your current location.',
                        );
                        return;
                      }

                      setState(() => sort = value);
                    },
                  ),
                ],
              ),
            ),
          if (list.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('No books found for these filters'),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
              sliver: SliverGrid.builder(
                gridDelegate:
                    const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 230,
                  mainAxisExtent: 270,
                ),
                itemCount: list.length,
                itemBuilder: (_, index) => card(list[index]),
              ),
            ),
        ],
      ),
    );
  }

  Widget profile() {
    final user = supabase.auth.currentUser;

    final me = Profile(
      id: myId,
      fullName:
          '${user?.userMetadata?['full_name'] ?? 'Student'}',
      email: user?.email ?? '',
    );

    final mine = books.where(
      (book) => book['seller_id'] == me.id,
    );

    Widget stat(IconData icon, String label, int value) {
      return Card(
        child: ListTile(
          leading: Icon(icon),
          title: Text(label),
          trailing: Text('$value'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: headerStyle,
          child: Column(
            children: [
              const CircleAvatar(
                radius: 40,
                backgroundColor: accent,
                child: Icon(Icons.person, size: 45),
              ),
              Text(
                me.fullName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                ),
              ),
              Text(
                me.email,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        stat(Icons.sell, 'Books listed', mine.length),
        stat(
          Icons.check_circle,
          'Books sold',
          mine.where((book) => book['status'] == 'sold').length,
        ),
        stat(Icons.favorite, 'Favorites', favs.length),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => supabase.auth.signOut(),
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<ThemeProvider>().isDark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          ['BookLoop', 'Favorites', 'My Books', 'Profile'][tab],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: dark
                ? 'Switch to light theme'
                : 'Switch to dark theme',
            onPressed: () => context.read<ThemeProvider>().toggle(),
            icon: Icon(
              dark ? Icons.light_mode : Icons.dark_mode,
            ),
          ),
          IconButton(
            tooltip: 'Chats',
            // Badge shows how many new messages arrived live.
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.forum),
            ),
            onPressed: () {
              setState(() => unread = 0);
              go(context, const InboxPage());
            },
          ),
          IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : tab == 3
              ? profile()
              : grid(),
      floatingActionButton: tab == 3
          ? null
          : FloatingActionButton.extended(
              onPressed: sell,
              icon: const Icon(Icons.add),
              label: const Text('Sell a book'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) {
          setState(() => tab = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite),
            label: 'Favorites',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book),
            label: 'My Books',
          ),
          NavigationDestination(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ---------- Sell / Edit Book ----------

class SellPage extends StatefulWidget {
  final Map? book;

  const SellPage({super.key, this.book});

  @override
  State<SellPage> createState() => _SellPageState();
}

class _SellPageState extends State<SellPage> {
  TextEditingController ctl(String key) {
    return TextEditingController(
      text: '${widget.book?[key] ?? ''}',
    );
  }

  late final title = ctl('title');
  late final author = ctl('author');
  late final price = ctl('price');
  late final phone = ctl('phone');
  late final desc = ctl('description');
  late final locationCtl = ctl('location');

  late String cat =
      widget.book?['category'] ?? categories.first;

  late String cond =
      widget.book?['condition'] ?? 'Good';

  double? bookLatitude;
  double? bookLongitude;

  Uint8List? photo;

  bool busy = false;
  bool gettingLocation = false;

  @override
  void initState() {
    super.initState();

    bookLatitude = numberValue(widget.book?['latitude']);
    bookLongitude = numberValue(widget.book?['longitude']);
  }

  Future<void> detectLocation() async {
    setState(() => gettingLocation = true);

    try {
      final position = await getCurrentPosition();

      final area = await getAreaName(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      setState(() {
        bookLatitude = position.latitude;
        bookLongitude = position.longitude;
        locationCtl.text = area;
      });

      message(context, 'Location detected successfully.');
    } catch (e) {
      if (mounted) {
        message(context, 'Location error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => gettingLocation = false);
      }
    }
  }

  Future<void> pick() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 75,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();

      if (mounted) {
        setState(() => photo = bytes);
      }
    } catch (e) {
      if (mounted) {
        message(context, 'Could not select image: $e');
      }
    }
  }

  Future<void> save() async {
    final amount = double.tryParse(price.text.trim());

    if (title.text.trim().isEmpty ||
        author.text.trim().isEmpty ||
        amount == null ||
        amount <= 0) {
      message(
        context,
        'Enter title, author and a valid price.',
      );
      return;
    }

    setState(() => busy = true);

    try {
      String? url = widget.book?['image_url']?.toString();

      if (photo != null) {
        final path =
            '$myId/${DateTime.now().millisecondsSinceEpoch}.jpg';

        final bucket = supabase.storage.from('book-images');

        await bucket.uploadBinary(
          path,
          photo!,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );

        url = bucket.getPublicUrl(path);
      }

      final data = {
        'title': title.text.trim(),
        'author': author.text.trim(),
        'price': amount,
        'phone': phone.text.trim(),
        'description': desc.text.trim(),
        'category': cat,
        'condition': cond,
        'image_url': url,
        'location': locationCtl.text.trim(),
        'latitude': bookLatitude,
        'longitude': bookLongitude,
      };

      if (widget.book == null) {
        await supabase.from('books').insert({
          ...data,
          'seller_id': myId,
          'status': 'available',
        });
      } else {
        await supabase
            .from('books')
            .update(data)
            .eq('id', widget.book!['id'])
            .eq('seller_id', myId);
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        message(context, 'Could not save: $e');
        setState(() => busy = false);
      }
    }
  }

  Future<void> delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete this book?'),
          content: const Text(
            'This listing will be permanently deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Keep'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (yes != true) return;

    try {
      final rows = await supabase
          .from('books')
          .delete()
          .eq('id', widget.book!['id'])
          .eq('seller_id', myId)
          .select();

      if (!mounted) return;

      if (rows.isEmpty) {
        message(
          context,
          'Not deleted. Check the delete policy.',
        );
        return;
      }

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        message(context, 'Error: $e');
      }
    }
  }

  Widget input(
    TextEditingController controller,
    String label, [
    TextInputType? type,
  ]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
        ),
      ),
    );
  }

  @override
  void dispose() {
    title.dispose();
    author.dispose();
    price.dispose();
    phone.dispose();
    desc.dispose();
    locationCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.book == null ? 'Sell a book' : 'Edit book',
        ),
        actions: [
          if (widget.book != null)
            IconButton(
              onPressed: busy ? null : delete,
              icon: const Icon(Icons.delete),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InkWell(
            onTap: pick,
            child: photo != null
                ? Image.memory(
                    photo!,
                    height: 200,
                    fit: BoxFit.cover,
                  )
                : cover(
                    widget.book ?? {'title': ''},
                    180,
                  ),
          ),
          TextButton.icon(
            onPressed: busy ? null : pick,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Choose photo'),
          ),
          input(title, 'Book title'),
          input(author, 'Author'),
          input(price, 'Price (PKR)', TextInputType.number),
          input(
            phone,
            'WhatsApp number (923xxxxxxxxx)',
            TextInputType.phone,
          ),
          TextField(
            controller: locationCtl,
            decoration: const InputDecoration(
              labelText: 'Your area / city',
              prefixIcon: Icon(Icons.location_on),
              hintText: 'Enter your area manually',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: gettingLocation || busy
                ? null
                : detectLocation,
            icon: gettingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              gettingLocation
                  ? 'Detecting location...'
                  : 'Use Current Location',
            ),
          ),
          input(desc, 'Description'),
          const Text('Category'),
          chips(
            categories,
            cat,
            (value) => setState(() => cat = value),
          ),
          const SizedBox(height: 12),
          const Text('Condition'),
          chips(
            conditions,
            cond,
            (value) => setState(() => cond = value),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(
              busy ? 'Saving...' : 'Save book',
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Chat ----------

class ChatPage extends StatefulWidget {
  final String bookId;
  final String title;
  final String otherId;
  final String? phone;

  const ChatPage({
    super.key,
    required this.bookId,
    required this.title,
    required this.otherId,
    this.phone,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final text = TextEditingController();

  @override
  void initState() {
    super.initState();
    openChatBookId = widget.bookId;
  }

  late final stream = supabase
      .from('chat_messages')
      .stream(primaryKey: ['id'])
      .eq('book_id', widget.bookId)
      .order('created_at', ascending: false);

  Future<void> send() async {
    final body = text.text.trim();

    if (body.isEmpty) return;

    try {
      await supabase.from('chat_messages').insert({
        'book_id': widget.bookId,
        'book_title': widget.title,
        'sender_id': myId,
        'receiver_id': widget.otherId,
        'body': body,
      });

      text.clear();
    } catch (e) {
      if (mounted) {
        message(context, 'Not sent: $e');
      }
    }
  }

  Future<void> open(Uri url) async {
    try {
      final success = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );

      if (!success && mounted) {
        message(context, 'Could not open this link.');
      }
    } catch (e) {
      if (mounted) {
        message(context, 'Could not open: $e');
      }
    }
  }

  @override
  void dispose() {
    if (openChatBookId == widget.bookId) openChatBookId = null;
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var number =
        (widget.phone ?? '').replaceAll(RegExp(r'\D'), '');

    if (number.startsWith('0')) {
      number = '92${number.substring(1)}';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (number.isNotEmpty) ...[
            IconButton(
              tooltip: 'WhatsApp',
              icon: const Icon(
                Icons.chat,
                color: Colors.green,
              ),
              onPressed: () {
                open(
                  Uri.https(
                    'wa.me',
                    '/$number',
                    {
                      'text': 'Is "${widget.title}" available?',
                    },
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Call',
              icon: const Icon(Icons.call),
              onPressed: () {
                open(Uri.parse('tel:+$number'));
              },
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: stream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Could not load chat'),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  final list = snapshot.data!
                      .map(ChatMessage.fromMap)
                      .where(
                        (message) =>
                            (message.senderId == myId &&
                                message.receiverId == widget.otherId) ||
                            (message.senderId == widget.otherId &&
                                message.receiverId == myId),
                      )
                      .toList();

                  if (list.isEmpty) {
                    return const Center(
                      child: Text('Say salam to start the chat'),
                    );
                  }

                  return ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final chatMessage in list)
                        Align(
                          alignment:
                              chatMessage.senderId == myId
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                          child: Card(
                            color: chatMessage.senderId == myId
                                ? accent
                                : Theme.of(context).cardColor,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(
                                chatMessage.body,
                                style: TextStyle(
                                  color: chatMessage.senderId == myId
                                      ? Colors.black
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: text,
                      onSubmitted: (_) => send(),
                      decoration: const InputDecoration(
                        hintText: 'Message',
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    onPressed: send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Inbox ----------

class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
      ),
      body: FutureBuilder(
        future: supabase
            .from('chat_messages')
            .select()
            .order('created_at', ascending: false),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load chats'),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final latest = <String, Map<String, dynamic>>{};

          for (final chat in snapshot.data!) {
            final other = chat['sender_id'] == myId
                ? chat['receiver_id']
                : chat['sender_id'];

            final key = '${chat['book_id']}|$other';

            latest.putIfAbsent(
              key,
              () => {...chat, 'other': other},
            );
          }

          if (latest.isEmpty) {
            return const Center(
              child: Text('No chats yet'),
            );
          }

          return ListView(
            children: [
              for (final chat in latest.values)
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person),
                  ),
                  title: Text('${chat['book_title']}'),
                  subtitle: Text(
                    '${chat['body']}',
                    maxLines: 1,
                  ),
                  onTap: () {
                    go(
                      context,
                      ChatPage(
                        bookId: '${chat['book_id']}',
                        title: '${chat['book_title']}',
                        otherId: '${chat['other']}',
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

