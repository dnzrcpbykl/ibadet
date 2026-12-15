import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'alerts.dart';
import 'model.dart';
import 'ui.dart';

class PrivacyPage extends StatefulWidget {
  const PrivacyPage(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  bool _busy = false;
  static final _published = Uri.tryParse(
    const String.fromEnvironment('PRIVACY_URL'),
  );

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Verilerim',
    children: [
      const FeatureBanner(
        icon: Icons.lock_outline,
        title: 'Kişisel kayıtların',
        subtitle:
            'Oruç, namaz, dua notu ve hatim bilgileri cihazında saklanır.',
      ),
      const Section('Veri işlemleri'),
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ListTile(
              enabled: !_busy,
              leading: const Icon(Icons.file_upload_outlined),
              title: const Text('Kayıtları dışa aktar'),
              subtitle: const Text(
                'Kişisel kayıt ve ayarlarını JSON dosyası olarak paylaş.',
              ),
              onTap: _export,
            ),
            const Divider(height: 1),
            ListTile(
              enabled: !_busy,
              leading: const Icon(
                Icons.delete_outline,
                color: Color(0xffa74637),
              ),
              title: const Text('Cihazdaki verileri sil'),
              subtitle: const Text(
                'Kayıtları, ayarları ve indirilen ayet seslerini kaldır.',
              ),
              onTap: _erase,
            ),
          ],
        ),
      ),
      if (_busy) const LinearProgressIndicator(),
      const Section('Çevrimiçi hizmetler'),
      const Surface(
        child: Text(
          'Namaz vakitleri için seçtiğin şehir ve varsa ilçe AlAdhan’a gönderilir. Kur’an metni ve sesi Al Quran Cloud ile ses sağlayıcısından alınır. Harita veya kaynak bağlantılarını açtığında ilgili hizmetin uygulaması ya da sitesi açılır. Paylaşma işlemi, seçtiğin dosyayı ve bilgiyi telefonun paylaşım menüsüne gönderir.',
        ),
      ),
      if (_published case final Uri url
          when url.scheme == 'https' && url.host.isNotEmpty)
        TextButton.icon(
          onPressed: () => external(context, url),
          icon: const Icon(Icons.open_in_new_rounded),
          label: const Text('Yayımlanan gizlilik politikasını aç'),
        ),
    ],
  );

  Future<void> _export() async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    final content = const JsonEncoder.withIndent(
      '  ',
    ).convert(widget.state.exportPersonalData());
    setState(() => _busy = true);
    try {
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(content)),
            mimeType: 'application/json',
          ),
        ],
        fileNameOverrides: ['ibadet-kayitlarim.json'],
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (mounted) notice(context, 'Kayıt dosyası paylaşılamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _erase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cihazdaki veriler silinsin mi?'),
        content: const Text(
          'Bu işlem geri alınamaz. Oruç ve namaz kayıtların, kişisel notların, ayarların ve indirdiğin ayet sesleri silinir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verileri sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final support = await getApplicationSupportDirectory();
      final recitations = Directory('${support.path}/recitation');
      if (await recitations.exists()) await recitations.delete(recursive: true);
      await widget.state.clearLocalData();
      await widget.alerts.sync(widget.state);
      if (mounted) {
        notice(context, 'Cihazdaki veriler ve hatırlatıcılar silindi.');
      }
    } catch (_) {
      if (mounted) {
        notice(context, 'Silme işlemi tamamlanamadı. Tekrar deneyebilirsin.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
