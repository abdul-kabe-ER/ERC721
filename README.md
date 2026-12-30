# 05 — ERC721 NFT (BasicNft)

## What is the topic?

ERC721 is the NFT standard. In ERC20 every token is identical (fungible), but
in ERC721 every token is **unique** (non-fungible) — each token has its own
id, its own owner, and its own metadata (a link to an image/description). In
this assignment we wrote a complete basic ERC721 ourselves, using no
OpenZeppelin or external library, so that the internal mechanism becomes clear.

## How does the contract work?

Contract: `src/BasicNft.sol`

- **State:** `s_owners` (tokenId => owner), `s_balances` (owner => how many
  NFTs), `s_tokenApprovals` (tokenId => approved address),
  `s_operatorApprovals` (owner => operator => bool), `s_tokenUris`
  (tokenId => metadata URI), and `s_tokenCounter`, which gives the next token
  id.
- **`mint(to, uri)`** — creates a new token; the id comes from the counter
  (0, 1, 2...), the owner and URI are saved, and the
  `Transfer(address(0), to, tokenId)` event is emitted. Minting to the zero
  address reverts.
- **`ownerOf(tokenId)` / `balanceOf(owner)` / `tokenURI(tokenId)`** — view
  functions. A token that does not exist reverts with
  `BasicNft__TokenDoesNotExist`.
- **`approve(to, tokenId)` / `getApproved(tokenId)`** — grant permission to
  transfer one specific token to someone else. Only the owner or an operator
  can approve.
- **`setApprovalForAll(operator, approved)` / `isApprovedForAll(owner,
  operator)`** — grant permission for **all** of your tokens to one operator
  (this is how marketplaces work).
- **`transferFrom(from, to, tokenId)`** — the caller must be the owner,
  approved, or an operator, otherwise it reverts with
  `BasicNft__NotOwnerNorApproved`. On transfer, the old approval is cleared so
  the previously approved person cannot take the new owner's token.
- **`safeTransferFrom(...)`** — after the transfer, if the recipient is a
  contract, its `onERC721Received` is checked; if the contract does not accept
  the NFT, the whole transaction reverts and the NFT is not lost.
- **`supportsInterface(interfaceId)`** — ERC165. It returns `true` for
  `0x80ac58cd` (ERC721), `0x5b5e139f` (Metadata), and `0x01ffc9a7` (ERC165).
  Marketplaces such as OpenSea use this to recognize that a contract is an NFT.
- **Custom errors** are used for every error (cheaper in gas), and **events**
  are emitted on every important action.

## Files

- `src/BasicNft.sol` — ERC721 contract
- `test/BasicNftTest.t.sol` — Foundry tests
- `script/DeployBasicNft.s.sol` — deploy script
- `foundry.toml` — Foundry config (solc 0.8.24)

## How to run forge test

```bash
cd 05-erc721-nft
export PATH="$HOME/.foundry/bin:$PATH"
forge test          # all tests
forge test -vv      # with more detail
forge build         # compile only
```

Deploy script (simulation; an actual deploy needs `--broadcast` and a key):

```bash
forge script script/DeployBasicNft.s.sol
```

## Viva / testing questions and answers

**Question 1: What is the fundamental difference between ERC721 and ERC20?**
Answer: ERC20 is fungible — every token is equal, and only the balance
matters. ERC721 is non-fungible — every token has a unique id and a separate
owner/metadata, so alongside `balanceOf` there is also `ownerOf(tokenId)`.

**Question 2: Why is the approval cleared on transfer?**
Answer: If it were not cleared, the person the old owner had approved could
still transfer the token even after it moved to the new owner — that would be
a security bug. That is why `transferFrom` sets
`s_tokenApprovals[tokenId] = address(0)`.

**Question 3: What is the difference between `safeTransferFrom` and
`transferFrom`?**
Answer: `safeTransferFrom` checks that if the recipient is a contract, it
knows how to accept an NFT via `onERC721Received`. Otherwise the NFT could get
stuck in a contract that can never move it out. For an EOA (a normal wallet)
this check is skipped.

**Question 4: What is `supportsInterface` for, and what is the ERC721 id?**
Answer: This is ERC165 — other contracts/marketplaces ask "are you ERC721?"
The ERC721 interface id is `0x80ac58cd`, and the metadata id is `0x5b5e139f`.

**Question 5: What is the difference between `approve` and
`setApprovalForAll`?**
Answer: `approve` grants permission for only **one** token;
`setApprovalForAll` grants an operator permission for **all** of the owner's
tokens (existing and future). When listing on a marketplace, one of these is
typically used.

**Question 6 (bonus): Why is tokenURI not on-chain, and why an IPFS link?**
Answer: Storing an image/metadata on-chain is very expensive. Only a small URI
(an IPFS link) is kept in the contract, and the actual data lives on IPFS —
cheap and decentralized.
