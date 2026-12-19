# Atividade Integradora 2: escalabilidade, recuperação e atualização

Continuação da Integradora 1. A aplicação roda no Kubernetes como uma imagem única
(`ghcr.io/vitorcruz1520-cloud/sistema-biblioteca`), com 2 réplicas, um Service
`ClusterIP` e o PostgreSQL em `k8s/postgres.yaml`.

## Versões publicadas no GHCR

| Versão | Mudança |
|--------|---------|
| `1.0.0` | Primeira versão no Kubernetes |
| `1.0.1` | O cabeçalho passa a exibir "versão 1.0.1" (`app/frontend/src/App.tsx`) |

## Demonstração automática

Com o `kubectl` apontando para o cluster, a partir da raiz do repositório:

```bash
bash scripts/demo-integradora2.sh
```

O script executa todas as etapas abaixo e grava a saída real de cada comando em
`docs/evidencias/integradora2/`.

## Etapas e comandos

### 1. Verificar Pods e Deployment

```bash
kubectl get deployment sistema-biblioteca -o wide
kubectl get pods -l app=sistema-biblioteca
kubectl get service sistema-biblioteca-service
```

### 2. Escalar de 2 para 4 réplicas

```bash
kubectl scale deployment/sistema-biblioteca --replicas=4
kubectl get pods -l app=sistema-biblioteca
```

### 3. Reduzir de 4 para 2 réplicas

```bash
kubectl scale deployment/sistema-biblioteca --replicas=2
kubectl get pods -l app=sistema-biblioteca
```

### 4. Autorrecuperação (self-healing)

```bash
kubectl delete pod <nome-de-um-pod>
kubectl get pods -l app=sistema-biblioteca
```

O ReplicaSet percebe que faltou uma réplica e cria um Pod novo com outro nome.

### 5. Atualizar para a versão 1.0.1

```bash
kubectl set image deployment/sistema-biblioteca biblioteca=ghcr.io/vitorcruz1520-cloud/sistema-biblioteca:1.0.1
kubectl annotate deployment/sistema-biblioteca kubernetes.io/change-cause="versao 1.0.1: exibe a versao no cabecalho" --overwrite
kubectl rollout status deployment/sistema-biblioteca
kubectl rollout history deployment/sistema-biblioteca
```

### 6. Rollback para a versão 1.0.0

```bash
kubectl rollout undo deployment/sistema-biblioteca
kubectl rollout status deployment/sistema-biblioteca
kubectl rollout history deployment/sistema-biblioteca
```

### 7. Conferir a versão servida

```bash
kubectl port-forward service/sistema-biblioteca-service 8088:80
```

Abra `http://localhost:8088`. Na 1.0.1 o cabeçalho mostra "versão 1.0.1"; depois
do rollback, volta ao texto da 1.0.0.

## Evidências

| Arquivo | O que mostra |
|---------|--------------|
| `evidencias/integradora2/01-implantacao.txt` | Secret, banco, Deployment e Service aplicados |
| `evidencias/integradora2/02-verificacao.txt` | 2 Pods, Deployment, Service e resposta HTTP |
| `evidencias/integradora2/03-escala-4.txt` | Escala para 4 réplicas |
| `evidencias/integradora2/04-escala-2.txt` | Redução para 2 réplicas |
| `evidencias/integradora2/05-autorrecuperacao.txt` | Pod excluído e substituído |
| `evidencias/integradora2/06-atualizacao-1.0.1.txt` | Rollout da 1.0.1 e histórico |
| `evidencias/integradora2/07-rollback-1.0.0.txt` | Rollback e histórico |
| `evidencias/replicas4 2026-11-25 112136.png` | Print da escala para 4 réplicas |
| `evidencias/replicas2 2026-11-25 112236.png` | Print da redução e da exclusão de Pod |
| `evidencias/volta1.0.0 2026-11-25 112321.png` | Aplicação aberta no navegador após o rollback |
