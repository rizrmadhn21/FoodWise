import 'dart:math' as math;

import 'package:flutter/material.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onCompleted});

  final VoidCallback onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  static const _pages = [
    _OnboardingPageData(
      icon: Icons.inventory_2_rounded,
      title: 'Semua Stok, dalam Satu Genggaman',
      description:
          'Catat dan kelola persediaan makanan rumah tangga dengan mudah. '
          'Ketahui apa yang kamu punya kapan saja.',
      accent: Color(0xFFCB722A),
      accentSoft: Color(0xFFF2BD53),
      badgeKiri: 'Kategori',
      ikonBadgeKiri: Icons.category_outlined,
      badgeKanan: 'Stok tercatat',
      ikonBadgeKanan: Icons.check_circle_outline_rounded,
    ),
    _OnboardingPageData(
      icon: Icons.calendar_month_rounded,
      title: 'Jangan Biarkan Makanan Terbuang',
      description:
          'Dapatkan pengingat sebelum makanan kedaluwarsa agar kamu bisa '
          'menggunakannya tepat waktu.',
      accent: Color(0xFF4F83A8),
      accentSoft: Color(0xFFD98278),
      badgeKiri: 'Kalender',
      ikonBadgeKiri: Icons.event_available_outlined,
      badgeKanan: '3 hari lagi',
      ikonBadgeKanan: Icons.notifications_active_outlined,
    ),
    _OnboardingPageData(
      icon: Icons.auto_awesome_rounded,
      title: 'Lebih Cerdas, Lebih Sedikit Sampah',
      description:
          'Manfaatkan AI untuk mengenali makanan dan pantau statistik sampah '
          'makanan agar pengelolaan dapur semakin bijak.',
      accent: Color(0xFF7558A6),
      accentSoft: Color(0xFF38A79B),
      badgeKiri: 'AI Assistant',
      ikonBadgeKiri: Icons.auto_awesome_outlined,
      badgeKanan: 'Statistik',
      ikonBadgeKanan: Icons.query_stats_rounded,
      tampilkanGrafik: true,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _lanjut() {
    if (_index == _pages.length - 1) {
      widget.onCompleted();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  void _kembali() {
    _controller.previousPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_index];
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF4),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/onboarding_background.jpeg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.52, 1],
                colors: [
                  Color(0x12FFFBF4),
                  Color(0x00FFFBF4),
                  Color(0xE6FFFBF4),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                children: [
                  _header(),
                  const SizedBox(height: 4),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (index) => setState(() => _index = index),
                      itemBuilder: (context, index) => _halaman(_pages[index]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: index == _index ? 24 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: index == _index
                              ? page.accent
                              : const Color(0xFFB9B7AF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (_index > 0) ...[
                        SizedBox(
                          width: 52,
                          height: 52,
                          child: OutlinedButton(
                            onPressed: _kembali,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: const Color(0xFF34352F),
                              backgroundColor: const Color(0xF7FFFFFF),
                              side: const BorderSide(color: Color(0xFFD8D6CE)),
                              shape: const CircleBorder(),
                            ),
                            child: const Icon(Icons.arrow_back_rounded),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: _lanjut,
                            style: FilledButton.styleFrom(
                              backgroundColor: page.accent,
                              foregroundColor: Colors.white,
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            icon: Icon(
                              _index == _pages.length - 1
                                  ? Icons.arrow_forward_rounded
                                  : Icons.east_rounded,
                              size: 19,
                            ),
                            label: Text(
                              _index == _pages.length - 1
                                  ? 'Mulai'
                                  : 'Lanjutkan',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xEFFFFFFF),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 38,
                height: 38,
                child: Image.asset(
                  'assets/images/foodwise_bag_logo.png',
                  fit: BoxFit.contain,
                  semanticLabel: 'Logo FoodWise',
                ),
              ),
              const SizedBox(width: 5),
              const Text(
                'FoodWise',
                style: TextStyle(
                  color: Color(0xFF28683A),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: widget.onCompleted,
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF3E403A),
            backgroundColor: const Color(0xEFFFFFFF),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: const Text(
            'Lewati',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _halaman(_OnboardingPageData page) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 390;
        final titleSize = constraints.maxWidth < 360 ? 27.0 : 31.0;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              Expanded(
                flex: compact ? 5 : 6,
                child: _ilustrasi(page, compact: compact),
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Text(
                  page.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFF262823),
                    fontSize: titleSize,
                    fontWeight: FontWeight.w800,
                    height: 1.08,
                    letterSpacing: -0.9,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Text(
                  page.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: const Color(0xFF62645D),
                    fontSize: compact ? 15 : 16,
                    height: 1.4,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              SizedBox(height: compact ? 6 : 12),
            ],
          ),
        );
      },
    );
  }

  Widget _ilustrasi(_OnboardingPageData page, {required bool compact}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 310.0);
        final height = math.min(constraints.maxHeight, 250.0);
        final circleSize = math.min(width * 0.58, height * 0.76);
        final iconSize = circleSize * 0.55;

        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Container(
                  width: circleSize,
                  height: circleSize,
                  decoration: BoxDecoration(
                    color: page.accentSoft.withValues(alpha: 0.25),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: circleSize * 0.68,
                  height: circleSize * 0.68,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [page.accent, page.accentSoft],
                    ),
                    borderRadius: BorderRadius.circular(circleSize * 0.25),
                    boxShadow: [
                      BoxShadow(
                        color: page.accent.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Icon(page.icon, color: Colors.white, size: iconSize),
                ),
                Positioned(
                  top: height * 0.17,
                  left: 0,
                  child: _badge(
                    page.ikonBadgeKiri,
                    page.badgeKiri,
                    page.accent,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: height * 0.34,
                  child: _badge(
                    page.ikonBadgeKanan,
                    page.badgeKanan,
                    page.accentSoft,
                  ),
                ),
                if (page.tampilkanGrafik)
                  Positioned(
                    right: width * 0.12,
                    bottom: height * 0.05,
                    child: _grafikMini(page),
                  ),
                if (!compact && !page.tampilkanGrafik)
                  Positioned(
                    left: width * 0.17,
                    bottom: height * 0.08,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: page.accentSoft,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _badge(IconData icon, String text, Color color) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 158),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xF7FFFFFF),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF292820).withValues(alpha: 0.09),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF42433E),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grafikMini(_OnboardingPageData page) {
    final barColors = [page.accent, page.accentSoft, const Color(0xFFF0C24F)];
    return Container(
      width: 82,
      height: 57,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xF7FFFFFF),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF292820).withValues(alpha: 0.1),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < barColors.length; index++)
            Container(
              width: 12,
              height: 16.0 + (index * 7),
              decoration: BoxDecoration(
                color: barColors[index],
                borderRadius: BorderRadius.circular(5),
              ),
            ),
        ],
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.icon,
    required this.title,
    required this.description,
    required this.accent,
    required this.accentSoft,
    required this.badgeKiri,
    required this.ikonBadgeKiri,
    required this.badgeKanan,
    required this.ikonBadgeKanan,
    this.tampilkanGrafik = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accent;
  final Color accentSoft;
  final String badgeKiri;
  final IconData ikonBadgeKiri;
  final String badgeKanan;
  final IconData ikonBadgeKanan;
  final bool tampilkanGrafik;
}
