import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const RagApp());

const String kBaseUrl = 'http://localhost:8000';

class RagApp extends StatelessWidget {
  const RagApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gemini RAG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const RagHomePage(),
    );
  }
}

class RagHomePage extends StatefulWidget {
  const RagHomePage({super.key});

  @override
  State<RagHomePage> createState() => _RagHomePageState();
}

class _RagHomePageState extends State<RagHomePage> {
  String? _uploadedFileName;
  bool _uploading = false;
  String? _uploadStatus;

  final _questionController = TextEditingController();
  bool _asking = false;
  String? _answer;
  List<String> _sources = [];

  Future<void> _pickAndUpload() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.isEmpty) return;

    final picked = result.files.first;
    setState(() {
      _uploading = true;
      _uploadStatus = null;
      _uploadedFileName = picked.name;
    });

    try {
      final uri = Uri.parse('$kBaseUrl/upload');
      final req = http.MultipartRequest('POST', uri)
        ..files.add(await http.MultipartFile.fromPath('file', picked.path!));
      final streamed = await req.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) {
        final msg = jsonDecode(body)['message'] as String;
        setState(() => _uploadStatus = 'Done: $msg');
      } else {
        final detail = jsonDecode(body)['detail'] ?? 'Upload failed';
        setState(() => _uploadStatus = 'Error: $detail');
      }
    } catch (e) {
      setState(() => _uploadStatus = 'Error: $e');
    } finally {
      setState(() => _uploading = false);
    }
  }

  Future<void> _askQuestion() async {
    final question = _questionController.text.trim();
    if (question.isEmpty) return;
    setState(() {
      _asking = true;
      _answer = null;
      _sources = [];
    });
    try {
      final uri = Uri.parse('$kBaseUrl/ask');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'question': question}),
      );
      final data = jsonDecode(resp.body);
      if (resp.statusCode == 200) {
        setState(() {
          _answer = data['answer'] as String;
          _sources = List<String>.from(data['sources'] ?? []);
        });
      } else {
        setState(() => _answer = 'Error: ${data["detail"] ?? "Unknown"}');
      }
    } catch (e) {
      setState(() => _answer = 'Error: $e');
    } finally {
      setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: cs.primary,
        foregroundColor: cs.onPrimary,
        title: const Text('Gemini RAG'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _uploadCard(context),
            const SizedBox(height: 16),
            _askCard(context),
            const SizedBox(height: 16),
            if (_answer != null) _answerCard(context, cs),
          ],
        ),
      ),
    );
  }

  Widget _uploadCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step 1 — Upload PDF',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _uploading ? null : _pickAndUpload,
              icon: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file),
              label: Text(_uploading ? 'Uploading...' : 'Pick a PDF'),
            ),
            if (_uploadedFileName != null) ...[
              const SizedBox(height: 8),
              Text(
                'File: $_uploadedFileName',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
            if (_uploadStatus != null) ...[
              const SizedBox(height: 8),
              Text(_uploadStatus!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _askCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Step 2 — Ask a Question',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _questionController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'What is this document about?',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _askQuestion(),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _asking ? null : _askQuestion,
              icon: _asking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: Text(_asking ? 'Thinking...' : 'Ask'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _answerCard(BuildContext context, ColorScheme cs) {
    return Card(
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Answer',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: cs.onSecondaryContainer),
            ),
            const SizedBox(height: 8),
            Text(_answer!, style: TextStyle(color: cs.onSecondaryContainer)),
            if (_sources.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Sources',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: cs.onSecondaryContainer,
                ),
              ),
              const SizedBox(height: 4),
              for (final s in _sources)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '- $s',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSecondaryContainer,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
