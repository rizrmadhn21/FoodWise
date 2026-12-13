import 'dart:io';

import 'package:flutter/material.dart';

import '../services/food_ai_service.dart';
import 'ai_scan_result_screen.dart';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

class FoodAIChatScreen extends StatefulWidget {
  const FoodAIChatScreen({super.key, this.scanResult, this.scanImagePath});

  final FoodAIResult? scanResult;
  final String? scanImagePath;

  @override
  State<FoodAIChatScreen> createState() => _FoodAIChatScreenState();
}

class _FoodAIChatScreenState extends State<FoodAIChatScreen> {
  final FoodAIService _aiService = FoodAIService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [];
  final List<Map<String, String>> _history = [];

  bool _isSending = false;

  bool get _hasScanContext => widget.scanResult != null;

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _buildScanIntroduction() {
    final result = widget.scanResult!;
    final sections = <String>[result.message.trim()];

    if (result.isFoodRelated && result.items.isNotEmpty) {
      sections
        ..add('')
        ..add('**Makanan yang berhasil dikenali**');

      for (final item in result.items) {
        sections
          ..add('')
          ..add('- 🍎 **${item.name}** · ${item.categorySuggestion}');

        if (item.visibleCondition.isNotEmpty) {
          sections.add('- 👀 **Kondisi terlihat:** ${item.visibleCondition}');
        }

        if (item.storageAdvice.isNotEmpty) {
          sections.add('- 🧊 **Saran penyimpanan:** ${item.storageAdvice}');
        }
      }

      sections
        ..add('')
        ..add('Kamu bisa bertanya lebih lanjut tentang makanan ini.');
    }

    return sections.join('\n');
  }

  Widget _buildScanImagePreview() {
    final theme = Theme.of(context);
    final imagePath = widget.scanImagePath;

    if (imagePath == null || imagePath.isEmpty) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: SizedBox(
          width: 340,
          height: 220,
          child: Image.file(
            File(imagePath),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Center(
              child: Icon(
                Icons.broken_image_outlined,
                color: theme.colorScheme.onSurfaceVariant,
                size: 36,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _buildFoodContext() {
    final result = widget.scanResult;

    if (result == null) return null;

    String shorten(String value) {
      return value.length > 100 ? value.substring(0, 100) : value;
    }

    final buffer = StringBuffer()
      ..writeln('Hasil Scan FoodWise:')
      ..writeln('Relevan dengan makanan: ${result.isFoodRelated}')
      ..writeln('Analisis: ${shorten(result.message)}');

    for (final item in result.items.take(5)) {
      buffer
        ..writeln('Nama: ${shorten(item.name)}')
        ..writeln('Kategori: ${shorten(item.categorySuggestion)}')
        ..writeln('Kondisi: ${shorten(item.visibleCondition)}')
        ..writeln('Penyimpanan: ${shorten(item.storageAdvice)}');
    }

    final context = buffer.toString();
    return context.length > 3000 ? context.substring(0, 3000) : context;
  }

  String _formatAssistantMessage(String message) {
    var text = message.trim().replaceAll('\r\n', '\n');
    // Beberapa respons mengirim escape newline sebagai teks literal ("\\n").
    // Ubah ke baris baru sebelum Markdown diproses agar list tidak menumpuk.
    text = text
        .replaceAll(RegExp(r'\\+r\\+n'), '\n')
        .replaceAll(RegExp(r'\\+n'), '\n')
        .replaceAll(RegExp(r'\\+r'), '\n');
    if (text.isEmpty) return text;

    final sectionPattern = RegExp(
      r'\b(Bahan(?:-bahan)?|Cara membuat|Cara memasak|Langkah(?:-langkah)?(?:\s+memasak)?|Tips|Catatan|Penyimpanan):\s*',
      caseSensitive: false,
    );
    final sections = sectionPattern.allMatches(text).toList();
    final hasIngredients = sections.any(
      (section) => section.group(1)!.toLowerCase().startsWith('bahan'),
    );
    final hasPreparation = sections.any((section) {
      final title = section.group(1)!.toLowerCase();
      return title.startsWith('cara membuat') ||
          title.startsWith('cara memasak') ||
          title.startsWith('langkah');
    });

    if (hasIngredients && hasPreparation) {
      final output = <String>[];
      final introduction = text.substring(0, sections.first.start).trim();
      if (introduction.isNotEmpty) output.add(introduction);

      for (var index = 0; index < sections.length; index++) {
        final section = sections[index];
        final end = index + 1 < sections.length
            ? sections[index + 1].start
            : text.length;
        final title = section.group(1)!;
        var content = text.substring(section.end, end).trim();
        output
          ..add('')
          ..add('**$title**');

        if (title.toLowerCase().startsWith('bahan')) {
          final alreadyListed = RegExp(
            r'^\s*[-*]\s+',
            multiLine: true,
          ).hasMatch(content);
          final ingredients = alreadyListed
              ? content
                    .split('\n')
                    .map(
                      (ingredient) =>
                          ingredient.replaceFirst(RegExp(r'^\s*[-*]\s*'), ''),
                    )
                    .where((ingredient) => ingredient.trim().isNotEmpty)
              : content
                    .split(
                      RegExp(
                        r',\s*(?=(?:\d+(?:[-–]\d+)?\s|garam\b|merica\b))',
                        caseSensitive: false,
                      ),
                    )
                    .map((ingredient) => ingredient.trim())
                    .where((ingredient) => ingredient.isNotEmpty);
          output.addAll(ingredients.map((ingredient) => '- $ingredient'));
        } else if (title.toLowerCase().startsWith('cara membuat') ||
            title.toLowerCase().startsWith('cara memasak') ||
            title.toLowerCase().startsWith('langkah')) {
          content = content.replaceAllMapped(
            RegExp(r'\s+(?=\d+[.)]\s+)'),
            (_) => '\n',
          );
          final steps = content
              .split('\n')
              .map(
                (step) =>
                    step.replaceFirst(RegExp(r'^\s*\d+[.)]\s*'), '').trim(),
              )
              .where((step) => step.isNotEmpty);
          var nomorLangkah = 1;
          output.addAll(steps.map((step) => '${nomorLangkah++}. $step'));
        } else {
          output.add(content);
        }
      }

      return output.join('\n').trim();
    }

    var formatted = text.replaceAllMapped(
      RegExp(r'\s+(\d+[.)])\s+'),
      (match) => '\n${match.group(1)} ',
    );
    formatted = formatted.replaceAllMapped(
      RegExp(r'([.!?])\s+(?=[A-ZÀ-Þ])'),
      (match) => '${match.group(1)}\n\n',
    );
    formatted = formatted.replaceAllMapped(
      RegExp(
        r'\s+(?=(?:Tekstur|Warna|Tanggal(?:/Riwayat simpan)?|Kondisi(?: terlihat)?|Saran penyimpanan|Makanan yang berhasil dikenali):)',
        caseSensitive: false,
      ),
      (_) => '\n',
    );
    formatted = formatted.replaceAllMapped(
      RegExp(
        r'^([ \t]*(?:(?:\d+[.)]|[-*])\s*)?)(Tekstur|Warna|Tanggal(?:/Riwayat simpan)?|Kondisi(?: terlihat)?|Saran penyimpanan|Makanan yang berhasil dikenali|Bahan(?:-bahan)?|Cara membuat|Cara memasak|Langkah(?:-langkah)?(?:\s+memasak)?|Tips|Catatan|Penyimpanan):',
        caseSensitive: false,
        multiLine: true,
      ),
      (match) => '${match.group(1)}**${match.group(2)}:**',
    );

    return formatted.trim();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage([String? presetMessage]) async {
    final message = (presetMessage ?? _messageController.text).trim();

    if (message.isEmpty || _isSending) return;

    setState(() {
      _isSending = true;
      _messages.add(_ChatMessage(text: message, isUser: true));
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      final response = await _aiService.sendMessage(
        message: message,
        history: List<Map<String, String>>.from(_history),
        foodContext: _buildFoodContext(),
      );

      if (!mounted) return;

      _history
        ..add({'role': 'user', 'text': message})
        ..add({'role': 'model', 'text': response.message});

      // Batasi riwayat percakapan agar request tetap ringan.
      while (_history.length > 20) {
        _history.removeRange(0, 2);
      }

      setState(() {
        _messages.add(
          _ChatMessage(
            text: _formatAssistantMessage(response.message),
            isUser: false,
          ),
        );
        _isSending = false;
      });
    } on FoodAIException catch (error) {
      if (!mounted) return;

      setState(() {
        _messages.add(_ChatMessage(text: error.message, isUser: false));
        _isSending = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _messages.add(
          const _ChatMessage(
            text: 'Terjadi kesalahan. Silakan coba kirim pesan kembali.',
            isUser: false,
          ),
        );
        _isSending = false;
      });
    }

    _scrollToBottom();
  }

  Future<void> _bukaHasilScan() async {
    final result = widget.scanResult;

    if (result == null || !result.isFoodRelated || result.items.isEmpty) {
      return;
    }

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AIScanResultScreen(result: result)),
    );
  }

  Widget _buildBubble(_ChatMessage message) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isUser
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: MarkdownBody(
          data: message.text,
          selectable: true,
          styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
            p: theme.textTheme.bodyMedium?.copyWith(
              color: isUser ? colors.onPrimaryContainer : colors.onSurface,
              height: 1.5,
            ),
            h1: theme.textTheme.titleLarge?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
            h2: theme.textTheme.titleMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
            h3: theme.textTheme.titleSmall?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
            strong: theme.textTheme.bodyMedium?.copyWith(
              color: isUser ? colors.onPrimaryContainer : colors.onSurface,
              fontWeight: FontWeight.bold,
            ),
            listBullet: theme.textTheme.bodyMedium?.copyWith(
              color: isUser ? colors.onPrimaryContainer : colors.onSurface,
            ),
            blockSpacing: 12,
            listIndent: 20,
            pPadding: EdgeInsets.zero,
          ),
        ),
      ),
    );
  }

  Widget _buildGreeting() {
    final theme = Theme.of(context);

    const suggestions = [
      'Bagaimana cara menyimpan sayuran?',
      'Berapa lama telur bertahan di kulkas?',
      'Beri aku ide resep sederhana.',
      'Bagaimana mengurangi sampah makanan?',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Icon(Icons.auto_awesome, size: 44, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text(
          'Halo! Ada yang ingin kamu tanyakan?',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Aku bisa membantu seputar makanan, penyimpanan, '
          'kedaluwarsa, pengurangan limbah, dan resep.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Text('Coba tanyakan:', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        ...suggestions.map(
          (suggestion) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ActionChip(
              label: Text(suggestion),
              onPressed: _isSending ? null : () => _sendMessage(suggestion),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Asisten AI'), centerTitle: true),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  if (_hasScanContext) ...[
                    _buildScanImagePreview(),
                    _buildBubble(
                      _ChatMessage(
                        text: _buildScanIntroduction(),
                        isUser: false,
                      ),
                    ),
                    if (widget.scanResult!.isFoodRelated &&
                        widget.scanResult!.items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: OutlinedButton.icon(
                          onPressed: _bukaHasilScan,
                          icon: const Icon(Icons.add_shopping_cart),
                          label: const Text(
                            'Lihat hasil Scan & Tambah ke Stok',
                          ),
                        ),
                      ),
                  ] else
                    _buildGreeting(),
                  ..._messages.map(_buildBubble),
                  if (_isSending)
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      enabled: !_isSending,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Tanyakan seputar makanan...',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _isSending ? null : _sendMessage,
                    icon: const Icon(Icons.send),
                    tooltip: 'Kirim pesan',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatMessage {
  const _ChatMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}
