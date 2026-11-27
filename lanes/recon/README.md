# recon lane

Maps the attack surface and finds the contact or recipient for a target. It runs in all three
modes and is the first lane against any new target. **Inputs**: an in-scope target (a domain, an
org, an app, a repo, or a package set) confirmed by the scope file. It drives mature OSS discovery
tools as workers (subfinder, amass, httpx, katana; see `docs/oss-landscape.md`), extracts the
client model with scripted parsing only (base URLs, route table, gate layer, token scheme,
identity provider), and finds the security contact (`security.txt`, security and contact pages,
app-store developer contact, a live mail domain). **Receipt output**: a surface map and a contact
list on disk, each entry carrying its source, with the orchestrator reading only one-line receipts
and named slices, never bulk output. Every candidate it surfaces is a lead for the reproduce lane,
never a finding. See `skills/recon.md`.
