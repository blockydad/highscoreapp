import 'tg_models.dart';

/// TG's required wording for evidence planning results.
const String tgEvidenceDisclaimer =
    'This is planning guidance based on the information you provided. It '
    'does not verify your evidence or guarantee acceptance. Twin Galaxies '
    'community adjudication determines whether a submitted performance is '
    'accepted under the applicable rules.';

const String tgConfirmRules =
    'Confirm the current rules on Twin Galaxies before recording or submitting.';

const String tgAnswersStoredNotice =
    'Answers are saved on this phone by Attract Mode, not Twin Galaxies.';

/// One fixed-choice question for tg_plan_recording_evidence. [key] and the
/// option values are the tool's own schema names; nothing free-form is ever
/// sent.
class EvidenceQuestion {
  const EvidenceQuestion(this.key, this.prompt, this.options, {this.help});
  final String key;
  final String prompt;
  final String? help;
  final List<(String, String)> options;
}

const List<EvidenceQuestion> evidenceQuestions = [
  EvidenceQuestion(
    'rules',
    'Have you read all the rules for this track?',
    [('read_in_full', 'Yes, in full'), ('incomplete', 'Not all of them')],
    help:
        'Twin Galaxies lists track rules, extra rules and platform '
        'rules, plus its general rules for every submission. This asks '
        'whether you have read all of them, not just the first section.',
  ),
  EvidenceQuestion('entries', 'Is this track open for new scores?', [
    ('open', 'Open'),
    ('closed', 'Closed'),
    ('unknown', 'Not sure'),
  ]),
  EvidenceQuestion(
    'settings',
    'Do your game and settings match the rules?',
    [
      ('match', 'They match'),
      ('conflict', 'Something differs'),
      ('unknown', 'Not sure'),
    ],
    help:
        'Check that you played the same game and version, on the platform '
        'and difficulty the rules name, and only used techniques they '
        'allow.',
  ),
  EvidenceQuestion(
    'edition',
    'Are these rules documented for the day you played?',
    [
      ('documented_for_run', 'Yes, documented'),
      ('current_only', 'I only know the current rules'),
      ('unknown', 'Not sure'),
    ],
  ),
  EvidenceQuestion(
    'evidenceMethod',
    'How is your run documented?',
    help:
        'Most tracks need a video. Pick another method only if these rules '
        'say it is allowed, or if you are not sure they do.',
    [
      ('recording', 'A video recording'),
      ('alternative_allowed', 'Another method these rules allow'),
      ('alternative_unconfirmed', 'Another method, not confirmed in the rules'),
    ],
  ),
  EvidenceQuestion('play', 'Does the recording show the play without gaps?', [
    ('continuous', 'Yes, continuous'),
    ('gap', 'There are gaps'),
    ('unknown', 'Not sure'),
  ]),
  EvidenceQuestion(
    'trackProof',
    "Do you have evidence for this track's own requirements?",
    [
      ('accounted_for', 'Yes'),
      ('missing', 'Something is missing'),
      ('unknown', 'Not sure'),
    ],
  ),
  EvidenceQuestion('prior', 'Was this footage used in an earlier attempt?', [
    ('no_known_attempt', 'No'),
    ('upload_only', 'Uploaded, never submitted'),
    ('submitted', 'Submitted'),
    ('pending', 'Pending'),
    ('rejected', 'Rejected'),
    ('outcome_unknown', 'Yes, outcome unknown'),
  ]),
];

/// The request for tg_plan_recording_evidence: the observed track's
/// identifiers (as TG approved: variationId, rulesTrackId,
/// publicRulesRevision, catalogSite) plus only the fixed-choice answers the
/// player picked. Unanswered questions are left out, so they stay unknown.
/// Never a game ID, rules text, names, links or anything personal.
Map<String, Object?> evidenceRequest(
  TgTrack track,
  Map<String, String> answers,
) {
  final args = <String, Object?>{
    'variationId': track.variationId,
    // The rules shown came from this same track observation.
    'rulesTrackId': track.variationId,
    'publicRulesRevision': ?track.publicRulesRevision,
    'catalogSite': ?track.catalogSite,
    // Players plan for TG's real scoreboard; Dev1 is TG's own test site.
    // Saying so up front stops TG asking "MAIN or Dev1?" every time.
    'target': 'main',
  };
  for (final q in evidenceQuestions) {
    final v = answers[q.key];
    if (v != null && q.options.any((o) => o.$1 == v)) args[q.key] = v;
  }
  return args;
}

/// Every field the request may ever hold (the published schema's names).
const Set<String> evidenceRequestFields = {
  'variationId',
  'rulesTrackId',
  'publicRulesRevision',
  'catalogSite',
  'target',
  'rules',
  'entries',
  'settings',
  'edition',
  'evidenceMethod',
  'play',
  'trackProof',
  'prior',
};

/// The player's saved answers for one game.
class EvidenceAnswers {
  const EvidenceAnswers({
    required this.gameId,
    required this.variationId,
    required this.answers,
    required this.updatedAt,
  });
  final int gameId;
  final int variationId;
  final Map<String, String> answers;
  final String updatedAt;
}
