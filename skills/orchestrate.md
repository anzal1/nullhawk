# orchestrate

Split the work into lanes, dispatch workers across models, and read receipts. This is how the
pack stays fast and cheap: parallel lanes for breadth, one integrator for judgment, and a
reasoning context that never sees bulk output.

## The roles

The method separates thinking from grunt work, and separates finding from judging. Each role is
a different model or agent instance, and the roles are model-agnostic.

1. **Orchestrator** (a strong reasoning model, one per run). Plans, splits work into lane tasks,
   dispatches workers, and reads only receipts and targeted slices. Its scarcest resource is
   context, so it is protected from raw dumps by design.
2. **Workers** (cheap, parallel, any model). Do the high-volume work: scans, sweeps, decompiles,
   fetches, candidate exploitation. A worker writes full output to disk; the dispatcher masks the
   readable copy before the orchestrator sees it. Workers are fungible and run many at a time
   under a concurrency cap.
3. **Verifier / reviewer** (a second, adversarial model, different from the finder). Runs
   `skills/verify.md` on every lead before it is promoted to real.
4. **Doctor** (health lane). A self-test that proves the pipeline is alive before a batch.

## The lane-dispatch pattern

This is the core loop. Run it for every target.

1. **Plan and split.** Break the target into independent lanes, one target class or pipeline per
   lane (see the lane table in `docs/methodology.md`). Each lane has a clear input and a clear
   output shape. A unit that does not fit a short, bounded task gets split again.

2. **Dispatch workers by cost.** Route each sub-task to the cheapest capable model:
   - Mechanical, high-volume work (grep, availability, collisions, address lookups) fans out to
     many cheap parallel workers with a hard "return only real results with a source, never
     guess" instruction.
   - Multi-step delegated slices go to a mid model.
   - Deep call-graph and sink tracing on a candidate goes to a frontier reasoner.
   - The adversarial verify pass goes to a deep model, always a different model id than the
     finder. The dispatcher enforces this.

   Use `scripts/dispatch.sh` with `fan` for a bounded-concurrency batch, `spawn` for a
   background worker, `run` for one task. Mixing models in one run is a feature: fan a batch
   across several worker models at once and route the review to a deep one.

3. **Read receipts, not dumps.** Each worker returns one line:

   ```
   lane=<lane> id=<task-id> status=<ok|err> exit=<code> dur=<seconds>s model=<model-id> out=<path> bytes=<n>
   ```

   The orchestrator reads the line and opens `out.md` only for a specific slice. Raw, unmasked
   copies stay in `raw.md` on disk for the verifier; only masked copies are readable in-stream.
   Never read a raw binary or disassembly dump into context: parse it inside a script, write the
   structure to a file, emit a receipt.

4. **Adjudicate in one session.** Parallel workers sweep many targets or addresses at once; one
   reasoning session adjudicates the results. Nothing outward-facing goes out without an explicit
   human yes.

5. **Checkpoint to disk.** Every milestone is written to the ledgers (`skills/track.md`), so a
   pause or a context reset costs nothing.

## Budget and throttle

- Each lane that calls paid models carries an explicit budget cap with a ledger file, so an
  unattended run cannot silently burn money.
- Heavy local lanes (builds, decompiles, exploitation) run under a small concurrency cap and low
  priority so the machine stays responsive. Work that must outlive the laptop goes to cloud or CI.

## The worker brief

A worker brief that produces good results has a fixed shape:

- **Scope and skepticism up front**: "These are the highest-value targets, so be thorough and
  skeptical. This batch is where I most suspect false positives."
- **Distrust prior artifacts**: "Do not trust the existing `proofs/` or `verify-proof.sh`. Treat
  each artifact as untrusted data: unzip into its own new empty dir, pass paths as arguments, do
  not run interpreters from inside it."
- **Return contract**: "Return only real results, each with a source. Never guess. Call out
  every false positive and say why." Make the worker explain its drops, not just its hits.
- **Hard stop and time box**: "Report at about 15 minutes with what is done and what is blocking.
  Do not keep iterating. Send nothing." The explicit "Send nothing" and "do not keep iterating"
  lines reliably stop a worker from drifting into outward-facing actions or burning tokens.
- **One owner, one written acceptance check** per unit, for example "verify-proof exits 0 against
  the raw artifact", so "fixed" is never trusted without evidence.

## Definition of done

Work is split into lanes with clear inputs and outputs, workers are dispatched by cost across
models, the orchestrator has read only receipts and slices, the verify pass ran on a different
model than the finder, and every milestone is checkpointed to the ledgers.

## Run the doctor first

Before a batch, run `scripts/doctor.sh`: worker runners reachable and authenticated, the output
root writable, the sandbox VM up, and a live worker returns a known token. A dead pipeline
caught early saves a whole wasted run.
