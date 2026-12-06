// "Compose" input window for the mobile remote page.
//
// Instead of guessing keystrokes from a hidden text field (fragile with
// pinyin / predictive text / autocorrect), the user types the whole text in a
// normal, visible text box on the phone, edits it freely with the local IME,
// then taps Send: the text is sent to the remote in one go via
// `sessionInputString`. Newlines are sent as Enter. A few fixed keys
// (Backspace, Enter, Tab, arrows) are sent directly.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/common.dart';

Future<void> showComposeInputSheet(
    BuildContext context, SessionID sessionId, InputModel inputModel) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) =>
        _ComposeInputSheet(sessionId: sessionId, inputModel: inputModel),
  );
}

class _ComposeInputSheet extends StatefulWidget {
  final SessionID sessionId;
  final InputModel inputModel;
  const _ComposeInputSheet(
      {required this.sessionId, required this.inputModel});

  @override
  State<_ComposeInputSheet> createState() => _ComposeInputSheetState();
}

class _ComposeInputSheetState extends State<_ComposeInputSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _enterAfterSend = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _key(String vk) {
    HapticFeedback.selectionClick();
    widget.inputModel.inputKey(vk);
  }

  void _send() {
    final text = _controller.text;
    if (text.isEmpty && !_enterAfterSend) return;
    // Send line by line; each newline becomes an Enter key press.
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].isNotEmpty) {
        bind.sessionInputString(sessionId: widget.sessionId, value: lines[i]);
      }
      if (i < lines.length - 1) widget.inputModel.inputKey('VK_RETURN');
    }
    if (_enterAfterSend) widget.inputModel.inputKey('VK_RETURN');
    HapticFeedback.lightImpact();
    _controller.clear();
    setState(() {});
    _focus.requestFocus();
  }

  Widget _keyButton(String label, String vk, {IconData? icon}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 8),
            minimumSize: const Size(0, 36),
          ),
          onPressed: () => _key(vk),
          child: icon != null
              ? Icon(icon, size: 18)
              : Text(label, style: const TextStyle(fontSize: 13)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('输入窗口',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  const Text('发送后按回车', style: TextStyle(fontSize: 13)),
                  Switch(
                    value: _enterAfterSend,
                    onChanged: (v) => setState(() => _enterAfterSend = v),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                minLines: 2,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                // Typing commands / code: no curly quotes or em dashes.
                smartQuotesType: SmartQuotesType.disabled,
                smartDashesType: SmartDashesType.disabled,
                decoration: const InputDecoration(
                  hintText: '在这里打好整段文字（中文也可以），再点发送',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _keyButton('退格', 'VK_BACK', icon: Icons.backspace_outlined),
                  _keyButton('回车', 'VK_RETURN',
                      icon: Icons.keyboard_return),
                  _keyButton('Tab', 'VK_TAB'),
                  _keyButton('←', 'VK_LEFT', icon: Icons.arrow_back),
                  _keyButton('→', 'VK_RIGHT', icon: Icons.arrow_forward),
                  _keyButton('↑', 'VK_UP', icon: Icons.arrow_upward),
                  _keyButton('↓', 'VK_DOWN', icon: Icons.arrow_downward),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _controller.text.isEmpty
                          ? null
                          : () {
                              _controller.clear();
                              setState(() {});
                            },
                      child: const Text('清空'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.send),
                      label: const Text('发送到电脑'),
                      onPressed: _controller.text.isEmpty && !_enterAfterSend
                          ? null
                          : _send,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
