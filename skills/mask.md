# mask

The boundary-masking procedure. Masking is a boundary property, not a storage property. The full
secret value must exist somewhere runnable, or the verifier cannot do its job. Masking is applied
every time a value crosses out of local evidence.

## The two sides of the boundary

- **Unmasked is expected in local evidence.** The proof directory, `raw.md`, temporary JSON, and
  fixtures hold the real value so the verifier can actually run. The full value must exist
  somewhere runnable.
- **Masked is required at every boundary**: chat and transcript, tool stdout, `out.md`, program
  and CERT text, engagement reports, commit messages, screenshots. The masked form keeps a few
  leading and trailing characters and the length, nothing more.

## The masked form

A masked value shows a few leading characters, a few trailing characters, and the length. Nothing
in between. For example a 40-character token becomes `abcd...wxyz (len 40)`. Enough to correlate
and to prove you held the real thing, not enough to use. Use `scripts/mask.py`, a pure
standard-library function, at the boundary; never reimplement masking inline.

## Rules

1. **Never pull a secret into the reasoning model's context** when a file path plus a masked
   receipt answers the question. The orchestrator reads the masked `out.md` and the receipt; the
   raw value stays in `raw.md` for the verifier only.

2. **Never read raw binary or disassembly dumps into context.** Parse inside a script, write the
   structure to a file, emit a one-line receipt. A hex table or a decompiled blob in the context
   is both expensive and a policy risk.

3. **Mask before every outward write.** The dispatcher masks the readable copy of worker output
   before the orchestrator sees it. Reports, commits, and screenshots are masked before they
   leave. If you add a new outward channel, route it through the masker.

4. **Masking is also practical safety.** Upstream model content filters abort a turn on raw
   credential shapes, raw cloud-protocol responses, and key prefixes. Masking at the boundary
   keeps a run from dying mid-turn and keeps engagement data out of third-party model logs.

## What not to do

- **Do not over-mask the evidence.** A constraint that blocks evidence raises false-report risk;
  it does not lower harm. The raw value must stay runnable in local evidence. Mask the boundary,
  not the proof directory.
- **Do not mask so hard the verifier cannot execute.** If the verifier only ever sees masked
  values, it cannot re-run the proof, and the finding degrades to prose with a severity filled in
  from the prose. Masking is a boundary, not a shredder.

## Definition of done

Every value that crosses a boundary is masked to a few leading and trailing characters plus the
length, the full value remains runnable in local evidence, and no raw secret, binary dump, or
disassembly has entered the reasoning context.
