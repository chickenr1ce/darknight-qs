# Dashboard card

The bottom right of the Dashboard tab holds one card that you pick. Right-click
the card and choose another, or use Settings → Dashboard → "Dashboard card". The
choice is saved in `${XDG_STATE_HOME:-~/.local/state}/quickshell/dashboard-card`.

| Card | Shows |
| --- | --- |
| Petri dish (default) | Conway's Game of Life, fed by your CPU. |
| Volume | A volume slider for every audio output. |

## Petri dish

Live cells are bright, and a cell that dies fades out over a few steps. New
clumps of cells drop in on their own, and more often while the CPU is busy.
Click or drag on the dish to drop some in yourself.

The dish pauses while the dashboard is closed or on another tab, and carries on
where it stopped. With Reduced motion on it holds still, but clicks still add
cells. Switching cards or restarting the shell starts a fresh dish.
