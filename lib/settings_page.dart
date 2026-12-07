import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _KonumSonucu {
  final String etiket;
  final double lat;
  final double lng;

  const _KonumSonucu(this.etiket, this.lat, this.lng);
}

class SettingsPage extends StatefulWidget {
  final VoidCallback onLocationUpdated;

  const SettingsPage({super.key, required this.onLocationUpdated});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _notifChannel = MethodChannel('com.ezanvakti/notification');

  String _seciliKonum = 'Konum seçilmedi';
  bool _gpsYukleniyor = false;
  bool _bildirimAcik = false;

  @override
  void initState() {
    super.initState();
    _konumuYukle();
  }

  Future<void> _konumuYukle() async {
    final prefs = await SharedPreferences.getInstance();
    final kayitli = prefs.getString('city_name');
    final bildirim = prefs.getBool('notif_enabled') ?? false;
    if (mounted) {
      setState(() {
        if (kayitli != null && kayitli.isNotEmpty) {
          _seciliKonum = kayitli;
        }
        _bildirimAcik = bildirim;
      });
    }
  }

  Future<void> _bildirimDegistir(bool acik) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_enabled', acik);
    if (!mounted) return;
    setState(() => _bildirimAcik = acik);

    try {
      if (acik) {
        await _notifChannel.invokeMethod('requestNotificationPermission');
        widget.onLocationUpdated();
      } else {
        await _notifChannel.invokeMethod('cancelPrayerNotification');
      }
    } catch (_) {}
  }

  String _adresFormatla(Map<String, dynamic>? addr, String fallback) {
    if (addr == null) return fallback;
    final ilce = addr['town'] ??
        addr['county'] ??
        addr['district'] ??
        addr['suburb'];
    final il = addr['province'] ?? addr['city'] ?? addr['state'];

    if (ilce != null && il != null && ilce != il) {
      return '$ilce, $il';
    }
    return (ilce ?? il ?? fallback).toString();
  }

  Future<List<_KonumSonucu>> _konumAra(String sorgu) async {
    final client = HttpClient();
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': sorgu,
        'countrycodes': 'tr',
        'format': 'json',
        'addressdetails': '1',
        'limit': '10',
        'accept-language': 'tr',
      });

      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'EzanVaktiProApp/1.0');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final List data = jsonDecode(body);

      final sonuclar = <_KonumSonucu>[];
      final gorulenler = <String>{};

      for (final item in data) {
        final lat = double.tryParse(item['lat']?.toString() ?? '');
        final lng = double.tryParse(item['lon']?.toString() ?? '');
        if (lat == null || lng == null) continue;

        final etiket = _adresFormatla(
          item['address'] as Map<String, dynamic>?,
          item['name']?.toString() ?? sorgu,
        );

        if (gorulenler.add(etiket)) {
          sonuclar.add(_KonumSonucu(etiket, lat, lng));
        }
      }
      return sonuclar;
    } finally {
      client.close();
    }
  }

  Future<String> _koordinattanAdresBul(double lat, double lng) async {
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
      final Map<String, dynamic> data = jsonDecode(body);

      return _adresFormatla(
        data['address'] as Map<String, dynamic>?,
        'GPS Konumu',
      );
    } catch (_) {
      return 'GPS Konumu';
    } finally {
      client.close();
    }
  }

  Future<void> _konumKaydet(_KonumSonucu konum) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('lat', konum.lat);
    await prefs.setDouble('lng', konum.lng);
    await prefs.setString('city_name', konum.etiket);

    if (!mounted) return;
    setState(() => _seciliKonum = konum.etiket);
    widget.onLocationUpdated();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${konum.etiket} seçildi, vakitler güncellendi.')),
    );
  }

  Future<void> _gpsIleGuncelle() async {
    setState(() => _gpsYukleniyor = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw 'Telefonun konum servisi kapalı.';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw 'Konum izni verilmedi.';
      }

      final pos = await Geolocator.getCurrentPosition();
      final adresAdi =
      await _koordinattanAdresBul(pos.latitude, pos.longitude);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('lat', pos.latitude);
      await prefs.setDouble('lng', pos.longitude);
      await prefs.setString('city_name', adresAdi);

      if (!mounted) return;
      setState(() => _seciliKonum = adresAdi);
      widget.onLocationUpdated();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$adresAdi olarak güncellendi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _gpsYukleniyor = false);
    }
  }

  void _konumSecDialog() {
    List<_KonumSonucu> sonuclar = [];
    bool araniyor = false;
    String? hata;
    Timer? debounce;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void aramaYap(String metin) {
              debounce?.cancel();
              final temiz = metin.trim();
              if (temiz.length < 2) {
                setModalState(() {
                  sonuclar = [];
                  araniyor = false;
                  hata = null;
                });
                return;
              }

              debounce = Timer(const Duration(milliseconds: 500), () async {
                setModalState(() {
                  araniyor = true;
                  hata = null;
                });
                try {
                  final bulunan = await _konumAra(temiz);
                  if (context.mounted) {
                    setModalState(() {
                      sonuclar = bulunan;
                      araniyor = false;
                    });
                  }
                } catch (_) {
                  if (context.mounted) {
                    setModalState(() {
                      araniyor = false;
                      hata = 'İnternet bağlantını kontrol et.';
                    });
                  }
                }
              });
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.7,
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        'İl veya İlçe Ara',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Örn: Atakum, Çankaya, Kadıköy...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: aramaYap,
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: araniyor
                          ? const Center(child: CircularProgressIndicator())
                          : hata != null
                          ? Center(child: Text(hata!))
                          : sonuclar.isEmpty
                          ? const Center(
                        child: Text(
                          'Aramak istediğin il veya ilçeyi yaz.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                          : ListView.builder(
                        itemCount: sonuclar.length,
                        itemBuilder: (context, index) {
                          final item = sonuclar[index];
                          return ListTile(
                            leading: const Icon(
                                Icons.location_on_outlined),
                            title: Text(item.etiket),
                            onTap: () {
                              debounce?.cancel();
                              Navigator.pop(context);
                              _konumKaydet(item);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() => debounce?.cancel());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('İl / İlçe Seç'),
                  subtitle: Text('Seçili: $_seciliKonum'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _konumSecDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.my_location),
                  title: const Text('GPS ile Konumu Bul'),
                  subtitle: const Text('Bulunduğun ilçeyi otomatik algıla'),
                  trailing: _gpsYukleniyor
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : null,
                  onTap: _gpsYukleniyor ? null : _gpsIleGuncelle,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('Vakitleri Güncelle'),
                  subtitle: const Text('Namaz vakitlerini yeniden hesapla'),
                  onTap: () {
                    widget.onLocationUpdated();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Vakitler güncellendi.')),
                    );
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_active_outlined),
                  title: const Text('Sabit Vakit Bildirimi'),
                  subtitle: const Text(
                      'Bildirim çubuğunda vakitleri sürekli göster'),
                  value: _bildirimAcik,
                  onChanged: _bildirimDegistir,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}