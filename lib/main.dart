import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'qibla_page.dart';
import 'quran_page.dart';
import 'settings_page.dart';

import 'package:flutter/services.dart';

void main() => runApp(const KuranApp());

class KuranApp extends StatelessWidget {
  const KuranApp({super.key});

  static const Color _mushafBg = Color(0xFFFDF8DC);
  static const Color _vurguRengi = Color(0xFF1E5631);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ezan Vakti Pro Max',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _mushafBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _vurguRengi,
          surface: _mushafBg,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _mushafBg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: _mushafBg,
          surfaceTintColor: Colors.transparent,
          indicatorColor: _vurguRengi.withValues(alpha: 0.15),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFF4ECCB),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE2D7B0), width: 1),
          ),
        ),
      ),
      home: const HomeShell(),
    );
  }
}

// ---------------------------------------------------------------------------
// VAKİTLER SAYFASI
// ---------------------------------------------------------------------------

class PrayerTimesPage extends StatefulWidget {
  final ValueNotifier<int>? locationVersion;

  const PrayerTimesPage({super.key, this.locationVersion});

  @override
  State<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends State<PrayerTimesPage>
    with WidgetsBindingObserver  {
  PrayerTimes? _times;
  DateTime? _tomorrowFajr;
  String? _cityName;
  String? _error;
  bool _loading = true;
  Timer? _timer;

  // Kerahat süresi (dakika)
  static const int _kerahatMin = 45;

  // İstivâ kerahati süresi (dakika), kaynaklarda 10-15 dk
  static const int _istivaMin = 15;

  // Sabah namazı (isfar) imsaktan kaç dakika sonra başlasın
  static const int _isfarMin = 30;

  static const _notifChannel = MethodChannel('com.ezanvakti/notification');

  String? _lastNotifKey; // Vakit değişince bildirimi yenilemek için
  DateTime? _loadedDate; // Gün değişince vakitleri yeniden hesaplamak için

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // İzin penceresinden dönünce ya da uygulamaya girince bildirimi yenile
    if (state == AppLifecycleState.resumed) _updateNotification();
  }

  void _tickNotification() {
    if (_times == null) return;
    final now = DateTime.now();
    if (_loadedDate != null && now.day != _loadedDate!.day) {
      _load(); // Gece yarısı geçti, yeni günün vakitleri
      return;
    }
    final key = '${_nextPrayer()?.name}|${now.hour}:${now.minute}';
    if (key != _lastNotifKey) {
      _lastNotifKey = key;
      _updateNotification();
    }
  }

  // Koordinattan "İlçe, İl" adını bulur (internet gerekir)
  Future<String?> _cityFromCoords(double lat, double lng) async {
    final client = HttpClient();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': lat.toString(),
        'lon': lng.toString(),
        'format': 'json',
        'addressdetails': '1',
        'accept-language': 'tr',
      });
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'EzanVaktiProApp/1.0');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final addr = data['address'] as Map<String, dynamic>?;
      if (addr == null) return null;
      final ilce =
          addr['town'] ?? addr['county'] ?? addr['district'] ?? addr['suburb'];
      final il = addr['province'] ?? addr['city'] ?? addr['state'];
      if (ilce != null && il != null && ilce != il) return '$ilce, $il';
      return (ilce ?? il)?.toString();
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<void> _updateNotification() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('notif_enabled') ?? false;
    debugPrint('>>> BİLDİRİM TETİKLENDİ | enabled=$enabled | times=${_times != null}');

    if (!enabled) {
      try {
        await _notifChannel.invokeMethod('cancelPrayerNotification');
      } catch (e) {
        debugPrint('BİLDİRİM İPTAL HATASI: $e');
      }
      return;
    }

    final t = _times;
    final next = _nextPrayer();
    if (t == null || next == null) return;

    final sabahStart = _plus(t.fajr, _isfarMin);
    int activeIdx = -1;
    if (_in(t.fajr, sabahStart)) {
      activeIdx = 0;
    } else if (_in(sabahStart, t.sunrise)) {
      activeIdx = 1;
    } else if (_in(t.sunrise, t.dhuhr)) {
      activeIdx = 2;
    } else if (_in(t.dhuhr, t.asr)) {
      activeIdx = 3;
    } else if (_in(t.asr, t.maghrib)) {
      activeIdx = 4;
    } else if (_in(t.maghrib, t.isha)) {
      activeIdx = 5;
    } else if (_ishaActive()) {
      activeIdx = 6;
    }

    final labels = {
      'İmsak': 'İmsaka',
      'Sabah': 'Sabaha',
      'Güneş': 'Güneşe',
      'Öğle': 'Öğleye',
      'İkindi': 'İkindiye',
      'Akşam': 'Akşama',
      'Yatsı': 'Yatsıya',
    };

    try {
      await _notifChannel.invokeMethod('showPrayerNotification', {
        'location': _cityName ?? 'Konum',
        'nextLabel': labels[next.name] ?? next.name,
        'nextName': next.name,
        'nextTime': _fmt(DateTime.now().add(next.remaining)),
        'remainingMs': next.remaining.inMilliseconds,
        'times': [
          _fmt(t.fajr),
          _fmt(sabahStart),
          _fmt(t.sunrise),
          _fmt(t.dhuhr),
          _fmt(t.asr),
          _fmt(t.maghrib),
          _fmt(t.isha),
        ],
        'activeIndex': activeIdx,
      });
      debugPrint('>>> BİLDİRİM BAŞARIYLA GÖNDERİLDİ');
    } catch (e) {
      debugPrint('BİLDİRİM HATASI: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.locationVersion?.addListener(_load);
    _load();
    // Canlı geri sayım için her saniye güncellensin
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _tickNotification();
    });
  }

  @override
  void dispose() {
    widget.locationVersion?.removeListener(_load);
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      double? lat = prefs.getDouble('lat');
      double? lng = prefs.getDouble('lng');
      String? city = prefs.getString('city_name');

      // Kayıtlı konum yoksa telefondan al ve kaydet
      if (lat == null || lng == null) {
        final pos = await _getPosition();
        lat = pos.latitude;
        lng = pos.longitude;
        await prefs.setDouble('lat', lat);
        await prefs.setDouble('lng', lng);
      }

      // Şehir adı kayıtlı değilse koordinattan bul ve kaydet
      if (city == null || city.isEmpty) {
        city = await _cityFromCoords(lat, lng)
            .timeout(const Duration(seconds: 6), onTimeout: () => null);
        if (city != null) await prefs.setString('city_name', city);
      }

      final params = CalculationMethodParameters.turkiye();
      final now = DateTime.now();
      final times = PrayerTimes(
        coordinates: Coordinates(lat, lng),
        date: now,
        calculationParameters: params,
        precision: true,
      );
      final tomorrowTimes = PrayerTimes(
        coordinates: Coordinates(lat, lng),
        date: now.add(const Duration(days: 1)),
        calculationParameters: params,
        precision: true,
      );

      if (!mounted) return;
      setState(() {
        _times = times;
        _tomorrowFajr = tomorrowTimes.fajr;
        _cityName = city;
        _loadedDate = now;
      });
      _updateNotification();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Position> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'Telefonun konum servisi kapalı. Açıp tekrar dene.';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw 'Konum izni verilmedi.';
    }
    return Geolocator.getCurrentPosition();
  }

  Future<void> _refreshLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('lat');
    await prefs.remove('lng');
    await prefs.remove('city_name');
    await _load();
  }

  // --- Yardımcılar ---------------------------------------------------------

  String _fmt(DateTime? t) {
    if (t == null) return '--:--';
    final l = t.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  DateTime? _plus(DateTime? t, int min) => t?.add(Duration(minutes: min));

  bool _in(DateTime? start, DateTime? end) {
    if (start == null || end == null) return false;
    final now = DateTime.now();
    return !now.isBefore(start) && now.isBefore(end);
  }

  bool _ishaActive() {
    final isha = _times?.isha;
    final fajr = _times?.fajr;
    if (isha == null || fajr == null) return false;
    final now = DateTime.now();
    return !now.isBefore(isha) || now.isBefore(fajr);
  }

  ({String name, Duration remaining})? _nextPrayer() {
    final t = _times;
    if (t == null) return null;

    final now = DateTime.now();
    final list = <(String, DateTime?)>[
      ('İmsak', t.fajr),
      ('Sabah', _plus(t.fajr, _isfarMin)),
      ('Güneş', t.sunrise),
      ('Öğle', t.dhuhr),
      ('İkindi', t.asr),
      ('Akşam', t.maghrib),
      ('Yatsı', t.isha),
    ];

    for (final (name, time) in list) {
      if (time != null && now.isBefore(time)) {
        return (name: name, remaining: time.difference(now));
      }
    }

    if (_tomorrowFajr != null && now.isBefore(_tomorrowFajr!)) {
      return (name: 'İmsak', remaining: _tomorrowFajr!.difference(now));
    }
    return null;
  }

  // --- Bileşenler ----------------------------------------------------------

  Widget _buildCountdownCard() {
    final next = _nextPrayer();
    if (next == null) return const SizedBox.shrink();

    final h = next.remaining.inHours.toString().padLeft(2, '0');
    final m = (next.remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (next.remaining.inSeconds % 60).toString().padLeft(2, '0');
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          child: Column(
            children: [
              Text(
                '${next.name} vaktine kalan süre',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$h:$m:$s',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: scheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(String name,
      {String? time, bool active = false, Color? activeColor}) {
    final scheme = Theme.of(context).colorScheme;
    final bgColor = active ? (activeColor ?? const Color(0xFFD6E6D1)) : null;

    return Card(
      margin: const EdgeInsets.all(4),
      color: bgColor,
      shape: active
          ? RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: activeColor != null
              ? const Color(0xFFB85D48)
              : scheme.primary,
          width: 1.5,
        ),
      )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            if (time != null) ...[
              const SizedBox(height: 4),
              Text(
                time,
                style:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Widget> cells, int columns) {
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += columns) {
      final chunk = cells.skip(i).take(columns).toList();
      final missing = columns - chunk.length;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (missing > 0) Spacer(flex: missing),
                ...chunk.map((c) => Expanded(flex: 2, child: c)),
                if (missing > 0) Spacer(flex: missing),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  // --- Ekran ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Namaz Vakitleri',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (_cityName != null && _cityName!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_on,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _cityName!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      )
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    final t = _times;
    const errorColor = Color(0xFFF5D5CB);
    final sabahStart = _plus(t?.fajr, _isfarMin);
    final duhaStart = _plus(t?.sunrise, _kerahatMin);
    final duhaEnd = _plus(t?.dhuhr, -_istivaMin);
    final sabahKerahatEnd = _plus(t?.sunrise, _kerahatMin);
    final istivaStart = _plus(t?.dhuhr, -_istivaMin);
    final aksamKerahatStart = _plus(t?.maghrib, -_kerahatMin);

    return ListView(
      children: [
        _buildCountdownCard(),
        const SizedBox(height: 4),
        _grid([
          _cell('İmsak',
              time: _fmt(t?.fajr), active: _in(t?.fajr, sabahStart)),
          _cell('Sabah',
              time: _fmt(sabahStart), active: _in(sabahStart, t?.sunrise)),
          _cell('Güneş', time: _fmt(t?.sunrise)),
          _cell('Öğle', time: _fmt(t?.dhuhr), active: _in(t?.dhuhr, t?.asr)),
          _cell('İkindi',
              time: _fmt(t?.asr), active: _in(t?.asr, t?.maghrib)),
          _cell('Akşam',
              time: _fmt(t?.maghrib), active: _in(t?.maghrib, t?.isha)),
          _cell('Yatsı', time: _fmt(t?.isha), active: _ishaActive()),
        ], 2),
        _sectionTitle('Nafile Namazlar'),
        _grid([
          _cell('Duha', active: _in(duhaStart, duhaEnd)),
          _cell('Evvâbîn', active: _in(t?.maghrib, t?.isha)),
        ], 2),
        _sectionTitle('Kerahat Vakitleri'),
        _grid([
          _cell('Sabah',
              active: _in(t?.sunrise, sabahKerahatEnd),
              activeColor: errorColor),
          _cell('Öğle',
              active: _in(istivaStart, t?.dhuhr), activeColor: errorColor),
          _cell('İkindi',
              active: _in(aksamKerahatStart, t?.maghrib),
              activeColor: errorColor),
        ], 3),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// ALT MENÜ İSKELETİ
// ---------------------------------------------------------------------------

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final ValueNotifier<int> _locationVersion = ValueNotifier(0);

  late final List<Widget> _pages = [
    PrayerTimesPage(locationVersion: _locationVersion),
    const QuranPage(),
    QiblaPage(locationVersion: _locationVersion),
    SettingsPage(onLocationUpdated: () => _locationVersion.value++),
  ];

  @override
  void dispose() {
    _locationVersion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.access_time),
            selectedIcon: Icon(Icons.access_time_filled),
            label: 'Vakitler',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Kuran',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Kıble',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }
}