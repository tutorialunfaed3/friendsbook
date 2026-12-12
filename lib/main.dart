import 'dart:convert';

import 'package:file_selector_android/file_selector_android.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

const String kAppVersion = '1.0.0';
const String kRepo = 'tutorialunfaed3/friendsbook';
const String kTautanPermanen =
    'https://github.com/tutorialunfaed3/friendsbook/releases/latest/download/friendsbook.apk';

void main() => runApp(const FriendsbookApp());

class FriendsbookApp extends StatelessWidget {
  const FriendsbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Friendsbook',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1877F2)),
        useMaterial3: true,
      ),
      home: const LayarUtama(),
    );
  }
}

class LayarUtama extends StatefulWidget {
  const LayarUtama({super.key});

  @override
  State<LayarUtama> createState() => _LayarUtamaState();
}

class _LayarUtamaState extends State<LayarUtama> {
  late final WebViewController _pengendali;
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    _pengendali = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _memuat = false);
        },
        onNavigationRequest: (permintaan) {
          final url = permintaan.url;
          if (url.contains('wa.me') ||
              url.contains('whatsapp.com') ||
              url.contains('facebook.com/sharer')) {
            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadFlutterAsset('assets/index.html');

    final platform = _pengendali.platform;
    if (platform is AndroidWebViewController) {
      platform.setDomStorageEnabled(true);
      platform.setOnShowFileSelector((params) async {
        final pemilih = FileSelectorAndroid();
        final berkas = await pemilih.getFiles(
          types: [
            XTypeGroup(
              label: 'media',
              extensions: params.acceptTypes
                  .where((t) => t.contains('/'))
                  .map((t) => t.split('/').last.replaceAll('*', ''))
                  .where((e) => e.isNotEmpty)
                  .toList(),
              mimeTypes: params.acceptTypes,
            ),
          ],
        );
        return berkas.map((b) => Uri.file(b.path).toString()).toList();
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _cekPembaruan());
  }

  bool _lebihBaru(String versiJauh, String versiSaya) {
    List<int> pecah(String v) =>
        v.replaceAll('v', '').split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final a = pecah(versiJauh);
    final b = pecah(versiSaya);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  Future<void> _cekPembaruan() async {
    try {
      final tanggapan = await http
          .get(Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'))
          .timeout(const Duration(seconds: 10));
      if (tanggapan.statusCode != 200) return;
      final data = jsonDecode(tanggapan.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] ?? '').toString();
      if (!_lebihBaru(tag, kAppVersion)) return;

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('versi_dilewati') == tag) return;
      if (!mounted) return;

      showDialog<void>(
        context: context,
        builder: (konteks) => AlertDialog(
          title: const Text('🎉 Pembaruan Tersedia'),
          content: Text(
            'Friendsbook versi ${tag.replaceAll('v', '')} sudah rilis '
            '(versi kamu: $kAppVersion).\n\n'
            'Perbarui sekarang supaya dapat fitur terbarunya. '
            'Data akun dan poinmu tetap aman.',
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await prefs.setString('versi_dilewati', tag);
                if (konteks.mounted) Navigator.pop(konteks);
              },
              child: const Text('Lewati Dulu'),
            ),
            FilledButton(
              onPressed: () {
                launchUrl(Uri.parse(kTautanPermanen),
                    mode: LaunchMode.externalApplication);
                Navigator.pop(konteks);
              },
              child: const Text('Perbarui Sekarang'),
            ),
          ],
        ),
      );
    } catch (_) {
      // Tanpa internet: abaikan, aplikasi tetap jalan.
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _pengendali.canGoBack()) {
          await _pengendali.goBack();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              WebViewWidget(controller: _pengendali),
              if (_memuat) const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
      ),
    );
  }
}
