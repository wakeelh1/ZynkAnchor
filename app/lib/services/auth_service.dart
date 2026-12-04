import 'package:material_ui/material_ui.dart';
import '../models/user.dart';
import 'api_service.dart';

class AuthService extends ChangeNotifier {
  User? _user;
  bool _isLoading = false;
  bool _isDarkMode = false;
  bool _ready = false;

  User? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isLoading => _isLoading;
  /// False until the saved login check has finished (used by the splash screen).
  bool get isReady => _ready;
  bool get isDarkMode => _isDarkMode;

  AuthService({bool autoLogin = true}) {
    if (autoLogin) {
      _tryAutoLogin();
    } else {
      _ready = true;
    }
  }

  Future<void> _tryAutoLogin() async {
    // Keep the splash visible for at least 1.5 seconds so it does not flash.
    final minShow = Future.delayed(const Duration(milliseconds: 1500));
    try {
      final token = await ApiService.getToken();
      if (token != null) {
        final data = await ApiService.get('/api/auth/profile')
            .timeout(const Duration(seconds: 60));
        final userJson = data['user'] is Map<String, dynamic>
            ? data['user'] as Map<String, dynamic>
            : data;
        _user = User.fromJson(userJson);
        _isDarkMode = _user?.theme == 'dark';
        notifyListeners();
      }
    } on ApiException catch (e) {
      // Only forget the saved login when the server rejects it.
      if (e.statusCode == 401 || e.statusCode == 422) {
        await ApiService.clearToken();
      }
    } catch (_) {
      // Network problem or timeout: keep the token, show the login screen.
    }
    await minShow;
    _ready = true;
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final data = await ApiService.post('/api/auth/login', {
        'email': email,
        'password': password,
      }, auth: false);
      await ApiService.setToken(data['token']);
      _user = User.fromJson(data['user']);
      _isDarkMode = _user?.theme == 'dark';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> register(
      String name, String email, String password, String role) async {
    _isLoading = true;
    notifyListeners();
    try {
      final data = await ApiService.post('/api/auth/register', {
        'name': name,
        'email': email,
        'password': password,
        'role': role,
      }, auth: false);
      await ApiService.setToken(data['token']);
      _user = User.fromJson(data['user']);
      _isDarkMode = _user?.theme == 'dark';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await ApiService.clearToken();
    _user = null;
    notifyListeners();
  }

  Future<void> updateProfile(Map<String, dynamic> updates) async {
    final data = await ApiService.put('/api/auth/profile', updates);
    final userJson = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : data;
    _user = User.fromJson(userJson);
    _isDarkMode = _user?.theme == 'dark';
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    try {
      await updateProfile({'theme': _isDarkMode ? 'dark' : 'light'});
    } catch (_) {
      // Keep local theme toggle even if backend sync fails
    }
  }
}
