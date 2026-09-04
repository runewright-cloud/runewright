// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:rune_duel/battle/models/battle_state.dart';
import 'package:rune_duel/battle/models/hex_battlefield.dart';
import 'package:rune_duel/battle/models/match_config.dart';
import 'package:rune_duel/battle/models/status_effect_ids.dart';
import 'package:rune_duel/battle/models/wizard_avatar.dart';
import 'package:rune_duel/engine/hex_grid.dart';
import 'package:rune_duel/ui/battlefield_range_coverage.dart';

import '../battle/models/certified_armor_fixture.dart';

WizardAvatar _avatar(
  String id,
  HexCoord position, {
  String teamId = 'friendly',
  int range = 1,
  int hp = 24,
  bool dormantRangeUp = false,
  bool waterArmor = false,
}) =>
    WizardAvatar(
      playerId: id,
      ownerPubkeyHex: '0x${'0' * 64}',
      hp: hp,
      mana: 100,
      maxMana: 100,
      position: position,
      teamId: teamId,
      baseSpellRange: range,
      armor: waterArmor ? armorOf(kWaterArmorCodes) : null,
      activeStatusEffects: dormantRangeUp
          ? [
              StatusEffect(
                effectTypeId: StatusEffectId.rangeUp,
                remainingTurns: 2,
                modifiers: const {'rangeDelta': 3},
                isDormant: true,
              ),
            ]
          : null,
    );

BattleState _state(
  List<WizardAvatar> avatars, {
  int radius = 5,
  Set<String> offField = const {},
}) {
  final battlefield = Battlefield(radius: radius);
  for (final avatar in avatars) {
    if (!offField.contains(avatar.playerId)) {
      battlefield.occupancy[avatar.playerId] = avatar.position;
    }
  }
  final playersByTeam = <String, List<String>>{};
  for (final avatar in avatars) {
    playersByTeam.putIfAbsent(avatar.teamId, () => []).add(avatar.playerId);
  }
  return BattleState(
    config: MatchConfig(gridRadius: radius, maxPlayers: avatars.length),
    avatars: avatars,
    teams: [
      for (final entry in playersByTeam.entries)
        Team(id: entry.key, playerIds: entry.value),
    ],
    battlefield: battlefield,
  );
}

void main() {
  group('computeSpellRangeCoverage', () {
    test('local wizard produces friendly coverage', () {
      final state = _state([_avatar('local', const HexCoord(0, 0))]);

      final coverage = computeSpellRangeCoverage(state, 'local');

      expect(
        coverage[const HexCoord(1, 0)],
        SpellRangeCoverage.friendly,
      );
    });

    test('same-team ally produces friendly coverage', () {
      final state = _state([
        _avatar('local', const HexCoord(-3, 0)),
        _avatar('ally', const HexCoord(2, 0)),
      ]);

      final coverage = computeSpellRangeCoverage(state, 'local');

      expect(
        coverage[const HexCoord(3, 0)],
        SpellRangeCoverage.friendly,
      );
    });

    test('different-team wizard produces hostile coverage', () {
      final state = _state([
        _avatar('local', const HexCoord(-3, 0)),
        _avatar('enemy', const HexCoord(2, 0), teamId: 'hostile'),
      ]);

      final coverage = computeSpellRangeCoverage(state, 'local');

      expect(
        coverage[const HexCoord(3, 0)],
        SpellRangeCoverage.hostile,
      );
    });

    test('tile outside every range is uncovered', () {
      final state = _state([_avatar('local', const HexCoord(0, 0))]);

      expect(
        computeSpellRangeCoverage(state, 'local'),
        isNot(contains(const HexCoord(3, 0))),
      );
    });

    test('Water Armor bonus expands coverage', () {
      final state = _state([
        _avatar(
          'local',
          const HexCoord(0, 0),
          waterArmor: true,
        ),
      ]);

      expect(
        computeSpellRangeCoverage(state, 'local')[const HexCoord(2, 0)],
        SpellRangeCoverage.friendly,
      );
    });

    test('otherwise-equivalent bare avatar returns to base range', () {
      final state = _state([_avatar('local', const HexCoord(0, 0))]);

      expect(
        computeSpellRangeCoverage(state, 'local'),
        isNot(contains(const HexCoord(2, 0))),
      );
    });

    test('friendly and hostile overlap produces both', () {
      final state = _state([
        _avatar('local', const HexCoord(0, 0), range: 2),
        _avatar(
          'enemy',
          const HexCoord(2, 0),
          teamId: 'hostile',
          range: 2,
        ),
      ]);

      expect(
        computeSpellRangeCoverage(state, 'local')[const HexCoord(1, 0)],
        SpellRangeCoverage.both,
      );
    });

    test('moving a wizard changes the covered coordinates', () {
      final local = _avatar('local', const HexCoord(-4, 0));
      final enemy = _avatar(
        'enemy',
        const HexCoord(0, 0),
        teamId: 'hostile',
      );
      final state = _state([local, enemy]);
      final before = computeSpellRangeCoverage(state, 'local');

      enemy.position = const HexCoord(2, 0);
      state.battlefield.occupancy[enemy.playerId] = enemy.position;
      final after = computeSpellRangeCoverage(state, 'local');

      expect(after, isNot(equals(before)));
      expect(after[const HexCoord(3, 0)], SpellRangeCoverage.hostile);
      expect(after[const HexCoord(-1, 0)], isNot(SpellRangeCoverage.hostile));
    });

    test('dead avatar does not project coverage', () {
      final state = _state([
        _avatar('local', const HexCoord(-3, 0)),
        _avatar(
          'enemy',
          const HexCoord(2, 0),
          teamId: 'hostile',
          hp: 0,
        ),
      ]);

      expect(
        computeSpellRangeCoverage(state, 'local'),
        isNot(contains(const HexCoord(2, 0))),
      );
    });

    test('occupancy-absent avatar does not project coverage', () {
      final state = _state(
        [
          _avatar('local', const HexCoord(-3, 0)),
          _avatar('enemy', const HexCoord(2, 0), teamId: 'hostile'),
        ],
        offField: const {'enemy'},
      );

      expect(
        computeSpellRangeCoverage(state, 'local'),
        isNot(contains(const HexCoord(2, 0))),
      );
    });

    test('a projecting wizard covers their own occupied tile', () {
      final state = _state([_avatar('local', const HexCoord(0, 0))]);

      expect(
        computeSpellRangeCoverage(state, 'local')[const HexCoord(0, 0)],
        SpellRangeCoverage.friendly,
      );
    });

    test('coverage is clipped to battlefield bounds', () {
      final state = _state(
        [_avatar('local', const HexCoord(0, 0), range: 99)],
        radius: 2,
      );

      final coverage = computeSpellRangeCoverage(state, 'local');

      expect(coverage, hasLength(state.battlefield.tileCount));
      expect(coverage.keys.every(state.battlefield.isInBounds), isTrue);
      expect(coverage, isNot(contains(const HexCoord(3, 0))));
    });

    test('covered coordinates agree with canonical hexDistance', () {
      const origin = HexCoord(1, -1);
      const range = 2;
      final state = _state([_avatar('local', origin, range: range)], radius: 4);

      final coverage = computeSpellRangeCoverage(state, 'local');

      for (var q = -4; q <= 4; q++) {
        for (var r = -4; r <= 4; r++) {
          final tile = HexCoord(q, r);
          if (!state.battlefield.isInBounds(tile)) continue;
          expect(
            coverage.containsKey(tile),
            hexDistance(origin, tile) <= range,
            reason: '$tile must use canonical axial hex distance',
          );
        }
      }
    });

    test('dormant range modifiers stay excluded via effectiveSpellRange', () {
      final local = _avatar(
        'local',
        const HexCoord(0, 0),
        dormantRangeUp: true,
      );
      final state = _state([local]);

      expect(local.effectiveSpellRange, 1);
      expect(
        computeSpellRangeCoverage(state, 'local'),
        isNot(contains(const HexCoord(2, 0))),
      );
    });
  });
}
