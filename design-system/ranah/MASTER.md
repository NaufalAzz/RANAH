# RANAH Design System Master

**Project:** RANAH — Aplikasi Informasi Bencana dan Evakuasi
**Visual Direction:** Modern Civic Tech × Geospatial Intelligence × Fluid Motion
**Signature:** Topographic contour lines (`RanahContours`), night-sea navy (Dark) & daylight cartography slate (Light), glacier/ocean cyan accent, preserved semantic disaster levels.

---

## 1. Dual Theme Token System (Dark Reference + Twin Light Mode)

| Token | Dark Mode (Reference) | Light Mode (Twin) | Role |
|---|---|---|---|
| `headerBg` | `#091522` | `#FFFFFF` | Top app bar / bottom nav |
| `pageBg` | `#0C1B2A` → `#102A3F` | `#F1F5F9` → `#E6EEF5` | Primary viewport canvas |
| `surface` | `#13263B` | `#FFFFFF` | Primary cards, panels, sheets |
| `surfaceRaised` | `#1A334D` | `#E8F0F7` | Active nav, inputs, hover, nested panels |
| `surfaceSubtle` | `#0F1F31` | `#F8FAFC` | Secondary wells, empty states |
| `line` | `#24FFFFFF` | `#D1DEE9` | 1px hairlines & dividers |
| `lineStrong` | `#3DFFFFFF` | `#8299AE` | Interactive control borders |
| `textPrimary` | `#F0F6FA` | `#0F1E2E` | Headings, primary labels (>12:1) |
| `textSecondary` | `#B8CAD9` | `#33485C` | Descriptions, subtitles (>7:1) |
| `textMuted` | `#8CA3B8` | `#52687D` | Metadata, timestamps (>4.8:1) |
| `accent` | `#5CE1E6` | `#0E3B52` | Active selection and primary actions; light focus `#0A7281` |
| `onAccent` | `#081420` | `#FFFFFF` | Text/icon on solid accent |
| `accentSoft` | `#1E5CE1E6` | `#E0EDF5` | Active pill / badge tint |
| `contourColor` | `#308CDACF` | `#160E3B52` | Topographic contour signature |

### Semantic Disaster Severity (Invariant Meaning Across Themes)

| Severity | Base | Dark Bg / Text | Light Bg / Text |
|---|---|---|---|
| Level IV (Awas / Darurat) | `#D51E25` | `#3B151D` / `#FFD5D7` | `#FEECEE` / `#9E1117` |
| Level III (Siaga) | `#EA580C` | `#3A2013` / `#FFD8BF` | `#FFF1E6` / `#9A3412` |
| Level II (Waspada) | `#D97706` | `#362812` / `#FFE7B3` | `#FEF6E2` / `#92400E` |
| Level I (Normal / Aman) | `#16A34A` | `#112F22` / `#B8F2CE` | `#E9F9EF` / `#14532D` |
| Info / Geospasial | `#0284C7` | `#102B42` / `#BDE7FF` | `#E8F4FD` / `#075985` |

---

## 2. Typography & Scale

- **Font:** `Plus Jakarta Sans` across Web and Android, bundled in `packages/ranah_accessibility/assets/fonts/`.
- **Weights:** `w400` body, `w500` UI labels/subtitles, `w600` headings & titles (no `w800`/`w900` shouty headers)
- **Scale:** Display/Page title `24–28px`, Section title `18–20px`, Body `14–16px`, Meta `12–13px`
- **Accessibility:** Supports dynamic text scaling, `tabular-nums` for coordinates/timestamps/magnitudes, minimum `48×48` interactive tap targets.

---

## 3. Motion & Interaction

- **Curve:** `Curves.easeOutCubic` (standard), spring-like `Curves.easeOutBack` only for small icon/badge pops (`<= 1.06` scale).
- **Durations:** `150ms` hover/press, `220ms` theme/state crossfade, `260ms` page/sheet reveal.
- **Reduced Motion:** Always check `MediaQuery.disableAnimationsOf(context)` — snap immediately to final state.
- **Emergency Rule:** Critical alerts, SOS call actions, and hazard banners never wait on entrance animations.
