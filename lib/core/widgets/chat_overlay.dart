import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../../viewmodels/trip_chat.dart';

class ChatRoutes extends NavigatorObserver {
  final visible = ValueNotifier(true);
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      visible.value =
          topRoute is PageRoute &&
          !const {
            '/login',
            '/register',
            '/splash',
          }.contains(topRoute.settings.name);
    });
  }
}

class ChatOverlay extends StatefulWidget {
  const ChatOverlay({
    super.key,
    required this.routes,
    required this.chat,
    required this.child,
  });
  static ValueChanged<bool>? previewListener(BuildContext context) =>
      context.findAncestorStateOfType<_ChatOverlayState>()?._onPreview;

  final ChatRoutes routes;
  final TripChat chat;
  final Widget child;
  @override
  State<ChatOverlay> createState() => _ChatOverlayState();
}

class _ChatOverlayState extends State<ChatOverlay> {
  Offset? position;
  bool _previewVisible = false;

  void _onPreview(bool visible) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _previewVisible != visible) {
        setState(() => _previewVisible = visible);
      }
    });
  }
  void open() {
    final nav = widget.routes.navigator;
    if (!widget.chat.signedIn || nav?.overlay == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: nav!.overlay!.context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .92,
          child: ChatPanel(chat: widget.chat),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final origin =
        position ??
        Offset(size.width - 70 - safe.right, size.height - 158 - safe.bottom);
    final offset = Offset(
      origin.dx.clamp(
        safe.left + 4,
        (size.width - 58 - safe.right).clamp(safe.left + 4, double.infinity),
      ),
      origin.dy.clamp(
        safe.top + 4,
        (size.height - 58 - safe.bottom).clamp(safe.top + 4, double.infinity),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          left: offset.dx,
          top: offset.dy,
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.routes.visible, widget.chat]),
            builder: (context, _) {
              if (_previewVisible ||
                  !widget.chat.signedIn ||
                  !widget.routes.visible.value ||
                  MediaQuery.viewInsetsOf(context).bottom > 0) {
                return const SizedBox.shrink();
              }
              return GestureDetector(
                onPanUpdate: (event) =>
                    setState(() => position = offset + event.delta),
                child: Material(
                  color: AppColors.primaryDark,
                  elevation: 5,
                  shape: const CircleBorder(
                    side: BorderSide(color: Colors.white, width: 2),
                  ),
                  child: IconButton(
                    onPressed: open,
                    constraints: const BoxConstraints.tightFor(
                      width: 54,
                      height: 54,
                    ),
                    icon: const Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          Icons.smart_toy_outlined,
                          semanticLabel: 'Ask Lora AI',
                          size: 28,
                          color: Colors.white,
                        ),
                        Positioned(
                          right: -5,
                          top: -5,
                          child: Icon(
                            Icons.auto_awesome,
                            size: 14,
                            color: AppColors.gold,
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
      ],
    );
  }
}

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, required this.chat});
  final TripChat chat;
  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final input = TextEditingController();
  final scroll = ScrollController();
  TripChat get chat => widget.chat;
  @override
  void initState() {
    super.initState();
    chat.addListener(changed);
  }

  void changed() {
    if (!chat.signedIn) {
      input.clear();
      final route = ModalRoute.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !chat.signedIn && route?.isCurrent == true) {
          Navigator.pop(context);
        }
      });
    }
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    chat.removeListener(changed);
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void submit() {
    if (chat.busy ||
        input.text.trim().isEmpty ||
        input.text.trim().length > 1500) {
      return;
    }
    chat.send(input.text);
    input.clear();
  }

  Widget bubble(ChatTurn turn) {
    final mine = turn.role == 'user';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .91,
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: mine ? AppColors.primaryDark : Colors.white,
              border: Border.all(
                color: mine ? AppColors.primaryDark : AppColors.border,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: SelectableText(
              turn.text,
              style: TextStyle(
                height: 1.4,
                color: mine ? Colors.white : AppColors.darkBrown,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = chat.messages;
    final items = <Widget>[
      if (messages.isEmpty && chat.failed == null) ...[
        const Text(
          'Where would you like to go?',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Tell me your destination, interests and budget, or ask me anything.',
        ),
        const SizedBox(height: 14),
        if (chat.signedIn)
          for (final prompt in [
            'Plan a day in Sibu for RM100',
            'What should I eat in Kyoto?',
            'How do I collect a creature?',
          ])
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ActionChip(
                  backgroundColor: AppColors.lightMint,
                  label: Text(prompt, softWrap: true),
                  onPressed: () => chat.send(prompt),
                ),
              ),
            ),
        const SizedBox(height: 12),
        const Text(
          'Gemini receives your question and recent chat history. Avoid sensitive details. Check opening hours and prices before visiting.',
          style: TextStyle(fontSize: 12, color: AppColors.secondaryText),
        ),
      ],
      for (final turn in messages) bubble(turn),
      if (chat.busy)
        const LinearProgressIndicator(semanticsLabel: 'Lora is thinking'),
      if (chat.failed != null) ...[
        bubble((role: 'user', text: chat.failed!)),
        Text(chat.error!),
        Row(
          children: [
            TextButton(
              onPressed: () => chat.send(chat.failed!),
              child: const Text('Retry'),
            ),
            TextButton(
              onPressed: () => input.text = chat.failed!,
              child: const Text('Edit question'),
            ),
          ],
        ),
      ],
    ];
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.lightMint,
                  child: Icon(
                    Icons.smart_toy_outlined,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Lora AI',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                if (messages.isNotEmpty || chat.failed != null)
                  IconButton(
                    tooltip: 'Clear chat',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      input.clear();
                      chat.clear();
                    },
                  ),
                IconButton(
                  tooltip: 'Close chat',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                controller: scroll,
                reverse: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: items,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: chat.signedIn
                ? Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: input,
                          minLines: 1,
                          maxLines: 3,
                          maxLength: 1500,
                          decoration: const InputDecoration(
                            hintText: 'Ask Lora anything…',
                            counterText: '',
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => submit(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send message',
                        onPressed: chat.busy ? null : submit,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  )
                : FilledButton(
                    onPressed: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.pushNamed('/login');
                    },
                    child: const Text('Sign in to chat'),
                  ),
          ),
        ],
      ),
    );
  }
}
