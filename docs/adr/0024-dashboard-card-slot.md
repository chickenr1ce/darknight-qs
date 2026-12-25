# ADR 0024: one dashboard card slot with a picked card

Date: 2026-12-25. Feature: dashboard card slot.

## Context

The bottom right of the Dashboard tab always showed the per-output volume
sliders, which the audio card and the bar already cover for the default output.
The user wanted something livelier there, and a choice of what fills it, with
cards of their own later.

## Decision

- **One slot, not a movable grid.** `windows/DashboardCardSlot.qml` fills the
  place of the volume block and shows one card. The other blocks stay fixed.
- **The service owns the choice, the slot owns the views.**
  `DashboardService.cards` lists each card's key and title, and `cardKey` is the
  pick, saved in the `dashboard-card` state file. `DashboardCardSlot.types` maps
  a key to its view. `scripts/test-dashboard-card.sh` fails when the two differ.
- **Only the picked card exists.** A `Loader` creates it, so an unpicked card
  costs nothing. A card with a timer stops it while the dashboard is hidden.
- **An unknown saved key keeps the default** and leaves the file alone.
- **The picker is the shared `ContextMenu`, drawn in the window's content item.**
  Inside the slot, a click elsewhere on the dashboard would not close it.
- **Petri dish is the default card.** The volume sliders stay as a card.

## Alternatives considered

- **Every block movable and resizable.** Much more layout work, for one spot
  that needed a choice.
- **Loading cards from a user folder now.** Deferred to the roadmap: two real
  cards should show what a card needs from the shell first. A card is code that
  runs with the user's rights, so that step also needs its own trust decision;
  ADR 0011 covers themes, which are only read.
