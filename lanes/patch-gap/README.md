# patch-gap lane

Mines incomplete fixes and the missed siblings of known patches. It applies in bounty and
defensive modes. **Inputs**: a repository's recent security commits, advisories, or patch notes.
It reads each fix, then checks whether the patch closed the whole class or just the one reported
payload: sibling inputs, adjacent endpoints, the same weakness one layer over, a different
encoding of the blocked payload. An incomplete fix that still lets a variant fire is a live
finding; a complete one is a tested negative worth recording. Deep call-graph and sink tracing on
each candidate goes to a frontier reasoner worker, while mechanical diffing fans out to cheap
workers. **Receipt output**: a list on disk of incomplete-fix candidates with the sibling that
still fires and a reproduction, each promoted to the reproduce lane, plus one-line receipts.
Defensively, the same lane confirms a fix closed the root cause rather than the symptom and hands
off to the harden-verify lane.
