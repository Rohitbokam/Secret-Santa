# 🎄 Secret Santa

A shared Christmas draw for Radha, Geetha, Bhama, Krishna, Ashok and Ram built with HTML, CSS, JavaScript and Supabase PostgreSQL.

[Play Secret Santa](https://rohitbokam.github.io/Secret-Santa/) · [Organiser dashboard](https://rohitbokam.github.io/Secret-Santa/admin.html)

## Play

Watch the snowy Christmas tree decorate itself, a hand place the star, and Santa walk in with a gift. After the opening, enter **your own name** (no PIN), and spin once. The draw is shared across all devices; revisiting with the same name returns the same result. No self-matches or duplicate recipients. Progress updates in real time. Light/dark theme and sound can be toggled. The animation can be skipped, and respects reduced-motion preferences.

**Important:** name-only access is a trust-based choice: anyone who knows a participant's name can enter that name and view or use their draw. Share the link with trusted friends only. No participant PIN is required. The database still prevents duplicate recipients and second spins across browsers and devices.

## Setup

1. On a new Supabase project, run database.sql and then name-only.sql in SQL Editor. On the existing project, only apply name-only.sql once. Participants can play immediately; no bootstrap codes are needed.
2. Set config.js to the project URL and public publishable key. Never include the secret/service-role key or database password in client code.
3. Optional organiser dashboard: as the project owner, run SELECT santa_private.setup_admin(); once and copy the single generated admin password privately. It is not needed by participants. Do not commit or share the password. If already set up, use the existing admin password. The organiser can see progress and reset the draw with explicit confirmation. PIN rotation is a legacy option that does not affect name-only mode.
4. Deploy from the main branch, root folder in GitHub Pages.

## Backend and tests

PostgreSQL generates a random derangement for all six members, with unique recipient and no-self constraints. An event row lock serializes all spin and reset operations. RLS and restricted permissions block direct anonymous access to private tables. The draw endpoint validates the registered name and returns an existing result after the first spin. The public progress table contains only aggregate progress and generation. The administrator endpoint still requires authentication, and no secrets are stored in GitHub.

The name-only migration was tested in a rolled-back transaction with all six participants: invalid names, case-insensitive names, exclusion of self and prior recipients, unique matches, retry preservation, 6/6 progress, and anonymous database privilege restrictions. The rollback left the live event at 0/6. The complete assignment list is never returned in a single endpoint response, but name-only access cannot verify identity or guarantee secrecy.
