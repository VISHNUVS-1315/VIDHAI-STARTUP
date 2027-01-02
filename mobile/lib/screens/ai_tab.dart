import 'package:flutter/material.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import 'float_page.dart';

/// One conversation. Kept in memory only until an AI service is connected.
class Chat {
  final messages = <({bool mine, String text})>[];
  String get title =>
      messages.isEmpty ? tr('new_chat') : messages.first.text;
}

class AiTab extends StatefulWidget {
  const AiTab({super.key, required this.chats});

  /// Owned by the caller so chats survive switching tabs. Newest first.
  final List<Chat> chats;

  @override
  State<AiTab> createState() => _AiTabState();
}

class _AiTabState extends State<AiTab> {
  final _input = TextEditingController();
  late var _chat =
      widget.chats.isEmpty ? _create() : widget.chats.first;

  Chat _create() {
    final chat = Chat();
    widget.chats.insert(0, chat);
    return chat;
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send([String? suggestion]) {
    final text = (suggestion ?? _input.text).trim();
    if (text.isEmpty) return;
    _input.clear();
    setState(() {
      // TODO: call the AI service here and add its reply instead.
      _chat.messages.add((mine: true, text: text));
      _chat.messages.add((mine: false, text: tr('ai_soon')));
    });
  }

  Widget _sidebar(BuildContext context) => Drawer(
        backgroundColor: Colors.white.withAlpha(240),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: Text(tr('new_chat')),
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  if (_chat.messages.isNotEmpty) _chat = _create();
                });
              },
            ),
            const SizedBox(height: 12),
            for (final c in widget.chats)
              ListTile(
                selected: c == _chat,
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(c.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _chat = c);
                },
              ),
          ],
        ),
      );

  Widget _bubble(({bool mine, String text}) m) => Align(
        alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: m.mine ? primaryGreen : Colors.white.withAlpha(235),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(m.text,
              style: TextStyle(color: m.mine ? Colors.white : deepGreen)),
        ),
      );

  Widget _empty() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Logo(size: 84),
              const SizedBox(height: 14),
              FloatTitle(tr('ask_anything')),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final key in ['ask_pest', 'ask_water', 'ask_price'])
                    ActionChip(
                      label: Text(tr(key)),
                      onPressed: () => _send(tr(key)),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        drawer: Builder(builder: _sidebar),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Builder(
                  builder: (context) => Row(children: [
                    CrystalButton(
                      icon: Icons.menu_rounded,
                      tooltip: tr('chats'),
                      onPressed: () => Scaffold.of(context).openDrawer(),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(child: FloatTitle('Valanji AI')),
                  ]),
                ),
              ),
              Expanded(
                child: _chat.messages.isEmpty
                    ? _empty()
                    : ListView(
                        reverse: true,
                        padding: const EdgeInsets.all(14),
                        children: [
                          for (final m in _chat.messages.reversed) _bubble(m),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                child: Glass(
                  padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: InputDecoration(
                          hintText: tr('message'),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: tr('send'),
                      icon: const Icon(Icons.arrow_upward_rounded),
                      onPressed: _send,
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      );
}
