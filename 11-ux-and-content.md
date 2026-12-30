# 11 — UX and content standards

Rules the owner set while testing the Daycare Portal as each role. They apply to any NaatuPaakam app.

---

## 1. User-facing messages

1. **Point people to the right human.** When someone can't get in or lacks access, the message
   names *their* administrator ("Please contact your school's administrator"), not a platform
   support email. Tenants support their own members. (one-family: "your family admin".)
2. **Disabled controls say why** — in a tooltip and ideally visibly. "Kept for tests" under a name
   beats "Protected — cannot be deleted". "Check-in is only for Active students." under a disabled
   button, linked with `aria-describedby`.
3. **Failed destructive actions show the error and keep the dialog open.** Never close a dialog as if
   it worked. Show the server's message: "Couldn't delete this user: …".
4. **Confirmations live inside the page** (inline "Yes, delete / Cancel"), never a browser `confirm()`.
   Say what is lost: "Delete this draft and its photos? This cannot be undone."
5. **Plain words.** "Not signed up", "Publish", "Documents & Forms" — words the user would say.
   Rename internal terms ("Paperwork" → "Documents & Forms") when users don't use them.
6. **Limits stated where they bite**: "PDF, JPEG or PNG, 4 MB at most; bigger photos are made smaller first".

## 2. Icons and states

- An icon toggle shows the **current state**; the label says the **action**. Password field: crossed
  eye while hidden, open eye while shown; `aria-label="Show password"` / "Hide password";
  `aria-pressed` for toggles. (Daycare had these backwards — a real bug report.)
- Status pills: one shared component with colour + icon + text per status (Active ✓ green,
  Graduated 🎓 blue, admissions statuses with a clock). Same pill everywhere the status appears.
- Product UI may use emoji sparingly for status; **landing pages use SVG icons, not emoji**.

## 3. Theme per product (never mix)

| Product | Primary | Notes |
|---|---|---|
| Daycare Portal | `#f97316` (orange), hover `#ea580c`, light `#fff7ed` | Nunito; gradient `#fff7ed → #faf5ff`; match Login.tsx |
| one-family / consumer sites | `#F72585` (hot pink), dark `#d61f6d` | Soft pink → mint hero gradient |

New pages copy the canonical page's styles (Daycare: Login.tsx).

## 4. Phone layout

Below 1024 px the Daycare sidebar becomes a drawer. Rules that made every page fit 360–390 px:

- No page scrolls sideways (test: `document.documentElement.scrollWidth <= innerWidth` on every page).
- Tables of people become one card per row (`table-cards` class with `data-label` cells); wide grids
  scroll inside their own box.
- Dialogs become full-width bottom sheets that scroll inside (`dialog-sheet`).
- Inputs 16 px (no iOS zoom); touch targets ≥ 44 px; page padding 16 px; header rows wrap.
- `viewport-fit=cover` + safe-area padding.
- Metric cards compact on phones (they took half the screen before).
- Desktop must stay pixel-identical when adding phone styles — check at 1280 px.

390 px is the common modern iPhone width; 360 px covers many Android phones.

## 5. Accessibility basics

- Every icon-only button has `aria-label` and `title`.
- Toggles: `aria-pressed`. Disabled-with-reason: `aria-describedby` to the reason.
- Dialogs: `role="dialog"` with an accessible name; focus moves in; Escape closes.
- Colour is never the only signal (pills have icon + text).

## 6. Landing page copy (from owner feedback)

- Punchy headlines; don't replace a catchy line without approval.
- Positive, aspirational tone, not problem-first.
- No fluffy fine print under CTAs ("No credit card required · Cancel anytime").
- Honest pricing ("Free during early access") over invented tiers.
- Section subtitles shouldn't wrap needlessly (widen max-width on wide sections).

## 7. Defaults that respect the user's time

- Lists open on the most useful filter (Students → Active).
- Detail pages open on the most used tab (student → Daily Activities).
- Fewer network requests on load (dedupe auth/profile fetches).
