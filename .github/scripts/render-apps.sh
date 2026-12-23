#!/usr/bin/env bash
# Render every app Argo CD deploys (user/apps/elite-cluster/*.yaml) the way Argo would,
# plus the Argo CD bootstrap, then validate the output with kubeconform.
# Fails if any app doesn't render or produces invalid objects.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
out=$(mktemp -d)
fail=0

render() { # name dir namespace
  local name=$1 dir=$2 ns=$3
  echo "::group::$name ($dir)"
  if [ -f "$dir/Chart.yaml" ]; then
    helm dependency update "$dir" >/dev/null
    helm template "$name" "$dir" --namespace "$ns" --include-crds --skip-schema-validation > "$out/$name.yaml"
  elif [ -f "$dir/kustomization.yaml" ]; then
    kustomize build --enable-helm "$dir" > "$out/$name.yaml"
  else
    cat "$dir"/*.yaml > "$out/$name.yaml"
  fi
  echo "$(grep -c '^kind:' "$out/$name.yaml" || true) objects"
  echo "::endgroup::"
}

for app in user/apps/elite-cluster/*.yaml; do
  name=$(yq '.metadata.name' "$app")
  dir=$(yq '.spec.source.path' "$app")
  ns=$(yq '.spec.destination.namespace' "$app")
  if ! render "$name" "$dir" "$ns"; then echo "::error file=$app::$name failed to render"; fail=1; fi
done
render argo-cd bootstrap/argo-cd argocd || { echo "::error::bootstrap/argo-cd failed to render"; fail=1; }

# CRD-based objects (Longhorn, cert-manager, ...) have no built-in schema; skip those.
kubeconform -summary -ignore-missing-schemas -skip CustomResourceDefinition "$out"/*.yaml || fail=1
exit $fail
