// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// EduPOAP: one soulbound (ERC-5192) badge per student per verified lecture.
//
// Built on OpenZeppelin Contracts v5 (audited) rather than hand-written
// ERC-721. Deploy to Polygon Amoy (chain id 80002) with a Hardhat deploy
// script, then set EDUPOAP_CONTRACT in the app's environment.
//
// The relayer address gets MINTER_ROLE and FACULTY_ROLE. The app server never
// holds a key.
//
// Access control (OpenZeppelin AccessControl, not Ownable): each power is a
// separate role, so the hot relayer key can mint and anchor but cannot revoke
// badges or hand out roles. Those stay with the admin, which should be a
// cold wallet or multisig. A leaked relayer key therefore cannot erase
// history; the admin revokes its roles and grants them to a new relayer.

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @dev ERC-5192 minimal soulbound interface. Interface id 0xb45a3c0e.
interface IERC5192 {
    event Locked(uint256 tokenId);
    event Unlocked(uint256 tokenId);
    function locked(uint256 tokenId) external view returns (bool);
}

contract EduPOAP is ERC721, AccessControl, IERC5192 {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant REVOKER_ROLE = keccak256("REVOKER_ROLE");
    /// May commit a session's check-in records on-chain (anchorSession).
    bytes32 public constant FACULTY_ROLE = keccak256("FACULTY_ROLE");

    struct Anchor {
        bytes32 recordsHash;
        uint64 anchoredAt; // block.timestamp of the anchoring transaction
    }

    /// tokenId => keccak256 of the lecture session (computed off-chain)
    mapping(uint256 => bytes32) public sessionOf;

    /// sessionHash => commitment to that session's check-in records.
    /// Public, so anyone can recompute the hash from the records and compare
    /// it here without trusting our backend.
    mapping(bytes32 => Anchor) public anchorOf;

    error Soulbound();
    error AlreadyAnchored(bytes32 sessionId);
    error EmptyRecordsHash();

    event AttendanceMinted(address indexed student, uint256 indexed tokenId, bytes32 indexed sessionHash);
    event AttendanceRevoked(uint256 indexed tokenId, string reason);
    event SessionAnchored(bytes32 indexed sessionId, bytes32 recordsHash, uint64 anchoredAt);

    constructor(address admin, address relayer) ERC721("CampusChain EduPOAP", "EDUPOAP") {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(REVOKER_ROLE, admin);
        _grantRole(MINTER_ROLE, relayer);
        _grantRole(FACULTY_ROLE, relayer);
    }

    /// Write-once per session. A second call reverts rather than re-anchoring:
    /// tamper evidence only holds if a committed hash can never be replaced,
    /// and a re-anchor path would let whoever holds FACULTY_ROLE quietly
    /// rewrite a record that a verifier reads from this mapping. The app
    /// anchors after check-in has closed, when the record set is final.
    function anchorSession(bytes32 sessionId, bytes32 recordsHash) external onlyRole(FACULTY_ROLE) {
        if (recordsHash == bytes32(0)) revert EmptyRecordsHash(); // zero means "not anchored"
        if (anchorOf[sessionId].recordsHash != bytes32(0)) revert AlreadyAnchored(sessionId);
        uint64 at = uint64(block.timestamp);
        anchorOf[sessionId] = Anchor(recordsHash, at);
        emit SessionAnchored(sessionId, recordsHash, at);
    }

    /// tokenId is derived off-chain from (session, student), so a repeat mint
    /// reverts in _mint (ERC721InvalidSender). That makes retries safe.
    function mintAttendance(address to, uint256 tokenId, bytes32 sessionHash) external onlyRole(MINTER_ROLE) {
        sessionOf[tokenId] = sessionHash;
        _mint(to, tokenId);
        emit Locked(tokenId);
        emit AttendanceMinted(to, tokenId, sessionHash);
    }

    /// For proven fraud found after minting. Burning is the only movement allowed.
    function revoke(uint256 tokenId, string calldata reason) external onlyRole(REVOKER_ROLE) {
        _burn(tokenId);
        delete sessionOf[tokenId];
        emit AttendanceRevoked(tokenId, reason);
    }

    function locked(uint256 tokenId) external view returns (bool) {
        _requireOwned(tokenId);
        return true;
    }

    /// Block every transfer: allow only mint (from == 0) and burn (to == 0).
    function _update(address to, uint256 tokenId, address auth) internal override returns (address) {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) revert Soulbound();
        return super._update(to, tokenId, auth);
    }

    function supportsInterface(bytes4 interfaceId) public view override(ERC721, AccessControl) returns (bool) {
        return interfaceId == type(IERC5192).interfaceId || super.supportsInterface(interfaceId);
    }
}
