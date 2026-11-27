# Tool guidance

Which tool for which job, and the output discipline that keeps the reasoning context small. This
component is prepended to workers so they use the right tool and return the right shape.

## Output discipline (the rule that matters most)

- **Receipts, not dumps.** Write bulk output to a file. Return one line:
  `lane=<lane> id=<id> status=<ok|err> exit=<code> dur=<s>s model=<id> out=<path> bytes=<n>`.
- **The cheapest token is the one that never enters the context.** Push all grep, dump, hex, and
  decompile volume to disk. Print only masked one-line receipts to the stream.
- **Parse binaries in a script, never in context.** Read the structure out with a script, write
  it to a file, emit a receipt. Never read a raw binary or disassembly into the reasoning context.
- **Mask at the boundary.** The readable copy (`out.md`) is masked; the raw copy (`raw.md`) stays
  on disk for the verifier.

## Which tool for which job

- **Subdomain and asset discovery, liveness, crawling, scanning, injection, secret detection,
  mobile analysis**: drive the mature OSS tool as a worker. Do not reimplement a solved layer.
  The tool-to-lane map is in `docs/oss-landscape.md`.
- **Existence and availability checks**: plain `grep` and a cheap worker beat a heavy model.
  Fan them out with a hard "return only real results with a source, never guess" instruction.
- **Reading decompiled code at volume**: a cheap, high-volume worker (a local open-weights model
  works well here). It costs nothing per token and does not rate-limit. Its right use is reading
  at volume, not existence checks.
- **Deep call-graph and sink tracing on a candidate**: a frontier reasoner.
- **The adversarial verify pass**: a deep model, always a different model id than the finder.
- **Ledger updates**: `scripts/track.py`, file-locked.
- **Scope checks**: `scripts/scope.py`, before touching any target.
- **Masking**: `scripts/mask.py`, at every boundary. Never reimplement inline.

## Untrusted artifacts

Every downloaded app, bundle, or repo is hostile. Unzip each into its own fresh empty directory.
Keep scripts in a different directory and pass the artifact path as an argument. Run interpreters
isolated so a planted module cannot execute on import. All of it inside the sandbox VM.

## Diagnosing a failing worker

- Read the first streamed event and the provider's own status field, not the adapter's exception
  text. A provider can return a block reason inside a `200` that a naive adapter reads as a stream
  error, then retries forever over a huge prompt. The guard converts a block into an immediate
  non-retried error.
- A UI click timeout is not proof the action failed. Verify the real state (the Sent folder, the
  written file) before retrying.
- Re-check which account or session a browser pane is bound to after any restart.
