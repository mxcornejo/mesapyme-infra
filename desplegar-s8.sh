#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
java=mesapyme-ms-solicitudes/src/main/java/cl/mesapyme/solicitudes
files=(mesapyme-web/app/page.tsx mesapyme-web/components/nueva-solicitud.tsx "$java/Publicador.java" "$java/Solicitudes.java")
for f in "${files[@]}"; do
  [[ -f "$f" && ! -L "$f" ]]
  cmp "$f" <(git -C "${f%%/*}" show "HEAD:${f#*/}")
done
export COPYFILE_DISABLE=1
tar czf "$tmp/src.tgz" "${files[@]}"
cat > "$tmp/run.sh" <<'REMOTE'
set -euo pipefail
stage=$PWD
cd "$HOME/mesapyme-integrado"
exec 9>"$HOME/.mesapyme-deploy.lock"
flock -n 9
dc() { (cd mesapyme-infra && sudo docker compose -f compose.oracle.yaml "$@"); }
dc config --quiet
tar tzf "$stage/src.tgz" > "$stage/files"
tar czf "$stage/anterior.tgz" -T "$stage/files"
echo "Respaldo en $stage"
stamp=$(date +%s)
for svc in web solicitudes; do
  image=$(sudo docker inspect -f '{{.Image}}' "mesapyme-integrado-$svc-1")
  sudo docker tag "$image" "mesapyme-integrado-$svc:prev-$stamp"
done
rollback() {
  trap - EXIT
  echo "Restaurando archivos e imágenes $stamp" >&2
  tar xzf "$stage/anterior.tgz"
  for svc in web solicitudes; do
    sudo docker tag "mesapyme-integrado-$svc:prev-$stamp" "mesapyme-integrado-$svc:latest"
  done
  dc up -d --no-build --no-deps solicitudes web
  exit 1
}
trap rollback EXIT
tar xzf "$stage/src.tgz"
dc build solicitudes
dc build web
dc up -d --no-build --no-deps solicitudes web
for i in {1..45}; do
  if curl -fsS --max-time 4 http://127.0.0.1:8090/ -o /dev/null &&
    sudo docker logs --tail 100 mesapyme-integrado-solicitudes-1 2>&1 | grep 'Started Application' >/dev/null &&
    dc exec -T web node -e 'fetch("http://solicitudes:8082/",{signal:AbortSignal.timeout(4000)}).then(r=>{if(r.status>=500)process.exit(1)})'; then
    trap - EXIT
    echo 'Web y Solicitudes responden. Verificar el flujo autenticado.'
    dc ps
    sudo docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}}' $(dc ps -q)
    exit 0
  fi
  sleep 3
done
exit 1
REMOTE
bash -n "$tmp/run.sh"
tar tzf "$tmp/src.tgz"
case "${1:-}" in
  --verificar) exit 0 ;;
  '') ;;
  *) exit 2 ;;
esac
tar -C "$tmp" -cf - run.sh src.tgz | ssh -o StrictHostKeyChecking=yes -o ConnectTimeout=12 -o ServerAliveInterval=20 -i mesapyme-ec2.pem ec2-user@44.205.101.31 'set -e; cd "$(mktemp -d "$HOME/s8.XXXXXXXX")"; tar xf -; bash run.sh'
