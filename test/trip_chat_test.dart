import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/widgets/chat_overlay.dart';
import 'package:nexora/viewmodels/trip_chat.dart';

void main() {
  testWidgets(
    'chat is hidden before sign-in, on auth screens, and after logout',
    (tester) async {
      final routes = ChatRoutes();
      final chat = TripChat();
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          navigatorObservers: [routes],
          builder: (_, child) =>
              ChatOverlay(routes: routes, chat: chat, child: child!),
          home: const Scaffold(body: Text('Guest')),
          routes: {'/login': (_) => const Scaffold(body: Text('Log in'))},
        ),
      );
      await tester.pumpAndSettle();
      final button = find.bySemanticsLabel('Ask Lora AI');
      expect(button, findsNothing);
      key.currentState!.pushNamed('/login');
      await tester.pumpAndSettle();
      chat.setOwner('user');
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      chat.setOwner(null);
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      expect(find.byType(ChatPanel), findsNothing);
    },
  );
  test('guest cannot send and account change drops pending replies', () async {
    final reply = Completer<String>();
    final chat = TripChat(ask: (_) => reply.future);
    await chat.send('hello');
    expect(chat.messages, isEmpty);
    chat.setOwner('a');
    final pending = chat.send('hello');
    await chat.send('duplicate');
    expect(chat.messages.length, 1);
    chat.setOwner('b');
    reply.complete('private');
    await pending;
    expect(chat.messages, isEmpty);
    expect(chat.busy, isFalse);
  });
  test('only four prior exchanges sent, retry retains valid context', () async {
    var count = 0;
    final chat = TripChat(
      ask: (turns) async {
        count = turns.length;
        if (turns.last.text == 'fail') throw Exception();
        return 'answer';
      },
    )..setOwner('a');
    for (var i = 0; i < 7; i++) {
      await chat.send('ask');
    }
    expect(count, 9);
    await chat.send('fail');
    expect(chat.failed, 'fail');
    expect(chat.messages.length, 14);
    await chat.send('retry');
    expect(chat.failed, isNull);
  });
  testWidgets('open, send, close, reopen and clear chat', (tester) async {
    final routes = ChatRoutes();
    final chat = TripChat(ask: (_) async => 'Visit Sibu Central Market.')
      ..setOwner('u');
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [routes],
        builder: (_, child) =>
            ChatOverlay(routes: routes, chat: chat, child: child!),
        home: const Scaffold(body: Text('Home')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ask Lora AI'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Where to go?');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Visit Sibu Central Market.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ask Lora AI'));
    await tester.pumpAndSettle();
    expect(find.text('Visit Sibu Central Market.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear chat'));
    await tester.pumpAndSettle();
    expect(chat.messages, isEmpty);
  });
}
