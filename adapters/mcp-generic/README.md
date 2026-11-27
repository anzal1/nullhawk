# Generic adapter

The lowest common denominator: any agent that can run a shell command and read a file. Select
it with `NULLHAWK_ADAPTER=mcp-generic` (the default). No plugin, no SDK. The receipt contract
and the tracker files do the coordination.

Use this for an MCP-capable agent with a shell tool, a local open-weight model behind a CLI, or
a custom orchestrator script.

## Mapping

| Operation | Generic |
|---|---|
| load-skill | Tell the agent: "Read SKILL.md, then the skill file for this lane." Or paste the file. |
| spawn-worker | A shell command: `sh scripts/dispatch.sh run LANE TASK --model M`. The command prints the receipt line. |
| spawn-reviewer | The same command with `NULLHAWK_FINDER_MODEL=<finder>` and a different `--model`. |
| read-slice | A file read: `sh scripts/dispatch.sh tail ID -n 40`, or any "read file lines A to B" tool on `out.md`. |

## Example

```sh
cp registry/models.example.yml registry/models.yml    # set invoke.mcp-generic for your CLI
export NULLHAWK_ADAPTER=mcp-generic

sh scripts/doctor.sh --no-sandbox
sh scripts/dispatch.sh run recon tasks/recon.md --model cheap-bulk
sh scripts/dispatch.sh list -n 5
sh scripts/dispatch.sh tail 261127-101500-recon-4242 -n 40
python3 -I scripts/track.py advance NH-0001 --evidence "lanes/recon/runs/<id>/out.md"
```

Any CLI that takes a prompt on stdin and prints the answer works with one registry line:

```yaml
mcp-generic: "your-llm-cli --model {model}"
```

If your CLI needs something this template cannot express, write a small script that follows
the runner contract (`MODEL [PROMPT_FILE|-]` in, answer on stdout, non-zero on failure) and
set `NULLHAWK_RUNNER=/path/to/script`.
