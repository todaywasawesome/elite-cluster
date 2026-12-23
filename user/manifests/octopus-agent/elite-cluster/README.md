# Octopus Kubernetes agent

Still running from the hand-installed Helm release `elite-cluster` in
`octopus-agent-elite-cluster`. This folder is the in-git replacement; its Application is
parked in `user/apps/notdeployed/octopus-agent.yaml` until the cutover below.

The Kubernetes monitor in the current install crashloops: the Octopus server answers its
gRPC stream with 401, so its stored authentication token is no longer accepted. The
registration tokens from the original install expired long ago, so cutting over needs new
ones.

## Cutover

1. In Octopus (Infrastructure > Deployment Targets), delete the `elite-cluster` target, then
   start "Add Kubernetes agent" and copy the bearer token and the monitor's server access
   token from the generated Helm command.
2. In 1Password, vault `elite-cluster`, create item `octopus-agent` with fields
   `bearer-token` and `server-access-token`.
3. Remove the old release and its state:
   `kubectl delete ns octopus-agent-elite-cluster` (the chart's cluster roles/bindings go
   with `kubectl delete clusterrole,clusterrolebinding -l app.kubernetes.io/instance=elite-cluster`).
4. `git mv user/apps/notdeployed/octopus-agent.yaml user/apps/elite-cluster/` and merge.

The chart registers the agent in Helm `pre-install` hooks, which Argo CD runs as PreSync
hooks on every sync. If re-registration on each sync causes trouble, set
`kubernetes-agent.kubernetesMonitor.registration.register: false` after the first successful sync.
