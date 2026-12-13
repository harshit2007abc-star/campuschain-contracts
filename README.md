# CampusChain Contracts

Smart contract for **CampusChain**, an anti-proxy attendance system for colleges.

CampusChain checks that a student is physically present in class (rotating QR code, GPS geofence and device check). At the end of a class it anchors a **salted hash** of the attendance records on a Polygon test network, so any later change to the records can be detected. Students receive a **non-transferable (soulbound) badge** as proof of presence.

> Status: early-stage project, built for the Polygon Amoy test network only. No external users yet. Not audited.

## What is in this repository

| Path | What it is |
|---|---|
| contracts/EduPOAP.sol | Attendance anchoring and soulbound badge contract (ERC-5192 interface, role-based access control, revocation) |

The web app, database, relayer and tests live in a separate private repository.

## How the contract works

- **One soulbound badge per student per lecture.** Built on OpenZeppelin Contracts v5 (ERC721 and AccessControl). Transfers are blocked; only minting and burning are allowed.
- **anchorSession** stores a hash of a class's check-in records. It is write-once: a committed hash can never be replaced, so tampering stays detectable.
- **Roles instead of a single owner.** The relayer key can mint badges and anchor sessions, but cannot revoke badges or grant roles. Those powers stay with an admin (intended to be a cold wallet or multisig), so a leaked relayer key cannot erase history.
- **revoke** burns a badge in case of proven fraud and records the reason in an event.
- **No personal data on-chain.** Only hashes and token ids are stored. No names, roll numbers or locations.

## How CampusChain uses it

1. A teacher starts a class and shows a QR code that changes every 15 seconds.
2. A student scans it. The server checks the QR, the student's location (geofence) and the registered device.
3. When the class ends, the server builds a salted hash of that class's records and anchors it with anchorSession.
4. Students earn their soulbound badge.

## Why a blockchain at all?

A normal database can be edited by an administrator without anyone noticing. Anchoring a hash on a public chain makes later changes **detectable**, which is useful for audits (for example NAAC/UGC inspections). The chain proves records were not changed after anchoring; it does not by itself prove each check-in was honest. That is why the system layers QR, GPS and device checks.

## Limitations

- GPS can be spoofed on modified phones. BLE proximity checks are planned, not built.
- Test network only. Not audited. Do not use in production without a security review.

## Alignment

UN SDG 4 (Quality Education) and SDG 16 (Strong Institutions).

## License

MIT, see LICENSE.
# campuschain-contracts
Soulbound attendance badge and anchoring smart contract for CampusChain, an anti-proxy attendance system for colleges.
