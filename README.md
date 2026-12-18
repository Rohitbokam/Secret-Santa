# 🎄 Secret Santa

[Play Secret Santa](https://rohitbokam.github.io/Secret-Santa/)

Six friends. Six surprises. One secret to keep. A shared draw for Radha, Geetha, Bhama, Krishna, Ashok and Ram, built with HTML, CSS, JavaScript and Supabase PostgreSQL.

## How to play

Watch the Christmas tree in the lower-left decorate from bottom to top, the star glow, and Santa arrive in his reindeer sleigh, deliver a gift, and depart to the right. The name form appears on the same screen. Enter your own name, then tap your gift to open it. No PIN or spinning wheel. The same browser remembers the opened gift; another browser receives only “Gift already opened.” A different browser or cleared storage cannot recover the original recipient. Matches opened before the device-linked migration remain completed but cannot be linked to their original browser. Share the link only with trusted friends: before a gift is opened, anyone who enters a registered name could claim it.

Double-click the Secret Santa heading to open the organiser dashboard. Only a valid private organiser password unlocks completed sender-to-recipient mappings. Pending matches are not shown. A password-confirmed reset requires typing RESET and confirming the warning.

## Setup

1. For a new Supabase project, run database.sql, name-only.sql and gift-access.sql in order using the SQL Editor. The current deployed project already has all migrations applied; do not rerun initialization. Entrants need no participant PIN.
2. Configure config.js with the project URL and public publishable key, never the database password or service role key.
3. In the owner's SQL Editor, run SELECT santa_private.setup_admin(); exactly once, and store the generated organiser password privately. Do not put it in GitHub, share it with participants, or publish the SQL result. The password is stored only as a bcrypt hash. The dashboard remains locked until this setup is done.
4. Deploy from main, root directory, via GitHub Pages.

## Draw integrity and privacy

The PostgreSQL database generates a single random derangement, ensures every recipient is unique and no participant receives themselves, and locks the event row so simultaneous requests cannot open a gift twice. Each opening records a hash of the browser's cryptographically random device token, not the raw token. The old publicly callable name-only result function is disabled. The public progress table has no pairings. Private tables are not exposed to browser roles. The browser's identity uses local storage, so it is browser-profile-specific rather than a hardware fingerprint.

The initial six-person draw, name case handling, duplicate prevention and permission boundaries were tested in rollback-only SQL transactions. Later tests verified valid gift preview, first opening, same-browser recovery, another browser receiving no recipient, preservation of the live completion count and password-gated organiser access. No real gifts were opened by tests. The website supports phone and desktop layouts, light/dark theme, animated characters, snow and reduced-motion accessibility.
