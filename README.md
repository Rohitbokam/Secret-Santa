# 🎄 Secret Santa

A shared Christmas draw for Radha, Geetha, Bhama, Krishna, Ashok and Ram, using HTML, CSS, JavaScript and Supabase PostgreSQL.

- [Play Secret Santa](https://rohitbokam.github.io/Secret-Santa/)
- [Organiser dashboard](https://rohitbokam.github.io/Secret-Santa/admin.html)

## How it works

Enter your name and private PIN. Spin once to reveal your uniquely assigned recipient. You cannot receive your own name or anyone already revealed to another participant. Return from any device with your PIN to see the same recipient. The spinning wheel is an animation of a result chosen and saved atomically by the database, not the source of randomness. Only the aggregate progress is publicly visible. The organiser can check completion, rotate PINs and explicitly reset the event, but cannot view matches via the dashboard.

## Setup

1. Create a Supabase project on the Free plan. In SQL Editor, run database.sql once in the empty project. This creates the private tables, row-level security, restricted RPC functions and Realtime progress publication.
2. In SQL Editor as database owner, run SELECT * FROM santa_private.bootstrap(); once. Copy the seven generated private codes somewhere secure. Send each participant only their own PIN; keep the ADMIN password private. Never commit codes or screenshots of this result. If a PIN is lost, use the organiser dashboard to rotate it. The database stores bcrypt hashes, not plaintext codes.
3. Set config.js to the project's URL and **publishable** API key only. Never use secret/service-role keys or the database password in frontend code.
4. In GitHub Settings → Pages, deploy from branch main, root folder. The frontend uses the official Supabase JavaScript v2 CDN. A working internet connection is required.

## Security and testing

PostgreSQL generates a random derangement of all six participants, with unique recipient and no-self constraints. Event locking serializes login, spin and reset operations. A spin writes the assignment and progress in the same transaction, so a retry returns the saved result. RLS and restricted permissions prevent reading private tables through the public API; the RPC verifies each participant's PIN and rate-limits failures. PINs and admin passwords stay in memory while signed in, never in browser storage. The available wheel names necessarily reveal the set of not-yet-revealed recipients, but not which friend received which name. Realtime updates public progress, with periodic refresh as fallback.

The database was tested in a rolled-back transaction: all six participants, invalid name/PIN, case-insensitive names, no self/duplicate matches, retry returns original recipient, progress 6/6, admin status and anonymous privilege restrictions. The rollback left the actual event at 0/6. To test multiple devices, use an organiser-approved disposable event, spin for each participant including simultaneous requests, reload or open a second device with the same code, confirm results are unchanged, then reset before sharing with the six members. Do not reset an active event without the organiser's approval.

Mobile responsive layout, system theme with manual toggle, animated Christmas tree and sleigh, snow, spinning wheel, sound toggle, gift reveal and confetti. Reduced-motion preferences are respected.
