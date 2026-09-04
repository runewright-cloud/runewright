// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rune_duel/battle/models/match_config.dart';
import 'package:rune_duel/battle/models/solo_battle_setup.dart';
import 'package:rune_duel/battle/models/status_effect_ids.dart';
import 'package:rune_duel/battle/models/wizard_avatar.dart';
import 'package:rune_duel/battle/networking/solo_battle_session.dart';
import 'package:rune_duel/engine/hex_grid.dart';
import 'package:rune_duel/spells/basic_spell_seed.dart';
import 'package:rune_duel/spells/chapter_asset.dart';
import 'package:rune_duel/spells/spell_asset.dart';
import 'package:rune_duel/src/rust/frb_generated.dart';
import 'package:rune_duel/ui/battle_screen.dart';
import 'package:rune_duel/ui/battlefield_painter.dart';

import '../battle/models/certified_armor_fixture.dart';
import '../identity/fake_secure_storage.dart';
import '../spells/fake_path_provider.dart';

const _localId = 'local';
const _localPubkey =
    '0x00000000000000000000000000000000000000000000000000000000000000c1';

Future<void> _settleAsync(WidgetTester tester, {int cycles = 40}) async {
  for (var i = 0; i < cycles; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<ChapterAsset> _seededChapter(WidgetTester tester) async {
  late List<SpellAsset> spells;
  await tester.runAsync(() async {
    await seedBasicSpells();
    spells = await SpellAsset.loadAll();
  });
  return ChapterAsset(
    id: 'movement-controls-test',
    name: 'Movement Controls',
    createdAt: DateTime.utc(2026, 9, 4),
    entries: [
      for (final spell in spells.take(3)) ChapterEntry(spellId: spell.id),
    ],
  );
}

Future<({SoloBattleSetup setup, ChapterAsset chapter})> _pumpBattle(
  WidgetTester tester, {
  bool airArmor = false,
  StatusEffect? status,
  Size size = const Size(800, 600),
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final chapter = await _seededChapter(tester);
  final setup = buildSoloBattleState(
    chapter,
    const MatchConfig(),
    localOwnerPubkeyHex: _localPubkey,
    localId: _localId,
    armor: airArmor ? armorOf(kAirArmorCodes) : null,
  );
  if (status != null) setup.state.avatars.first.activeStatusEffects.add(status);

  await tester.pumpWidget(
    MaterialApp(
      home: BattleScreen(
        state: setup.state,
        localPlayerId: _localId,
        chapter: chapter,
        session: SoloBattleSession(state: setup.state),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(size: size, textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  );
  await _settleAsync(tester);
  expect(find.text('DASH'), findsOneWidget);
  return (setup: setup, chapter: chapter);
}

WizardAvatar _local(SoloBattleSetup setup) =>
    setup.state.avatars.firstWhere((avatar) => avatar.playerId == _localId);

Future<void> _enterMovement(WidgetTester tester) async {
  await tester.tap(find.text('DASH'));
  await tester.pump();
  expect(find.text('STAY'), findsOneWidget);
}

HexCoord _adjacentTarget(SoloBattleSetup setup) {
  final origin = _local(setup).position;
  return HexCoord(origin.q, origin.r - 1);
}

Future<void> _tapHex(WidgetTester tester, HexCoord hex) async {
  final board = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is BattlefieldPainter,
  );
  expect(board, findsOneWidget);
  final customPaint = tester.widget<CustomPaint>(board);
  final painter = customPaint.painter! as BattlefieldPainter;
  final rect = tester.getRect(board);
  final localPoint = hexToPixel(
    hex,
    Offset(rect.width / 2, rect.height / 2),
    painter.hexSize,
  );
  await tester.tapAt(rect.topLeft + localPoint);
  await tester.pump();
}

Future<void> _waitForTurn(SoloBattleSetup setup, WidgetTester tester) async {
  for (
    var i = 0;
    i < 160 &&
        (setup.state.turnNumber == 0 || find.text('DASH').evaluate().isEmpty);
    i++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(setup.state.turnNumber, 1);
  expect(find.text('DASH'), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await RustLib.init();
  });

  late Directory tempDir;

  setUp(() async {
    installFakeSecureStorage();
    tempDir = await installFakePathProvider();
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  group('movement allowance indicator', () {
    testWidgets('shows the default active wizard allowance', (tester) async {
      final (:setup, :chapter) = await _pumpBattle(tester);
      expect(chapter.entries, isNotEmpty);

      expect(_local(setup).effectiveMoveSpeed, 2);
      expect(find.text('MOVE: 2'), findsOneWidget);
    });

    testWidgets('reflects the Air Armor movement bonus', (tester) async {
      final (:setup, chapter: _) = await _pumpBattle(tester, airArmor: true);

      expect(_local(setup).armor!.moveSpeedBonus, 1);
      expect(find.text('MOVE: 3'), findsOneWidget);
    });

    testWidgets(
      'reflects an active movement status through the canonical getter',
      (tester) async {
        final status = StatusEffect(
          effectTypeId: StatusEffectId.speedDown,
          remainingTurns: 2,
          modifiers: const {'speedDelta': -1},
        );
        final (:setup, chapter: _) = await _pumpBattle(tester, status: status);
        final local = _local(setup);

        expect(local.effectiveMoveSpeed, 1);
        expect(find.text('MOVE: ${local.effectiveMoveSpeed}'), findsOneWidget);
      },
    );

    testWidgets('updates to the same-turn Dash allowance used by movement', (
      tester,
    ) async {
      await _pumpBattle(tester);

      expect(find.text('MOVE: 2'), findsOneWidget);
      await _enterMovement(tester);
      expect(find.text('MOVE: 4'), findsOneWidget);
    });
  });

  group('movement confirmation label and plumbing', () {
    testWidgets('selection, clearing, and current-tile taps choose the label', (
      tester,
    ) async {
      final (:setup, chapter: _) = await _pumpBattle(tester);
      await _enterMovement(tester);
      final target = _adjacentTarget(setup);

      expect(find.text('STAY'), findsOneWidget);
      await _tapHex(tester, _local(setup).position);
      expect(find.text('STAY'), findsOneWidget);

      await _tapHex(tester, target);
      expect(find.text('CONFIRM MOVE'), findsOneWidget);
      expect(find.text('STAY'), findsNothing);

      await _tapHex(tester, target);
      expect(find.text('STAY'), findsOneWidget);
      expect(find.text('CONFIRM MOVE'), findsNothing);
    });

    testWidgets('pressing STAY submits the existing empty movement path', (
      tester,
    ) async {
      final (:setup, chapter: _) = await _pumpBattle(tester);
      final origin = _local(setup).position;
      await _enterMovement(tester);

      await tester.tap(find.text('STAY'));
      await _waitForTurn(setup, tester);

      expect(_local(setup).position, origin);
    });

    testWidgets('pressing CONFIRM MOVE submits the selected movement path', (
      tester,
    ) async {
      final (:setup, chapter: _) = await _pumpBattle(tester);
      final target = _adjacentTarget(setup);
      await _enterMovement(tester);
      await _tapHex(tester, target);

      await tester.tap(find.text('CONFIRM MOVE'));
      await _waitForTurn(setup, tester);

      expect(_local(setup).position, target);
    });

    testWidgets('CONFIRM MOVE fits the established narrow phone width', (
      tester,
    ) async {
      final (:setup, chapter: _) = await _pumpBattle(
        tester,
        size: const Size(360, 740),
      );
      await _enterMovement(tester);
      await _tapHex(tester, _adjacentTarget(setup));

      final label = find.text('CONFIRM MOVE');
      expect(label, findsOneWidget);
      expect(tester.getRect(label).right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });
  });
}
