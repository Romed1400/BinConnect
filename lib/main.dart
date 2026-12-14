import 'dart:async';
import 'dart:convert';
import 'dart:math';

// ignore_for_file: deprecated_member_use
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String _bleServiceUuid = '0000ffe0-0000-1000-8000-00805f9b34fb';
const String _bleStatusUuid = '0000ffe1-0000-1000-8000-00805f9b34fb';
const String _bleLidUuid = '0000ffe2-0000-1000-8000-00805f9b34fb';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartBinApp());
}

class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({
    super.key,
    required this.languageCode,
    required super.child,
  });

  final String languageCode;

  static AppLanguageScope of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppLanguageScope>()!;
  }

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) {
    return languageCode != oldWidget.languageCode;
  }
}

String tr(BuildContext context, String french, String english) {
  return AppLanguageScope.of(context).languageCode == 'en' ? english : french;
}

class SmartBinApp extends StatefulWidget {
  const SmartBinApp({super.key});

  @override
  State<SmartBinApp> createState() => _SmartBinAppState();
}

class _SmartBinAppState extends State<SmartBinApp> {
  ThemeMode _themeMode = ThemeMode.system;
  Locale _locale = const Locale('fr');

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString('themeMode') ?? 'system';
    final language = preferences.getString('language') ?? 'fr';
    if (!mounted) return;
    setState(() {
      _themeMode = saved == 'dark'
          ? ThemeMode.dark
          : saved == 'light'
          ? ThemeMode.light
          : ThemeMode.system;
      _locale = Locale(language);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BinConnect',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      locale: _locale,
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF144776),
          brightness: Brightness.light,
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          titleMedium: TextStyle(fontWeight: FontWeight.w700),
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101820),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF144776),
          brightness: Brightness.dark,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF182630),
          elevation: 0,
          margin: EdgeInsets.zero,
        ),
      ),
      home: AppLanguageScope(
        languageCode: _locale.languageCode,
        child: DashboardPage(
          onThemeChanged: (mode) => setState(() => _themeMode = mode),
          onLanguageChanged: (language) =>
              setState(() => _locale = Locale(language)),
        ),
      ),
    );
  }
}

class BinAlert {
  const BinAlert({
    required this.title,
    required this.message,
    required this.createdAt,
  });

  final String title;
  final String message;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'title': title,
    'message': message,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BinAlert.fromJson(Map<String, dynamic> json) => BinAlert(
    title: json['title']?.toString() ?? 'Alerte',
    message: json['message']?.toString() ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
        DateTime.now(),
  );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.onThemeChanged,
    required this.onLanguageChanged,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<String> onLanguageChanged;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Timer? _pollTimer;
  Timer? _demoTimer;
  StreamSubscription<List<ScanResult>>? _bleScanSubscription;
  BluetoothDevice? _bleDevice;
  BluetoothCharacteristic? _bleLidCharacteristic;
  final List<ScanResult> _bleResults = [];
  String _esp32Address = '';
  bool _isDemo = true;
  bool _isConnected = false;
  bool _lidOpen = false;
  bool _lidBusy = false;
  int _fillLevel = 68;
  double _liters = 40.8;
  double _capacityLiters = 60;
  int _battery = 82;
  String _lastUpdate = 'À l\'instant';
  bool _fullAlertShown = false;
  final List<int> _history = [42, 48, 51, 55, 57, 62, 68];
  int _selectedPage = 0;
  int _lidOpenCount = 0;
  Duration _timeTo80 = Duration.zero;
  DateTime? _fillStartTime;
  bool _alert80Shown = false;
  bool _notificationsEnabled = true;
  final List<DateTime> _lidOpenEvents = [];
  final List<BinAlert> _alertEvents = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _startDemo();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _demoTimer?.cancel();
    _bleScanSubscription?.cancel();
    _bleDevice?.disconnect();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final preferences = await SharedPreferences.getInstance();
    final lidEvents = preferences.getStringList('lidOpenEvents') ?? [];
    final alertEvents = preferences.getStringList('alertEvents') ?? [];
    final timeSeconds = preferences.getInt('timeTo80Seconds') ?? 0;
    final fillStartIso = preferences.getString('fillStartTime');

    if (!mounted) return;
    setState(() {
      _lidOpenCount = preferences.getInt('lidOpenCount') ?? lidEvents.length;
      _lidOpenEvents
        ..clear()
        ..addAll(
          lidEvents.map(DateTime.tryParse).whereType<DateTime>().toList(),
        );
      _alertEvents
        ..clear()
        ..addAll(
          alertEvents.map((value) {
            try {
              return BinAlert.fromJson(
                jsonDecode(value) as Map<String, dynamic>,
              );
            } catch (_) {
              return null;
            }
          }).whereType<BinAlert>(),
        );
      _timeTo80 = Duration(seconds: timeSeconds);
      _fillStartTime = fillStartIso == null
          ? null
          : DateTime.tryParse(fillStartIso);
      _notificationsEnabled =
          preferences.getBool('notificationsEnabled') ?? true;
    });
  }

  Future<void> _saveHistory() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('lidOpenCount', _lidOpenCount);
    await preferences.setStringList(
      'lidOpenEvents',
      _lidOpenEvents.map((date) => date.toIso8601String()).take(100).toList(),
    );
    await preferences.setStringList(
      'alertEvents',
      _alertEvents
          .take(100)
          .map((alert) => jsonEncode(alert.toJson()))
          .toList(),
    );
    await preferences.setInt('timeTo80Seconds', _timeTo80.inSeconds);
    await preferences.setString(
      'fillStartTime',
      (_fillStartTime ?? DateTime.now()).toIso8601String(),
    );
  }

  void _updateFillHistory(int fillLevel) {
    final now = DateTime.now();
    if (fillLevel <= 5) {
      _fillStartTime = now;
      _timeTo80 = Duration.zero;
    } else if (_fillStartTime == null && fillLevel > 5) {
      _fillStartTime = now;
    }
    if (fillLevel >= 80 && _timeTo80 == Duration.zero) {
      _timeTo80 = now.difference(_fillStartTime ?? now);
      if (_timeTo80.isNegative) _timeTo80 = Duration.zero;
    }
  }

  void _recordAlert(String title, String message) {
    setState(() {
      _alertEvents.insert(
        0,
        BinAlert(title: title, message: message, createdAt: DateTime.now()),
      );
      if (_alertEvents.length > 100) _alertEvents.removeLast();
    });
    _saveHistory();
  }

  void _startDemo() {
    _demoTimer?.cancel();
    _demoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_isDemo) return;
      setState(() {
        _fillLevel = (_fillLevel + (Random().nextBool() ? 1 : -1)).clamp(
          35,
          92,
        );
        _liters = (_fillLevel / 100 * _capacityLiters);
        _battery = (_battery - (Random().nextInt(2))).clamp(20, 100);
        final nextLidOpen = Random().nextInt(6) == 0;
        if (nextLidOpen && !_lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = nextLidOpen;
        _lastUpdate = _formatUpdateTime();
        _history.removeAt(0);
        _history.add(_fillLevel);
        _updateFillHistory(_fillLevel);
      });
      _saveHistory();
      _checkFullAlert();
    });
  }

  Future<void> _connectToEsp32([BuildContext? sheetContext]) async {
    final address = _esp32Address.trim();
    if (address.isEmpty) return;

    final baseUrl = address.startsWith('http') ? address : 'http://$address';
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Adresse invalide. Entrez l’adresse IP de votre ESP32',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    setState(() => _isConnected = false);

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/status'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw Exception('Code ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      setState(() {
        _fillLevel = _readInt(data, [
          'fill',
          'fillLevel',
          'percentage',
        ], 0).clamp(0, 100);
        _capacityLiters = _readDouble(data, [
          'capacityLiters',
          'capacity',
          'litersTotal',
        ], _capacityLiters);
        _liters = _readDouble(data, [
          'liters',
          'volumeLiters',
          'volume',
        ], _fillLevel / 100 * _capacityLiters);
        final lidOpen =
            data['lidOpen'] == true ||
            data['lid'] == 'open' ||
            data['lid'] == true;
        if (!_lidOpen && lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = lidOpen;
        _battery = _readInt(data, ['battery'], 100).clamp(0, 100);
        _esp32Address = baseUrl;
        _isDemo = false;
        _isConnected = true;
        _lastUpdate = _formatUpdateTime();
        _history.removeAt(0);
        _history.add(_fillLevel);
        _updateFillHistory(_fillLevel);
      });
      _saveHistory();

      _demoTimer?.cancel();
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _fetchStatus(),
      );
      _checkFullAlert();
      if (mounted) {
        if (sheetContext != null && sheetContext.mounted) {
          Navigator.pop(sheetContext);
        }
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de joindre l’ESP32 : $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _fetchStatus() async {
    if (_esp32Address.isEmpty) return;
    try {
      final response = await http
          .get(Uri.parse('$_esp32Address/status'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      setState(() {
        _fillLevel = _readInt(data, [
          'fill',
          'fillLevel',
          'percentage',
        ], 0).clamp(0, 100);
        _capacityLiters = _readDouble(data, [
          'capacityLiters',
          'capacity',
          'litersTotal',
        ], _capacityLiters);
        _liters = _readDouble(data, [
          'liters',
          'volumeLiters',
          'volume',
        ], _fillLevel / 100 * _capacityLiters);
        final lidOpen =
            data['lidOpen'] == true ||
            data['lid'] == 'open' ||
            data['lid'] == true;
        if (!_lidOpen && lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = lidOpen;
        _battery = _readInt(data, ['battery'], _battery).clamp(0, 100);
        _isConnected = true;
        _lastUpdate = _formatUpdateTime();
        _history.removeAt(0);
        _history.add(_fillLevel);
        _updateFillHistory(_fillLevel);
      });
      _saveHistory();
      _checkFullAlert();
    } catch (_) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          _lastUpdate = 'Connexion perdue';
        });
      }
    }
  }

  int _readInt(Map<String, dynamic> data, List<String> keys, int fallback) {
    for (final key in keys) {
      final value = data[key];
      if (value is num) return value.round();
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
        final parsedDouble = double.tryParse(value);
        if (parsedDouble != null) return parsedDouble.round();
      }
    }
    return fallback;
  }

  String _formatUpdateTime() {
    final now = DateTime.now();
    final hours = now.hour.toString().padLeft(2, '0');
    final minutes = now.minute.toString().padLeft(2, '0');
    final seconds = now.second.toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  double _readDouble(
    Map<String, dynamic> data,
    List<String> keys,
    double fallback,
  ) {
    for (final key in keys) {
      final value = data[key];
      if (value is num) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value);
        if (parsed != null) return parsed;
      }
    }
    return fallback;
  }

  Future<void> _showFullNotification() async {
    return;
  }

  Future<void> _setLid(bool open) async {
    if (_lidBusy) return;
    if (_bleDevice != null && _bleLidCharacteristic != null) {
      setState(() => _lidBusy = true);
      try {
        await _bleLidCharacteristic!.write(
          utf8.encode(open ? 'OPEN' : 'CLOSE'),
          withoutResponse: false,
        );
        if (mounted) {
          setState(() {
            if (open && !_lidOpen) {
              _lidOpenCount++;
              _lidOpenEvents.insert(0, DateTime.now());
            }
            _lidOpen = open;
          });
          _saveHistory();
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Impossible de commander le couvercle par Bluetooth : $error',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _lidBusy = false);
      }
      return;
    }
    if (_esp32Address.isEmpty || !_isConnected) {
      setState(() {
        if (open && !_lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = open;
      });
      _saveHistory();
      return;
    }

    setState(() => _lidBusy = true);
    try {
      final response = await http
          .post(Uri.parse('$_esp32Address/lid/${open ? 'open' : 'close'}'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        throw Exception('Code ${response.statusCode}');
      }
      setState(() {
        if (open && !_lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = open;
      });
      _saveHistory();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de commander le couvercle : $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _lidBusy = false);
    }
  }

  void _checkFullAlert() {
    final notificationsEnabled = _notificationsEnabled;

    if (!notificationsEnabled) {
      if (_fillLevel < 75) _alert80Shown = false;
      if (_fillLevel < 85) _fullAlertShown = false;
      return;
    }

    if (_fillLevel >= 80 && !_alert80Shown) {
      _alert80Shown = true;
      _updateFillHistory(_fillLevel);
      _recordAlert(
        'Poubelle à 80 %',
        'La poubelle a atteint 80 % de remplissage.',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF8A651E),
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: const Row(
              children: [
                Icon(Icons.notifications_active_rounded, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Poubelle remplie à 80 %',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } else if (_fillLevel < 75) {
      _alert80Shown = false;
    }

    if (_fillLevel >= 90 && !_fullAlertShown) {
      _fullAlertShown = true;
      _recordAlert(
        'Poubelle presque pleine',
        'Le seuil critique de 90 % est atteint.',
      );
      if (mounted) {
        _showFullNotification();
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFC84B31),
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: const Row(
              children: [
                Icon(Icons.priority_high_rounded, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Poubelle presque pleine — collecte recommandée',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } else if (_fillLevel < 85) {
      _fullAlertShown = false;
    }
  }

  Future<void> _startBleScan() async {
    try {
      if (await FlutterBluePlus.isSupported == false) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bluetooth non disponible sur cet appareil'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Activez le Bluetooth dans les paramètres'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      await FlutterBluePlus.stopScan();
      await _bleScanSubscription?.cancel();
      setState(() => _bleResults.clear());
      _bleScanSubscription = FlutterBluePlus.scanResults.listen((results) {
        if (!mounted) return;
        setState(() {
          _bleResults
            ..clear()
            ..addAll(
              results.where((result) {
                final name = result.advertisementData.advName;
                return name.isEmpty ||
                    name.toLowerCase().contains('binconnect') ||
                    name.toLowerCase().contains('poubelle') ||
                    name.toLowerCase().contains('esp32');
              }),
            );
        });
      });
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 10),
        withNames: const ['BinConnect', 'ESP32', 'Poubelle'],
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recherche Bluetooth impossible : $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _connectBle(
    ScanResult result, [
    BuildContext? sheetContext,
  ]) async {
    try {
      await FlutterBluePlus.stopScan();
      await result.device.connect(timeout: const Duration(seconds: 15));
      final services = await result.device.discoverServices();
      BluetoothCharacteristic? statusCharacteristic;
      BluetoothCharacteristic? lidCharacteristic;

      for (final service in services) {
        if (service.uuid.str.toLowerCase() != _bleServiceUuid) continue;
        for (final characteristic in service.characteristics) {
          final uuid = characteristic.uuid.str.toLowerCase();
          if (uuid == _bleStatusUuid) statusCharacteristic = characteristic;
          if (uuid == _bleLidUuid) lidCharacteristic = characteristic;
        }
      }

      if (statusCharacteristic == null) {
        throw Exception(
          'Caractéristique BLE de données introuvable ($_bleStatusUuid)',
        );
      }

      await statusCharacteristic.setNotifyValue(true);
      statusCharacteristic.onValueReceived.listen((value) {
        if (value.isNotEmpty) {
          _applyBleStatus(utf8.decode(value, allowMalformed: true));
        }
      });

      final initialValue = await statusCharacteristic.read();
      if (initialValue.isNotEmpty) {
        _applyBleStatus(utf8.decode(initialValue, allowMalformed: true));
      }

      if (!mounted) return;
      setState(() {
        _bleDevice = result.device;
        _bleLidCharacteristic = lidCharacteristic;
        _isDemo = false;
        _isConnected = true;
        _esp32Address =
            'Bluetooth : ${result.advertisementData.advName.isEmpty ? result.device.remoteId.str : result.advertisementData.advName}';
      });
      _demoTimer?.cancel();
      _pollTimer?.cancel();

      if (sheetContext != null && sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Connexion Bluetooth impossible : $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _applyBleStatus(String text) {
    try {
      final data = jsonDecode(text);
      if (data is! Map<String, dynamic>) return;
      if (!mounted) return;
      setState(() {
        _fillLevel = _readInt(data, [
          'fill',
          'fillLevel',
          'percentage',
        ], 0).clamp(0, 100);
        _capacityLiters = _readDouble(data, [
          'capacityLiters',
          'capacity',
          'litersTotal',
        ], _capacityLiters);
        _liters = _readDouble(data, [
          'liters',
          'volumeLiters',
          'volume',
        ], _fillLevel / 100 * _capacityLiters);
        final lidOpen =
            data['lidOpen'] == true ||
            data['lid'] == 'open' ||
            data['lid'] == true;
        if (!_lidOpen && lidOpen) {
          _lidOpenCount++;
          _lidOpenEvents.insert(0, DateTime.now());
        }
        _lidOpen = lidOpen;
        _battery = _readInt(data, ['battery'], _battery).clamp(0, 100);
        _isConnected = true;
        _lastUpdate = _formatUpdateTime();
        _history.removeAt(0);
        _history.add(_fillLevel);
        _updateFillHistory(_fillLevel);
      });
      _saveHistory();
      _checkFullAlert();
    } catch (_) {
      if (mounted) {
        setState(() => _isConnected = false);
      }
    }
  }

  void _openConnectionSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 18,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDE3DF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Connecter une poubelle',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Saisissez l’adresse locale de l’ESP32 ou du pont Python Windows.',
                style: TextStyle(color: Color(0xFF68756F)),
              ),
              const SizedBox(height: 18),
              TextField(
                autofocus: true,
                keyboardType: TextInputType.url,
                onChanged: (value) => _esp32Address = value,
                controller: TextEditingController(text: _esp32Address),
                decoration: InputDecoration(
                  hintText: '<adresse-ip-esp32>',
                  prefixIcon: const Icon(Icons.router_rounded),
                  filled: true,
                  fillColor: const Color(0xFFF5F7F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'OU',
                      style: TextStyle(
                        color: Color(0xFF98A49F),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _startBleScan,
                icon: const Icon(Icons.bluetooth_searching_rounded),
                label: const Text('Rechercher une poubelle Bluetooth'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: const Color(0xFF144776),
                  side: const BorderSide(color: Color(0xFF144776)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_bleResults.isNotEmpty) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _bleResults.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final result = _bleResults[index];
                      final name = result.advertisementData.advName.isEmpty
                          ? 'ESP32 ${result.device.remoteId.str}'
                          : result.advertisementData.advName;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFEAF1F7),
                          foregroundColor: Color(0xFF144776),
                          child: Icon(Icons.delete_outline_rounded),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(result.device.remoteId.str),
                        trailing: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                        ),
                        onTap: () => _connectBle(result, sheetContext),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'L’ESP32 doit exposer une route GET /status avec :\n'
                  '{"fill":68,"liters":40.8,"capacityLiters":60,"lidOpen":false,"battery":82}\n'
                  'Commandes du couvercle : POST /lid/open ou /lid/close',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF4E6259),
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () => _connectToEsp32(sheetContext),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF144776),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Se connecter',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSelectedPage(bool isWide) {
    if (_selectedPage == 1) {
      return _HistoryPage(
        lidOpenCount: _lidOpenCount,
        lidOpenEvents: _lidOpenEvents,
        timeTo80: _timeTo80,
      );
    }
    if (_selectedPage == 2) {
      return _AlertsPage(alertEvents: _alertEvents);
    }
    if (_selectedPage == 3) {
      return _SettingsPage(
        onThemeChanged: widget.onThemeChanged,
        onLanguageChanged: widget.onLanguageChanged,
      );
    }
    return _DashboardContent(
      fillLevel: _fillLevel,
      liters: _liters,
      capacityLiters: _capacityLiters,
      lidOpen: _lidOpen,
      lidBusy: _lidBusy,
      battery: _battery,
      history: _history,
      lastUpdate: _lastUpdate,
      isWide: isWide,
      onConnect: _openConnectionSheet,
      onSetLid: _setLid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      body: Row(
        children: [
          if (isWide)
            _Sidebar(
              onConnect: _openConnectionSheet,
              selectedPage: _selectedPage,
              onSelected: (page) => setState(() => _selectedPage = page),
            ),
          Expanded(
            child: SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    isDemo: _isDemo,
                    isConnected: _isConnected,
                    onConnect: _openConnectionSheet,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isWide ? 32 : 18,
                        10,
                        isWide ? 32 : 18,
                        28,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: _buildSelectedPage(isWide),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : _BottomNav(
              selectedPage: _selectedPage,
              onSelected: (page) => setState(() => _selectedPage = page),
              onConnect: _openConnectionSheet,
            ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.onConnect,
    required this.selectedPage,
    required this.onSelected,
  });

  final VoidCallback onConnect;
  final int selectedPage;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      color: const Color(0xFF12365A),
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(8)),
                child: Image.asset('logo.png', width: 34, height: 34),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'BinConnect',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 40),
          _NavItem(
            icon: Icons.grid_view_rounded,
            label: tr(context, 'Tableau de bord', 'Dashboard'),
            active: selectedPage == 0,
            onTap: () => onSelected(0),
          ),
          _NavItem(
            icon: Icons.history_rounded,
            label: tr(context, 'Historique', 'History'),
            active: selectedPage == 1,
            onTap: () => onSelected(1),
          ),
          _NavItem(
            icon: Icons.notifications_none_rounded,
            label: tr(context, 'Alertes', 'Alerts'),
            active: selectedPage == 2,
            onTap: () => onSelected(2),
          ),
          _NavItem(
            icon: Icons.settings_outlined,
            label: tr(context, 'Paramètres', 'Settings'),
            active: selectedPage == 3,
            onTap: () => onSelected(3),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onConnect,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Ajouter'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF12365A),
              backgroundColor: const Color(0xFF9CB8D1),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1D568A) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: active ? const Color(0xFF9CB8D1) : const Color(0xFF9FB0AA),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? Colors.white : const Color(0xFFBCC8C3),
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.isDemo,
    required this.isConnected,
    required this.onConnect,
  });

  final bool isDemo;
  final bool isConnected;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Row(
        children: [
          if (MediaQuery.sizeOf(context).width < 900)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(7)),
                child: Image(
                  image: AssetImage('logo.png'),
                  width: 30,
                  height: 30,
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'Tableau de bord', 'Dashboard'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  tr(context, 'Poubelle principale', 'Main bin'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7B8882),
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isDemo
                  ? const Color(0xFFFFF4DB)
                  : (isConnected
                        ? const Color(0xFFEAF1F7)
                        : const Color(0xFFFDEAE5)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDemo
                        ? const Color(0xFFC18A24)
                        : (isConnected
                              ? const Color(0xFF144776)
                              : const Color(0xFFC84B31)),
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  isDemo
                      ? tr(context, 'Démonstration', 'Demo')
                      : (isConnected
                            ? tr(context, 'En ligne', 'Online')
                            : tr(context, 'Hors ligne', 'Offline')),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isDemo
                        ? const Color(0xFF8A651E)
                        : (isConnected
                              ? const Color(0xFF144776)
                              : const Color(0xFFC84B31)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: onConnect,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF526159),
            ),
            icon: const Icon(Icons.settings_outlined, size: 20),
          ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.fillLevel,
    required this.liters,
    required this.capacityLiters,
    required this.lidOpen,
    required this.lidBusy,
    required this.battery,
    required this.history,
    required this.lastUpdate,
    required this.isWide,
    required this.onConnect,
    required this.onSetLid,
  });

  final int fillLevel;
  final double liters;
  final double capacityLiters;
  final bool lidOpen;
  final bool lidBusy;
  final int battery;
  final List<int> history;
  final String lastUpdate;
  final bool isWide;
  final VoidCallback onConnect;
  final ValueChanged<bool> onSetLid;

  @override
  Widget build(BuildContext context) {
    final statusColor = fillLevel >= 90
        ? const Color(0xFFC84B31)
        : const Color(0xFF144776);
    final statusText = fillLevel >= 90
        ? 'Collecte recommandée'
        : 'Collecte non requise';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            SizedBox(
              width: isWide ? 410 : double.infinity,
              child: _FillCard(
                fillLevel: fillLevel,
                liters: liters,
                capacityLiters: capacityLiters,
              ),
            ),
            SizedBox(
              width: isWide ? 330 : double.infinity,
              child: _StatusCard(
                title: 'Couvercle',
                value: lidOpen ? 'Ouvert' : 'Fermé',
                subtitle: lidOpen ? 'Attention à la fermeture' : 'Bien fermé',
                icon: lidOpen
                    ? Icons.lock_open_rounded
                    : Icons.lock_outline_rounded,
                color: lidOpen
                    ? const Color(0xFFB77A16)
                    : const Color(0xFF144776),
                background: lidOpen
                    ? const Color(0xFFFFF5DF)
                    : const Color(0xFFEAF1F7),
                lidOpen: lidOpen,
                lidBusy: lidBusy,
                onSetLid: onSetLid,
              ),
            ),
            if (isWide)
              SizedBox(
                width: 330,
                child: _StatusCard(
                  title: 'Batterie ESP32',
                  value: '$battery%',
                  subtitle: battery > 25
                      ? 'Autonomie normale'
                      : 'Recharge recommandée',
                  icon: Icons.bolt_rounded,
                  color: battery > 25
                      ? const Color(0xFF144776)
                      : const Color(0xFFC84B31),
                  background: battery > 25
                      ? const Color(0xFFEAF1F7)
                      : const Color(0xFFFDEAE5),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 760) {
              return Column(
                children: [
                  _HistoryCard(history: history),
                  const SizedBox(height: 14),
                  _InfoCard(
                    fillLevel: fillLevel,
                    liters: liters,
                    capacityLiters: capacityLiters,
                    lidOpen: lidOpen,
                    battery: battery,
                    lastUpdate: lastUpdate,
                    statusColor: statusColor,
                    statusText: statusText,
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: _HistoryCard(history: history)),
                const SizedBox(width: 14),
                Expanded(
                  child: _InfoCard(
                    fillLevel: fillLevel,
                    liters: liters,
                    capacityLiters: capacityLiters,
                    lidOpen: lidOpen,
                    battery: battery,
                    lastUpdate: lastUpdate,
                    statusColor: statusColor,
                    statusText: statusText,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FillCard extends StatelessWidget {
  const _FillCard({
    required this.fillLevel,
    required this.liters,
    required this.capacityLiters,
  });

  final int fillLevel;
  final double liters;
  final double capacityLiters;

  @override
  Widget build(BuildContext context) {
    final color = fillLevel >= 90
        ? const Color(0xFFC84B31)
        : const Color(0xFF144776);
    return Container(
      height: 250,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Niveau de remplissage',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF68756F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$fillLevel%',
                      style: const TextStyle(
                        fontSize: 52,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${liters.toStringAsFixed(1)} L / ${capacityLiters.toStringAsFixed(0)} L',
                      style: const TextStyle(
                        color: Color(0xFF68756F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: fillLevel >= 90
                            ? const Color(0xFFFDEAE5)
                            : const Color(0xFFEAF1F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        fillLevel >= 90 ? 'Seuil critique' : 'Niveau stable',
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: 104,
            height: 202,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F4F2),
              borderRadius: BorderRadius.circular(52),
              border: Border.all(color: const Color(0xFFDDE5E1), width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: 202 * fillLevel / 100,
                    width: 104,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [color.withValues(alpha: 0.72), color],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Icon(
                    Icons.recycling_rounded,
                    size: 24,
                    color: fillLevel > 55
                        ? Colors.white
                        : const Color(0xFF99A69F),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.background,
    this.lidOpen,
    this.lidBusy,
    this.onSetLid,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color background;
  final bool? lidOpen;
  final bool? lidBusy;
  final ValueChanged<bool>? onSetLid;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 250,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF68756F),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (lidOpen != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: lidBusy == true
                      ? null
                      : () => onSetLid?.call(!(lidOpen ?? false)),
                  icon: lidBusy == true
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          lidOpen == true
                              ? Icons.lock_outline_rounded
                              : Icons.lock_open_rounded,
                          size: 18,
                        ),
                  label: Text(
                    lidBusy == true
                        ? 'Commande...'
                        : (lidOpen == true ? 'Fermer' : 'Ouvrir'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color.withValues(alpha: 0.35)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.history});

  final List<int> history;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Remplissage sur 24 h',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                'Tendance',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF144776),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: CustomPaint(
              painter: _ChartPainter(history),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '00:00',
                  style: TextStyle(fontSize: 10, color: Color(0xFF98A49F)),
                ),
              ),
              Expanded(
                child: Text(
                  '06:00',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: Color(0xFF98A49F)),
                ),
              ),
              Expanded(
                child: Text(
                  '12:00',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: Color(0xFF98A49F)),
                ),
              ),
              Expanded(
                child: Text(
                  '18:00',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: Color(0xFF98A49F)),
                ),
              ),
              Expanded(
                child: Text(
                  '24:00',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10, color: Color(0xFF98A49F)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.values);

  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFEFF3F1)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - (values[i] / 100 * size.height);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final controlX = (previous.dx + current.dx) / 2;
      linePath.cubicTo(
        controlX,
        previous.dy,
        controlX,
        current.dy,
        current.dx,
        current.dy,
      );
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF144776).withValues(alpha: 0.18),
            const Color(0xFF144776).withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = const Color(0xFF144776)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      points.last,
      5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      points.last,
      5,
      Paint()
        ..color = const Color(0xFF144776)
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) =>
      oldDelegate.values != values;
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.fillLevel,
    required this.liters,
    required this.capacityLiters,
    required this.lidOpen,
    required this.battery,
    required this.lastUpdate,
    required this.statusColor,
    required this.statusText,
  });

  final int fillLevel;
  final double liters;
  final double capacityLiters;
  final bool lidOpen;
  final int battery;
  final String lastUpdate;
  final Color statusColor;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Résumé',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          _SummaryRow(
            label: 'Remplissage',
            value: '$fillLevel%',
            icon: Icons.delete_outline_rounded,
          ),
          _SummaryRow(
            label: 'Volume',
            value:
                '${liters.toStringAsFixed(1)} / ${capacityLiters.toStringAsFixed(0)} L',
            icon: Icons.water_drop_outlined,
          ),
          _SummaryRow(
            label: 'Couvercle',
            value: lidOpen ? 'Ouvert' : 'Fermé',
            icon: lidOpen
                ? Icons.lock_open_rounded
                : Icons.lock_outline_rounded,
          ),
          _SummaryRow(
            label: 'Batterie',
            value: '$battery%',
            icon: Icons.battery_5_bar_rounded,
          ),
          const Spacer(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.circle, size: 8, color: statusColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 14,
                color: Color(0xFF98A49F),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Dernière mise à jour : $lastUpdate',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF98A49F),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF7D8C85)),
          const SizedBox(width: 9),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Color(0xFF68756F)),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.onConnect,
    required this.selectedPage,
    required this.onSelected,
  });

  final VoidCallback onConnect;
  final int selectedPage;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      height: 68,
      elevation: 0,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFE8F1ED),
      selectedIndex: selectedPage,
      onDestinationSelected: onSelected,
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.grid_view_outlined),
          selectedIcon: const Icon(Icons.grid_view_rounded),
          label: tr(context, 'Accueil', 'Home'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.history_rounded),
          label: tr(context, 'Historique', 'History'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.notifications_none_rounded),
          label: tr(context, 'Alertes', 'Alerts'),
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          label: tr(context, 'Réglages', 'Settings'),
        ),
      ],
    );
  }
}

class _HistoryPage extends StatelessWidget {
  const _HistoryPage({
    required this.lidOpenCount,
    required this.lidOpenEvents,
    required this.timeTo80,
  });

  final int lidOpenCount;
  final List<DateTime> lidOpenEvents;
  final Duration timeTo80;

  String _formatDuration(Duration duration) {
    if (duration == Duration.zero) return 'En cours';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '$hours h $minutes min';
    return '$minutes min';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'Historique', 'History'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            SizedBox(
              width: 260,
              child: _HistoryMetric(
                icon: Icons.lock_open_rounded,
                title: tr(context, 'Ouvertures totales', 'Total openings'),
                value: '$lidOpenCount',
                color: const Color(0xFF144776),
              ),
            ),
            SizedBox(
              width: 260,
              child: _HistoryMetric(
                icon: Icons.speed_rounded,
                title: tr(context, 'Temps jusqu’à 80 %', 'Time to 80%'),
                value: _formatDuration(timeTo80),
                color: const Color(0xFFC18A24),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          tr(context, 'Dernières ouvertures', 'Latest openings'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (lidOpenEvents.isEmpty)
          _EmptyHistory(
            icon: Icons.lock_open_rounded,
            text: tr(
              context,
              'Aucune ouverture enregistrée',
              'No opening recorded',
            ),
          )
        else
          ...lidOpenEvents
              .take(30)
              .map(
                (date) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEAF1F7),
                      foregroundColor: Color(0xFF144776),
                      child: Icon(Icons.lock_open_rounded),
                    ),
                    title: const Text('Couvercle ouvert'),
                    subtitle: Text(
                      '${date.day.toString().padLeft(2, '0')}/'
                      '${date.month.toString().padLeft(2, '0')}/'
                      '${date.year} à '
                      '${date.hour.toString().padLeft(2, '0')}:'
                      '${date.minute.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const Spacer(),
          Text(title, style: const TextStyle(color: Color(0xFF68756F))),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _AlertsPage extends StatelessWidget {
  const _AlertsPage({required this.alertEvents});

  final List<BinAlert> alertEvents;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'Alertes', 'Alerts'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        if (alertEvents.isEmpty)
          _EmptyHistory(
            icon: Icons.notifications_none_rounded,
            text: tr(
              context,
              'Aucune notification enregistrée',
              'No notification recorded',
            ),
          )
        else
          ...alertEvents
              .take(50)
              .map(
                (alert) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFFFF4DB),
                      foregroundColor: Color(0xFFC18A24),
                      child: Icon(Icons.notifications_active_rounded),
                    ),
                    title: Text(alert.title),
                    subtitle: Text(
                      '${alert.message}\n'
                      '${alert.createdAt.day.toString().padLeft(2, '0')}/'
                      '${alert.createdAt.month.toString().padLeft(2, '0')}/'
                      '${alert.createdAt.year} à '
                      '${alert.createdAt.hour.toString().padLeft(2, '0')}:'
                      '${alert.createdAt.minute.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
              ),
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6EBE8)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 34, color: const Color(0xFF98A49F)),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: Color(0xFF68756F))),
        ],
      ),
    );
  }
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage({
    required this.onThemeChanged,
    required this.onLanguageChanged,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<String> onLanguageChanged;

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  String _theme = 'system';
  bool _notificationsEnabled = true;
  String _language = 'fr';

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _theme = preferences.getString('themeMode') ?? 'system';
      _notificationsEnabled =
          preferences.getBool('notificationsEnabled') ?? true;
      _language = preferences.getString('language') ?? 'fr';
    });
  }

  Future<void> _setTheme(String mode) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('themeMode', mode);
    if (!mounted) return;
    setState(() => _theme = mode);
    widget.onThemeChanged(
      mode == 'dark'
          ? ThemeMode.dark
          : mode == 'light'
          ? ThemeMode.light
          : ThemeMode.system,
    );
  }

  Future<void> _setNotifications(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('notificationsEnabled', enabled);
    if (!mounted) return;
    setState(() => _notificationsEnabled = enabled);
  }

  Future<void> _setLanguage(String language) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('language', language);
    if (!mounted) return;
    setState(() => _language = language);
    widget.onLanguageChanged(language);
  }

  Future<void> _openGitHub() async {
    final uri = Uri.parse('https://github.com/Romed1400/BinConnect');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, 'Paramètres', 'Settings'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'Thème', 'Theme'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'light',
                      label: Text(tr(context, 'Clair', 'Light')),
                      icon: Icon(Icons.light_mode_rounded),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      label: Text(tr(context, 'Sombre', 'Dark')),
                      icon: Icon(Icons.dark_mode_rounded),
                    ),
                    ButtonSegment(
                      value: 'system',
                      label: Text(tr(context, 'Auto', 'Auto')),
                      icon: Icon(Icons.brightness_auto_rounded),
                    ),
                  ],
                  selected: {_theme},
                  onSelectionChanged: (values) => _setTheme(values.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.notifications_active_rounded),
            title: Text(tr(context, 'Notifications', 'Notifications')),
            subtitle: Text(
              _notificationsEnabled
                  ? tr(context, 'Alertes activées', 'Alerts enabled')
                  : tr(context, 'Alertes désactivées', 'Alerts disabled'),
            ),
            value: _notificationsEnabled,
            onChanged: _setNotifications,
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, 'Langue', 'Language'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'fr',
                      label: Text(tr(context, 'Français', 'Français')),
                      icon: Icon(Icons.language_rounded),
                    ),
                    ButtonSegment(
                      value: 'en',
                      label: Text('English'),
                      icon: Icon(Icons.translate_rounded),
                    ),
                  ],
                  selected: {_language},
                  onSelectionChanged: (values) => _setLanguage(values.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.code_rounded),
            title: Text(tr(context, 'Projet GitHub', 'GitHub project')),
            subtitle: const Text('github.com/Romed1400/BinConnect'),
            trailing: const Icon(Icons.open_in_new_rounded),
            onTap: _openGitHub,
          ),
        ),
      ],
    );
  }
}
