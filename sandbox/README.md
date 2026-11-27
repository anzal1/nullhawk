# Sandbox

Nullhawk workers scan, decompile, and fire real exploits. They also open files they did not
write: downloaded apps, bundles, target repos. None of that runs on your laptop. It runs in a
disposable Linux VM with limited network, and the host stays clean.

## What the VM gives you

- **Containment.** A malicious artifact or a bad payload hits a throwaway guest. Your host
  files, shell history, browser sessions, and keys are not mounted.
- **Controlled egress.** Outbound traffic is default-drop with an allow-list: in-scope hosts,
  your model endpoints, package sources. A compromised artifact cannot phone home, and
  engagement data cannot leave through a side channel.
- **Short-lived credentials.** Vendor credentials and engagement credentials live in the VM for
  the run and go away with it. They never touch the host or the orchestrator's context.
- **Reproducibility.** A pinned image plus a provision step defines the toolchain. Every run
  starts from a fresh instance, so state never bleeds between targets.
- **Bounded load.** The VM is capped (4 CPUs, 4 GB by default) and started at low priority, so
  a batch does not melt the machine. Run at most two heavy lanes at once.

## Layout

```
sandbox/
  README.md               this file
  provision.sh            up, status, exec, egress, wipe, run
  egress-policy.example   copy to egress-policy and edit
  image/                  your image notes and sandbox/image/packages.txt (toolchain list)
  .state/                 generated VM config (gitignored)
```

## Run it

Lima is the default path: free, open source, no account, one YAML file per VM, macOS and
Linux hosts. `brew install lima` or your distro package.

```sh
# one time: choose a guest image and pin it (see "Choosing an image")
export NULLHAWK_IMAGE_URL="https://example.invalid/path/to/cloud-image.img"   # TODO
export NULLHAWK_IMAGE_SHA="<sha256 of that file>"                            # TODO
cp sandbox/egress-policy.example sandbox/egress-policy                        # then edit

sh sandbox/provision.sh up            # fresh instance, egress applied
export NULLHAWK_EXEC_PREFIX="sh $PWD/sandbox/provision.sh exec --"
sh scripts/doctor.sh                  # sandbox reachable? worker ping ok?
sh scripts/dispatch.sh run recon tasks/recon.md --model cheap-bulk
sh sandbox/provision.sh wipe          # delete the VM and the work dir
```

Or let one command own the whole lifecycle: `sh sandbox/provision.sh run -- <command>` brings
the VM up, runs the command inside, and wipes it on exit.

The dispatcher runs only the model-invoking runner inside the VM (`NULLHAWK_EXEC_PREFIX`). The
prompt goes in on stdin and the answer comes back on stdout, so the repo is mounted read-only
and masked output is written on the host. Agent CLIs that execute tools do so inside the VM,
in the writable work directory.

## Choosing an image

`provision.sh` does not pick one for you, on purpose. Choose a current, supported Linux cloud
image for your host architecture (aarch64 on Apple silicon, x86_64 elsewhere), pin its
sha256, and put your toolchain in `sandbox/image/packages.txt`, one package per line:
decompilers, recon tools, an exploit framework if the mode needs one. Treat the package list
as the single definition of the lab. Keep it small. Anything optional should be
feature-detected by the lane, never assumed.

## Egress policy

`egress-policy.example` is the template. Entries are `kind host ports`. The scope file's
hosts are merged in automatically through `scripts/scope.py egress`, so a target you
authorize is reachable and one you do not is not. Known limits of the skeleton:

- Hostnames resolve to addresses at apply time. Re-run `provision.sh egress` if they rotate.
- Wildcard scope entries cannot be expressed in a firewall. List concrete hosts, or put an
  allow-listing proxy in front of the VM.
- DNS is open to any resolver until you pin it (a marked TODO in `provision.sh`).

## Other virtualization paths

The contract is "work runs in a disposable, network-constrained VM; the host and the
orchestrator context stay clean". Any of these satisfies it if you rewrite the five
functions in `provision.sh`:

- Multipass (Canonical, free): `multipass launch`, `multipass exec`, `multipass delete --purge`.
- Plain QEMU or libvirt with a cloud-init seed, on a Linux host.
- Firecracker or Cloud Hypervisor microVMs, on a Linux host with KVM.

A container alone is a weaker boundary, because it shares the host kernel. Fine for
web-only recon, not for exploit work against untrusted artifacts.

## What never goes in the VM

Your personal keys, your cloud credentials, your ssh agent, and your browser profile. Give
the run what it needs and nothing else.
