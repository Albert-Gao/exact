# Recipe: moving an app to content owners and local safe areas

Exact lays out every route, sheet, tab panel, split column and arranged pane as a content owner
(LLP 1123): the host tells the kernel the owner's safe area, and the kernel lays the route out in
its content root, the owner's area less that safe area, as a `UIView` pinned to the safe-area
layout guide is. The route's background colour still fills under the bars. A scroller at an edge
reaches into the band there and takes it as its content inset, as a hand-built `UITableView` does.
Nothing is added to a route's own padding any more. The build refuses the earlier forms and names
each replacement, so an app that builds has moved its author forms. What else to check is below.

## The forms

| Earlier form | Now |
|---|---|
| `-exact-safe-area="none"` on a route | `-exact-safe-area-ignore="container"` |
| `-exact-safe-area="top"`, any edge list | `-exact-safe-area-ignore="container top"`: `container` and the same edges |
| `-exact-safe-area="bar bottom"` | `-exact-safe-area-bar="bottom"` |
| `env(-exact-layout-margins-inset-left)`, every `env(-exact-<region>-inset-<edge>)` | `var(--exact-layout-margins-inset-left)`: `var(--exact-<region>-inset-<edge>)` |
| `-exact-scroll-edge-effect="soft"` | `-exact-scroll-edge-effect-style="top right bottom left soft"` |
| `-exact-scroll-edge-effect="none"` | `-exact-scroll-edge-effect-hidden="top right bottom left"` |
| `--exact-safe-area-inset-bottom="0px"` to change what a subtree reads | `-exact-safe-area-ignore` or `-exact-additional-safe-area` on that box; or a custom property of your own, `--sheet-foot="var(--exact-safe-area-inset-bottom)"`, read as `var(--sheet-foot)` |

`-exact-safe-area-ignore` takes `container`, `keyboard` or both, then edges (`top right bottom left start
end`); with no edges it ignores every edge. `container` alone leaves the keyboard region in
place, as SwiftUI's `ignoresSafeArea(.container)` does.

## What reads differently

- **Padding a route by its inset.** The content root already clears the safe area, so a box
  inside it reads `var(--exact-safe-area-inset-top)` as 0, as a `UIView` inside the safe region
  reports none. To pad by the inset yourself, ignore that edge first: `-exact-safe-area-ignore="container top"`
  on the route, then `padding-top="var(--exact-safe-area-inset-top)"` on the content. A route that
  padded itself by the inset without ignoring the edge now clears it once, as before; one that also
  padded a box inside it no longer pads twice.
- **`env(safe-area-inset-*)`** is still the document's inset: 0 inside a route under the default
  `viewport-fit="auto"`. Padding by it adds nothing there; under `cover` it adds the device inset on
  top of the content root's clearance.
- **A scroller's last row** rests its `padding-bottom` above the home indicator, as UIKit's does.
  Do not add `env(safe-area-inset-bottom)` to it.
- **A row of controls over a list** is content. The list no longer runs under it by itself; to
  make a bar the list scrolls under, say `-exact-safe-area-bar="bottom"` (or `top`) on the row,
  and the list's inset takes the bar's height.
- **Layout margins and readable content** are a box's own reading (`var(--exact-layout-margins-inset-left)`),
  not the window's. On the web they are unavailable, so give a fallback:
  `var(--exact-readable-content-inset-left, 16px)`.
- **A box that reads its own observation and moves by it** can oscillate: a margin on the edge it
  reads, a box centred on that axis. The build warns (`lower-value-moves-reader`); pad a child instead.
  A box under a large title that reads its top inset follows the title's collapse; the build suggests
  `-exact-safe-area-track="observed-max"` (`lower-safe-area-observed-max`) where it should not.

## Checking a screen

Build with `bun exact.mjs contract build app.contract --json --errors-only`: each refused form
names its replacement. Then drive the screen on a simulator with a side inset, as an iPhone Duo
unfolded or a phone held sideways, where the side bands are not 0:
`bun exact.mjs agent ios tree "screenshot out.png"`. Check that pictures and backgrounds reach the
display's edges and that text and controls stay inside the safe area. On an iPhone Duo,
`bun exact.mjs verify ios` also reads the screen in each pose and names what lies under a bar,
the hinge or the keys.
