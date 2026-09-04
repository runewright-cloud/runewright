// SPDX-License-Identifier: GPL-3.0-or-later
//
// battlefield_range_coverage.dart — presentation-only spell-range coverage.

import 'dart:math' show max, min;

import '../battle/models/battle_state.dart';
import '../battle/models/hex_battlefield.dart' show hexDistance;
import '../battle/models/wizard_avatar.dart' show WizardAvatar;
import '../engine/hex_grid.dart' show HexCoord;

/// Which side can reach a battlefield tile with its current spell range.
enum SpellRangeCoverage { friendly, hostile, both }

/// Builds a stable, presentation-only snapshot of current spell reach.
///
/// Reach is deliberately only the avatar's canonical
/// [WizardAvatar.effectiveSpellRange]: spell-specific targeting, line of
/// sight, cloud restrictions, selected enhancements, and delayed-cast history
/// belong to their own UI/engine paths.
Map<HexCoord, SpellRangeCoverage> computeSpellRangeCoverage(
  BattleState state,
  String localPlayerId,
) {
  WizardAvatar? local;
  for (final avatar in state.avatars) {
    if (avatar.playerId == localPlayerId) {
      local = avatar;
      break;
    }
  }
  if (local == null) return const {};

  final sources = <({HexCoord origin, int range, bool friendly})>[];
  for (final avatar in state.avatars) {
    final origin = state.battlefield.occupancy[avatar.playerId];
    if (!avatar.isAlive ||
        origin == null ||
        !state.battlefield.isInBounds(origin)) {
      continue;
    }
    sources.add((
      origin: origin,
      range: avatar.effectiveSpellRange,
      friendly: avatar.teamId == local.teamId,
    ));
  }

  final coverage = <HexCoord, SpellRangeCoverage>{};
  final radius = state.battlefield.radius;
  for (var q = -radius; q <= radius; q++) {
    final r1 = max(-radius, -q - radius);
    final r2 = min(radius, -q + radius);
    for (var r = r1; r <= r2; r++) {
      final tile = HexCoord(q, r);
      var friendly = false;
      var hostile = false;
      for (final source in sources) {
        if (hexDistance(source.origin, tile) > source.range) continue;
        if (source.friendly) {
          friendly = true;
        } else {
          hostile = true;
        }
        if (friendly && hostile) break;
      }
      if (friendly || hostile) {
        coverage[tile] = friendly && hostile
            ? SpellRangeCoverage.both
            : friendly
            ? SpellRangeCoverage.friendly
            : SpellRangeCoverage.hostile;
      }
    }
  }
  return Map.unmodifiable(coverage);
}
