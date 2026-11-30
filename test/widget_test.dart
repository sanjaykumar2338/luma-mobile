// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:luma_mobile/core/api_client.dart';
import 'package:luma_mobile/main.dart';
import 'package:luma_mobile/ui/luma_design.dart';

void main() {
  testWidgets('empty states provide actionable user-facing copy',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: EmptyState(
                title: 'No sermons yet',
                message: 'Submit a sermon to begin.'))));

    expect(find.text('No sermons yet'), findsOneWidget);
    expect(find.text('Submit a sermon to begin.'), findsOneWidget);
  });

  testWidgets('premium navigation exposes the handoff destinations',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: lumaTheme(),
        home: Scaffold(
            bottomNavigationBar: LumaBottomBar(index: 0, onChanged: (_) {}))));

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.bySemanticsLabel('New study'), findsOneWidget);
    expect(find.text('Plans'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
  });

  testWidgets('design system renders the dark hero and accent CTA',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: lumaTheme(),
        home: Scaffold(
            body: Padding(
                padding: const EdgeInsets.all(24),
                child: LumaDarkCard(
                    child: LumaAccentButton(
                        label: 'Continue study', onPressed: () {}))))));

    expect(find.text('Continue study'), findsOneWidget);
    expect(find.byType(LumaDarkCard), findsOneWidget);
    expect(find.byType(LumaAccentButton), findsOneWidget);
  });

  testWidgets('study segmented navigation exposes all three client sections',
      (tester) async {
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
        theme: lumaTheme(),
        home: Scaffold(
            body: LumaStudySegmented(
                selected: selected, onChanged: (value) => selected = value))));

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Scripture'), findsOneWidget);
    expect(find.text('Reflect'), findsOneWidget);
    await tester.tap(find.text('Reflect'));
    expect(selected, 2);
  });

  test('processing labels only use backend states', () {
    expect(sermonProcessingLabel('awaiting_captions'), 'Awaiting transcript');
    expect(
        sermonProcessingLabel('retrieving_transcript'), 'Retrieving content');
    expect(sermonProcessingLabel('transcribing'), 'Transcribing');
    expect(sermonProcessingLabel('processing'), 'Processing');
    expect(sermonProcessingLabel('failed'), 'Failed');
  });

  testWidgets('Bible reader renders the book list and assigned chapter',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = ApiClient(
        client: MockClient((request) async => http.Response(
            jsonEncode(request.url.path.endsWith('/chapters/1')
                ? {
                    'data': {
                      'reference': 'Genesis 1:1',
                      'text':
                          'In the beginning, God created the heavens and the earth.',
                      'verses': [
                        {
                          'number': 1,
                          'text':
                              'In the beginning, God created the heavens and the earth.'
                        }
                      ]
                    }
                  }
                : {
                    'data': [
                      {'id': 'genesis', 'name': 'Genesis', 'chapter_count': 50},
                      {'id': 'exodus', 'name': 'Exodus', 'chapter_count': 40}
                    ]
                  }),
            200)));
    await tester.pumpWidget(MaterialApp(
        theme: lumaTheme(),
        home:
            BibleReader(api: api, initialBook: 'genesis', initialChapter: 1)));
    await tester.pumpAndSettle();
    expect(find.text('Bible reader'), findsOneWidget);
    expect(find.text('Genesis'), findsOneWidget);
    expect(find.text('Chapter 1'), findsOneWidget);
    expect(find.textContaining('In the beginning'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
