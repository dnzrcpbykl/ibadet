import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const pine = Color(0xff103f35);
const mint = Color(0xffdfede5);
const cream = Color(0xfff8f6f0);
const gold = Color(0xfff3cc8b);
const ink = Color(0xff162c25);
const muted = Color(0xff53655d);
const line = Color(0xffe4e7dc);
const sand = Color(0xfff6e7d1);
const clay = Color(0xff784821);
const lilac = Color(0xffede9f6);
const iris = Color(0xff55466d);
const appTitle = 'İbadet';

ThemeData makeTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: pine,
    surface: Colors.white,
  ).copyWith(primary: pine, onSurface: ink, secondaryContainer: mint);
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: cream,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: cream,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: ink,
        fontFamily: 'Manrope',
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -.6,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xfffdfcf8),
      indicatorColor: mint,
      elevation: 1,
      height: 67,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected) ? pine : muted,
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: Color(0xffbccbc0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      side: const BorderSide(color: line),
      backgroundColor: const Color(0xfffdfcf8),
      selectedColor: mint,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      labelStyle: const TextStyle(
        color: pine,
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    ),
    dividerTheme: const DividerThemeData(color: line),
  );
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.tint = Colors.white,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: tint,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x070d3027),
          blurRadius: 12,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: child,
  );
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}

class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.onRefresh});
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 25),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    );
    return SafeArea(
      top: false,
      child: onRefresh == null
          ? list
          : RefreshIndicator(onRefresh: onRefresh!, child: list),
    );
  }
}

class DetailPage extends StatelessWidget {
  const DetailPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
  });
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: actions),
    body: PageList(children: children),
  );
}

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.tint = mint,
    this.iconColor = pine,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color tint;
  final Color iconColor;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
    leading: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 21, color: iconColor),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    subtitle: subtitle == null
        ? null
        : Text(subtitle!, style: const TextStyle(color: muted, fontSize: 12)),
    trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: muted),
    onTap: onTap,
  );
}

class FeatureBanner extends StatelessWidget {
  const FeatureBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.tint = mint,
    this.foreground = pine,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        colors: [tint, Color.lerp(tint, Colors.white, .38)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Row(
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .74),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: foreground, size: 24),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 12,
                    height: 1.45,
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

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    height: size,
    width: size,
    decoration: BoxDecoration(
      color: pine,
      borderRadius: BorderRadius.circular(size * .25),
    ),
    child: CustomPaint(painter: ArchPainter()),
  );
}

class ArchPainter extends CustomPainter {
  ArchPainter({this.watermark = false});
  final bool watermark;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s / 100);
    final arch = Path()
      ..moveTo(25, 76)
      ..lineTo(25, 53)
      ..cubicTo(25, 39, 39, 32, 50, 20)
      ..cubicTo(61, 32, 75, 39, 75, 53)
      ..lineTo(75, 76);
    canvas.drawPath(
      arch,
      Paint()
        ..color = watermark
            ? gold.withValues(alpha: .22)
            : const Color(0xfff7f4e8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = watermark ? 1.3 : 4.4
        ..strokeCap = StrokeCap.round,
    );
    final star = Path()
      ..moveTo(50, 43)
      ..quadraticBezierTo(52, 55, 62, 57)
      ..quadraticBezierTo(52, 59, 50, 71)
      ..quadraticBezierTo(48, 59, 38, 57)
      ..quadraticBezierTo(48, 55, 50, 43)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = watermark ? gold.withValues(alpha: .18) : gold,
    );
  }

  @override
  bool shouldRepaint(covariant ArchPainter oldDelegate) =>
      oldDelegate.watermark != watermark;
}

void openPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void notice(BuildContext context, String message) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(message)));

Future<void> external(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Show a visible fallback if the device has no handler.
  }
  if (context.mounted) notice(context, 'Bağlantı açılamadı.');
}

Future<void> shareText(BuildContext context, String text) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
  try {
    await Share.share(text, sharePositionOrigin: origin);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) notice(context, 'Metin panoya kopyalandı.');
  }
}

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  String label = '',
  bool multiline = false,
  bool numeric = false,
}) async {
  String value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        decoration: InputDecoration(labelText: label.isEmpty ? null : label),
        keyboardType: numeric
            ? TextInputType.number
            : (multiline ? TextInputType.multiline : TextInputType.text),
        maxLines: multiline ? 4 : 1,
        onChanged: (text) => value = text,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, value.trim()),
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
}

Uri mapSearch(String query) =>
    Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
