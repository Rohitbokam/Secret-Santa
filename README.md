# 🎄 Secret Santa

[Play Secret Santa](https://rohitbokam.github.io/Secret-Santa/)

Six friends. Six surprises. One secret to keep. A shared draw for Nikki, Rohit, Ashok, Supriya, Manju and Prashanthi, built with HTML, CSS, JavaScript and Supabase PostgreSQL.

## How to play

Enter your own name, save exactly five wishes, then spin the wheel. The fake-out is visual only: it pauses on Manju for everyone except Manju, whose wheel pauses on Prashanthi. The second spin reveals the real server-assigned match. The same browser remembers that match and checks for the recipient’s wishes every five seconds while the result is visible. A refresh also checks immediately. Only that recipient’s Secret Santa can read the saved list.

Share the link only with the group. Name entry is not identity verification: a different browser cannot reopen a claimed draw, and clearing local browser storage removes access to a saved result. An organizer reset starts a new round and clears the old wishes and draw state.

Double-click the Secret Santa heading to open the organiser dashboard. Only a valid private organiser password unlocks completed sender-to-recipient mappings. Pending matches are not shown. A password-confirmed reset requires typing RESET and confirming the warning.

## Setup

1. For a new Supabase project, run database.sql, name-only.sql, gift-access.sql and wishlist.sql in order using the SQL Editor. Update the six seed member names in database.sql to match the wheel before starting a new project. For the existing project, apply only wishlist.sql; do not rerun the initial schema or older RPC definitions. Entrants need no participant PIN.
2. Configure config.js with the project URL and public publishable key, never the database password or service role key.
3. In the owner's SQL Editor, run SELECT santa_private.setup_admin(); exactly once, and store the generated organiser password privately. Do not put it in GitHub, share it with participants, or publish the SQL result. The password is stored only as a bcrypt hash. The dashboard remains locked until this setup is done.
4. Deploy from main, root directory, via GitHub Pages.

## Draw integrity and privacy

The PostgreSQL database generates a single random derangement, ensures every recipient is unique and no participant receives themselves, and locks the event row so simultaneous requests cannot open a gift twice. Each opening records a hash of the browser's cryptographically random device token, not the raw token. The old publicly callable name-only result function is disabled. The public progress table has no pairings or wish text; wishes are stored on private assignment rows and queried only after verifying the original browser. Private tables are not exposed to browser roles. The browser's identity uses local storage, so it is browser-profile-specific rather than a hardware fingerprint.

The initial six-person draw, name case handling, duplicate prevention and permission boundaries were tested in rollback-only SQL transactions. Later tests verified valid gift preview, first opening, same-browser recovery, another browser receiving no recipient, preservation of the live completion count and password-gated organiser access. No real gifts were opened by tests. The website supports phone and desktop layouts, light/dark theme, animated characters, snow and reduced-motion accessibility.
