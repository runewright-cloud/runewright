# Deferred roadmap — Library-assisted grimoire discovery

**Decision recorded:** 2026-12-23 (revised to encourage return visits)  
**Status:** Design accepted; feasibility assessment positive; not implemented.  
**Priority:** Post-core spell-crafting / grimoire workflow. Not a prerequisite for the current runic-flow experiments, spell construction, proof integration, or duel implementation.

## Design intent

Encourage real-world library visits, research-oriented play, and sharing between researchers and duelists. With no online matchmaking, recurring visits to familiar public libraries can help local playgroups form and sustain in-person gatherings; exploration is welcome but must not crowd out returning to one's preferred group. The limitation is on discovering new grimoires, not on owning, solving, copying, receiving, trading, or casting from existing grimoires. It is a voluntary, flavorful constraint in ordinary play, not a mechanism for economic scarcity or a competitive security boundary.

This note applies to the newer seeded-grimoire design (emotion-weighted orb generation), not the older cellular-automaton spell-authoring system documented elsewhere on this repository's September 2026 checkpoint.

## Decided player-facing rules

- Each player may generate **one new grimoire independently per week**, without visiting a library.
- The **first day a player visits each distinct public library branch within a week grants three new grimoires**. Each subsequent day they visit that same branch within that week grants **one new grimoire**. A branch can award grimoires at most once per day, regardless of the number of visits. This rewards returning to one's regular playgroup while retaining a modest incentive for exploration.
- Players retain the existing ability to select the emotional bias of a grimoire before its random generation.
- Grimoires remain freely copyable and tradeable, including solved books and veiled books if supported by the grimoire-sharing system. No location check or discovery allowance is required to receive or use a shared book.
- Access to libraries or location permission must not gate core gameplay. Players who cannot travel can participate through independent research and sharing. Library attendance confers no exclusive spells, stats, casting advantages, or other gameplay perks. It only accelerates exploration of the same freely shareable grimoire space; discovery may be strategically useful in the evolving meta, but its results are transferable.
- Motivated players can circumvent the discovery limits (e.g. alternate identities, modified clients or location spoofing). Prevent casual accidental or opportunistic rerolls in the ordinary client; do not escalate into an anti-cheat arms race, or add a location-based requirement to spell validity.

## Candidate implementation (not yet ratified)

1. Build a versioned, compact library catalogue with stable branch IDs, names and coordinates; deduplicate records and distinguish public branches from private/school libraries, book drops, and mobile outlets.
2. US source: [IMLS Public Libraries Survey](https://www.imls.gov/research-evaluation/surveys/public-libraries-survey-pls), using the public outlet-level data. International expansion: [OpenStreetMap library features](https://wiki.openstreetmap.org/wiki/Tag:amenity%3Dlibrary), obtainable through [Geofabrik extracts](https://download.geofabrik.de/). Check classification, coordinate quality, coverage, and [OSM attribution/database licensing](https://www.openstreetmap.org/copyright) before distribution.
3. Bundle or periodically download the catalogue, and perform proximity checks on-device. Flutter's [geolocator](https://pub.dev/packages/geolocator) can request a foreground position and compute distances. An initial test radius around 100 m is a tuning hypothesis, not a settled rule; account for uncertain fixes, large buildings and adjacent branches. No paid per-visit mapping API, background tracking, or participation by library staff is required.
4. When a player explicitly requests library research, check proximity and whether that branch has already been credited that day; grant three generation opportunities on the first credited day that week or one on subsequent credited days. The actual book generation can remain in the existing seeded generator. Track credited visits and generation slots persistently per identity, branch and week, including the independent slot. Choose emotional weights before revealing a book, and keep the chosen result stable if the app is closed or restarted.
5. Consider deriving unique private generation entropy from an identity-bound seed, epoch, branch ID and slot, or separating the local quota ledger from book seed derivation entirely. **Do not publish a seed that allows observers to enumerate public library IDs and recover a player's visit history.** Shared books should remain reproducible and verifiable without transmitting raw coordinates, library IDs, visit timestamps or location attestations. Hashing a publicly enumerable branch ID and week with a public key is not sufficient privacy.
6. Keep location handling, allowance bookkeeping, and the cryptographic validation of a generated book/spell separate. No additional ZK location proof or trusted central service is proposed.

## Open decisions / acceptance checks

- Define consistent daily and weekly calendar boundaries (time zone/reset conventions remain open). The once-per-day-per-branch limit is settled; reopening the application or leaving and returning on the same day must not grant additional opportunities. Avoid forced travel, background tracking or dwell-time tasks. Decide whether a visit grants claims to spend later or whether creation must happen on-site. Default proposal: unused weekly opportunities expire without penalty, with no streaks or mandatory check-ins.
- Confirm entitlement behavior across backup/restore and multiple devices without compromising the no-server design; accept that rollback and client modification cannot be securely prevented under purely local enforcement.
- Confirm coordinate accuracy, catalogue coverage, stable identifiers, missing-library handling, and the proximity UX when location access is denied or inaccurate.
- Prototype against a small real catalogue and fake location fixtures: independent cap, three claims on the first day at branch A, one on a later day that week, no duplicate credit for reopening the app or revisiting on the same day, three at distinct branch B, weekly reset, denied permissions, and normal share/import with no location check.
- Verify that public/shared grimoire data cannot reveal library visitation and that location checks introduce no coupling to spell proof verification.

## Sequencing

Revisit once ordinary grimoire generation, emotional bias selection, persistence and sharing have a stable design. Preserve unrestricted generation in developer/test tools while those systems are under construction. The first production-facing increment should be the local catalogue, explicit proximity check and weekly/visit-based discovery allowances. A library map or voluntary community coordination may be considered separately, but additional location-based gameplay perks are out of scope.
