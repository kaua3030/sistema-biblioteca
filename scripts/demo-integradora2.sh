#!/usr/bin/env bash
# Demonstracao da Atividade Integradora 2: escalabilidade, recuperacao,
# atualizacao para 1.0.1 e rollback para 1.0.0.
#
# Uso (a partir da raiz do repositorio, com kubectl apontando para o cluster):
#   bash scripts/demo-integradora2.sh
#
# Cada etapa grava a saida real dos comandos em docs/evidencias/integradora2/.

set -euo pipefail

IMAGEM_BASE="${IMAGEM_BASE:-ghcr.io/vitorcruz1520-cloud/sistema-biblioteca}"
DEPLOY="sistema-biblioteca"
CONTAINER="biblioteca"
SERVICE="sistema-biblioteca-service"
PORTA_LOCAL="${PORTA_LOCAL:-8088}"
SAIDA="${SAIDA:-docs/evidencias/integradora2}"

DB_USER="${DB_USER:-biblioteca}"
DB_PASSWORD="${DB_PASSWORD:-biblioteca123}"
DB_NAME="${DB_NAME:-biblioteca}"

mkdir -p "$SAIDA"
ARQUIVO=""

etapa() {
  ARQUIVO="$SAIDA/$1.txt"
  : > "$ARQUIVO"
  echo "### $2" | tee -a "$ARQUIVO"
  echo "### $(date '+%Y-%m-%d %H:%M:%S %z')" | tee -a "$ARQUIVO"
}

rodar() {
  echo "" | tee -a "$ARQUIVO"
  echo "\$ $*" | tee -a "$ARQUIVO"
  "$@" 2>&1 | tee -a "$ARQUIVO"
}

# Mostra a versao que o Service esta entregando (texto do cabecalho no bundle do frontend).
versao_servida() {
  kubectl port-forward "service/$SERVICE" "$PORTA_LOCAL:80" >/dev/null 2>&1 &
  local pf=$!
  sleep 3
  local js
  js=$(curl -s "http://127.0.0.1:$PORTA_LOCAL/" | grep -o 'assets/[^"]*\.js' | head -1)
  {
    echo ""
    echo "\$ curl -s http://127.0.0.1:$PORTA_LOCAL/api/health"
    curl -s "http://127.0.0.1:$PORTA_LOCAL/api/health"
    echo ""
    echo "\$ curl -s http://127.0.0.1:$PORTA_LOCAL/$js | grep -o 'acervo[^\"]*'"
    curl -s "http://127.0.0.1:$PORTA_LOCAL/$js" | grep -o 'acervo[^"]*' | head -1 || true
  } 2>&1 | tee -a "$ARQUIVO" || true
  kill "$pf" 2>/dev/null || true
  wait "$pf" 2>/dev/null || true
}

etapa 00-ambiente "Ambiente do cluster"
rodar kubectl version
rodar kubectl get nodes -o wide

etapa 01-implantacao "Implantacao da versao 1.0.0 (2 replicas)"
kubectl create secret generic biblioteca-db-secret \
  --from-literal=DB_USER="$DB_USER" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --from-literal=DB_NAME="$DB_NAME" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null
rodar kubectl get secret biblioteca-db-secret
rodar kubectl apply -f k8s/postgres.yaml
rodar kubectl rollout status deployment/biblioteca-db --timeout=180s
rodar kubectl apply -f k8s/deployment.yaml
rodar kubectl apply -f k8s/service.yaml
rodar kubectl rollout status "deployment/$DEPLOY" --timeout=240s

etapa 02-verificacao "Verificacao de Pods, Deployment e Service"
rodar kubectl get deployment "$DEPLOY" -o wide
rodar kubectl get pods -l app=sistema-biblioteca -o wide
rodar kubectl get service "$SERVICE"
versao_servida

etapa 03-escala-4 "Escalando de 2 para 4 replicas"
rodar kubectl scale "deployment/$DEPLOY" --replicas=4
rodar kubectl rollout status "deployment/$DEPLOY" --timeout=240s
rodar kubectl get deployment "$DEPLOY"
rodar kubectl get pods -l app=sistema-biblioteca -o wide

etapa 04-escala-2 "Reduzindo de 4 para 2 replicas"
rodar kubectl scale "deployment/$DEPLOY" --replicas=2
sleep 15
rodar kubectl get deployment "$DEPLOY"
rodar kubectl get pods -l app=sistema-biblioteca -o wide

etapa 05-autorrecuperacao "Exclusao manual de um Pod e recriacao automatica"
rodar kubectl get pods -l app=sistema-biblioteca
POD=$(kubectl get pods -l app=sistema-biblioteca -o jsonpath='{.items[0].metadata.name}')
rodar kubectl delete pod "$POD"
rodar kubectl rollout status "deployment/$DEPLOY" --timeout=240s
rodar kubectl get pods -l app=sistema-biblioteca -o wide
rodar kubectl get deployment "$DEPLOY"

etapa 06-atualizacao-1.0.1 "Atualizacao do Deployment para a imagem 1.0.1"
rodar kubectl set image "deployment/$DEPLOY" "$CONTAINER=$IMAGEM_BASE:1.0.1"
rodar kubectl annotate "deployment/$DEPLOY" kubernetes.io/change-cause="versao 1.0.1: exibe a versao no cabecalho" --overwrite
rodar kubectl rollout status "deployment/$DEPLOY" --timeout=240s
rodar kubectl get pods -l app=sistema-biblioteca -o wide
rodar kubectl get deployment "$DEPLOY" -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
rodar kubectl rollout history "deployment/$DEPLOY"
versao_servida

etapa 07-rollback-1.0.0 "Rollback para a versao 1.0.0"
rodar kubectl rollout undo "deployment/$DEPLOY"
rodar kubectl rollout status "deployment/$DEPLOY" --timeout=240s
rodar kubectl get pods -l app=sistema-biblioteca -o wide
rodar kubectl get deployment "$DEPLOY" -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
rodar kubectl rollout history "deployment/$DEPLOY"
versao_servida

echo ""
echo "Evidencias gravadas em $SAIDA/"
