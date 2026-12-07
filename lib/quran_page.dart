import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sure {
  final int no;
  final String ad;
  final int sayfa;

  const _Sure(this.no, this.ad, this.sayfa);
}

// Diyanet Mushafı PDF sayfa düzeni (1: Fatiha ... 605: İhlas, Felak, Nas)
const List<_Sure> _sureler = [
  _Sure(1, 'Fatiha', 1),
  _Sure(2, 'Bakara', 2),
  _Sure(3, 'Âl-i İmrân', 50),
  _Sure(4, 'Nisâ', 77),
  _Sure(5, 'Mâide', 106),
  _Sure(6, 'En\'âm', 128),
  _Sure(7, 'A\'râf', 151),
  _Sure(8, 'Enfâl', 177),
  _Sure(9, 'Tevbe', 187),
  _Sure(10, 'Yûnus', 208),
  _Sure(11, 'Hûd', 221),
  _Sure(12, 'Yûsuf', 235),
  _Sure(13, 'Ra\'d', 249),
  _Sure(14, 'İbrâhîm', 255),
  _Sure(15, 'Hicr', 262),
  _Sure(16, 'Nahl', 267),
  _Sure(17, 'İsrâ', 282),
  _Sure(18, 'Kehf', 293),
  _Sure(19, 'Meryem', 305),
  _Sure(20, 'Tâhâ', 312),
  _Sure(21, 'Enbiyâ', 322),
  _Sure(22, 'Hac', 332),
  _Sure(23, 'Mü\'minûn', 342),
  _Sure(24, 'Nûr', 350),
  _Sure(25, 'Furkân', 359),
  _Sure(26, 'Şuarâ', 367),
  _Sure(27, 'Neml', 377),
  _Sure(28, 'Kasas', 385),
  _Sure(29, 'Ankebût', 396),
  _Sure(30, 'Rûm', 404),
  _Sure(31, 'Lokmân', 411),
  _Sure(32, 'Secde', 415),
  _Sure(33, 'Ahzâb', 418),
  _Sure(34, 'Sebe\'', 428),
  _Sure(35, 'Fâtır', 434),
  _Sure(36, 'Yâsîn', 440),
  _Sure(37, 'Sâffât', 446),
  _Sure(38, 'Sâd', 453),
  _Sure(39, 'Zümer', 458),
  _Sure(40, 'Mü\'min', 467),
  _Sure(41, 'Fussilet', 477),
  _Sure(42, 'Şûrâ', 483),
  _Sure(43, 'Zuhruf', 489),
  _Sure(44, 'Duhân', 496),
  _Sure(45, 'Câsiye', 499),
  _Sure(46, 'Ahkâf', 502),
  _Sure(47, 'Muhammed', 507),
  _Sure(48, 'Fetih', 511),
  _Sure(49, 'Hucurât', 515),
  _Sure(50, 'Kâf', 518),
  _Sure(51, 'Zâriyât', 520),
  _Sure(52, 'Tûr', 523),
  _Sure(53, 'Necm', 526),
  _Sure(54, 'Kamer', 528),
  _Sure(55, 'Rahmân', 531),
  _Sure(56, 'Vâkıa', 534),
  _Sure(57, 'Hadîd', 537),
  _Sure(58, 'Mücâdele', 542),
  _Sure(59, 'Haşr', 545),
  _Sure(60, 'Mümtehine', 549),
  _Sure(61, 'Saf', 551),
  _Sure(62, 'Cuma', 553),
  _Sure(63, 'Münâfikûn', 554),
  _Sure(64, 'Tegâbün', 556),
  _Sure(65, 'Talâk', 558),
  _Sure(66, 'Tahrîm', 560),
  _Sure(67, 'Mülk', 562),
  _Sure(68, 'Kalem', 564),
  _Sure(69, 'Hâkka', 566),
  _Sure(70, 'Meâric', 568),
  _Sure(71, 'Nûh', 570),
  _Sure(72, 'Cin', 572),
  _Sure(73, 'Müzzemmil', 574),
  _Sure(74, 'Müddessir', 575),
  _Sure(75, 'Kıyâmet', 577),
  _Sure(76, 'İnsân', 578),
  _Sure(77, 'Mürselât', 580),
  _Sure(78, 'Nebe\'', 582),
  _Sure(79, 'Nâziât', 583),
  _Sure(80, 'Abese', 585),
  _Sure(81, 'Tekvîr', 586),
  _Sure(82, 'İnfitâr', 587),
  _Sure(83, 'Mutaffifîn', 588),
  _Sure(84, 'İnşikâk', 589),
  _Sure(85, 'Bürûc', 590),
  _Sure(86, 'Târık', 591),
  _Sure(87, 'A\'lâ', 592),
  _Sure(88, 'Gâşiye', 592),
  _Sure(89, 'Fecr', 593),
  _Sure(90, 'Beled', 594),
  _Sure(91, 'Şems', 595),
  _Sure(92, 'Leyl', 596),
  _Sure(93, 'Duhâ', 596),
  _Sure(94, 'İnşirâh', 597),
  _Sure(95, 'Tîn', 597),
  _Sure(96, 'Alak', 598),
  _Sure(97, 'Kadir', 599),
  _Sure(98, 'Beyyine', 599),
  _Sure(99, 'Zilzâl', 600),
  _Sure(100, 'Âdiyât', 600),
  _Sure(101, 'Kâria', 601),
  _Sure(102, 'Tekâsür', 601),
  _Sure(103, 'Asr', 602),
  _Sure(104, 'Hümeze', 602),
  _Sure(105, 'Fîl', 602),
  _Sure(106, 'Kureyş', 603),
  _Sure(107, 'Mâûn', 603),
  _Sure(108, 'Kevser', 603),
  _Sure(109, 'Kâfirûn', 604),
  _Sure(110, 'Nasr', 604),
  _Sure(111, 'Tebbet', 604),
  _Sure(112, 'İhlâs', 605),
  _Sure(113, 'Felak', 605),
  _Sure(114, 'Nâs', 605),
];

class QuranPage extends StatefulWidget {
  const QuranPage({super.key});

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  static const String _lastPageKey = 'quran_last_page';
  static const String _bookmarksKey = 'quran_bookmarks';

  PageController? _pageController;
  int _mevcutSayfa = 1;
  int _toplamSayfa = 0;
  List<int> _yerImleri = [];
  bool _yuklendi = false;

  @override
  void initState() {
    super.initState();
    _verileriYukle();
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  Future<void> _verileriYukle() async {
    final prefs = await SharedPreferences.getInstance();
    final sonSayfa = (prefs.getInt(_lastPageKey) ?? 1).clamp(1, 605).toInt();
    final kayitliListe = prefs.getStringList(_bookmarksKey) ?? [];

    final yerImleri = kayitliListe
        .map((e) => int.tryParse(e))
        .whereType<int>()
        .toList()
      ..sort();

    if (!mounted) return;

    setState(() {
      _mevcutSayfa = sonSayfa;
      _yerImleri = yerImleri;
      _pageController = PageController(initialPage: sonSayfa - 1);
      _yuklendi = true;
    });
  }

  Future<void> _sonSayfayiKaydet(int sayfa) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, sayfa);
  }

  Future<void> _yerImleriniKaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _bookmarksKey,
      _yerImleri.map((e) => e.toString()).toList(),
    );
  }

  void _yerImiDegistir() {
    setState(() {
      if (_yerImleri.contains(_mevcutSayfa)) {
        _yerImleri.remove(_mevcutSayfa);
      } else {
        _yerImleri.add(_mevcutSayfa);
        _yerImleri.sort();
      }
    });
    _yerImleriniKaydet();
  }

  void _yerImleriniGoster() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (_yerImleri.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text('Henüz kayıtlı yer imi yok.'),
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Kayıtlı Yer İmleri',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _yerImleri.length,
                    itemBuilder: (context, index) {
                      final sayfa = _yerImleri[index];
                      return ListTile(
                        leading: const Icon(Icons.bookmark),
                        title: Text('Sayfa $sayfa'),
                        onTap: () {
                          Navigator.pop(context);
                          _pageController?.jumpToPage(sayfa - 1);
                        },
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            setState(() {
                              _yerImleri.remove(sayfa);
                            });
                            setModalState(() {});
                            _yerImleriniKaydet();
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _sureleriGoster() {
    String arama = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtrelenmis = _sureler.where((s) {
              final q = arama.toLowerCase();
              return s.ad.toLowerCase().contains(q) ||
                  s.no.toString().contains(q);
            }).toList();

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.75,
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      'Sureler',
                      style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Padding(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Sure adı veya numarası ara...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) {
                        setModalState(() {
                          arama = val;
                        });
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtrelenmis.length,
                      itemBuilder: (context, index) {
                        final sure = filtrelenmis[index];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            child: Text(
                              '${sure.no}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          title: Text(sure.ad),
                          trailing: Text(
                            'Sayfa ${sure.sayfa}',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            final hedef = sure.sayfa.clamp(1, _toplamSayfa);
                            _pageController?.jumpToPage(hedef - 1);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
  String get _mevcutSureAdi {
    final sure = _sureler.lastWhere(
          (s) => s.sayfa <= _mevcutSayfa,
      orElse: () => _sureler.first,
    );
    return sure.ad;
  }

  int get _mevcutCuz {
    if (_mevcutSayfa <= 21) return 1;
    return (((_mevcutSayfa - 2) ~/ 20) + 1).clamp(1, 30);
  }

  @override
  Widget build(BuildContext context) {
    final yerImiVarMi = _yerImleri.contains(_mevcutSayfa);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: _toplamSayfa > 0
            ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _mevcutSureAdi,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$_mevcutCuz. Cüz • Sayfa $_mevcutSayfa / $_toplamSayfa',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        )
            : const Text('Kur\'an'),
        actions: [
          IconButton(
            icon: Icon(yerImiVarMi ? Icons.bookmark : Icons.bookmark_border),
            tooltip: yerImiVarMi ? 'Yer İmini Kaldır' : 'Yer İmi Ekle',
            onPressed: _toplamSayfa > 0 ? _yerImiDegistir : null,
          ),
          IconButton(
            icon: const Icon(Icons.bookmarks_outlined),
            tooltip: 'Kayıtlı Yer İmleri',
            onPressed: _toplamSayfa > 0 ? _yerImleriniGoster : null,
          ),
          IconButton(
            icon: const Icon(Icons.menu_book),
            tooltip: 'Sureler',
            onPressed: _toplamSayfa > 0 ? _sureleriGoster : null,
          ),
        ],
      ),
      body: !_yuklendi
          ? const Center(child: CircularProgressIndicator())
          : PdfDocumentViewBuilder.asset(
        'assets/mushaf.pdf',
        builder: (context, document) {
          if (document == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (_toplamSayfa != document.pages.length) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  _toplamSayfa = document.pages.length;
                });
              }
            });
          }

          return PageView.builder(
            controller: _pageController,
            reverse: true,
            itemCount: document.pages.length,
            onPageChanged: (index) {
              final yeniSayfa = index + 1;
              setState(() {
                _mevcutSayfa = yeniSayfa;
              });
              _sonSayfayiKaydet(yeniSayfa);
            },
            itemBuilder: (context, index) {
              return Container(
                color: Colors.white,
                alignment: Alignment.center,
                child: PdfPageView(
                  document: document,
                  pageNumber: index + 1,
                ),
              );
            },
          );
        },
      ),
    );
  }
}