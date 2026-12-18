import 'package:flutter_test/flutter_test.dart';
import 'package:luma_mobile/core/sermon_companion_models.dart';
import 'package:luma_mobile/ui/sermon_companion.dart';

void main() {
  test('rejects native Apple Pages files before upload', () {
    expect(isSupportedCompanionDocument('notes.pages'), isFalse);
    expect(isSupportedCompanionDocument('notes.PAGES'), isFalse);
    expect(companionUnsupportedPagesMessage, contains('PDF or DOCX'));
    expect(companionDocumentUploadGuidance,
        'Supported formats: PDF, Word (.docx), and TXT. Apple Pages documents must be exported as PDF or Word first.');
  });

  test('keeps supported document formats available', () {
    expect(isSupportedCompanionDocument('notes.pdf'), isTrue);
    expect(isSupportedCompanionDocument('notes.docx'), isTrue);
    expect(isSupportedCompanionDocument('notes.txt'), isTrue);
  });

  test('parses queued companion resources without inventing content', () {
    final companion = SermonCompanion.fromJson({
      'id': 4,
      'title': 'Sunday notes',
      'status': 'awaiting_transcript',
      'personal_notes': 'Listen and obey.',
      'scripture_references': ['James 1:22'],
      'attachments': [
        {
          'id': 8,
          'kind': 'audio',
          'original_name': 'sermon.m4a',
          'status': 'queued'
        },
      ],
      'devotional_plans': [
        {
          'id': 9,
          'days_count': 5,
          'status': 'generating',
          'progress': {'completed_days': []}
        },
      ],
    });

    expect(companion.status, 'awaiting_transcript');
    expect(companion.attachments.single.status, 'queued');
    expect(companion.plans.single.daysCount, 5);
    expect(companion.recap, isNull);
  });

  test('reads stable journal client keys and completion state', () {
    final entry = SermonCompanionJournalEntry.fromJson({
      'id': 3,
      'entry_type': 'reflection',
      'content': 'Apply it this week.',
      'client_key': 'companion-4-reflection',
    });
    final day = SermonCompanionDay.fromJson({
      'id': 2,
      'day_number': 1,
      'title': 'Listen',
      'theme': 'Practice',
      'scripture_reference': 'James 1:22',
      'translation': 'KJV',
      'scripture_text': 'Be doers.',
      'reflection': 'Reflect.',
      'reflection_question': 'What will you do?',
      'practical_application': 'Act today.',
      'prayer': 'Help me.',
      'completed_at': '2026-11-27T08:00:00Z',
    });

    expect(entry.clientKey, 'companion-4-reflection');
    expect(day.completed, isTrue);
  });

  test('reads generated plan progress from the production resource', () {
    final plan = SermonCompanionPlan.fromJson({
      'id': 11,
      'days_count': 5,
      'status': 'completed',
      'progress': {
        'completed_days': [21],
        'completion_percentage': 20
      },
    });
    expect(plan.completedDays, [21]);
    expect(plan.daysCount, 5);
  });

  test('failed audio gives a concrete recording recovery step', () {
    const attachment = SermonCompanionAttachment(
      id: 9,
      kind: 'audio',
      originalName: 'sample.wav',
      status: 'failed',
      processingError: 'Attachment processing failed. Please retry.',
    );
    expect(companionAttachmentGuidance(attachment),
        contains('clear new recording'));
  });

  test('memory cards hide the verse until server completion', () {
    final card = SermonCompanionMemoryCard.fromJson({
      'id': 17,
      'reference': 'John 3:16',
      'translation': 'WEB',
      'verse_text': null,
      'fill_in_blank': {'text': '____ ____ so loved the world.'},
      'practice': {'attempts': 1, 'completed': false},
    });
    expect(card.blankCount, 2);
    expect(card.verseText, isNull);
    expect(card.attempts, 1);
    final result = SermonCompanionMemoryResult.fromJson({
      'correct': false,
      'blank_results': [true, false],
      'attempts': 2,
      'completed': false,
    });
    expect(result.blankResults, [true, false]);
    expect(result.completed, isFalse);
  });
}
