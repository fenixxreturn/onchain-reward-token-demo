# On-Chain Reward Token Demo

Minimal Foundry project: contributors earn ERC-20 reward tokens when a task
is marked complete, and each task can be rewarded **exactly once on-chain**.

## The point: idempotent minting

An off-chain "check DB, then mint" flow can double-mint under concurrency or
retries (read-then-write race). Here the idempotency guard lives on-chain:

```solidity
if (rewarded[taskId]) revert AlreadyRewarded(taskId);
rewarded[taskId] = true;   // effect before interaction (CEI)
token.mint(to, amount);
```

Two transactions for the same `taskId` cannot both succeed — the second
reverts `AlreadyRewarded`, whatever the caller's retry logic does.

## Contracts

- `src/RewardToken.sol` — ERC-20 (OpenZeppelin v5), `Ownable2Step`; only the
  owner (the distributor) can mint.
- `src/RewardDistributor.sol` — `Ownable2Step`; owner calls
  `reward(taskId, to, amount)`, which validates inputs, marks the task
  rewarded, mints, and emits `Rewarded`.

## Tests

Dependencies are standard Foundry libs (not vendored). Fetch them once, then run:

```
forge install foundry-rs/forge-std OpenZeppelin/openzeppelin-contracts
forge test
```

Covers: unauthorized reward/mint revert, double-reward reverts
`AlreadyRewarded` (exact selector), exact balances/supply after reward,
zero-address/zero-amount reverts, two-step ownership transfer, and a fuzz
property (total supply == sum of unique rewarded amounts) that was
mutation-checked: deleting the idempotency guard makes it fail.

## Scope / limits

Demo-sized on purpose: a single trusted rewarder (owner), no batch rewards,
no pausing, no reward schedule, not audited. The design isolates one idea —
on-chain per-task idempotency — and tests it properly.
