/// The rules of docs/mobile/04-code-standards.md, section 2.
///
/// They read lib/ as text, so there is no package to keep and no compiler to
/// wait for: what matters here is who imports whom, and how things are named.
library;

typedef Rule = Iterable<String> Function(SourceFile file, SourceTree tree);

const architectureRules = <String, Rule>{
  'M1': _livesInTheTree,
  'M2': _isNamedAfterItsFolder,
  'M3': _domainKnowsOnlyDart,
  'M4': _viewsNeverTouchData,
  'M5': _viewModelsKnowNoWidget,
  'M6': _featuresIgnoreEachOther,
  'M7': _repositoriesIgnoreEachOther,
  'M8': _onlyConfigPicksImplementations,
  'M9': _onlyTheDemoSeesTheDemo,
  'M10': _noPrintAndOneClock,
  'M11': _nothingImportsUpward,
};

/// Every broken rule, as `M4 ui/…/seats_screen.dart: what is wrong`.
List<String> breaches(SourceTree tree) => [
  for (final file in tree.files)
    for (final MapEntry(key: number, value: rule) in architectureRules.entries)
      for (final wrong in rule(file, tree)) '$number ${file.path}: $wrong',
];

class SourceTree(final List<SourceFile> files) {
  SourceFile? at(String path) =>
      files.where((file) => file.path == path).firstOrNull;
}

/// A file of lib/, reduced to what the rules ask about.
class SourceFile(final String path, String text) {
  /// The code alone: no comment, and every string emptied.
  final String code = text.replaceAllMapped(
    _stringOrComment,
    (match) => (match[0] ?? '').startsWith('/') ? '' : "''",
  );

  /// Files of this app, as paths inside lib/.
  final List<String> own = [
    for (final target in _targets(path, text))
      if (target.startsWith(_self)) target.substring(_self.length),
  ];

  /// Everything else: `dart:` libraries and packages.
  final List<String> outside = [
    for (final target in _targets(path, text))
      if (!target.startsWith(_self)) target,
  ];

  String get folder =>
      path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

  String get name =>
      path.substring(path.lastIndexOf('/') + 1).replaceFirst('.dart', '');

  String? get feature => _feature.firstMatch(path)?.group(1);

  bool get isView => feature != null && folder.endsWith('/views');

  bool get isViewModel => feature != null && folder.endsWith('/view_models');

  bool get isRepository => folder == 'data/repositories';

  /// The public types it declares.
  Iterable<String> get types =>
      _type.allMatches(code).map((match) => match.group(2) ?? '');

  /// Nothing but contracts inside.
  bool get isInterface =>
      _type.allMatches(code).isNotEmpty &&
      _type
          .allMatches(code)
          .every((match) => match.group(1) == 'abstract interface class ');

  /// What its classes promise to be.
  Set<String> get implemented => {
    for (final clause in _implements.allMatches(code))
      ..._word.allMatches(clause.group(1) ?? '').map((word) => word[0] ?? ''),
  };
}

const _self = 'package:soldout/';

final _stringOrComment = RegExp(
  r"'''[\s\S]*?'''"
  r'|"""[\s\S]*?"""'
  r"|'(?:\\.|[^'\\\n])*'"
  r'|"(?:\\.|[^"\\\n])*"'
  r'|//[^\n]*'
  r'|/\*[\s\S]*?\*/',
);
final _directive = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);
final _feature = RegExp('^ui/features/([a-z_]+)/');
final _type = RegExp(
  '^((?:(?:abstract|base|final|interface|sealed|mixin) )*'
  r'(?:class|mixin|enum|extension type) )(?:const )?([A-Z]\w*)',
  multiLine: true,
);
final _implements = RegExp(r'\bimplements\s+([\w\s,<>?.]+)');
final _word = RegExp(r'\w+');

Iterable<String> _targets(String path, String text) => _directive
    .allMatches(text)
    .map((match) => Uri.parse('$_self$path').resolve(match[1] ?? ''))
    .map((target) => '$target');

bool _isIn(String path, String folder) => path.startsWith('$folder/');

// --- M1 ---

final _tree = RegExp(
  r'^(main\.dart|main_demo\.dart|app\.dart|('
  'config|demo'
  '|domain/(models|use_cases)'
  '|data/(models|repositories|services(/(http|database))?)'
  '|ui/core(/(theme|widgets))?'
  '|ui/features/(events|seats|waiting_room|checkout|orders|tickets|account'
  '|gate|pending)/(views|view_models)'
  r')/[a-z0-9_]+\.dart)$',
);

Iterable<String> _livesInTheTree(SourceFile file, SourceTree _) => [
  if (!_tree.hasMatch(file.path)) 'there is no such place in lib/',
];

// --- M2 ---

const _suffixes = <String, List<String>>{
  'data/services': ['Service'],
  'data/services/http': ['Client', 'AccessTokenSource'],
  'data/services/database': ['AppDatabase', 's'],
  'data/repositories': ['Repository', 'SessionReader'],
  'data/models': ['ApiModel'],
  'domain/use_cases': ['UseCase'],
  'view_models': ['ViewModel', 'State'],
};

/// Endings that say which layer a class belongs to, and so tell on the ones
/// that are somewhere else. A fake server, in the demo, may be a client.
const _layerEndings = <String>[
  'Service',
  'Client',
  'Repository',
  'ApiModel',
  'UseCase',
  'ViewModel',
  'Screen',
];

Iterable<String> _isNamedAfterItsFolder(SourceFile file, SourceTree _) sync* {
  final endings = _suffixes[file.isViewModel ? 'view_models' : file.folder];
  if (endings != null) {
    if (!endings.map(_snake).any(file.name.endsWith)) {
      yield 'the file name should end in ${endings.map(_snake).join(' or ')}';
    }
    for (final type in file.types) {
      if (!endings.any(type.endsWith)) {
        yield '$type should end in ${endings.join(' or ')}';
      }
    }
  } else if (file.folder != 'demo') {
    for (final type in file.types) {
      final ending = _layerEndings.where(type.endsWith).firstOrNull;
      if (ending != null && !(ending == 'Screen' && file.isView)) {
        yield '$type belongs in the folder of every $ending';
      }
    }
  }
}

String _snake(String type) => type
    .replaceAllMapped(RegExp('(?<!^)[A-Z]'), (letter) => '_${letter[0]}')
    .toLowerCase();

// --- M3 ---

const _plainDart = <String>[
  'dart:async',
  'dart:collection',
  'dart:math',
  'dart:typed_data',
  'package:clock/',
  'package:collection/',
  'package:freezed_annotation/',
  'package:meta/',
];

Iterable<String> _domainKnowsOnlyDart(SourceFile file, SourceTree tree) sync* {
  if (!_isIn(file.path, 'domain')) return;
  final isUseCase = file.folder == 'domain/use_cases';
  for (final target in file.outside) {
    if (!_plainDart.any(target.startsWith)) yield 'imports $target';
  }
  for (final target in file.own) {
    final allowed =
        _isIn(target, 'domain/models') ||
        isUseCase && _isIn(target, 'domain/use_cases') ||
        isUseCase && (tree.at(target)?.isRepository ?? false);
    if (!allowed) yield 'imports $target';
  }
}

// --- M4 ---

Iterable<String> _viewsNeverTouchData(SourceFile file, SourceTree _) sync* {
  if (!file.isView) return;
  for (final target in file.own) {
    if (!_isIn(target, 'ui') && !_isIn(target, 'domain/models')) {
      yield 'imports $target';
    }
  }
  for (final target in file.outside) {
    if (target == 'dart:io' || target.startsWith('package:http/')) {
      yield 'imports $target';
    }
  }
}

// --- M5 ---

const _viewModelTools = <String>[
  ..._plainDart,
  'package:flutter/foundation.dart',
  'package:logging/',
];

const _viewModelBases = {'ui/core/command.dart', 'ui/core/state_notifier.dart'};

Iterable<String> _viewModelsKnowNoWidget(
  SourceFile file,
  SourceTree tree,
) sync* {
  if (!file.isViewModel) return;
  for (final target in file.outside) {
    if (!_viewModelTools.any(target.startsWith)) yield 'imports $target';
  }
  for (final target in file.own) {
    final allowed =
        _isIn(target, 'domain') ||
        _viewModelBases.contains(target) ||
        target.contains('/view_models/') ||
        (tree.at(target)?.isRepository ?? false);
    if (!allowed) yield 'imports $target';
  }
}

// --- M6 ---

Iterable<String> _featuresIgnoreEachOther(SourceFile file, SourceTree _) => [
  if (file.feature != null)
    for (final target in file.own)
      if (_feature.firstMatch(target)?.group(1) case final other?
          when other != file.feature)
        'imports $target, of another feature',
];

// --- M7 ---

Iterable<String> _repositoriesIgnoreEachOther(
  SourceFile file,
  SourceTree tree,
) => [
  if (file.isRepository)
    for (final target in file.own.map(tree.at).nonNulls)
      if (target.isRepository && !target.types.any(file.implemented.contains))
        'imports ${target.path}: joining the two is work for a use case',
];

// --- M8 ---

Iterable<String> _onlyConfigPicksImplementations(
  SourceFile file,
  SourceTree tree,
) => [
  if (file.folder != 'config' && !file.isRepository)
    for (final target in file.own.map(tree.at).nonNulls)
      if (target.isRepository && !target.isInterface)
        'imports ${target.path} instead of its interface',
];

// --- M9 ---

Iterable<String> _onlyTheDemoSeesTheDemo(SourceFile file, SourceTree _) => [
  if (file.path != 'main_demo.dart' && file.folder != 'demo')
    for (final target in file.own)
      if (_isIn(target, 'demo')) 'imports $target',
];

// --- M10 ---

final _print = RegExp(r'\b(?:print|debugPrint)\(');
final _deviceTime = RegExp(r'\bDateTime\.(?:now|timestamp)\b|\bclock\.now\b');

/// The demo plays the server, so it carries a clock of its own.
Iterable<String> _noPrintAndOneClock(SourceFile file, SourceTree _) => [
  if (_print.hasMatch(file.code)) 'prints',
  if (_deviceTime.hasMatch(file.code) &&
      file.path != 'domain/models/server_clock.dart' &&
      file.folder != 'demo')
    'reads the clock of the phone instead of asking ServerClock',
];

// --- M11 ---

/// What sits above each folder, and so cannot be seen from it. The domain, the
/// views and the view models have rules of their own.
const _above = <String, List<String>>{
  'data/models': ['data/services', 'data/repositories', 'ui', 'config'],
  'data/services': ['data/repositories', 'ui', 'config'],
  'data/repositories': ['ui', 'config'],
  'ui/core': ['ui/features', 'data', 'domain/use_cases', 'config'],
};

Iterable<String> _nothingImportsUpward(SourceFile file, SourceTree _) => [
  for (final MapEntry(key: folder, value: above) in _above.entries)
    if (_isIn(file.path, folder))
      for (final target in file.own)
        if (above.any((higher) => _isIn(target, higher)))
          'imports $target, which is above it',
];
