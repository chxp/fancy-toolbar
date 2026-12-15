# fancy-toolbar

[中文](README.md) | English

A package for drawing Emacs tool-bar badges in SVG: **shape** and **text** are completely separated — the text can be a string or a function re-evaluated on every refresh; the shape can be rounded, capsule-shaped, or slanted/chevron pieces whose seams join with neighbours into one continuous colour strip.

The default theme is `slant-right` (solid, right-slanted parallelograms); a single `require` lays out the whole tool bar and turns on `fancy-toolbar-mode`:

![Default layout: Emacs badge + session + tab + buffer + clock chain + window buttons](images/default-layout.png)

This package was written entirely by AI (DeepSeek-v4.1-flash) and is for demonstration only. Feel free to change anything you like.

This package has only been tested on Ubuntu 22.04 with Emacs 31.1.

## Why this package

This is a temporary or transitional package: the hope is that a future Emacs can organise its interface with `GtkHeaderBar`, which is more flexible and free than `MenuBar` or `TitleBar`.

What I mainly want is the functionality of a `GtkHeaderBar`-like strip pinned to the very top of the window, updating live with state, able to drag the window to resize it, and supporting window snapping. Each of Emacs' built-in options is missing a piece:

- **`tab-bar`** can host tabs and badges, but dragging its blank area does not move the window — it never receives the window-manager move/maximise/snap opportunities that only the title bar and the native tool bar get.
- **`header-line`** is per **window**, not per **frame**. After splitting, every window gets its own line; a side-by-side split only covers one half. It is also part of the window's content and is redrawn with it, not frame-level chrome.
- **The native tool bar (`tool-bar-map`)** is the only true frame-level strip drawn by GTK, and its content can change with time and buffers, but its API only offers "button + fixed image": text cannot change and shapes cannot stitch.

fancy-toolbar fills that last gap:

- **Live text**: clock, buffer name, tab name, current session name are re-evaluated on every refresh.
- **Shapes decoupled from text**: one renderer, pluggable shape backends; a new shape takes a dozen lines.
- **Stitching**: `slant-right` / `slant-left` / `chevron` pick up the neighbour's colour to complete the seam so adjacent badges form one continuous strip.
- **Theming**: a theme is a layout function; four built-in themes, switchable with one variable, plus support for registering your own.
- **Batteries included**: Emacs button, session name, tab, buffer name, clock chain, window buttons and a default layout.

`fancy-toolbar` has these shortcomings:

- Objects cannot be right-aligned; they can only be arranged left to right, since `GtkToolBar` does not support right alignment.
- There is no way to paint an arbitrary draggable window region: Elisp cannot create `Gtk` objects, so the blank space in between is literally a blank `SVG` image. Dragging the window only works over the empty area with no content at the far right.

## Gallery

Four built-in themes in a real GTK tool bar (screenshots, top to bottom: `slant-right`, `mixed`, `slant-left`, `arrow`):

![Four themes: right slant, mixed rounded, left slant, arrow](images/themes-live.png)

More:

![Six built-in shapes](images/shapes.png)

![A simulated tool bar row](images/toolbar-row.png)

![Clock stroke widths and font sizes](images/clock-widths.png)

![Three Emacs button styles: icon, icon + version, drawn](images/emacs-icon-styles.png)

![Slant angles: 15/30/45 degrees; arrow angles: 30/45/60 degrees](images/angles.png)

## Installation

> **⚠️ First thing after installing: run `M-x fancy-toolbar-gtk-css-install` once, then fully restart Emacs.**
>
> GTK themes give every button inside the tool bar its own padding, border and background, leaving a visible gap between the badge images and the tool bar so the badges look as if they float inside little button boxes. Right after installing this package, run **`M-x fancy-toolbar-gtk-css-install`** (or call `(fancy-toolbar-gtk-css-install)` in your init file) to write the zero-padding rules into `~/.config/gtk-3.0/gtk.css`, preserving any existing content. Only then do the badge images sit flush against the tool bar and join seamlessly.
>
> **GTK reads `gtk.css` only once at startup, so you must fully restart Emacs for it to take effect.** After the restart the tool bar is noticeably more compact and continuous, and looks much better. To undo it, run `M-x fancy-toolbar-gtk-css-remove` and restart again.

### Requirements

- Emacs **27.1** or newer.
- A GUI build with SVG support (GTK/X or pgtk): `(image-type-available-p 'svg)` must be non-`nil`.
- Only built-in libraries are used (`svg`, `cl-lib`, `subr-x`, `seq`); no third-party dependencies.

### Option 1: `package-vc` (Emacs 29+)

```elisp
(package-vc-install "https://github.com/chxp/fancy-toolbar")
```

(Replace the URL with the actual repository address.)

### Option 2: `straight.el` + `use-package`

```elisp
(use-package fancy-toolbar
  :straight (:host github :repo "chxp/fancy-toolbar")
  :init
  (setq fancy-toolbar-session-prefix "ES: "))
```

### Option 3: manual `load-path`

```elisp
(add-to-list 'load-path "/path/to/fancy-toolbar")
(require 'fancy-toolbar)
```

With `use-package` for a local checkout:

```elisp
(use-package fancy-toolbar
  :load-path "/path/to/fancy-toolbar"
  :init
  (setq fancy-toolbar-theme 'slant-right)       ; before require, see below
  (setq fancy-toolbar-session-prefix "ES: "))
```

> **Note**: variables such as the theme (`fancy-toolbar-theme`) and the session prefix must be set in `:init` (i.e. before `require`). Do not call `fancy-toolbar-load-theme` in `:config` just to pick a theme — `require` already builds the badges from these variables, and calling it again only rebuilds everything for nothing.
>
> `:custom` works too, but Emacs 31's bundled `use-package` (2.4.x) evaluates `:custom` values as **expressions**: symbols must be quoted as `'slant-right`, otherwise you get `void-variable: slant-right` and the whole form fails before the package is loaded:
>
> ```elisp
> (use-package fancy-toolbar
>   :load-path "/path/to/fancy-toolbar"
>   :custom
>   (fancy-toolbar-session-prefix "ES: ")
>   (fancy-toolbar-theme 'slant-right))
> ```

### Load and go

`(require 'fancy-toolbar)` immediately calls `fancy-toolbar-default-setup` for `fancy-toolbar-theme` (default `slant-right`) and enables `fancy-toolbar-mode`. To use the package as a toolkit only:

```elisp
(setq fancy-toolbar-auto-setup nil)
(require 'fancy-toolbar)
```

Pick another theme before `require`:

```elisp
(setq fancy-toolbar-theme 'arrow)
(require 'fancy-toolbar)
```

Or switch at runtime / pass arguments:

```elisp
(fancy-toolbar-load-theme 'mixed)              ; switch theme (clears old badges first)
(fancy-toolbar-load-theme 'arrow :buffer "#2e7d32") ; recolour the buffer badge too
(fancy-toolbar-load-theme 'arrow :angle 35)    ; change the angle for the whole strip
M-x fancy-toolbar-list-themes                   ; list available themes
```

> **Important**: after installing, run **`M-x fancy-toolbar-gtk-css-install`** first, then fully restart Emacs, to remove the inner padding of the GTK tool-bar buttons. Without this step a gap remains between the badge images and the tool bar and the look suffers badly; with it the badges sit flush against the tool bar and form one continuous coloured strip (see "GTK zero-padding" below).

## Quick start: the default layout

Left to right:

```
Emacs button → session → tab → buffer → push gap → clock chain → small gap → minimise / maximise / close
```

Loading runs the equivalent of:

```elisp
(fancy-toolbar-default-setup)
;; Expands to (registration order = left to right):
(fancy-toolbar-add-emacs-button)           ; icon + version, click shows emacs-version
(fancy-toolbar-add-session :width 218)     ; current session name (easysession by default)
(fancy-toolbar-add-tab :width 218)         ; current tab name, shown when >1 tabs
(fancy-toolbar-add-buffer :width 218)      ; current buffer name
(fancy-toolbar-add-spacer 'gap-push 238)   ; pushes the right group to the end
(fancy-toolbar-add-clock-chain)            ; date — weekday — time
(fancy-toolbar-add-spacer 'gap-min 20)
(fancy-toolbar-add-window-buttons :order '(min max close))
(fancy-toolbar-mode 1)
```

Default sizes:

| Item | Default | Variable |
| --- | --- | --- |
| Height / font size | 16 px / 16 px | `fancy-toolbar-height` / `fancy-toolbar-font-size` |
| Clock font size | 15 px | `fancy-toolbar-clock-font-size` |
| Gap between the two groups | 238 px | `fancy-toolbar-default-gap` |
| Session / tab / buffer width | 218 px | `fancy-toolbar-default-session-width` / `-tab-width` / `-buffer-width` |
| Auto refresh interval | 20 s | `fancy-toolbar-refresh-interval` |

Arguments accepted by `fancy-toolbar-default-setup` (same for `fancy-toolbar-load-theme` and the `:setup` of custom themes):

| Argument | Meaning |
| --- | --- |
| `:theme` | Theme to use for this call, default `fancy-toolbar-theme` |
| `:enable` | `nil` registers badges but does not enable `fancy-toolbar-mode` |
| `:icon-dir` | Window button icon directory, default `fancy-toolbar-icon-directory` |
| `:emacs-style` | Emacs button style; `drawn` gives a plain-text badge in solid themes |
| `:session-source` | Session name source (key or function); `nil` omits the badge |
| `:gap` | Push gap between the two groups |
| `:session-width` / `:buffer-width` / `:tab-width` | Fixed widths of the three badges |
| `:emacs-button` | `nil` omits the Emacs badge |
| `:angle` | Angle (degrees) shared by the whole solid strip |
| `:emacs` `:session` `:tab` `:buffer` `:date` `:weekday` `:time` `:control` `:control-min` `:control-max` `:control-close` | Per-item colours for solid themes (also `:text-color`) |

```elisp
;; Register widgets without taking over the tool bar yet
(fancy-toolbar-default-setup :enable nil)
(fancy-toolbar-mode 1)

;; Ad-hoc overrides
(fancy-toolbar-default-setup :theme 'mixed)
(fancy-toolbar-default-setup :session-source nil)
(fancy-toolbar-default-setup :icon-dir "~/some/icons")
(fancy-toolbar-default-setup :emacs-style 'drawn)
```

## Themes

A theme is simply a function that lays badges out, registered in `fancy-toolbar-themes`. The four built-in themes share the **exact same layout** (order and positions); they differ only in shapes and colours:

| Theme | Look |
| --- | --- |
| `slant-right` (default) | Solid, both sides slanted, separator "/"; the Emacs badge is a solid purple block with the flattened icon inside |
| `mixed` | Emacs icon capsule, solid rounded buffer badge, outlined capsule clock, right-arrow tab |
| `slant-left` | Solid, both sides slanted, separator "\" |
| `arrow` | Solid, ">" tip meeting the next block's notch, forming an arrow chain |

See the screenshots above.

### Colours of the solid themes

`slant-right`, `slant-left` and `arrow` are the solid family: full-colour blocks with white text, coloured by `fancy-toolbar-solid-colors`:

```elisp
(setq fancy-toolbar-solid-colors
      '((emacs . "#855CD6") (session . "#2196f3") (tab . "#2196f3")
        (buffer . "#4caf50")
        (date . "#4caf50") (weekday . "#ff9800") (time . "#2196f3")
        (control . "#8a8a8a")
        (control-min . "#a3a3a3") (control-max . "#8a8a8a")
        (control-close . "#6b6b6b")))
```

Keys: `emacs`, `session`, `tab`, `buffer`, `date`/`weekday`/`time` (the three clock segments), `control` (window-button base), and `control-min`/`control-max`/`control-close` (per-button greys, falling back to `control`).

Session and tab both default to `#2196f3`: with a single tab the tab badge is hidden, and with several tabs the two blue blocks sit next to each other with an invisible seam. To tell them apart, recolour one of them:

```elisp
(fancy-toolbar-load-theme 'slant-right :tab "#1976d2")
```

The same colour keys can be passed directly to `fancy-toolbar-load-theme` / `fancy-toolbar-default-setup` (the `mixed` theme ignores them).

### Slant angles

Slanted and chevron shapes have one degree of freedom: how steep the edge is. Angles are measured as the **angle between the slanted edge and the vertical** (acute, 0 < angle < 90):

```
horizontal run (px) = badge height × tan(angle)
at 16 px height:  0° → 0     30° → 9.24 (default)     45° → 16
```

![Slant and arrow angles](images/angles.png)

Defaults: `fancy-toolbar-slant-angle` = **30°**, `fancy-toolbar-arrow-angle` = **45°** (tip angle 2 × 45° = 90°).

```elisp
;; Global defaults (set before require so badges are built with them)
(setq fancy-toolbar-slant-angle 40)
(setq fancy-toolbar-arrow-angle 30)

;; One badge only
(fancy-toolbar-image "work" :shape 'chevron :angle 30)

;; One theme: :angle goes to the whole strip (Emacs block, clock segments, window buttons)
(fancy-toolbar-load-theme 'slant-right :angle 40)
```

When writing a shape, use `(fancy-toolbar-angle-run 30 16)` → `9.24` instead of calling `tan` yourself.

### Custom themes

Registering a theme means registering a `:setup` function that receives the same arguments as `fancy-toolbar-default-setup`, and must honour `:enable` (`nil` = register only, do not enable the mode), otherwise `fancy-toolbar-load-theme` cannot use it for previews.

```elisp
(fancy-toolbar-register-theme 'mine
  :name "My theme"
  :description "Orange arrows with just a buffer badge and a clock"
  :setup (lambda (&rest args)
           (fancy-toolbar-add-buffer :shape 'chevron :fill "#e65100")
           (fancy-toolbar-add-clock-chain :shape 'chevron
                                          :color-key :fill :gap 0)
           (fancy-toolbar-add-window-buttons
            :glyph-args (list :shape 'chevron :fill "#616161"
                              :text-color "#FFFFFF" :padding 6))
           (when (if (plist-member args :enable)
                     (plist-get args :enable)
                   t)
             (fancy-toolbar-mode 1))))

(setq fancy-toolbar-theme 'mine)
;; or switch at runtime
(fancy-toolbar-load-theme 'mine)
```

### Built-in shapes

| Name | Look | Notes |
| --- | --- | --- |
| `rounded` | Solid rounded rectangle | Most common, good for buffer names |
| `outline` | Outlined rounded rectangle | Light background, dark text |
| `capsule` | Outlined capsule (two round ends) | Good for time |
| `arrow` | Rounded left + arrow right | Good for tabs |
| `slant-right` | Solid right-slanted parallelogram | Both sides slanted, "/" separator, stitches with neighbours |
| `slant-left` | Solid left-slanted parallelogram | Mirror of `slant-right`, "\" separator |
| `chevron` | Solid arrow (spaceline style) | Left notch + right tip, chains into arrows |
| `rect` | Square block | Status-bar look; also used for spacers |
| `tab` | Round top, square bottom | Folder-tab look |

Stitching shapes (`slant-right`, `slant-left`, `chevron`) get their seam colours injected automatically from the **actual visible neighbours** on the tool bar:

- With a neighbour on that side, half a triangle filled with the neighbour's colour completes the seam;
- Without a stitchable neighbour (end of the row, spacer, icon badge), the shape closes its own slant cleanly;
- The leftmost badge gets `:flat-left`, a square left edge flush with the window.

Calling `fancy-toolbar-image` directly on a stitching shape without `:join-left` / `:join-right` yields a standalone badge slanted on both sides with background triangles.

### Custom shapes

A shape backend does two things: draw the background and return the text box.

```elisp
(fancy-toolbar-register-shape
  'wedge
  :draw (lambda (svg spec)
          (let* ((w (plist-get spec :w))
                 (h (plist-get spec :h))
                 (slant (* 0.4 h))
                 (fill (plist-get spec :fill))
                 (join (plist-get spec :join-left)))
            ;; left side is reserved for the left neighbour (if any)
            (when join
              (svg-polygon svg (list (cons 0 0) (cons slant 0) (cons 0 h))
                           :fill join))
            (svg-polygon svg (list (cons slant 0) (cons w 0)
                                   (cons w h) (cons 0 h))
                         :fill fill)
            ;; text box: (left . width)
            (cons (/ slant 2.0) (- w slant))))
  :defaults (lambda () (list :fill "#009688" :text-color "#FFFFFF")))
```

Useful keys in `spec`:

| Key | Meaning |
| --- | --- |
| `:w` / `:h` | Badge width / height (px) |
| `:fill` / `:stroke` / `:stroke-width` / `:text-color` / `:background` | Colours and stroke width |
| `:angle` | Resolved angle (degrees) |
| `:join-left` | Left neighbour's colour; `nil` when there is none |
| `:join-right` | Right neighbour's colour; non-`nil` when another block follows |
| `:flat-left` | Non-`nil` for the first block in the row |
| `:dx` | Horizontal offset of this segment when drawn inside a chain image |

- To participate in stitching, register with `:join t` and honour `:join-left` / `:join-right` / `:flat-left`.
- `:pad-left` / `:pad-right` express extra padding outside the coloured shape; a number or a function of `spec`.
- Compute slant lengths with `(fancy-toolbar-angle-run ANGLE HEIGHT)`, `(fancy-toolbar--slant-width spec)` or `(fancy-toolbar--chevron-tip spec)` so height and angle changes need no code edits.
- In `fancy-toolbar-shapes`, `:angle` may be a variable symbol (e.g. `fancy-toolbar-slant-angle`) so defcustom changes take effect immediately; `:defaults` may be omitted to use the global `fancy-toolbar-fill` / `fancy-toolbar-text-color` etc.

## Badge reference

### Emacs button

The top-left badge, in one of three styles controlled by `fancy-toolbar-emacs-icon-style` (default `icon-version`):

| Value | Look | Icon source |
| --- | --- | --- |
| `icon` | The stock Emacs icon scaled to badge height | `emacs.svg` in the Emacs installation |
| `icon-version` (default) | Icon's circle stretched into a capsule with the version (`31.1`) on the right | Same |
| `drawn` | No icon; the package draws a purple outlined capsule reading `Emacs 31.1` | No file needed |

![Three Emacs button styles](images/emacs-icon-styles.png)

- Solid themes (`slant-right` / `slant-left` / `arrow`) have a **fourth look**: a theme-shaped colour block with the icon flattened into one colour, leaving only the white E on purple. There `:emacs-style` only distinguishes two cases: `drawn` falls back to a plain-text badge, anything else uses the colour block.
- Icon lookup probes only a few fixed locations (`share/icons` next to `invocation-directory`, the install/source layouts relative to `data-directory`, `/usr/share/icons/...`, `/usr/local/share/icons/...`) and caches the result. If nothing is found it silently falls back to `drawn`; it never leaves a blank button.
- Custom icon: `(setq fancy-toolbar-emacs-icon-file "/path/to/emacs.svg")`. Re-probe after changing variables: `M-x fancy-toolbar-refresh-emacs-icon`.
- The canvas is always filled with `fancy-toolbar-background` (`#FAFAFA`) before drawing, so corners are never transparent (transparent pixels turn black under some GTK themes). To see through anyway: `(fancy-toolbar-add-emacs-button :background 'transparent)`.

```elisp
(setq fancy-toolbar-emacs-icon-style 'drawn)   ; no dependency on the installation at all
(setq fancy-toolbar-emacs-icon-style 'icon)    ; icon only, no version
(setq fancy-toolbar-emacs-drawn-version nil)   ; no version in the drawn style
```

Clicking the badge runs `fancy-toolbar-show-version` (echoes the full `emacs-version`). Related: `fancy-toolbar-emacs-version`, `fancy-toolbar-emacs-icon-image`, `fancy-toolbar-refresh-emacs-icon`, `fancy-toolbar-show-version`, `fancy-toolbar-add-emacs-button`.

### Session badge

The "which session am I in" badge to the right of the Emacs button. It reads the easysession name by default, is blue (`#2196f3`) in every theme, and has a fixed width of 218 px (`fancy-toolbar-default-session-width`) so later badges do not shift when you switch sessions.

Sources live in a table, `fancy-toolbar-session-sources`:

| Source | Reads | When it shows |
| --- | --- | --- |
| `easysession` (default) | `(easysession-get-session-name)` | Only after a session is loaded |
| `activities` | Current activity name (without the `α: ` prefix) | When the current frame has an activity |
| `workspace` | Current tab-bar tab name | Only when the tab was explicitly renamed with `tab-bar-rename-tab` |

```elisp
(setq fancy-toolbar-session-source 'activities)  ; switch source
(setq fancy-toolbar-session-source 'workspace)   ; tab-bar tab name
(setq fancy-toolbar-session-source nil)          ; omit the badge
(setq fancy-toolbar-session-prefix "ES: ")       ; show "ES: work"
```

**Three levels of customisation**, lightest to heaviest:

```elisp
;; 1. Just hand over a function returning a string; nil or "" hides the badge
(fancy-toolbar-add-session :source (lambda () (system-name)))

;; 2. Register a named source: reusable and selectable via fancy-toolbar-session-source
(fancy-toolbar-register-session-source
 'host "hostname" (lambda () (system-name)))
(setq fancy-toolbar-session-source 'host)

;; 3. Change the look too: same arguments as fancy-toolbar-define
(fancy-toolbar-add-session :source 'easysession
                           :shape 'rounded :fill "#00695c" :min-width 120)
```

Details:

- **No third-party package is required**: getters check `fboundp` first; if a package is missing or not loaded yet, the source yields nil and the badge hides instead of leaving an empty block.
- **Auto refresh**: `:hooks` / `:advice` registered in the source table redraw the badge after session/activity switches, controlled by `fancy-toolbar-session-auto-refresh` (default `t`). Turn it off to rely on `fancy-toolbar-refresh-interval`.
- Changing `fancy-toolbar-session-source` at runtime takes effect on the next `(fancy-toolbar-refresh)` (the badge re-reads the variable on every evaluation). To make the **new** source also auto-refresh, re-run `fancy-toolbar-default-setup` or `fancy-toolbar-load-theme` — refresh callbacks are attached when the badge is created.
- See what each source currently yields: `M-x fancy-toolbar-list-session-sources`.
- Custom sources may pass `:hooks` (hook variables) and `:advice` (commands); see the docstring of `fancy-toolbar-session-sources`.

### Tab and buffer badges

```elisp
(fancy-toolbar-add-tab :width 218)     ; shape arrow, blue #2196f3; shown with >1 tabs
(fancy-toolbar-add-buffer :width 218)  ; shape rounded, green #4caf50
```

- The tab badge defaults to min-width 160 (218 in the default layout) and shows only when more than one tab exists (`predicate`).
- The buffer badge defaults to min-width 140 (218 in the default layout) and reads `(buffer-name)` live.
- Both accept every `fancy-toolbar-image` rendering argument, e.g. `(fancy-toolbar-add-buffer :shape 'slant-right :fill "#2e7d32")`.

### Clock

Two mutually exclusive variants, both using the key `clock` (the later registration wins):

```elisp
(fancy-toolbar-add-clock)        ; single outlined capsule, format "%Y-%m-%d %a %H:%M"
(fancy-toolbar-add-clock-chain)  ; default layout: date / weekday / time with dashed links
```

![Clock stroke widths and font sizes](images/clock-widths.png)

Options:

| Variable | Default | Meaning |
| --- | --- | --- |
| `fancy-toolbar-clock-formats` | `'("%Y-%m-%d" "%a" "%H:%M")` | Three formats for the chain |
| `fancy-toolbar-clock-colors` | `'("#4caf50" "#ff9800" "#2196f3")` | Three colours (solid themes use `:color-key :fill`) |
| `fancy-toolbar-clock-font-size` | 15 | Clock font size (both variants) |
| `fancy-toolbar-chain-gap` | 12 | Gap between segments; `0` means seamless |
| `fancy-toolbar-chain-link-color` | `"#888888"` | Dashed link colour |
| `fancy-toolbar-chain-link-width` | 2 | Dashed link width |
| `fancy-toolbar-chain-link-dash` | `"4 2"` | Dash pattern (string; `nil` = solid) |

```elisp
(fancy-toolbar-add-clock-chain :shape 'capsule :gap 6 :link-width 1
                               :formats '("%m-%d" "%a" "%H:%M"))
(fancy-toolbar-add-clock-chain :color-key :fill       ; how solid themes use it
                               :gap 0 :shape 'slant-right
                               :colors '("#4caf50" "#ff9800" "#2196f3"))
```

`fancy-toolbar-clock-segments` returns the three strings: `(fancy-toolbar-clock-segments)`.

### Window buttons and spacers

```elisp
(fancy-toolbar-add-window-buttons)                       ; default order: min max close
(fancy-toolbar-add-window-buttons :order '(close max min))
(fancy-toolbar-add-window-buttons :icon-dir "~/my-icons") ; use icons instead of glyphs
```

- By default the three buttons are outlined capsule glyphs: minimise "—", maximise "+", close "×". No file is read.
- With `:icon-dir` (or global `fancy-toolbar-icon-directory`), it looks for `c-min.svg`, `c-max.svg`, `c-close.svg` (PNG works too). A missing file falls back to the glyph for that button; nothing errors.
- `:glyph-args` controls the glyph fallback: a plist, or a function taking the button name (`min`/`max`/`close`) and returning a plist. Solid themes use it to draw solid colour buttons.
- Commands: `fancy-toolbar-minimize`, `fancy-toolbar-toggle-maximize`, `fancy-toolbar-quit` (see "Window commands" below).

Spacers are background-coloured gaps:

```elisp
(fancy-toolbar-add-spacer 'gap-push 238)  ; push the right group to the end
(fancy-toolbar-add-spacer 'gap-min 20)    ; small gap before the window buttons
(fancy-toolbar-spacer 20)                 ; just the spacer image
```

### Fonts, strokes and text metrics

Global defaults (all in the `fancy-toolbar` custom group): `height` (16), `font-size` (16), `font-family` (`nil`), `font-weight` (`"bold"`), `padding` (6), `radius` (8), `stroke-width` (4), `background` (`"#FAFAFA"`), `fill` (`"#4caf50"`), `stroke` (`"#4caf50"`), `text-color` (`"#FFFFFF"`), `outline-text-color` (`"#333333"`), `max-chars` (18), `baseline-ratio` (0.36), `ascii-width-ratio` (0.62), `wide-width-ratio` (1.0), `width-function` (`nil`).

**Every badge can override** `:stroke-width`, `:font-size` and other rendering arguments individually:

```elisp
(fancy-toolbar-define 'my-badge "busy"
                      :shape 'capsule :stroke-width 2 :font-size 14)
(fancy-toolbar-add-buffer :font-size 14)         ; smaller buffer badge
(fancy-toolbar-add-clock-chain :stroke-width 2)  ; thinner clock border
```

Chain images allow per-segment overrides (segment keys win over shared arguments):

```elisp
(fancy-toolbar-chain-image
 '((:text "2026-12-02" :stroke "#4caf50" :font-size 13)
   (:text "Wed"        :stroke "#ff9800")
   (:text "21:41"      :stroke "#2196f3" :stroke-width 2))
 :shape 'capsule :font-size 15)
```

Note that the default layout runs at `require` time, and re-running `fancy-toolbar-default-setup` re-registers `clock`, `tab-name` etc. with default arguments. Register overridden badges after it, or set global defaults before `require`.

Text width is estimated as 0.62 em per ASCII character and 1.0 em per wide character by default. For exact measurement set `fancy-toolbar-width-function` to a function taking `(STRING FONT-SIZE)` and returning pixels, or give `:width` / `:min-width` explicitly.

### GTK zero-padding (do this first after installing)

On GTK3 builds the tool bar is a real `GtkToolbar` and every badge sits inside a `GtkToolButton` whose padding, border and background come from the GTK theme CSS; `tool-bar-button-margin` / `tool-bar-border` cannot control button padding. **Without handling this, a gap remains between the badge images and the tool bar, spoiling the overall look** — after installing, first run **`M-x fancy-toolbar-gtk-css-install`** and restart Emacs. This package can write a zero-padding rule into the GTK user stylesheet:

```elisp
(setq fancy-toolbar-gtk-css-manage t)   ; must be set before require
(require 'fancy-toolbar)
```

Or run manually at any time:

```
M-x fancy-toolbar-gtk-css-install     ; write / replace this package's rule block (other content preserved)
M-x fancy-toolbar-gtk-css-remove      ; remove this package's rule block
M-x fancy-toolbar-gtk-report          ; report GTK environment and stylesheet state
```

- Target file defaults to `~/.config/gtk-3.0/gtk.css` (`fancy-toolbar-gtk-css-file`).
- Selector defaults to `window#Emacs` (`fancy-toolbar-gtk-css-selector`); change it if you start Emacs as `emacs --name foo`.
- The rule block is delimited by begin/end markers and writing it is idempotent; the first rewrite makes a `.fancy-toolbar-bak` backup next to the file.
- **GTK reads `gtk.css` once at process start; restart Emacs after writing it.**

## Configuration reference

| Variable | Default | Meaning |
| --- | --- | --- |
| `fancy-toolbar-theme` | `slant-right` | Theme used at load time |
| `fancy-toolbar-auto-setup` | `t` | Auto layout and enable mode on load |
| `fancy-toolbar-height` | 16 | Badge height (px) |
| `fancy-toolbar-font-size` | 16 | Font size (px) |
| `fancy-toolbar-font-family` | `nil` | Font family, `nil` renderer default |
| `fancy-toolbar-font-weight` | `"bold"` | Font weight |
| `fancy-toolbar-padding` | 6 | Left/right text padding |
| `fancy-toolbar-radius` | 8 | Corner radius |
| `fancy-toolbar-baseline-ratio` | 0.36 | Baseline shift ratio |
| `fancy-toolbar-max-chars` | 18 | Maximum characters shown |
| `fancy-toolbar-ascii-width-ratio` | 0.62 | ASCII width / font size |
| `fancy-toolbar-wide-width-ratio` | 1.0 | Wide char width / font size |
| `fancy-toolbar-width-function` | `nil` | Custom width measurement |
| `fancy-toolbar-background` | `"#FAFAFA"` | Canvas colour |
| `fancy-toolbar-fill` | `"#4caf50"` | Default solid fill |
| `fancy-toolbar-stroke` | `"#4caf50"` | Default outline stroke |
| `fancy-toolbar-stroke-width` | 4 | Default stroke width |
| `fancy-toolbar-text-color` | `"#FFFFFF"` | Default solid text colour |
| `fancy-toolbar-outline-text-color` | `"#333333"` | Default outline text colour |
| `fancy-toolbar-slant-angle` | 30 | Slant angle (degrees) |
| `fancy-toolbar-arrow-angle` | 45 | Chevron angle (degrees) |
| `fancy-toolbar-solid-colors` | see above | Solid theme palette |
| `fancy-toolbar-chain-gap` | 12 | Chain segment gap |
| `fancy-toolbar-chain-link-color` | `"#888888"` | Chain link colour |
| `fancy-toolbar-chain-link-width` | 2 | Chain link width |
| `fancy-toolbar-chain-link-dash` | `"4 2"` | Chain link dash pattern |
| `fancy-toolbar-clock-formats` | `'("%Y-%m-%d" "%a" "%H:%M")` | Clock segment formats |
| `fancy-toolbar-clock-colors` | `'("#4caf50" "#ff9800" "#2196f3")` | Clock segment colours |
| `fancy-toolbar-clock-font-size` | 15 | Clock font size |
| `fancy-toolbar-icon-directory` | `nil` | Window button icon directory; `nil` uses glyphs |
| `fancy-toolbar-emacs-icon-style` | `icon-version` | Emacs button style: `icon` / `icon-version` / `drawn` |
| `fancy-toolbar-emacs-icon-file` | `nil` | Explicit Emacs icon file |
| `fancy-toolbar-emacs-icon-font-size` | 15 | Version text size |
| `fancy-toolbar-emacs-drawn-version` | `t` | Show version in drawn style |
| `fancy-toolbar-emacs-icon-fallback-color` | `"#7d55c7"` | Fallback colour if primary colour cannot be parsed |
| `fancy-toolbar-session-source` | `easysession` | Session name source |
| `fancy-toolbar-session-prefix` | `""` | Session name prefix |
| `fancy-toolbar-session-auto-refresh` | `t` | Redraw after session/activity switches |
| `fancy-toolbar-default-gap` | 238 | Gap between the two groups |
| `fancy-toolbar-default-session-width` | 218 | Session badge width |
| `fancy-toolbar-default-buffer-width` | 218 | Buffer badge width |
| `fancy-toolbar-default-tab-width` | 218 | Tab badge width |
| `fancy-toolbar-refresh-interval` | 20 | Refresh timer interval (s) |
| `fancy-toolbar-reset-on-mode-change` | `t` | Clear and rebuild `tool-bar-map` on major-mode change |
| `fancy-toolbar-button-margin` | 0 | Written to `tool-bar-button-margin` |
| `fancy-toolbar-style` | `image` | Written to `tool-bar-style` |
| `fancy-toolbar-gtk-css-file` | `~/.config/gtk-3.0/gtk.css` | GTK stylesheet path |
| `fancy-toolbar-gtk-css-selector` | `"window#Emacs"` | GTK rule selector |
| `fancy-toolbar-gtk-css-manage` | `nil` | Sync GTK rule automatically on load |

Other public variables: `fancy-toolbar-widgets` (registered badges; order = left to right), `fancy-toolbar-shapes`, `fancy-toolbar-themes`, `fancy-toolbar-session-sources`, `fancy-toolbar-mode`.

## API reference

### Rendering

#### `(fancy-toolbar-image TEXT &rest ARGS)`

Render `TEXT` (a string or a function returning one) into an `image` object. Missing `ARGS` fall back to the matching `fancy-toolbar-` variables:

| Argument | Default | Meaning |
| --- | --- | --- |
| `:shape` | `rounded` | Shape name, see "Built-in shapes" |
| `:height` | 16 | Badge height (px) |
| `:font-size` | 16 | Font size (px) |
| `:font-family` | `nil` | Font family |
| `:font-weight` | `"bold"` | Font weight |
| `:padding` | 6 | Horizontal text padding |
| `:radius` | 8 | Corner radius |
| `:fill` | `"#4caf50"` | Fill colour |
| `:stroke` | `"#4caf50"` | Stroke colour |
| `:stroke-width` | 4 | Stroke width |
| `:text-color` | `"#FFFFFF"` | Text colour |
| `:background` | `"#FAFAFA"` | Canvas colour |
| `:max-chars` | 18 | Truncate beyond this many characters |
| `:min-width` | `nil` | Minimum width |
| `:width` | `nil` | Fixed total width, disables text fitting |
| `:align` | `center` | `center` or `left` |
| `:angle` | shape default | Angle (degrees), only for stitching shapes |
| `:join-left` | `nil` | Left neighbour colour, fills the left half-triangle |
| `:join-right` | `nil` | Right neighbour colour, fills the right half-triangle |
| `:flat-left` | `nil` | Non-`nil` for the first block: square left edge |

The last three are normally injected by the renderer according to the actual tool-bar order; passing none gives a standalone badge slanted on both sides.

#### `(fancy-toolbar-item TEXT &rest ARGS)`

Build a `menu-item` usable directly with `define-key`, taking the same arguments as `fancy-toolbar-image` plus `:command` and `:help`. Handy in `tab-bar-format` or custom keymaps.

```elisp
(define-key some-map [badge]
  (fancy-toolbar-item "hello" :shape 'arrow :fill "#2196f3"))
```

#### `(fancy-toolbar-chain-image SEGMENTS &rest ARGS)`

Draw several badge segments into one image, linked by dashed lines when `gap > 0`. Each element of `SEGMENTS` is a plist: `:text` is that segment's text and any other key overrides the shared argument.

Shared arguments are those of `fancy-toolbar-image`, plus:

| Argument | Default | Meaning |
| --- | --- | --- |
| `:gap` | 12 | Segment gap; `0` means seamless |
| `:link-color` | `"#888888"` | Link colour |
| `:link-width` | 2 | Link width |
| `:link-dash` | `"4 2"` | Dash pattern (string; `nil` = solid) |

```elisp
(fancy-toolbar-chain-image
 '((:text "2026-12-02" :stroke "#4caf50")
   (:text "Wed"        :stroke "#ff9800")
   (:text "19:20"      :stroke "#2196f3"))
 :shape 'capsule)
```

Stitching shapes inside a chain automatically pass the previous segment's fill as `:join-left` and the next segment's fill as `:join-right`, so `:gap 0` yields a continuous strip; the outer neighbours of the chain come from the surrounding context (e.g. the tool bar).

#### Other rendering helpers

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-spacer &optional WIDTH)` | Background-coloured spacer image, default 10 px |
| `(fancy-toolbar-angle-run ANGLE &optional HEIGHT)` | Horizontal run from angle: `height × tan(angle)`, 2 decimals, clamped to 0–89° |
| `(fancy-toolbar-truncate STRING MAX-CHARS)` | Truncate with ellipsis |
| `(fancy-toolbar-string-width STRING &optional FONT-SIZE)` | Estimate text pixel width |

### Badge management

#### `(fancy-toolbar-define KEY TEXT &rest ARGS)`

Register or update a tool bar badge. `KEY` is a unique symbol; `TEXT` is a string or a function returning one. `ARGS` are the `fancy-toolbar-image` rendering arguments plus:

| Argument | Meaning |
| --- | --- |
| `:command` | Command run on click, default `ignore` |
| `:help` | Tooltip, string or function |
| `:predicate` | Show only when it returns non-`nil` |
| `:image` | An `image` object or a function returning one (skips SVG text rendering) |
| `:file` | An SVG/PNG icon file (for window buttons and the like) |
| `:surface` | This badge's "surface colour", used by neighbours to fill the seam (meaningful with `:image` / `:file`) |
| `:shape` | Shape name even when `:image` supplies the picture, so neighbours know it can stitch |

Re-registering the same `KEY` **replaces in place**, keeping its position on the tool bar. Returns the new widget record.

```elisp
(fancy-toolbar-define 'org-badge "ORG"
                      :shape 'tab
                      :fill "#ff9800"
                      :predicate (lambda () (derived-mode-p 'org-mode)))
```

#### Other management functions

| Function / command | Purpose |
| --- | --- |
| `(fancy-toolbar-undefine KEY)` | Remove a badge |
| `(fancy-toolbar-apply &optional RESET)` | Write registered badges into `tool-bar-map` in order; non-nil `RESET` clears the map first (`M-x` accepts a prefix argument) |
| `(fancy-toolbar-refresh &optional FORCE)` | Re-render; skips unchanged content unless `FORCE` is non-nil |
| `fancy-toolbar-mode` | Global minor mode: takes over the tool bar, runs the timer, hooks state changes |

### Preset badges

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-add-emacs-button &rest ARGS)` | Emacs button; accepts `:style` `:key` `:file` `:background` `:version` |
| `(fancy-toolbar-add-session &rest ARGS)` | Session badge; accepts `:source` `:prefix` `:predicate` plus `fancy-toolbar-define` args |
| `(fancy-toolbar-add-tab &rest ARGS)` | Tab badge (key `tab-name`) |
| `(fancy-toolbar-add-buffer &rest ARGS)` | Buffer badge (key `buffer-name`) |
| `(fancy-toolbar-add-clock &rest ARGS)` | Single clock badge (key `clock`), accepts `:format` etc. |
| `(fancy-toolbar-add-clock-chain &rest ARGS)` | Three-segment clock chain (key `clock`), accepts `:colors` `:color-key` `:formats` `:gap` `:shape` `:font-size` etc. |
| `(fancy-toolbar-clock-segments &optional FORMATS TIME)` | Return the three strings |
| `(fancy-toolbar-add-window-buttons &rest ARGS)` | Window buttons; accepts `:icon-dir` `:order` `:glyph-args` |
| `(fancy-toolbar-add-spacer &optional KEY WIDTH)` | Spacer block, `KEY` defaults to `spacer`, `WIDTH` to 10 |

### Session name sources

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-session-name &optional SOURCE)` | Current name for a source, or `nil` |
| `(fancy-toolbar-session-source-getter SOURCE)` | Resolve a source key or function to a getter |
| `(fancy-toolbar-register-session-source KEY LABEL GETTER &rest ARGS)` | Register/update a named source; `ARGS` may include `:hooks` and `:advice` |
| `M-x fancy-toolbar-list-session-sources` | List sources and their current values |

### Themes and layout

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-default-setup &rest ARGS)` | Lay out badges for `fancy-toolbar-theme` and enable the mode |
| `(fancy-toolbar-load-theme &optional THEME &rest ARGS)` | Switch theme, clearing old badges first; `ARGS` go to the theme |
| `(fancy-toolbar-register-theme NAME &rest ARGS)` | Register/replace a theme; `ARGS`: `:name` `:description` `:setup` |
| `(fancy-toolbar-theme-names)` | All registered theme names in registration order |
| `M-x fancy-toolbar-list-themes` | List themes in the echo area |

### Emacs icon helpers

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-emacs-version)` | Major.minor version only (`31.1.50` → `31.1`) |
| `(fancy-toolbar-emacs-icon-image &optional STYLE FILE BACKGROUND)` | Icon-button image for a style, or `nil` if the icon cannot be used |
| `(fancy-toolbar-refresh-emacs-icon)` | Drop the path cache and probe again |
| `(fancy-toolbar-show-version)` | Echo the full `emacs-version` |

### Window commands

| Command | Purpose |
| --- | --- |
| `fancy-toolbar-minimize` | Minimise the current frame (`iconify-frame`) |
| `fancy-toolbar-toggle-maximize` | Toggle frame maximisation (`toggle-frame-maximized`) |
| `fancy-toolbar-quit` | Quit Emacs (`save-buffers-kill-emacs`) |

### GTK stylesheet

| Function | Purpose |
| --- | --- |
| `(fancy-toolbar-gtk-p)` | Whether this is a GTK3 build (gtk / pgtk) |
| `(fancy-toolbar-gtk-css-installed-p &optional FILE)` | Whether the rule block is present |
| `(fancy-toolbar-gtk-css-install &optional FILE)` | Write / replace the rule block (preserves other content) |
| `(fancy-toolbar-gtk-css-remove &optional FILE)` | Remove the rule block |
| `M-x fancy-toolbar-gtk-report` | Report GTK environment, file path and whether the rules are live |

### All `M-x` commands

`fancy-toolbar-mode`, `fancy-toolbar-load-theme`, `fancy-toolbar-list-themes`, `fancy-toolbar-apply`, `fancy-toolbar-refresh`, `fancy-toolbar-show-version`, `fancy-toolbar-refresh-emacs-icon`, `fancy-toolbar-list-session-sources`, `fancy-toolbar-gtk-css-install`, `fancy-toolbar-gtk-css-remove`, `fancy-toolbar-gtk-report`, `fancy-toolbar-minimize`, `fancy-toolbar-toggle-maximize`, `fancy-toolbar-quit`.

## Images only

You can use `fancy-toolbar-image` / `fancy-toolbar-item` without the tool bar:

```elisp
;; Insert into any buffer
(insert-image (fancy-toolbar-image "hello" :shape 'chevron))

;; Use in tab-bar
(add-to-list 'tab-bar-format
             (lambda ()
               (propertize " "
                           'display
                           (fancy-toolbar-image
                            (lambda () (format-time-string "%H:%M"))
                            :shape 'capsule :stroke "#2196f3"))))

;; Use in a custom keymap
(define-key some-map [badge]
  (fancy-toolbar-item "hello" :shape 'arrow :fill "#2196f3"))
```

## Companion package: `fancy-header-line`

`fancy-header-line` is a separate package that renders the same badges in the `header-line`: shapes, colours, font sizes and clock chains are reused, the whole line is drawn by Emacs itself, it supports "left group + centred clock + right group" via `:align-to`, and its blank areas can drag the window (on X11 it sends `_NET_WM_MOVERESIZE`, so un-maximising, half-screen tiling and edge snapping work just like dragging the title bar).

```elisp
(require 'fancy-header-line)
(fancy-header-line-mode 1)
```

![Header-line version: three badges on the left, clock chain in the middle, window buttons on the right](images/header-line.png)

Under dark themes the canvas follows the `header-line` face and outlined badges pick a contrasting text colour:

![The same row under a dark theme](images/header-line-dark.png)

| Option | Default | Meaning |
| --- | --- | --- |
| `fancy-header-line-window` | `first` | Which window gets a line: `first` / `selected` / `all` |
| `fancy-header-line-ignore-buffers` | `nil` | Buffers that keep their own header-line |
| `fancy-header-line-drag` | `t` | Whether blank areas drag the window |
| `fancy-header-line-drag-method` | `wm` | `wm` delegates to the window manager, `emacs` moves the frame in elisp |
| `fancy-header-line-gap` | 0 | Gap between badges |
| `fancy-header-line-right-margin` | 0 | Right margin of the right group |
| `fancy-header-line-tab-width` / `-buffer-width` | `nil` | Fixed widths, `nil` fits to text |
| `fancy-header-line-background` | `nil` | Canvas colour, `nil` follows the `header-line` face |
| `fancy-header-line-refresh-interval` | 0.3 | Idle check interval (s) |
| `fancy-header-line-format-function` | `fancy-header-line-default-format` | Replace the whole row layout |

Diagnostics: `M-x fancy-header-line-describe` prints the actual pixel widths of the left/centre/right groups and the drag method; `M-x fancy-header-line-doctor` collects the version, `window-system`, canvas colour, each window's `header-line-format` parameter and the three group widths in a buffer, guarding each line separately.

When writing your own `fancy-header-line-format-function`: `:align-to` offsets must be written as `(100)` to mean absolute pixels; a bare `100` means 100 characters. Likewise `(space :width (30))` is 30 pixels.

With a split, only one line exists (`fancy-header-line-window` = `first` puts it in the top-left window of each frame, `selected` follows the cursor, `all` puts one in every window). It is always **per-window**: a side-by-side split only covers half, and a side window pushes its start to the right — a structural property of header-lines, not an implementation limitation.

## Known trade-offs

- Text width is **estimated** by default (0.62 em for ASCII, 1.0 em for wide characters). For exact results set `fancy-toolbar-width-function` or use `:width`.
- Vertical centring is approximate (`fancy-toolbar-baseline-ratio`); visual centres can differ by a pixel or two depending on the font.
- 16 px height with 16 px text trades a little breathing room for maximum font size: Latin descenders (y, g) and the top/bottom of CJK glyphs may be clipped by about half a pixel. For no clipping at all raise `fancy-toolbar-height` to 18+, or use a smaller clock font as the built-in clock does (15 px).
- With `fancy-toolbar-reset-on-mode-change` (default `t`), changing major mode clears and rebuilds `tool-bar-map`, which also removes buttons added by other packages. Set it to `nil` if you don't want that.
- Solid-theme Emacs badges flatten the icon into a single colour, so the original icon gradient is gone. Use the `mixed` theme for the gradient, or `(fancy-toolbar-load-theme 'arrow :emacs-style 'drawn)` for a text-only badge.
- In the `mixed` theme the session badge is a right arrow right after the Emacs capsule; the capsule does not stitch, so the arrow's left notch shows the background colour. Use `:shape 'rounded` for the session badge if that bothers you.
- Every badge image fills its canvas with `fancy-toolbar-background` (`#FAFAFA`) first, while a GTK theme might use e.g. `#F5F5F5` for the tool bar. Set `fancy-toolbar-background` to the real colour if you want corners and slants to blend perfectly.
- Slanted and chevron shapes rely on neighbours for their seam colours, so don't put a transparent badge between two stitching blocks and expect them to join. Use `fancy-toolbar-add-spacer` to break a group; it is the intended disconnect point.
- Larger angles take more horizontal room (run = height × tan angle): at 45° each side gives up 8 px, beyond 60° arrow tips get long and the text area narrows; 20°–45° usually looks best.
- Window buttons with `:icon-dir` (real icons) opt out of stitching: icon colours are not in the arguments, so the stitcher treats them as a break.
- Switching themes with `fancy-toolbar-load-theme` clears existing badges; if you registered extra badges outside the default layout, register them again (or put them in your theme's `:setup`).

## Development and testing

```sh
# Byte-compile (must be warning-free)
make compile
# or
emacs -Q --batch -L . -f batch-byte-compile fancy-toolbar.el

# ERT unit tests
make test
# or
emacs -Q --batch -L . -l test/fancy-toolbar-test.el -f ert-run-tests-batch-and-exit
```

Use an Emacs build with SVG support (31.x recommended). Some older system builds lack SVG and fail with errors like `void-function imagep`, which look like geometry bugs.

Preview images and live screenshots (development only):

```sh
make preview   # regenerate images/ previews (needs Inkscape and ImageMagick)
make live      # launch Emacs under Xvfb + KWin and screenshot all four themes
```

Repository layout:

| Path | Contents |
| --- | --- |
| `fancy-toolbar.el` | The package (single file) |
| `test/fancy-toolbar-test.el` | ERT tests |
| `example/init-fancy-toolbar.el` | Commented configuration example |
| `images/` | Screenshots referenced by the READMEs |
| `dev/` | Preview and GUI screenshot scripts (development only) |
| `Makefile` | Compile, test and image targets |
| `LICENSE` | GPL-3.0 |

## License

GPL-3.0-or-later, see [LICENSE](LICENSE).
