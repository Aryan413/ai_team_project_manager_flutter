import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/backend_service.dart';

class AskProjectScreen extends StatefulWidget {
  final ProjectModel project;
  const AskProjectScreen({super.key, required this.project});

  @override
  State<AskProjectScreen> createState() => _AskProjectScreenState();
}

class _AskProjectScreenState extends State<AskProjectScreen> {
  final _service = BackendService();
  final _questionCtrl = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  bool _sending = false;

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendQuestion() async {
    final q = _questionCtrl.text.trim();
    if (q.isEmpty || _sending) return;

    setState(() {
      _messages.add({'role': 'user', 'text': q});
      _questionCtrl.clear();
      _sending = true;
    });

    try {
      final res = await _service.askProject(
        projectId: widget.project.projectId,
        question: q,
      );
      final sources = (res['sources'] as List?)?.join(', ');
      setState(() {
        _messages.add({
          'role': 'ai',
          'text': res['answer'] ?? 'No answer returned.',
          'sources': sources,
        });
      });
    } catch (e) {
      setState(() {
        _messages.add({'role': 'error', 'text': '$e'});
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ask Your Project (RAG)')),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Upload a proposal PDF/TXT on the project screen, then ask questions grounded in your document.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final msg = _messages[i];
                      final isUser = msg['role'] == 'user';
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Card(
                          color: isUser
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(msg['text'] as String),
                                if (msg['sources'] != null &&
                                    (msg['sources'] as String).isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Sources: ${msg['sources']}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _questionCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Ask about features, deliverables, stack...',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _sendQuestion(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _sendQuestion,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
