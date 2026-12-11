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
    help:
        'Rules sometimes change. Twin Galaxies judges a run by the rules in '
        'force on the day it was played. Pick "Yes" if you can show which '
        'rules applied then, such as a run played under today\'s rules or a '
        'saved, dated copy. Pick "current rules" if your run is older and '
        "you've only seen today's version.",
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
    help:
        'Some tracks ask for proof beyond the final score, like showing '
        'the difficulty switch, the settings screen at the start, or the '
        "time left at the end. Check this track's rules and make sure your "
        'recording shows each one.',
  ),
  EvidenceQuestion('prior', 'Was this run used in an earlier attempt?', [
    ('no_known_attempt', 'No'),
    ('upload_only', 'Uploaded, never submitted'),
    ('submitted', 'Submitted'),
    ('pending', 'Pending'),
    ('rejected', 'Rejected'),
    ('outcome_unknown', 'Yes, outcome unknown'),
  ]),
];

/// Questions that only make sense for a video. "Does the recording show the
/// play without gaps?" and "earlier attempt with this footage" contradict an
/// answer saying the run isn't a video, which Twin Galaxies rejects as
/// inconsistent, so they are skipped (and never sent) in that case.
const Set<String> recordingOnlyQuestions = {'play', 'prior'};

bool evidenceQuestionApplies(String key, Map<String, String> answers) {
  final method = answers['evidenceMethod'];
  if (method == null || method == 'recording') return true;
  return !recordingOnlyQuestions.contains(key);
}

/// Answers that tend to contradict each other, explained in plain words,
/// so the review can flag them before anything is sent. Empty when none
/// are known to clash.
List<String> evidenceConflicts(Map<String, String> answers) {
  final out = <String>[];
  final method = answers['evidenceMethod'];
  final notVideo = method != null && method != 'recording';
  if (notVideo && answers['trackProof'] == 'accounted_for') {
    out.add(
      "You said the run isn't a video, but also that it shows everything "
      "this track asks for. Check that the method you picked can show those.",
    );
  }
  if (answers['rules'] == 'incomplete' && answers['settings'] == 'match') {
    out.add(
      "You haven't read all the rules yet, so it's too early to say your "
      'settings match them. "Not sure" fits better for now.',
    );
  }
  if (answers['rules'] == 'incomplete' &&
      answers['edition'] == 'documented_for_run') {
    out.add(
      "You haven't read all the rules yet, so you can't be sure which "
      'edition applied on the day you played. "Not sure" fits better.',
    );
  }
  return out;
}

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
    // Whether the track takes new scores is Twin Galaxies' own listing, so
    // it is filled in from the track rather than asked.
    if (track.acceptsNewScores != null)
      'entries': track.acceptsNewScores! ? 'open' : 'closed',
  };
  for (final q in evidenceQuestions) {
    if (args.containsKey(q.key)) continue;
    if (!evidenceQuestionApplies(q.key, answers)) continue;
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

/// Short names for the planner's field names, used when TG's reply or
/// error mentions one.
const Map<String, String> _fieldNames = {
  'rules': 'rules read',
  'entries': 'track open for scores',
  'settings': 'game and settings',
  'edition': 'rules for the day you played',
  'evidenceMethod': 'how the run is documented',
  'play': 'play without gaps',
  'trackProof': "the track's own requirements",
  'prior': 'earlier attempt',
  'priorTrackId': 'earlier attempt track',
  'priorSite': 'earlier attempt site',
  'target': 'scoreboard',
  'catalogSite': 'scoreboard',
  'variationId': 'track',
  'rulesTrackId': 'track',
  'publicRulesRevision': 'rules version',
  'playedOn': 'date played',
  'setupAt': 'setup time in the video',
  'resultAt': 'result time in the video',
  'duration': 'video length',
};

/// Codes Twin Galaxies' planner uses in its lists ("missing", "evidence
/// questions"), as plain phrases.
const Map<String, String> _codePhrases = {
  'applicable_rule_edition': 'Which rules applied on the day you played',
  'rule_edition': 'Which rules applied on the day you played',
  'setup_timestamp': 'Where the video shows the game being set up',
  'result_timestamp': 'Where the video shows the final score',
  'gap_in_play': 'Whether play stops or cuts away anywhere',
  'track_specific_evidence': "Proof of this track's own requirements",
  'rules_read': 'Reading all of the rules',
  'settings_match': 'Whether your game and settings match the rules',
  'entries_open': 'Whether the track takes new scores',
  'evidence_method': 'How the run is documented',
  'prior_attempt': 'Your earlier attempt with this footage',
  'played_on': 'The date you played',
  'duration': 'How long the video is',
};

/// Friendly titles for list headings in the planner's reply.
const Map<String, String> tgListTitles = {
  'missing': 'Still missing',
  'evidenceQuestions': 'Things to check in your recording',
  'evidence_questions': 'Things to check in your recording',
  'openQuestions': 'Open questions',
  'alternatives': 'Other options',
  'limitations': 'Limits of this guidance',
  'warnings': 'Watch out for',
};

final RegExp _codeToken = RegExp(r'\b[a-z][a-z0-9]*(?:_[a-z0-9]+)+\b');

/// A code like "alternative_unconfirmed" or "trackProof" as plain words:
/// the app's own answer label when it is one, else the words spelled out.
String tgPlainCode(String code) {
  final phrase = _codePhrases[code];
  if (phrase != null) return phrase;
  final field = _fieldNames[code];
  if (field != null) return field;
  for (final q in evidenceQuestions) {
    for (final (value, label) in q.options) {
      if (value == code) return label.toLowerCase();
    }
  }
  if (code == 'main') return 'main scoreboard';
  if (code == 'dev1') return 'Twin Galaxies test site';
  return code
      .replaceAll('_', ' ')
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .toLowerCase();
}

/// True for a bare code (snake_case or a known field name), not a sentence.
bool tgLooksLikeCode(String s) =>
    _fieldNames.containsKey(s) ||
    RegExp(r'^[a-z][a-z0-9]*(_[a-z0-9]+)+$').hasMatch(s);

/// Replaces codes inside TG's text with plain words, leaving the rest as
/// written.
String tgPlainText(String text) {
  // A bare code on its own reads as a sentence.
  final bare = _codePhrases[text.trim()];
  if (bare != null) return bare;
  var out = text.replaceAllMapped(_codeToken, (m) => tgPlainCode(m[0]!));
  for (final e in _fieldNames.entries) {
    if (!e.key.contains(RegExp('[A-Z]'))) continue;
    out = out.replaceAll(RegExp('\\b${e.key}\\b'), e.value);
  }
  return out;
}
