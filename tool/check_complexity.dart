// Copyright 2027 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//    https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:pub_semver/pub_semver.dart';

class ComplexityResult {
  final String file;
  final String name;
  final int line;
  final int complexity;

  const ComplexityResult({
    required this.file,
    required this.name,
    required this.line,
    required this.complexity,
  });
}

class _ComplexityConfig {
  final int maxComplexity;
  final String targetDir;

  const _ComplexityConfig({
    required this.maxComplexity,
    required this.targetDir,
  });
}

List<ComplexityResult> measureComplexity(
  String source, {
  String filePath = '<memory>',
}) {
  final parseResult = parseString(
    content: source,
    path: filePath == '<memory>' ? null : filePath,
    featureSet: FeatureSet.fromEnableFlags2(
      sdkLanguageVersion: Version(3, 8, 0),
      flags: const [],
    ),
    throwIfDiagnostics: false,
  );

  if (parseResult.errors.isNotEmpty) {
    final first = parseResult.errors.first;
    final line = parseResult.lineInfo.getLocation(first.offset).lineNumber;
    throw FormatException('Syntax error in $filePath:$line: ${first.message}');
  }

  final collector = _DeclarationCollector(
    filePath: filePath,
    lineInfo: parseResult.lineInfo,
  );
  parseResult.unit.accept(collector);
  return collector.results;
}

class _DeclarationCollector extends RecursiveAstVisitor<void> {
  final String filePath;
  final LineInfo lineInfo;
  final List<ComplexityResult> results = [];

  _DeclarationCollector({required this.filePath, required this.lineInfo});

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _record(
      node.name.lexeme,
      node.offset,
      node.functionExpression.body,
      skipNode: node,
    );
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final owner = _enclosingTypeName(node.parent);
    final label = owner == null
        ? node.name.lexeme
        : '$owner.${node.name.lexeme}';
    _record(label, node.offset, node.body);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final owner = _enclosingTypeName(node.parent) ?? node.typeName?.name ?? '';
    final ctorName = node.name?.lexeme;
    final label = ctorName == null ? owner : '$owner.$ctorName';
    _record(label, node.offset, node.body);
    super.visitConstructorDeclaration(node);
  }

  void _record(
    String name,
    int offset,
    FunctionBody body, {
    AstNode? skipNode,
  }) {
    final counter = _DecisionPointCounter(rootNode: skipNode);
    body.accept(counter);
    final line = lineInfo.getLocation(offset).lineNumber;
    results.add(
      ComplexityResult(
        file: filePath,
        name: name,
        line: line,
        complexity: 1 + counter.count,
      ),
    );
  }

  String? _enclosingTypeName(AstNode? start) {
    var current = start;
    while (current != null) {
      if (current is ClassDeclaration) {
        return current.namePart.typeName.lexeme;
      }
      if (current is MixinDeclaration) return current.name.lexeme;
      if (current is ExtensionDeclaration) return current.name?.lexeme;
      if (current is EnumDeclaration) {
        return current.namePart.typeName.lexeme;
      }
      current = current.parent;
    }
    return null;
  }
}

class _DecisionPointCounter extends RecursiveAstVisitor<void> {
  final AstNode? rootNode;
  int count = 0;

  _DecisionPointCounter({this.rootNode});

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    // Nested named function declarations are measured independently so their
    // branches are not double-counted inside the enclosing function.
    if (identical(node, rootNode)) {
      super.visitFunctionDeclaration(node);
    }
  }

  @override
  void visitIfStatement(IfStatement node) {
    count++;
    super.visitIfStatement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    count++;
    super.visitIfElement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    count++;
    super.visitForStatement(node);
  }

  @override
  void visitForElement(ForElement node) {
    count++;
    super.visitForElement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    count++;
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    count++;
    super.visitDoStatement(node);
  }

  @override
  void visitSwitchCase(SwitchCase node) {
    count++;
    super.visitSwitchCase(node);
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    count++;
    super.visitSwitchPatternCase(node);
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    if (node.guardedPattern.pattern is! WildcardPattern) {
      count++;
    }
    super.visitSwitchExpressionCase(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    count++;
    super.visitCatchClause(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    count++;
    super.visitConditionalExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    final op = node.operator.type;
    if (op == TokenType.AMPERSAND_AMPERSAND ||
        op == TokenType.BAR_BAR ||
        op == TokenType.QUESTION_QUESTION) {
      count++;
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (node.operator.type == TokenType.QUESTION_QUESTION_EQ) {
      count++;
    }
    super.visitAssignmentExpression(node);
  }
}

_ComplexityConfig _parseArgs(List<String> args) {
  var maxComplexity = 10;
  var targetDir = 'lib';
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--max' && i + 1 < args.length) {
      maxComplexity = int.parse(args[++i]);
    } else if (arg.startsWith('--max=')) {
      maxComplexity = int.parse(arg.substring('--max='.length));
    } else {
      targetDir = arg;
    }
  }
  return _ComplexityConfig(maxComplexity: maxComplexity, targetDir: targetDir);
}

List<File> _collectDartFiles(String targetDir) {
  final dir = Directory(targetDir);
  if (!dir.existsSync()) {
    throw FileSystemException('Directory not found', targetDir);
  }
  final files = <File>[];
  for (final entity in dir.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final path = entity.path;
    if (path.endsWith('.dart') && !path.endsWith('.g.dart')) {
      files.add(entity);
    }
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  return files;
}

void main(List<String> args) {
  final config = _parseArgs(args);
  final files = _collectDartFiles(config.targetDir);
  final violations = <ComplexityResult>[];
  var totalFunctions = 0;
  var maxObserved = 0;

  for (final file in files) {
    final source = file.readAsStringSync();
    final results = measureComplexity(source, filePath: file.path);
    for (final result in results) {
      totalFunctions++;
      if (result.complexity > maxObserved) maxObserved = result.complexity;
      if (result.complexity > config.maxComplexity) violations.add(result);
    }
  }

  for (final v in violations) {
    stdout.writeln(
      '${v.file}:${v.line} ${v.name} — '
      'complexity ${v.complexity} (max ${config.maxComplexity})',
    );
  }

  if (violations.isNotEmpty) {
    stderr.writeln(
      'Found ${violations.length} function(s) exceeding complexity '
      '${config.maxComplexity}.',
    );
    exit(1);
  }

  stdout.writeln(
    'Complexity check passed: ${files.length} files, $totalFunctions '
    'functions, max observed $maxObserved (limit ${config.maxComplexity}).',
  );
}
