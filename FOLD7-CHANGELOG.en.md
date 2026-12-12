# Fold7 changelog

English · [简体中文](FOLD7-CHANGELOG.zh-CN.md)

## macOS test builds

### 0.7.0 (build 8)

Verify the original window size and position after leaving the virtual display. Correct an incomplete restore before the next capture. Fixed-size windows still restore position only.

### 0.7.0 (build 7)

Keep fixed-size windows at their native size on the virtual display and restore just their position. If a window cannot move, keep streaming it in place until the next explicit pick or Fit.

### 0.7.0 (build 6)

When Accessibility accepts a resize, wait up to one second for Window Server to report the new size before capturing. Log the requested, accepted and observed sizes and any timeout. No extra resize requests.

### 0.7.0 (build 5)

Move the window onto the virtual display before resizing it, then align the origin after the size settles. Android and iPhone use the same placement logic. Android Fit can explicitly retry the current window.

### 0.7.0 (build 3)

Ports the window-resize fix to the Sill 0.7.0 codebase and keeps the existing Fold7 test app identifier. The test app is named Sill for Fold7. [View commit](https://github.com/sunlightcandy/sill/commit/ed2c8d638618ca8ed173a083c6b28b16ce67bb95)

### 0.6.2 (build 2)

Improves Finder fitting on the virtual display and avoids rewriting the frame of a full-screen window during placement. [View commit](https://github.com/sunlightcandy/sill/commit/63369366dee61e10690f686bf04ce707b87b563c)

### 0.6.2 (build 1)

Retries missed window resizing after orientation changes and gives the Fold7 test app its own identifier. [View commit](https://github.com/sunlightcandy/sill/commit/8e2298c748f2f062aac99d2a8dedfb7873661508)
