# PAW EA ROBOT V2

Responsive PHP dashboard starter for InfinityFree hosting.

## Current status
- Mobile-first PAW EA ROBOT dashboard matching the supplied visual reference.
- Demo-only interface with robot list, license input, and STOP/SYMBOLS/DELETE demonstration controls.
- Explicitly shows MT5 bridge as not connected.
- No trading execution and no fake license activation.

## Deploy to InfinityFree
1. Upload `index.php` to the hosting account's `htdocs/` directory.
2. Open the assigned hosting domain over HTTPS.
3. Keep secrets out of this public repository.

## Next integration work
- Create MySQL tables for users, licenses, robots, and audit logs.
- Implement server-side license validation with hashed license keys.
- Add authenticated API endpoints and an MT5 bridge running on the Windows VPS.
- Test only on a demo MT5 account first.

## Security
Never request or store an MT5 master password or investor password in this website. Do not commit database passwords, API tokens, or private keys.
