import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../ui/components.dart';
import '../ui/dashboard_components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';

class GuideSpecRow {
  const GuideSpecRow(this.label, this.value);

  final String label;
  final String value;
}

class GuideTopic {
  const GuideTopic({
    required this.code,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.tone,
    required this.summary,
    required this.specs,
    required this.actions,
  });

  final String code;
  final String category;
  final String title;
  final String subtitle;
  final String badge;
  final String icon;
  final String tone;
  final String summary;
  final List<GuideSpecRow> specs;
  final List<String> actions;
}

class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  static const quickSpecs = <
    ({String label, String value, String note, String icon, String tone})
  >[
    (
      label: 'Suhu Udara',
      value: '25–30 °C',
      note: 'Malam 18–22 °C · Device 1',
      icon: 'thermometer',
      tone: 'amber',
    ),
    (
      label: 'Lembap Udara',
      value: '60–80 %',
      note: 'Ideal 60–70 % · Device 1',
      icon: 'drop',
      tone: 'blue',
    ),
    (
      label: 'Media & Tanah',
      value: '60–80 %',
      note: 'pH 6,0–6,8 · Device 2',
      icon: 'leaf',
      tone: 'green',
    ),
    (
      label: 'Mutu SNI',
      value: 'Super · 1 · 2',
      note: 'SNI 4480:2016 · ≤ 4 cm',
      icon: 'shield',
      tone: 'green',
    ),
  ];

  static const topics = <GuideTopic>[
    GuideTopic(
      code: '01',
      category: 'climate',
      title: 'Suhu Udara & Ventilasi',
      subtitle: 'Kipas & pengendalian stres panas di greenhouse',
      badge: '25–30 °C',
      icon: 'thermometer',
      tone: 'amber',
      summary:
          'Cabai rawit (Capsicum frutescens L.) beradaptasi pada rentang 21–34 °C, namun dalam greenhouse suhu siang perlu dijaga di 25–30 °C agar bunga dan bakal buah tidak rontok akibat stres panas.',
      specs: [
        GuideSpecRow('Suhu siang ideal', '25–30 °C'),
        GuideSpecRow('Suhu malam ideal', '18–22 °C'),
        GuideSpecRow('Batas waspada', '> 30 °C (aktifkan kipas/naungan)'),
      ],
      actions: [
        'Setel batas atas kipas (th_suhu_max) di Pengaturan mendekati 30 °C sesuai fase tanaman.',
        'Saat Device 1 melampaui ambang, pastikan kipas menyala serta ventilasi sisi greenhouse terbuka.',
        'Periksa dua sensor suhu (Suhu 1 & Suhu 2) untuk memastikan aliran udara merata di area tajuk.',
      ],
    ),
    GuideTopic(
      code: '02',
      category: 'climate',
      title: 'Kelembapan Udara & OPT',
      subtitle: 'Cegah antraknosa, jamur daun, dan kutu kebul',
      badge: '60–80 % RH',
      icon: 'drop',
      tone: 'blue',
      summary:
          'Kelembapan relatif (RH) mengatur laju transpirasi cabai rawit. Angka di atas 80% mempercepat penyakit jamur seperti antraknosa (patek), sedangkan di bawah 60% memicu stres air dan serangan hama.',
      specs: [
        GuideSpecRow('Kelembapan optimal', '60–70 % RH'),
        GuideSpecRow('Batas toleransi', '60–80 % RH'),
        GuideSpecRow('Risiko > 80 % RH', 'Jamur/antraknosa & serapan Ca turun'),
      ],
      actions: [
        'Jika RH terus di atas 80%, nyalakan kipas sirkulasi dan kurangi penyiraman sore agar uap tidak mengembun.',
        'Atur jarak tanam dan pangkas tunas air berlebih supaya sirkulasi udara di sela daun tetap lancar.',
        'Pantau gejala hama tungau dan kutu kebul apabila RH turun di bawah 60% dalam waktu lama.',
      ],
    ),
    GuideTopic(
      code: '03',
      category: 'climate',
      title: 'Kelembapan Media, pH & Irigasi',
      subtitle: 'Kapasitas lapang, komposisi media, dan drainase akar',
      badge: 'pH 6,0–6,8',
      icon: 'leaf',
      tone: 'green',
      summary:
          'Akar cabai rawit membutuhkan media gembur dan lembap stabil pada 60–80% kapasitas lapang tanpa genangan. Media terlalu basah (waterlogging) cepat memicu busuk akar.',
      specs: [
        GuideSpecRow('Lembap tanah ideal', '60–80 % kapasitas lapang'),
        GuideSpecRow('pH media optimal', '6,0–6,8 (toleran 5,5–7,0)'),
        GuideSpecRow('Media pot/polybag', 'Tanah : Kompos : Sekam bakar (2:1:1)'),
      ],
      actions: [
        'Bila tanah masam (pH < 6,0), tambahkan kapur pertanian/dolomit 2–4 minggu sebelum pindah tanam.',
        'Tancapkan probe Tanah 1–3 di zona perakaran aktif dan kalibrasi batas soil_on serta soil_off dengan media setempat.',
        'Gunakan irigasi terukur pagi atau sore hari; pastikan lubang drainase polybag atau bedengan mengalir lancar.',
      ],
    ),
    GuideTopic(
      code: '04',
      category: 'climate',
      title: 'Cahaya Penuh & Tandon Pompa',
      subtitle: 'Kebutuhan sinar matahari dan keandalan air irigasi',
      badge: 'Tandon >= 20 %',
      icon: 'tank',
      tone: 'blue',
      summary:
          'Cabai rawit menghendaki pencahayaan penuh sepanjang hari pada ketinggian 0–1.000 mdpl. Naungan berlebih menurunkan pembungaan, sementara tandon harus terjaga untuk menyuplai irigasi tetes.',
      specs: [
        GuideSpecRow('Kebutuhan cahaya', 'Sinar matahari penuh (tanpa naungan berat)'),
        GuideSpecRow('Adaptasi lahan', '0–1.000 mdpl'),
        GuideSpecRow('Pengaman tandon', 'Jaga di atas tank_min (>= 20 %)'),
      ],
      actions: [
        'Bersihkan plastik UV atau atap greenhouse secara berkala agar transmisi cahaya tidak terhambat debu.',
        'Periksa level air Tandon Device 2 serta kebersihan saringan dan selang tetes sebelum mengaktifkan mode otomatis.',
        'Atur durasi maksimum pompa (pump_max_run) untuk mencegah over-watering saat sensor atau selang terganggu.',
      ],
    ),
    GuideTopic(
      code: '05',
      category: 'sni',
      title: 'Kelas Mutu & Ukuran SNI 4480:2016',
      subtitle: 'Standar BSN mutu buah segar Capsicum frutescens L.',
      badge: 'SNI 4480:2016',
      icon: 'shield',
      tone: 'green',
      summary:
          'SNI 4480:2016 (revisi SNI 01-4480-1998) mewajibkan cabai segar sehat, utuh, bernas, padat (firm), bersih, bebas hama/penyakit, bebas memar suhu/kelembapan ekstrem, serta warna dan bentuk sesuai varietas.',
      specs: [
        GuideSpecRow('Kelas Super', 'Bebas kerusakan · toleransi salah mutu <= 5%'),
        GuideSpecRow('Kelas 1', 'Cacat ringan <= 5% · total toleransi <= 10%'),
        GuideSpecRow('Kelas 2', 'Kerusakan <= 10% · total toleransi <= 15%'),
        GuideSpecRow('Kode Ukuran Rawit', 'Kode 1 (<= 2 cm) & Kode 2 (2 < 4 cm)'),
      ],
      actions: [
        'Sortir hasil panen terpisah per varietas, kelas mutu (Super, Kelas 1, Kelas 2), dan kode panjang buah.',
        'Cabai rawit umumnya tergolong Kode 1 (<= 2 cm) hingga Kode 2 (2 < 4 cm), dan varietas panjang dapat masuk Kode 3 (4 < 8 cm).',
        'Panen saat tingkat kematangan seragam menggunakan wadah bersih agar buah tidak memar atau tergores.',
      ],
    ),
    GuideTopic(
      code: '06',
      category: 'sni',
      title: 'Keamanan Pangan, Kemasan & Admin',
      subtitle: 'Residu SNI 7313/7387, Permentan 22/2021, dan perawatan alat',
      badge: 'GAP & Label',
      icon: 'info',
      tone: 'neutral',
      summary:
          'Penerapan budidaya hortikultura yang baik (Permentan No. 22 Tahun 2021, sejalan prinsip IndoGAP/SNI 8969) menjamin ketertelusuran produksi, kemasan higienis, serta batas aman residu kimia.',
      specs: [
        GuideSpecRow('Residu pestisida', 'Sesuai BMR SNI 7313'),
        GuideSpecRow('Cemaran logam berat', 'Sesuai batas aman SNI 7387'),
        GuideSpecRow('Label kemasan SNI', 'Nama jenis, kelas, bobot, asal & pengemas'),
      ],
      actions: [
        'Catat setiap aplikasi pupuk dan pengendalian OPT; patuhi jeda waktu aman sebelum panen.',
        'Gunakan kemasan bersih berventilasi agar cabai tidak berembun dan tetap seragam satu mutu per wadah.',
        'Hubungi admin apabila probe tanah/suhu terbaca stagnan, selang tetes tersumbat, tandon bocor, atau pompa tidak merespons.',
      ],
    ),
  ];

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  String _category = 'all';
  final Set<String> _expanded = <String>{'01'};

  List<GuideTopic> get _visibleTopics => _category == 'all'
      ? GuidePage.topics
      : GuidePage.topics.where((t) => t.category == _category).toList();

  void _toggle(String code) {
    setState(() {
      if (_expanded.contains(code)) {
        _expanded.remove(code);
      } else {
        _expanded.add(code);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final topics = _visibleTopics;

    return PageBody(
      children: [
        const PageIntro(
          eyebrow: 'Edukasi / Cabai Rawit',
          title: 'Panduan Cabai Rawit',
          description:
              'Standar lingkungan tumbuh dan mutu panen Capsicum frutescens sesuai SNI 4480:2016 serta praktik hortikultura yang baik.',
        ),
        const SizedBox(height: 14),
        const _ChiliQuickSpecCard(),
        const SizedBox(height: 12),
        _GuideCategoryBar(
          key: const Key('guide-category-filter'),
          selected: _category,
          onSelect: (next) => setState(() {
            _category = next;
            final firstVisible = _visibleTopics.firstOrNull?.code;
            if (firstVisible != null && !_expanded.any((c) => _visibleTopics.any((item) => item.code == c))) {
              _expanded.add(firstVisible);
            }
          }),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < topics.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _GuideTopicCard(
            topic: topics[i],
            expanded: _expanded.contains(topics[i].code),
            onToggle: () => _toggle(topics[i].code),
          ),
        ],
        const SizedBox(height: 14),
        Notice(
          title: 'Rujukan SNI & Kalibrasi Kebun',
          message:
              'Target lingkungan merujuk pedoman budidaya cabai rawit (Kementan/Permentan 22/2021) dan standar mutu buah SNI 4480:2016. Sesuaikan ambang otomatis di Pengaturan setelah kalibrasi media.',
          key: const Key('guide-sni-notice'),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            'Tip: ketuk kartu topik untuk membuka parameter SNI dan langkah lapangan.',
            style: TextStyle(fontSize: 11.5, color: t.muted),
          ),
        ),
      ],
    );
  }
}

class _ChiliQuickSpecCard extends StatelessWidget {
  const _ChiliQuickSpecCard();

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    const specs = GuidePage.quickSpecs;

    Widget cell(int i) {
      final item = specs[i];
      final colors = t.tone(item.tone);
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GrowviaIcon(item.icon, size: 14, color: colors.foreground),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: t.secondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: t.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              item.note,
              style: TextStyle(fontSize: 11, color: t.muted, height: 1.3),
            ),
          ],
        ),
      );
    }

    return FlatCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (scale > 1.35 || constraints.maxWidth < 260) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const GrowviaBadge(
                        'Cabai Rawit · SNI',
                        tone: 'green',
                        dot: true,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'SNI 4480:2016 · Permentan 22/2021',
                        style: TextStyle(fontSize: 11.5, color: t.muted),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    const GrowviaBadge(
                      'Cabai Rawit · SNI',
                      tone: 'green',
                      dot: true,
                    ),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        'SNI 4480:2016',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: t.secondary,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Container(height: 1, color: t.line),
          LayoutBuilder(
            builder: (context, constraints) {
              if (scale > 1.4 || constraints.maxWidth < 250) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < specs.length; i++) ...[
                      if (i > 0) Container(height: 1, color: t.line),
                      cell(i),
                    ],
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: cell(0)),
                        Container(width: 1, color: t.line),
                        Expanded(child: cell(1)),
                      ],
                    ),
                  ),
                  Container(height: 1, color: t.line),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: cell(2)),
                        Container(width: 1, color: t.line),
                        Expanded(child: cell(3)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GuideCategoryBar extends StatelessWidget {
  const _GuideCategoryBar({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final String selected;
  final ValueChanged<String> onSelect;

  static const _items = <(String, String)>[
    ('all', 'Semua'),
    ('climate', 'Iklim & Air'),
    ('sni', 'Mutu SNI'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    Widget segment(String id, String label) {
      final active = selected == id;
      return Semantics(
        button: true,
        selected: active,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(id),
            borderRadius: BorderRadius.circular(8.5),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: active ? t.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(8.5),
                border: Border.all(
                  color: active ? t.green.withValues(alpha: 0.4) : Colors.transparent,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: t.scrim.withValues(alpha: 0.06),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: active ? t.green : t.secondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.soft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (scale > 1.35 || constraints.maxWidth < 270) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  segment(_items[i].$1, _items[i].$2),
                ],
              ],
            );
          }
          return Row(
            children: [
              for (var i = 0; i < _items.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: segment(_items[i].$1, _items[i].$2)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _GuideTopicCard extends StatelessWidget {
  const _GuideTopicCard({
    required this.topic,
    required this.expanded,
    required this.onToggle,
  });

  final GuideTopic topic;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final colors = t.tone(topic.tone);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: colors.foreground.withValues(alpha: 0.25)),
      ),
      child: Text(
        topic.badge,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: colors.foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return FlatCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            child: InkWell(
              key: Key('guide-topic-${topic.code}'),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: GrowviaIconTile(
                        icon: topic.icon,
                        tone: topic.tone,
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                switch (topic.category) {
                                  'climate' =>
                                    topic.icon == 'leaf' || topic.icon == 'tank'
                                        ? 'IRIGASI'
                                        : 'IKLIM',
                                  _ =>
                                    topic.icon == 'shield'
                                        ? 'MUTU PANEN'
                                        : 'GAP & ALAT',
                                },
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: t.muted,
                                ),
                              ),
                              if (scale <= 1.35) badge,
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            topic.title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: t.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            topic.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: t.secondary,
                              height: 1.35,
                            ),
                          ),
                          if (scale > 1.35) ...[const SizedBox(height: 6), badge],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: GrowviaIcon(
                          'chevron-down',
                          size: 16,
                          color: expanded ? t.ink : t.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded) ...[
            Container(height: 1, color: t.line),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    topic.summary,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: t.secondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: t.soft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < topic.specs.length; i++) ...[
                          if (i > 0)
                            Container(
                              height: 1,
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              color: t.line,
                            ),
                          _SpecLine(
                            row: topic.specs[i],
                            stacked: scale > 1.35,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < topic.actions.length; i++) ...[
                    if (i > 0) const SizedBox(height: 7),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.only(top: 7),
                          decoration: BoxDecoration(
                            color: colors.foreground,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            topic.actions[i],
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: t.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecLine extends StatelessWidget {
  const _SpecLine({required this.row, required this.stacked});

  final GuideSpecRow row;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            row.label,
            style: TextStyle(fontSize: 12, color: t.secondary),
          ),
          const SizedBox(height: 2),
          Text(
            row.value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            row.label,
            style: TextStyle(fontSize: 12, color: t.secondary),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: Text(
            row.value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
