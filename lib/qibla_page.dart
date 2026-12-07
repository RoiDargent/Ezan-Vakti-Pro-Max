import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QiblaPage extends StatefulWidget {
  final ValueNotifier<int>? locationVersion;

  const QiblaPage({super.key, this.locationVersion});

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  // Kâbe koordinatları
  static const double _kaabaLat = 21.4225;
  static const double _kaabaLng = 39.8262;

  double? _qibla; // Kuzeyden itibaren saat yönünde derece
  String? _error;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    widget.locationVersion?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.locationVersion?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('lat');
    final lng = prefs.getDouble('lng');
    if (!mounted) return;
    if (lat == null || lng == null) {
      setState(() {
        _qibla = null;
        _error = 'Konum henüz kaydedilmemiş. Önce Vakitler sekmesinde '
            'konum izni ver, sonra buradaki yenile düğmesine bas.';
      });
      return;
    }
    setState(() {
      _error = null;
      _qibla = _bearingToKaaba(lat, lng);
    });
  }

  // İki nokta arası başlangıç yönü (büyük daire formülü)
  double _bearingToKaaba(double lat, double lng) {
    final phi1 = lat * math.pi / 180;
    final phi2 = _kaabaLat * math.pi / 180;
    final dLng = (_kaabaLng - lng) * math.pi / 180;
    final y = math.sin(dLng) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLng);
    final deg = math.atan2(y, x) * 180 / math.pi;
    return (deg + 360) % 360;
  }

  double _rad(double deg) => deg * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kıble'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Konumu yeniden oku',
            onPressed: _load,
          ),
        ],
      ),
      body: _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      )
          : _qibla == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
                child: Text('Pusula okunamadı.'));
          }
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator());
          }
          final heading = snapshot.data?.heading;
          if (heading == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                    'Bu telefonda pusula sensörü bulunamadı.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return _buildCompass(heading);
        },
      ),
    );
  }

  Widget _buildCompass(double heading) {
    final qibla = _qibla!;
    final scheme = Theme.of(context).colorScheme;

    // Telefonun baktığı yön ile kıble arasındaki fark (-180..180)
    final diff = ((qibla - heading + 540) % 360) - 180;
    final aligned = diff.abs() < 3;

    // Kıbleye hizalanınca bir kez titret
    if (aligned && !_wasAligned) HapticFeedback.mediumImpact();
    _wasAligned = aligned;

    final accent = aligned ? Colors.green : scheme.primary;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 300,
            height: 300,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Kuzeyi gösteren kadran (telefon döndükçe ters yönde döner)
                Transform.rotate(
                  angle: -_rad(heading),
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.outline, width: 2),
                    ),
                    child: const Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('K',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ),
                // Kıble işareti
                Transform.rotate(
                  angle: _rad(qibla - heading),
                  child: SizedBox(
                    width: 300,
                    height: 300,
                    child: Column(
                      children: [
                        const SizedBox(height: 28),
                        Icon(Icons.mosque, size: 40, color: accent),
                        Expanded(
                          child: Container(width: 4, color: accent),
                        ),
                        const SizedBox(height: 150),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                      color: scheme.outline, shape: BoxShape.circle),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            aligned ? 'Kıbleye dönüksün' : 'Cami simgesini yukarıya getir',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: accent),
          ),
          const SizedBox(height: 8),
          Text('Kıble yönü: ${qibla.toStringAsFixed(0)}°   '
              'Baktığın yön: ${((heading + 360) % 360).toStringAsFixed(0)}°'),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'Telefonu yere paralel tut. Doğru çalışmıyorsa telefonu '
                  'havada 8 şekli çizerek kalibre et.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}