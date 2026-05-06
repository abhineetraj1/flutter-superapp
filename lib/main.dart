import 'package:flutter/material.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'database.dart';

void main() async {
  // Ensure Flutter is initialized.
  WidgetsFlutterBinding.ensureInitialized();
  bool initialConnectionSuccess = true;
  // Connect to the database before running the app.
  try {
    await DatabaseService().connect();
  } catch (e) {
    initialConnectionSuccess = false;
    print("Database connection error: $e");
  }
  runApp(MyApp(initialConnectionSuccess: initialConnectionSuccess));
}

// --- AUTHENTICATION PROVIDER ---

enum UserType { user, company, none }

class AuthProvider with ChangeNotifier {
  Map<String, dynamic>? _currentUser;
  UserType _userType = UserType.none;

  Map<String, dynamic>? get currentUser => _currentUser;
  UserType get userType => _userType;
  bool get isLoggedIn => _currentUser != null;

  final DatabaseService _dbService = DatabaseService();

  Future<void> login(String identifier, String password, UserType type) async {
    final user = await _dbService.login(
      identifier: identifier,
      password: password,
      userType: type == UserType.user ? 'user' : 'company',
    );
    if (user != null) {
      _currentUser = user;
      _userType = type;
      notifyListeners();
    } else {
      throw 'Login failed. Please check your credentials.';
    }
  }

  Future<void> signUp({
    required String name,
    required String password,
    required String identifier,
    required UserType type,
  }) async {
    final user = await _dbService.signUp(
      name: name,
      password: password,
      identifier: identifier,
      userType: type == UserType.user ? 'user' : 'company',
    );
    if (user != null) {
      _currentUser = user;
      _userType = type;
      notifyListeners();
    } else {
      throw 'Signup failed.';
    }
  }

  void logout() {
    _currentUser = null;
    _userType = UserType.none;
    notifyListeners();
  }

  Future<void> reloadUser() async {
    if (_currentUser != null && _currentUser!['_id'] != null) {
      await _dbService.reloadUser(
          _currentUser!['_id'], _userType == UserType.user ? 'user' : 'company', (updated) => _currentUser = updated);
      notifyListeners();
    }
  }
}

// --- ROOT WIDGET ---

class MyApp extends StatelessWidget {
  final bool initialConnectionSuccess;
  const MyApp({super.key, this.initialConnectionSuccess = true});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AuthProvider(),
      child: MaterialApp(
        title: 'Recruite',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
        // Modern 2026 Aesthetic: Clean, Blue & White, Light Theme
          useMaterial3: true,
          brightness: Brightness.light,
          colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB), // Royal Blue
          primary: const Color(0xFF2563EB),
          secondary: const Color(0xFF3B82F6), // Lighter Blue
            surface: Colors.white,
          background: const Color(0xFFF8FAFC), // Slate 50
            onPrimary: Colors.white,
            onSecondary: Colors.white,
          onBackground: const Color(0xFF0F172A), // Slate 900
          onSurface: const Color(0xFF0F172A),
          error: const Color(0xFFEF4444),
          ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
          appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFFF8FAFC),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
          iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
            titleTextStyle: TextStyle(
            color: const Color(0xFF0F172A),
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          cardTheme: CardThemeData(
            elevation: 0,
            color: Colors.white,
            shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.grey.shade100),
            ),
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
          fillColor: const Color(0xFFF1F5F9), // Slate 100
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2),
            ),
            labelStyle: TextStyle(color: Colors.grey.shade600),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFDBEAFE), // Blue 100
            labelTextStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: Color(0xFF2563EB));
              }
              return IconThemeData(color: Colors.grey.shade500);
            }),
          ),
        ),
        home: initialConnectionSuccess ? const AuthWrapper() : const ConnectionErrorScreen(),
      ),
    );
  }
}

// --- CONNECTION ERROR SCREEN ---

class ConnectionErrorScreen extends StatefulWidget {
  const ConnectionErrorScreen({super.key});

  @override
  State<ConnectionErrorScreen> createState() => _ConnectionErrorScreenState();
}

class _ConnectionErrorScreenState extends State<ConnectionErrorScreen> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    setState(() => _isRetrying = true);
    try {
      await DatabaseService().connect();
      // If success, navigate to AuthWrapper
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AuthWrapper()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Still unable to connect. Check your network/database.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isRetrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            Text('No Internet / Network Error', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Could not connect to the database.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade600)),
            const SizedBox(height: 32),
            _isRetrying 
                ? const CircularProgressIndicator()
                : ElevatedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry Connection'),
                  )
          ],
        ),
      ),
    );
  }
}

// --- SCREEN WRAPPER ---

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    if (authProvider.isLoggedIn) {
      if (authProvider.userType == UserType.user) {
        return const UserDashboard();
      } else if (authProvider.userType == UserType.company) {
        return const CompanyDashboard();
      }
    }
    return const LoginScreen();
  }
}

// --- AUTH SCREENS ---

class AccountTypeToggle extends StatelessWidget {
  final UserType userType;
  final ValueChanged<UserType> onChanged;

  const AccountTypeToggle({super.key, required this.userType, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: Theme.of(context).inputDecorationTheme.fillColor,
        borderRadius: BorderRadius.circular(27),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildToggleOption(
            context: context,
            title: 'User',
            icon: Icons.person,
            value: UserType.user,
          ),
          _buildToggleOption(
            context: context,
            title: 'Company',
            icon: Icons.business,
            value: UserType.company,
          ),
        ],
      ),
    );
  }

  Widget _buildToggleOption({required BuildContext context, required String title, required IconData icon, required UserType value}) {
    final isSelected = userType == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(23),
            boxShadow: isSelected ? [
              BoxShadow(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))
            ] : [],
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: isSelected ? Colors.white : Colors.grey.shade600),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey.shade600,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  UserType _userType = UserType.user;
  bool _isLoading = false;

  void _login() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        await Provider.of<AuthProvider>(context, listen: false).login(
          _identifierController.text,
          _passwordController.text,
          _userType,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.connect_without_contact, size: 60, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text('Welcome Back', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Login to your account', style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey.shade600
                )),
                const SizedBox(height: 40),
                AccountTypeToggle(
                  userType: _userType,
                  onChanged: (type) {
                    setState(() => _userType = type);
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _identifierController,
                  decoration: InputDecoration(
                    labelText: _userType == UserType.user ? 'User Email' : 'Company Email',
                    prefixIcon: const Icon(Icons.email),
                  ),
                  validator: (value) => value!.isEmpty ? 'Please enter your email' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                  ),
                  obscureText: true,
                  validator: (value) => value!.isEmpty ? 'Please enter your password' : null,
                ),
                const SizedBox(height: 30),
                _isLoading
                    ? const CircularProgressIndicator()
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _login,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text('Login'),
                        ),
                      ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) {
                      return const SignUpScreen();
                    }));
                  },
                  child: const Text("Don't have an account? Sign Up"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  UserType _userType = UserType.user;
  bool _isLoading = false;

  void _signUp() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        await Provider.of<AuthProvider>(context, listen: false).signUp(
          name: _nameController.text,
          identifier: _identifierController.text,
          password: _passwordController.text,
          type: _userType,
        );
        if (mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AccountTypeToggle(
                  userType: _userType,
                  onChanged: (type) {
                    setState(() => _userType = type);
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.badge),
                  ),
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _identifierController,
                  decoration: InputDecoration(
                    labelText: _userType == UserType.user
                        ? 'User Email'
                        : 'Company Email',
                    prefixIcon: const Icon(Icons.email),
                  ),
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your email' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                  ),
                  obscureText: true,
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your password' : null,
                ),
                const SizedBox(height: 30),
                _isLoading
                    ? const CircularProgressIndicator()
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _signUp,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text('Sign Up'),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- USER DASHBOARD ---

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  int _selectedIndex = 0;

  static const List<Widget> _widgetOptions = <Widget>[
    UserJobListScreen(),
    UserApplicationsScreen(),
    UserEventsScreen(),
    UserCoursesScreen(),
    UserProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext acontext) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Dashboard'),
      ),
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: NavigationBar(
            elevation: 0,
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.work_outline),
                selectedIcon: Icon(Icons.work),
                label: 'Jobs',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'Applications',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_outlined),
                selectedIcon: Icon(Icons.event),
                label: 'Events',
              ),
              NavigationDestination(
                icon: Icon(Icons.school_outlined),
                selectedIcon: Icon(Icons.school),
                label: 'Courses',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onItemTapped,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          ),
        ),
      ),
    );
  }
}

// --- USER PROFILE SCREEN ---

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {

  // Helper to build profile sections with add/edit/delete
  Widget _buildSection({
    required BuildContext context,
    required String title,
    required IconData icon,
    required List items,
    required Widget Function(dynamic item, int index) itemBuilder,
    required VoidCallback onAdd,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onAdd,
                  tooltip: 'Add $title',
                ),
              ],
            ),
            const Divider(),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16.0),
                child: Center(child: Text('No items added yet.')),
              )
            else
              ...items.asMap().entries.map((e) => itemBuilder(e.value, e.key)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Center(child: Text('User not found.'));
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      children: [
        _buildProfileHeader(context, user),
        const SizedBox(height: 24),
        _buildSection(
          context: context,
          title: 'Education',
          icon: Icons.school,
          items: (user['education'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['institution'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${item['degree']} • ${item['start']} - ${item['end']}"),
            trailing: _buildItemActions(context, 'education', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'education'),
        ),
        _buildSection(
          context: context,
          title: 'Projects',
          icon: Icons.code,
          items: (user['projects'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item['description'] ?? ''),
            trailing: _buildItemActions(context, 'projects', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'projects'),
        ),
        _buildSection(
          context: context,
          title: 'Experience',
          icon: Icons.business_center,
          items: (user['experience'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['role'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${item['company_name'] ?? 'N/A'}\n${item['start'] ?? ''} - ${item['end'] ?? ''}\n${item['description'] ?? ''}"),
            isThreeLine: true,
            trailing: _buildItemActions(context, 'experience', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'experience'),
        ),
        _buildSection(
          context: context,
          title: 'Certifications',
          icon: Icons.verified,
          items: (user['certifications'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item['link'] != null && item['link'].toString().isNotEmpty ? item['link'] : 'No link provided'),
            trailing: _buildItemActions(context, 'certifications', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'certifications'),
        ),
        _buildSection(
          context: context,
          title: 'Volunteer Experience',
          icon: Icons.volunteer_activism,
          items: (user['volunteer'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['role'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${item['organization'] ?? 'N/A'}\n${item['start'] ?? ''} - ${item['end'] ?? ''}\n${item['description'] ?? ''}"),
            isThreeLine: true,
            trailing: _buildItemActions(context, 'volunteer', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'volunteer'),
        ),
        _buildSection(
          context: context,
          title: 'Patents',
          icon: Icons.lightbulb,
          items: (user['patents'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['title'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${item['application_number'] ?? ''} • ${item['date'] ?? ''}\n${item['link'] ?? ''}"),
            isThreeLine: true,
            trailing: _buildItemActions(context, 'patents', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'patents'),
        ),
        _buildSection(
          context: context,
          title: 'Research Papers',
          icon: Icons.menu_book,
          items: (user['research_papers'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['title'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${item['publication'] ?? ''} • ${item['date'] ?? ''}\n${item['link'] ?? ''}"),
            isThreeLine: true,
            trailing: _buildItemActions(context, 'research_papers', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'research_papers'),
        ),
        _buildSection(
          context: context,
          title: 'Languages',
          icon: Icons.language,
          items: (user['languages'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['name'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item['proficiency'] ?? ''),
            trailing: _buildItemActions(context, 'languages', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'languages'),
        ),
        _buildSection(
          context: context,
          title: 'Rewards',
          icon: Icons.emoji_events,
          items: (user['rewards'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['name'] ?? 'N/A'),
            trailing: _buildItemActions(context, 'rewards', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'rewards'),
        ),
        _buildSection(
          context: context,
          title: 'Skills',
          icon: Icons.star,
          items: (user['skills'] as List?) ?? [],
          itemBuilder: (item, index) => ListTile(
            title: Text(item['name'] ?? 'N/A'),
            trailing: _buildItemActions(context, 'skills', item, index),
          ),
          onAdd: () => _showAddEditDialog(context, 'skills'),
        ),
      ],
    );
  }

  Widget _buildProfileHeader(BuildContext context, Map<String, dynamic> user) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
             CircleAvatar(
              radius: 50,
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              child: Icon(Icons.person, size: 50, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 16),
            Text(user['name'] ?? 'User Name', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            Text(user['email'] ?? 'No Email Provided', style: Theme.of(context).textTheme.bodyMedium),
            Text(user['phone'] != null && user['phone'].toString().isNotEmpty ? user['phone'] : 'No Phone Provided', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Edit'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => authProvider.logout(),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Logout'),
                  style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemActions(BuildContext context, String type, dynamic item, int index) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.edit, size: 20, color: Colors.blue),
          onPressed: () => _showAddEditDialog(context, type, item: item, index: index),
          constraints: const BoxConstraints(),
          padding: const EdgeInsets.all(8),
        ),
        IconButton(
          icon: const Icon(Icons.delete, size: 20, color: Colors.red),
          onPressed: () => _showDeleteConfirmDialog(context, type, index),
          constraints: const BoxConstraints(),
          padding: const EdgeInsets.all(8),
        ),
      ],
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, String type, int index) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Item'),
        content: const Text('Are you sure you want to delete this item?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteItem(context, type, index);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _deleteItem(BuildContext context, String type, int index) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final userId = auth.currentUser!['_id'];
    try {
      await DatabaseService().removeUserArrayItem(userId, type, index);
      await auth.reloadUser();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  // Generic Dialog for adding/editing items
  void _showAddEditDialog(BuildContext context, String type, {dynamic item, int? index}) {
    final formKey = GlobalKey<FormState>();
    final Map<String, dynamic> values = item != null ? Map<String, dynamic>.from(item) : {};

    // Define fields based on type
    List<String> fields = [];
    if (type == 'education') {
      fields = ['degree', 'institution', 'start', 'end'];
    } else if (type == 'projects') {
      fields = ['name', 'description', 'links'];
    } else if (type == 'experience') {
      fields = ['role', 'company_name', 'start', 'end', 'description'];
    } else if (type == 'certifications') {
      fields = ['name', 'link'];
    } else if (type == 'volunteer') {
      fields = ['role', 'organization', 'start', 'end', 'description'];
    } else if (type == 'languages') {
      fields = ['name', 'proficiency'];
    } else if (type == 'patents') {
      fields = ['title', 'application_number', 'date', 'link'];
    } else if (type == 'research_papers') {
      fields = ['title', 'publication', 'date', 'link'];
    } else if (type == 'skills') {
      fields = ['name'];
    } else {
      fields = ['name', 'description', 'datetime'];
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('${index == null ? "Add" : "Edit"} ${type[0].toUpperCase()}${type.substring(1).replaceAll('_', ' ')}'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: fields.map((field) {
                    if (field == 'start' || field == 'end' || field == 'date') {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(1950),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null) {
                              setState(() {
                                values[field] = DateFormat.yMMM().format(picked);
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: field.toUpperCase(),
                              suffixIcon: const Icon(Icons.calendar_today, size: 20),
                            ),
                            child: Text(
                              values[field]?.toString() ?? 'Select Date',
                              style: TextStyle(color: values[field] != null ? Theme.of(context).colorScheme.onSurface : Colors.grey.shade600),
                            ),
                          ),
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: TextFormField(
                        initialValue: values[field]?.toString(),
                        maxLines: field == 'description' ? 3 : 1,
                        decoration: InputDecoration(
                            labelText: field.replaceAll('_', ' ').toUpperCase()),
                        onSaved: (val) => values[field] = val ?? '',
                        validator: (val) {
                          if (field == 'links' || field == 'link') return null; // Optional
                          return (val == null || val.isEmpty) ? 'Field required' : null;
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState!.validate()) {
                    formKey.currentState!.save();
                    
                    // Prevent null dates if they were skipped
                    for (var f in fields) {
                      if ((f == 'start' || f == 'end' || f == 'date') && values[f] == null) {
                        values[f] = '';
                      }
                    }

                    final auth = Provider.of<AuthProvider>(context, listen: false);
                    final userId = auth.currentUser!['_id'];
                    
                    if (index != null) {
                      await DatabaseService().updateUserArrayItem(userId, type, index, values);
                    } else {
                      await DatabaseService().addUserArrayItem(userId, type, values);
                    }
                    await auth.reloadUser(); // Refresh UI
                    if (context.mounted) Navigator.pop(ctx);
                  }
                },
                child: Text(index == null ? 'Add' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// --- COMPANY DASHBOARD ---

class CompanyDashboard extends StatefulWidget {
  const CompanyDashboard({super.key});

  @override
  State<CompanyDashboard> createState() => _CompanyDashboardState();
}

class _CompanyDashboardState extends State<CompanyDashboard> {
  int _selectedIndex = 0;

  static const List<Widget> _widgetOptions = <Widget>[
    CompanyJobsScreen(),
    CompanyEventsScreen(),
    CompanyCoursesScreen(),
    CompanyProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final companyName = authProvider.currentUser?['name'] ?? 'Company';

    return Scaffold(
      appBar: AppBar(
        title: Text('$companyName Dashboard'),
      ),
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),
      floatingActionButton: _selectedIndex != 3
          ? FloatingActionButton(
              onPressed: () {
                if (_selectedIndex == 0) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) {
                    return const PostJobScreen();
                  })).then((_) => setState(() {}));
                } else if (_selectedIndex == 1) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) {
                    return const PostEventScreen();
                  })).then((_) => setState(() {}));
                } else if (_selectedIndex == 2) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) {
                    return const PostCourseScreen();
                  })).then((_) => setState(() {}));
                }
              },
              tooltip: _selectedIndex == 0 ? 'Post Job' : _selectedIndex == 1 ? 'Post Event' : 'Post Course',
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(12.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: NavigationBar(
            elevation: 0,
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.business_center_outlined),
                selectedIcon: Icon(Icons.business_center),
                label: 'Jobs',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_outlined),
                selectedIcon: Icon(Icons.event),
                label: 'Events',
              ),
              NavigationDestination(
                icon: Icon(Icons.school_outlined),
                selectedIcon: Icon(Icons.school),
                label: 'Courses',
              ),
              NavigationDestination(
                icon: Icon(Icons.apartment_outlined),
                selectedIcon: Icon(Icons.apartment),
                label: 'Profile',
              ),
            ],
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onItemTapped,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          ),
        ),
      ),
    );
  }
}

// --- COURSES SCREENS ---

class CompanyCoursesScreen extends StatefulWidget {
  const CompanyCoursesScreen({super.key});

  @override
  State<CompanyCoursesScreen> createState() => _CompanyCoursesScreenState();
}

class _CompanyCoursesScreenState extends State<CompanyCoursesScreen> {
  String _filterStatus = 'All'; // All, Open, Closed

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text('Filter: '),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _filterStatus,
                underline: const SizedBox(),
                onChanged: (val) => setState(() => _filterStatus = val!),
                items: ['All', 'Open', 'Closed'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: DatabaseService().getCompanyCourses(auth.currentUser!['_id'], status: _filterStatus),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final courses = snapshot.data ?? [];
              if (courses.isEmpty) return const Center(child: Text('No courses found.'));

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: courses.length,
                itemBuilder: (context, index) {
                  final course = courses[index];
                  final attendeesCount = (course['attendees'] as List?)?.length ?? 0;

                  return Card(
                    child: ListTile(
                      title: Text(course['name'] ?? 'Course'),
                      subtitle: Text("Domain: ${course['domain'] is List ? (course['domain'] as List).join(', ') : course['domain']}\nDeadline: ${DateFormat.yMMMd().format(course['datetime'] ?? DateTime.now())}\nRegistrants: $attendeesCount"),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => PostCourseScreen(course: course))).then((_) => setState(() {}));
                            },
                          ),
                          const Icon(Icons.arrow_forward_ios, size: 16),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => CourseAttendeesScreen(courseId: course['_id'], courseName: course['name'])));
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class PostCourseScreen extends StatefulWidget {
  final Map<String, dynamic>? course;
  const PostCourseScreen({super.key, this.course});

  @override
  State<PostCourseScreen> createState() => _PostCourseScreenState();
}

class _PostCourseScreenState extends State<PostCourseScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _formData = {};
  late DateTime _selectedDate;
  List<Map<String, String>> _benefits = [];
  List<String> _domains = [];

  @override
  void initState() {
    super.initState();
    if (widget.course != null) {
      _formData.addAll(widget.course!);
      _selectedDate = widget.course!['datetime'] ?? DateTime.now().add(const Duration(days: 7));
      if (widget.course!['benefits'] != null) {
        _benefits = List<Map<String, String>>.from(
          (widget.course!['benefits'] as List).map((e) => Map<String, String>.from(e))
        );
      }
      if (widget.course!['domain'] is List) {
        _domains = List<String>.from(widget.course!['domain'].map((e) => e.toString()));
      } else if (widget.course!['domain'] is String) {
        _domains = [widget.course!['domain']];
      }
    } else {
      _selectedDate = DateTime.now().add(const Duration(days: 7));
    }
  }

  void _addBenefit() {
    String title = '';
    String description = '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Benefit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Title'),
              onChanged: (v) => title = v,
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(labelText: 'Description'),
              onChanged: (v) => description = v,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (title.isNotEmpty) {
                setState(() => _benefits.add({'title': title, 'description': description}));
                Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _editBenefit(int index) {
    String title = _benefits[index]['title'] ?? '';
    String description = _benefits[index]['description'] ?? '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Benefit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: title,
              decoration: const InputDecoration(labelText: 'Title'),
              onChanged: (v) => title = v,
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: description,
              decoration: const InputDecoration(labelText: 'Description'),
              onChanged: (v) => description = v,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (title.isNotEmpty) {
                setState(() {
                  _benefits[index] = {'title': title, 'description': description};
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.course == null ? 'Add Course' : 'Edit Course')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: _formData['name'],
                decoration: const InputDecoration(labelText: 'Course Name'),
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['name'] = v,
              ),
              const SizedBox(height: 12),
              StringListEditor(title: 'Domains', items: _domains),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _formData['price'],
                decoration: const InputDecoration(labelText: 'Price (e.g., \$49.99 or Free)'),
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['price'] = v,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _formData['description'],
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3,
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['description'] = v,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text("Registration Deadline: ${DateFormat.yMMMd().format(_selectedDate)}"),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime(2030), initialDate: _selectedDate);
                      if (d != null) {
                        if (mounted) setState(() => _selectedDate = d);
                      }
                    },
                    child: const Text('Pick Date'),
                  )
                ],
              ),
              const Divider(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Benefits', style: Theme.of(context).textTheme.titleLarge),
                  IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: _addBenefit),
                ],
              ),
              ..._benefits.asMap().entries.map((e) {
                final idx = e.key;
                final benefit = e.value;
                return Card(
                  color: Theme.of(context).colorScheme.surface,
                  child: ListTile(
                    title: Text(benefit['title'] ?? ''),
                    subtitle: Text(benefit['description'] ?? ''),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit, size: 20), onPressed: () => _editBenefit(idx)),
                        IconButton(icon: const Icon(Icons.delete, size: 20, color: Colors.red), onPressed: () => setState(() => _benefits.removeAt(idx))),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      if (_domains.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please add at least one domain.')));
                        return;
                      }
                      _formKey.currentState!.save();
                      _formData['datetime'] = _selectedDate;
                      _formData['benefits'] = _benefits;
                      _formData['domain'] = _domains;
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      if (widget.course != null) {
                        await DatabaseService().updateCourse(widget.course!['_id'], _formData);
                      } else {
                        await DatabaseService().postCourse(auth.currentUser!['_id'], _formData);
                      }
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: Text(widget.course == null ? 'Post Course' : 'Update Course'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

class CourseAttendeesScreen extends StatelessWidget {
  final ObjectId courseId;
  final String? courseName;
  const CourseAttendeesScreen({super.key, required this.courseId, this.courseName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Registrants: $courseName')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: DatabaseService().getCourseAttendees(courseId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final users = snapshot.data ?? [];
          if (users.isEmpty) return const Center(child: Text('No registrants yet.'));

          return ListView.builder(
            itemCount: users.length,
            padding: const EdgeInsets.all(12),
            itemBuilder: (context, index) {
              final user = users[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(user['name'] ?? 'Unknown'),
                  subtitle: Text(user['identifier'] ?? user['email'] ?? user['phone'] ?? ''),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class UserCoursesScreen extends StatefulWidget {
  const UserCoursesScreen({super.key});

  @override
  State<UserCoursesScreen> createState() => _UserCoursesScreenState();
}

class _UserCoursesScreenState extends State<UserCoursesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: TabBar(
            controller: _tabController,
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Theme.of(context).colorScheme.primary,
            tabs: const [
              Tab(text: 'Browse Courses'),
              Tab(text: 'Registered Courses'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildBrowseTab(),
              _buildMyCoursesTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBrowseTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Search by title or description...',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (val) => setState(() {}),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: DatabaseService().getCourses(query: _searchController.text),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final courses = snapshot.data ?? [];
              if (courses.isEmpty) return const Center(child: Text('No courses found.'));

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: courses.length,
                itemBuilder: (context, index) {
                  final course = courses[index];
                  return Card(
                    child: ListTile(
                      title: Text(course['name'] ?? 'Course Name', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text("Domain: ${course['domain'] is List ? (course['domain'] as List).join(', ') : course['domain']} | Price: ${course['price']}"),
                          const SizedBox(height: 4),
                          Text(course['description'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => UserCourseDetailsScreen(course: course)));
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMyCoursesTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getUserCourses(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final courses = snapshot.data ?? [];
        if (courses.isEmpty) return const Center(child: Text('No registered courses.'));

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: courses.length,
          itemBuilder: (context, index) {
            final course = courses[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  child: Icon(Icons.school, color: Theme.of(context).colorScheme.primary),
                ),
                title: Text(course['name'] ?? 'Course Name'),
                subtitle: Text("Domain: ${course['domain'] is List ? (course['domain'] as List).join(', ') : course['domain']}\nDeadline: ${DateFormat.yMMMd().format(course['datetime'] ?? DateTime.now())}"),
                isThreeLine: true,
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => UserCourseDetailsScreen(course: course)));
                },
              ),
            );
          },
        );
      },
    );
  }
}

class UserCourseDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> course;
  const UserCourseDetailsScreen({super.key, required this.course});

  @override
  State<UserCourseDetailsScreen> createState() => _UserCourseDetailsScreenState();
}

class _UserCourseDetailsScreenState extends State<UserCourseDetailsScreen> {
  bool _isRegistering = false;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final userId = auth.currentUser!['_id'];
    final attendees = widget.course['attendees'] as List? ?? [];
    final isRegistered = attendees.contains(userId);
    final deadlineDate = widget.course['datetime'] ?? DateTime.now();
    final isClosed = deadlineDate.isBefore(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Course Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.course['name'] ?? 'Course Name', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.category, color: Colors.grey.shade600, size: 20),
                const SizedBox(width: 8),
                Text(widget.course['domain'] is List ? (widget.course['domain'] as List).join(', ') : widget.course['domain'] ?? 'Domain', style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.attach_money, color: Colors.grey.shade600, size: 20),
                const SizedBox(width: 8),
                Text(widget.course['price'] ?? 'Free', style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.timer, color: Colors.grey.shade600, size: 20),
                const SizedBox(width: 8),
                Text("Register by: ${DateFormat.yMMMMd().format(deadlineDate)}", style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 32),
            Text('About this Course', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(widget.course['description'] ?? 'No description provided.', style: const TextStyle(fontSize: 16, height: 1.5)),
            const SizedBox(height: 24),
            if ((widget.course['benefits'] as List? ?? []).isNotEmpty) ...[
              Text('Benefits', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...(widget.course['benefits'] as List).map<Widget>((b) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(b['description'] ?? '', style: TextStyle(color: Colors.grey.shade700)),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
              const SizedBox(height: 32),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton(
            onPressed: (isRegistered || isClosed || _isRegistering) ? null : () async {
              setState(() => _isRegistering = true);
              try {
                await DatabaseService().registerForCourse(userId, widget.course['_id']);
                widget.course['attendees'].add(userId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registered successfully!')));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              } finally {
                if (mounted) setState(() => _isRegistering = false);
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: isRegistered ? Colors.green : Theme.of(context).colorScheme.primary,
            ),
            child: _isRegistering 
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(isRegistered ? 'Already Registered' : isClosed ? 'Registration Closed' : 'Register Now'),
          ),
        ),
      ),
    );
  }
}

// --- EVENTS FEATURE SCREENS ---

class UserEventsScreen extends StatefulWidget {
  const UserEventsScreen({super.key});

  @override
  State<UserEventsScreen> createState() => _UserEventsScreenState();
}

class _UserEventsScreenState extends State<UserEventsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _filterStatus = 'Upcoming'; // Upcoming, Past

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: TabBar(
            controller: _tabController,
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Theme.of(context).colorScheme.primary,
            tabs: const [
              Tab(text: 'Browse Events'),
              Tab(text: 'My Events'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildBrowseTab(),
              _buildMyEventsTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBrowseTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    hintText: 'Search events...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (val) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _filterStatus,
                underline: const SizedBox(),
                onChanged: (val) => setState(() => _filterStatus = val!),
                items: ['Upcoming', 'Past'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: DatabaseService().getEvents(query: _searchController.text, status: _filterStatus),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final events = snapshot.data ?? [];
              if (events.isEmpty) return const Center(child: Text('No events found.'));

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: events.length,
                itemBuilder: (context, index) {
                  final event = events[index];
                  return Card(
                    child: ListTile(
                      title: Text(event['name'] ?? 'Event Name', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(DateFormat.yMMMd().add_jm().format(event['datetime'] ?? DateTime.now())),
                          Text(event['venue'] ?? 'Online'),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 4,
                            children: (event['benefits'] as List? ?? []).map<Widget>((b) => Chip(
                              label: Text(b.toString(), style: const TextStyle(fontSize: 10)),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            )).toList(),
                          ),
                        ],
                      ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => UserEventDetailsScreen(event: event)));
                  },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMyEventsTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getUserEvents(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final events = snapshot.data ?? [];
        if (events.isEmpty) return const Center(child: Text('No registered events.'));

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  child: Icon(Icons.event, color: Theme.of(context).colorScheme.primary),
                ),
                title: Text(event['name'] ?? 'Event Name'),
                subtitle: Text("${DateFormat.yMMMd().add_jm().format(event['datetime'] ?? DateTime.now())}\n${event['venue']}"),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    );
  }
}

class CompanyEventsScreen extends StatefulWidget {
  const CompanyEventsScreen({super.key});

  @override
  State<CompanyEventsScreen> createState() => _CompanyEventsScreenState();
}

class _CompanyEventsScreenState extends State<CompanyEventsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _filterStatus = 'Upcoming'; // Upcoming, Past

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: TabBar(
            controller: _tabController,
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Theme.of(context).colorScheme.primary,
            tabs: const [
              Tab(text: 'My Events'),
              Tab(text: 'Browse Events'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildMyEventsTab(),
              _buildBrowseTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMyEventsTab() {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getCompanyEvents(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final events = snapshot.data ?? [];
        if (events.isEmpty) return const Center(child: Text('No events hosted yet.'));

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            final attendeesCount = (event['attendees'] as List?)?.length ?? 0;

            return Card(
              child: ListTile(
                title: Text(event['name'] ?? 'Event'),
                subtitle: Text("${DateFormat.yMMMd().add_jm().format(event['datetime'] ?? DateTime.now())}\nAttendees: $attendeesCount"),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => PostEventScreen(event: event))).then((_) => setState(() {}));
                      },
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16),
                  ],
                ),
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => EventAttendeesScreen(eventId: event['_id'], eventName: event['name'])));
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBrowseTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    hintText: 'Search all events...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (val) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _filterStatus,
                underline: const SizedBox(),
                onChanged: (val) => setState(() => _filterStatus = val!),
                items: ['Upcoming', 'Past'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: DatabaseService().getEvents(query: _searchController.text, status: _filterStatus),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              final events = snapshot.data ?? [];
              if (events.isEmpty) return const Center(child: Text('No events found.'));

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: events.length,
                itemBuilder: (context, index) {
                  final event = events[index];
                  return Card(
                    child: ListTile(
                      title: Text(event['name'] ?? 'Event Name', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(DateFormat.yMMMd().add_jm().format(event['datetime'] ?? DateTime.now())),
                          Text(event['venue'] ?? 'Online'),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class PostEventScreen extends StatefulWidget {
  final Map<String, dynamic>? event;
  const PostEventScreen({super.key, this.event});

  @override
  State<PostEventScreen> createState() => _PostEventScreenState();
}

class _PostEventScreenState extends State<PostEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _formData = {};
  late DateTime _selectedDate;
  List<String> _benefits = [];
  int? _capacity;

  @override
  void initState() {
    super.initState();
    if (widget.event != null) {
      _formData.addAll(widget.event!);
      _selectedDate = widget.event!['datetime'] ?? DateTime.now().add(const Duration(days: 7));
      if (widget.event!['benefits'] != null && widget.event!['benefits'] is List) {
        _benefits = List<String>.from(widget.event!['benefits']);
      }
      _capacity = widget.event!['capacity'];
    } else {
      _selectedDate = DateTime.now().add(const Duration(days: 7));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.event == null ? 'Host New Event' : 'Edit Event')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                initialValue: _formData['name'],
                decoration: const InputDecoration(labelText: 'Event Name'),
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['name'] = v,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _formData['description'],
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3,
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['description'] = v,
              ),
              const SizedBox(height: 12),
              StringListEditor(title: 'Benefits', items: _benefits),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _capacity?.toString(),
                decoration: const InputDecoration(labelText: 'Limited Seats (Optional)'),
                keyboardType: TextInputType.number,
                onSaved: (v) {
                  if (v != null && v.trim().isNotEmpty) {
                    _capacity = int.tryParse(v.trim());
                    _formData['capacity'] = _capacity;
                  } else {
                    _formData['capacity'] = null;
                  }
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: _formData['venue'],
                decoration: const InputDecoration(labelText: 'Venue / Link'),
                validator: (v) => v!.isEmpty ? 'Required' : null,
                onSaved: (v) => _formData['venue'] = v,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text("Date: ${DateFormat.yMMMd().add_jm().format(_selectedDate)}"),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime(2030), initialDate: _selectedDate);
                      if (d != null) {
                        if (mounted) setState(() => _selectedDate = d);
                      }
                    },
                    child: const Text('Pick Date'),
                  )
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      _formKey.currentState!.save();
                      _formData['datetime'] = _selectedDate;
                      _formData['benefits'] = _benefits;
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      if (widget.event != null) {
                        await DatabaseService().updateEvent(widget.event!['_id'], _formData);
                      } else {
                        await DatabaseService().postEvent(auth.currentUser!['_id'], _formData);
                      }
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: Text(widget.event == null ? 'Host Event' : 'Update Event'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

class EventAttendeesScreen extends StatelessWidget {
  final ObjectId eventId;
  final String? eventName;
  const EventAttendeesScreen({super.key, required this.eventId, this.eventName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Attendees: $eventName')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: DatabaseService().getEventAttendees(eventId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final users = snapshot.data ?? [];
          if (users.isEmpty) return const Center(child: Text('No attendees yet.'));

          return ListView.builder(
            itemCount: users.length,
            padding: const EdgeInsets.all(12),
            itemBuilder: (context, index) {
              final user = users[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(user['name'] ?? 'Unknown'),
                  subtitle: Text(user['identifier'] ?? user['email'] ?? user['phone'] ?? ''),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// --- REUSABLE WIDGETS ---

class StringListEditor extends StatefulWidget {
  final String title;
  final List<String> items;
  const StringListEditor({super.key, required this.title, required this.items});

  @override
  State<StringListEditor> createState() => _StringListEditorState();
}

class _StringListEditorState extends State<StringListEditor> {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () {
                String val = '';
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Add ${widget.title}'),
                    content: TextField(
                      decoration: InputDecoration(labelText: widget.title),
                      onChanged: (v) => val = v,
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      ElevatedButton(
                        onPressed: () {
                          if (val.trim().isNotEmpty) {
                            setState(() => widget.items.add(val.trim()));
                            Navigator.pop(ctx);
                          }
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        if (widget.items.isEmpty)
           Padding(padding: const EdgeInsets.only(bottom: 16), child: Text('No items added.', style: TextStyle(color: Colors.grey.shade600))),
        ...widget.items.asMap().entries.map((e) => Card(
          elevation: 0,
          color: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade300),
          ),
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(e.value),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                  onPressed: () => setState(() => widget.items.removeAt(e.key)),
                ),
              ],
            ),
          ),
        )),
        const SizedBox(height: 12),
      ],
    );
  }
}

// --- NEW SCREENS START HERE ---

class UserJobListScreen extends StatefulWidget {
  const UserJobListScreen({super.key});

  @override
  State<UserJobListScreen> createState() => _UserJobListScreenState();
}

class _UserJobListScreenState extends State<UserJobListScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _allJobs = [];
  List<Map<String, dynamic>> _filteredJobs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchJobs();
    _searchController.addListener(_filterJobs);
  }

  @override
  void dispose() {
    _searchController.removeListener(_filterJobs);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchJobs() async {
    try {
      final jobs = await DatabaseService().getJobs();
      if (mounted) {
        setState(() {
          _allJobs = jobs;
          _filteredJobs = jobs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to load jobs: $e')));
      }
    }
  }

  void _filterJobs() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredJobs = _allJobs.where((job) {
        final role = (job['role'] as String?)?.toLowerCase() ?? '';
        final skillsObj = job['skills'];
        final skillsStr = (skillsObj is List) ? skillsObj.join(' ').toLowerCase() : (skillsObj as String?)?.toLowerCase() ?? '';
        return role.contains(query) || skillsStr.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Filter by role or skills...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredJobs.isEmpty
                  ? const Center(child: Text('No active jobs found.'))
                  : Consumer<AuthProvider>(
                      builder: (context, auth, child) {
                        final user = auth.currentUser;
                        final isProfileComplete = user != null &&
                            (user['education'] as List? ?? []).isNotEmpty &&
                            (user['skills'] as List? ?? []).isNotEmpty;

                        return ListView.builder(
                          itemCount: _filteredJobs.length,
                          padding: const EdgeInsets.all(12),
                          itemBuilder: (context, index) {
                            final job = _filteredJobs[index];
                            return Card(
                              child: ListTile(
                                title: Text(job['role'] ?? 'Role',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text("Type: ${job['type'] ?? 'N/A'} | Duration: ${job['duration'] ?? 'N/A'}"),
                                    const SizedBox(height: 4),
                                    Text(
                                        "Package: ${job['package'] ?? 'N/A'} | Skills: ${job['skills'] is List ? (job['skills'] as List).join(', ') : job['skills'] ?? ''}"),
                                    const SizedBox(height: 4),
                                    Text(job['description'] ?? ''),
                                  ],
                                ),
                                isThreeLine: true,
                                trailing: ElevatedButton(
                                  onPressed: isProfileComplete
                                      ? () =>
                                          _applyForJob(context, auth, job['_id'])
                                      : () => _showIncompleteProfileWarning(context),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    minimumSize: const Size(0, 36),
                                  ),
                                  child: const Text('Apply'),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
        ),
      ],
    );
  }

  void _applyForJob(BuildContext context, AuthProvider auth, ObjectId jobId) async {
    try {
      await DatabaseService().applyForJob(auth.currentUser!['_id'], jobId);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Applied successfully!')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showIncompleteProfileWarning(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please add Education and Skills to your profile to apply.'),
        duration: Duration(seconds: 3),
      ),
    );
  }
}

class UserApplicationsScreen extends StatelessWidget {
  const UserApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getApplicationsForUser(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final apps = snapshot.data ?? [];

        if (apps.isEmpty) return const Center(child: Text('You haven\'t applied to any jobs yet.'));

        return ListView.builder(
          itemCount: apps.length,
          padding: const EdgeInsets.all(12),
          itemBuilder: (context, index) {
            final app = apps[index];
            final job = app['job'] ?? {};
            final company = app['company'] ?? {};
            final status = app['status'] ?? 'unknown';
            
            Color statusColor = Colors.grey;
            if (status == 'accepted') statusColor = Colors.green;
            if (status == 'rejected') statusColor = Colors.red;
            if (status == 'applied') statusColor = Colors.blue;

            return Card(
              child: ListTile(
                title: Text(job['role'] ?? 'Unknown Role'),
                subtitle: Text("${company['name'] ?? 'Company'} • Applied: ${DateFormat.yMMMd().format(app['appliedAt'] ?? DateTime.now())}"),
                trailing: Chip(
                  label: Text(status.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  backgroundColor: statusColor.withOpacity(0.2),
                  labelStyle: TextStyle(color: statusColor),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class CompanyJobsScreen extends StatefulWidget {
  const CompanyJobsScreen({super.key});

  @override
  State<CompanyJobsScreen> createState() => _CompanyJobsScreenState();
}

class _CompanyJobsScreenState extends State<CompanyJobsScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getCompanyJobs(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final jobs = snapshot.data ?? [];

        if (jobs.isEmpty) return const Center(child: Text('No jobs posted yet.'));

        return ListView.builder(
          itemCount: jobs.length,
          padding: const EdgeInsets.all(12),
          itemBuilder: (context, index) {
            final job = jobs[index];
            final isActive = job['status'] == 'active';

            return Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(job['role'] ?? 'Role'),
                    subtitle: Text("Posted: ${DateFormat.yMMMd().format(job['postedAt'] ?? DateTime.now())}\nApplicants: Tap to view"),
                    trailing: Switch(
                      value: isActive,
                      onChanged: (val) async {
                        await DatabaseService().updateJobStatus(job['_id'], val ? 'active' : 'inactive');
                        setState(() {});
                      },
                    ),
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => JobApplicantsScreen(jobId: job['_id'], jobTitle: job['role'])));
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class PostJobScreen extends StatefulWidget {
  const PostJobScreen({super.key});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _formData = {};
  
  String _selectedType = 'Job';
  String? _selectedDuration = 'All time';
  List<String> _skills = [];
  List<String> _perks = [];

  List<String> get _durationOptions {
    if (_selectedType == 'Job' || _selectedType == 'Full Time') {
      return ['All time', '1 month', '2 months', '3 months', '6 months'];
    }
    return ['1 month', '2 months', '3 months', '6 months'];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post New Job')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildField('role', 'Job Role'),
              _buildField('description', 'Description', maxLines: 3),
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: DropdownButtonFormField<String>(
                  value: _selectedType,
                  decoration: const InputDecoration(labelText: 'Job Type'),
                  items: ['Job', 'Internship', 'Full Time', 'Part Time'].map((type) {
                    return DropdownMenuItem(value: type, child: Text(type));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedType = val;
                        if (!_durationOptions.contains(_selectedDuration)) {
                          _selectedDuration = _durationOptions.first;
                        }
                      });
                    }
                  },
                  onSaved: (val) => _formData['type'] = val,
                ),
              ),
              StringListEditor(title: 'Skills', items: _skills),
              StringListEditor(title: 'Perks', items: _perks),
              _buildField('package', 'Package (e.g. 10 LPA)'),
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: DropdownButtonFormField<String>(
                  value: _selectedDuration,
                  decoration: const InputDecoration(labelText: 'Duration'),
                  items: _durationOptions.map((d) {
                    return DropdownMenuItem(value: d, child: Text(d));
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedDuration = val),
                  onSaved: (val) => _formData['duration'] = val,
                ),
              ),
              _buildField('working_days', 'Working Days (per week)'),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      if (_skills.isEmpty) {
                         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please add at least one skill.')));
                         return;
                      }
                      _formKey.currentState!.save();
                      _formData['skills'] = _skills;
                      _formData['perks'] = _perks;
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      await DatabaseService().postJob(auth.currentUser!['_id'], _formData);
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: const Text('Post Job'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(String key, String label, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        decoration: InputDecoration(labelText: label),
        maxLines: maxLines,
        validator: (v) => v!.isEmpty ? 'Required' : null,
        onSaved: (v) => _formData[key] = v,
      ),
    );
  }
}

class JobApplicantsScreen extends StatefulWidget {
  final ObjectId jobId;
  final String? jobTitle;
  const JobApplicantsScreen({super.key, required this.jobId, this.jobTitle});

  @override
  State<JobApplicantsScreen> createState() => _JobApplicantsScreenState();
}

class _JobApplicantsScreenState extends State<JobApplicantsScreen> {
  List<Map<String, dynamic>> _allApplicants = [];
  List<Map<String, dynamic>> _filteredApplicants = [];
  String _selectedStatus = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchApplicants();
  }

  Future<void> _fetchApplicants() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final applicants = await DatabaseService().getJobApplicants(widget.jobId);
      if (mounted) {
        setState(() {
          _allApplicants = applicants;
          _filterApplicants(); // Apply initial/current filter
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load applicants: $e')));
      }
    }
  }

  void _filterApplicants([String? status]) {
    if (status != null) {
      _selectedStatus = status;
    }

    setState(() {
      if (_selectedStatus == 'all') {
        _filteredApplicants = _allApplicants;
      } else {
        _filteredApplicants = _allApplicants.where((app) {
          return app['status'] == _selectedStatus;
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Applicants for ${widget.jobTitle}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
            child: Wrap(
              spacing: 8.0,
              children: ['all', 'applied', 'accepted', 'rejected'].map((status) {
                return ChoiceChip(
                  label: Text(status.toUpperCase()),
                  selected: _selectedStatus == status,
                  onSelected: (selected) {
                    if (selected) _filterApplicants(status);
                  },
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredApplicants.isEmpty
                    ? const Center(child: Text('No applicants match the filter.'))
                    : ListView.builder(
                        itemCount: _filteredApplicants.length,
                        itemBuilder: (context, index) {
                          final app = _filteredApplicants[index];
                          final user = app['user'];
                          final status = app['status'];

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: ExpansionTile(
                              title: Text(user['name'] ?? 'Unknown User'),
                              subtitle: Text("Status: ${status.toUpperCase()}"),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text("Phone: ${user['phone'] ?? 'N/A'}"),
                                      _buildApplicantDetailSection(context, 'Education', user['education'] as List?),
                                      _buildApplicantDetailSection(context, 'Skills', user['skills'] as List?),
                                      _buildApplicantDetailSection(context, 'Experience', user['experience'] as List?),
                                      _buildApplicantDetailSection(context, 'Projects', user['projects'] as List?),
                                      _buildApplicantDetailSection(context, 'Certifications', user['certifications'] as List?),
                                      _buildApplicantDetailSection(context, 'Volunteer', user['volunteer'] as List?),
                                      _buildApplicantDetailSection(context, 'Languages', user['languages'] as List?),
                                      _buildApplicantDetailSection(context, 'Patents', user['patents'] as List?),
                                      _buildApplicantDetailSection(context, 'Research Papers', user['research_papers'] as List?),
                                      const SizedBox(height: 16),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton(
                                            onPressed: () => _updateStatus(app['_id'], 'rejected'),
                                            child: const Text('Reject', style: TextStyle(color: Colors.red)),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton(
                                            onPressed: () => _updateStatus(app['_id'], 'accepted'),
                                            child: const Text('Accept'),
                                          ),
                                        ],
                                      )
                                    ],
                                  ),
                                )
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplicantDetailSection(
      BuildContext context, String title, List<dynamic>? items) {
    if (items == null || items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          ...items.map((item) {
            if (title == 'Education') {
              return ListTile(
                dense: true,
                title: Text(item['institution'] ?? 'N/A'),
                subtitle: Text(
                    "${item['degree']} (${item['start']} - ${item['end']})"),
              );
            }
            if (title == 'Experience') {
              return ListTile(
                dense: true,
                title: Text(item['role'] ?? 'N/A'),
                subtitle: Text(item['company_name'] ?? 'N/A'),
              );
            }
            if (title == 'Certifications') {
              return ListTile(
                dense: true,
                title: Text(item['name'] ?? 'N/A'),
                subtitle: Text(item['link'] ?? 'N/A'),
              );
            }
            if (title == 'Volunteer') {
              return ListTile(
                dense: true,
                title: Text(item['role'] ?? 'N/A'),
                subtitle: Text(item['organization'] ?? 'N/A'),
              );
            }
            if (title == 'Languages') {
              return ListTile(
                dense: true,
                title: Text(item['name'] ?? 'N/A'),
                subtitle: Text(item['proficiency'] ?? 'N/A'),
              );
            }
            if (title == 'Patents' || title == 'Research Papers') {
              return ListTile(
                dense: true,
                title: Text(item['title'] ?? 'N/A'),
                subtitle: Text(item['link'] ?? 'N/A'),
              );
            }
            // For Skills, Projects, etc.
            return ListTile(dense: true, title: Text(item['name'] ?? 'N/A'));
          }),
        ],
      ),
    );
  }

  Future<void> _updateStatus(ObjectId appId, String status) async {
    await DatabaseService().updateApplicationStatus(appId, status);
    setState(() {}); // Refresh list
  }
}

class CompanyProfileScreen extends StatelessWidget {
  const CompanyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  child: Icon(Icons.business, size: 50, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 24),
                Text(user?['name'] ?? 'Company Name', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(user?['email'] ?? 'No Email Provided', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey.shade600)),
                Text(
                  (user != null && user['phone'] is String && (user['phone'] as String).isNotEmpty)
                      ? user['phone']
                      : 'No Phone Provided',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit Profile'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => authProvider.logout(),
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text('Logout'),
                      style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser!;
    _nameController = TextEditingController(text: user['name']);
    _emailController = TextEditingController(text: user['email'] ?? '');
    _phoneController = TextEditingController(text: user['phone'] ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _save() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final typeStr = auth.userType == UserType.user ? 'user' : 'company';
        await DatabaseService().updateAccountDetails(
          auth.currentUser!['_id'],
          typeStr,
          _nameController.text,
          _emailController.text,
          _phoneController.text,
          _passwordController.text,
        );
        await auth.reloadUser();
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully')));
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.badge)),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: Icon(Icons.email)),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone)),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'New Password (leave blank to keep current)',
                  prefixIcon: Icon(Icons.lock_reset),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 32),
              _isLoading ? const CircularProgressIndicator() : SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _save,
                  child: const Text('Save Changes'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

class UserEventDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> event;
  const UserEventDetailsScreen({super.key, required this.event});

  @override
  State<UserEventDetailsScreen> createState() => _UserEventDetailsScreenState();
}

class _UserEventDetailsScreenState extends State<UserEventDetailsScreen> {
  bool _isRegistering = false;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final userId = auth.currentUser!['_id'];
    final attendees = widget.event['attendees'] as List? ?? [];
    final isRegistered = attendees.contains(userId);
    final eventDate = widget.event['datetime'] ?? DateTime.now();
    final isPast = eventDate.isBefore(DateTime.now());
    
    final capacity = widget.event['capacity'] as int?;
    final isFull = capacity != null && attendees.length >= capacity;

    return Scaffold(
      appBar: AppBar(title: const Text('Event Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.event['name'] ?? 'Event Name', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.calendar_today, color: Colors.grey.shade600, size: 20),
                const SizedBox(width: 8),
                Text(DateFormat.yMMMMd().add_jm().format(eventDate), style: const TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.location_on, color: Colors.grey.shade600, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.event['venue'] ?? 'Online', style: const TextStyle(fontSize: 16))),
              ],
            ),
            const SizedBox(height: 32),
            Text('About this Event', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(widget.event['description'] ?? 'No description provided.', style: const TextStyle(fontSize: 16, height: 1.5)),
            const SizedBox(height: 24),
            if ((widget.event['benefits'] as List? ?? []).isNotEmpty) ...[
              Text('Benefits / Highlights', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: (widget.event['benefits'] as List).map<Widget>((b) => Chip(
                  label: Text(b.toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                  backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                )).toList(),
              ),
              const SizedBox(height: 32),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: ElevatedButton(
            onPressed: (isRegistered || isPast || isFull || _isRegistering) ? null : () async {
              setState(() => _isRegistering = true);
              try {
                await DatabaseService().registerForEvent(userId, widget.event['_id']);
                widget.event['attendees'].add(userId); // Local UI update
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registered successfully!')));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              } finally {
                if (mounted) setState(() => _isRegistering = false);
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: isRegistered ? Colors.green : Theme.of(context).colorScheme.primary,
            ),
            child: _isRegistering 
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(isRegistered ? 'Already Registered' : isPast ? 'Event Ended' : isFull ? 'Registration Closed (Full)' : 'Register Now'),
          ),
        ),
      ),
    );
  }
}
