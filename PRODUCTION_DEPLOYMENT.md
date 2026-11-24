# Production Deployment Guide

## Overview

This guide covers deploying the Admin Backend to production with Docker Compose or Kubernetes, including CI/CD, monitoring, and logging.

---

## 1. Push to Registry

### Docker Hub

```bash
# Login to Docker Hub
docker login

# Tag image
docker build -t your-username/admin-backend:1.0.0 ./backend

# Push
docker push your-username/admin-backend:1.0.0
```

### AWS ECR

```bash
# Create ECR repository
aws ecr create-repository --repository-name admin-backend

# Login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 123456789.dkr.ecr.us-east-1.amazonaws.com

# Tag and push
docker tag admin-backend:latest 123456789.dkr.ecr.us-east-1.amazonaws.com/admin-backend:1.0.0
docker push 123456789.dkr.ecr.us-east-1.amazonaws.com/admin-backend:1.0.0
```

### Using Push Script

```bash
chmod +x push-to-registry.sh

# Docker Hub
./push-to-registry.sh dockerhub your-username/admin-backend 1.0.0

# AWS ECR
./push-to-registry.sh ecr 123456789.dkr.ecr.us-east-1.amazonaws.com 1.0.0

# Google GCR
./push-to-registry.sh gcr gcr.io/my-project 1.0.0

# Azure ACR
./push-to-registry.sh acr myregistry.azurecr.io 1.0.0
```

---

## 2. CI/CD Pipeline Setup

### GitHub Actions

The repository includes `.github/workflows/ci-cd.yml` with:

- **Testing**: Lint, build, unit tests, e2e tests
- **Building**: Multi-platform Docker image build with caching
- **Security**: Trivy vulnerability scanning
- **Deployment**: Webhook trigger for production deployment

#### Required GitHub Secrets

```
DOCKER_USERNAME        # Docker Hub username
DOCKER_PASSWORD        # Docker Hub token (not password)
DEPLOY_WEBHOOK_URL     # Your deployment endpoint
```

#### Set Up Secrets

```bash
# GitHub CLI
gh secret set DOCKER_USERNAME -b "your-username"
gh secret set DOCKER_PASSWORD -b "your-token"
gh secret set DEPLOY_WEBHOOK_URL -b "https://your-deployment-url"

# Or manually: Settings > Secrets and variables > Actions > New repository secret
```

#### Trigger Deployment

Deployments automatically trigger on:
- Push to `main` branch
- Pull requests to `main` or `develop`

Manual trigger:
```bash
gh workflow run ci-cd.yml -f registry=dockerhub
```

---

## 3. Docker Compose Deployment

### Setup Production Environment

```bash
# Copy and edit environment variables
cp .env.production.example .env.production

# Edit with real values
nano .env.production
```

**Required values:**
- `DOCKER_REGISTRY`: Your registry (e.g., your-username, 123456789.dkr.ecr.us-east-1.amazonaws.com)
- `IMAGE_NAME`: admin-backend
- `IMAGE_TAG`: latest or version tag
- `DB_USER`: admin
- `DB_PASSWORD`: Strong random password
- `DB_NAME`: admin_db
- `JWT_SECRET`: 32+ character random string
- `CORS_ORIGIN`: Your frontend URL
- `LOG_LEVEL`: info (production)

### Deploy

```bash
# Single machine deployment
docker compose -f docker-compose.production.yml --env-file .env.production up -d

# View logs
docker compose -f docker-compose.production.yml logs -f backend

# Stop
docker compose -f docker-compose.production.yml down
```

### With Monitoring (Prometheus + Grafana)

```bash
# Start with monitoring stack
docker compose -f docker-compose.production.yml --profile monitoring up -d

# Access dashboards
# Prometheus: http://localhost:9090
# Grafana: http://localhost:3001 (admin/admin)
```

---

## 4. Kubernetes Deployment

### Prerequisites

```bash
# Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl && sudo mv kubectl /usr/local/bin/

# Install Helm (optional)
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### Deploy

```bash
# Update image references in deployment files
sed -i 's|your-registry|your-username|g' k8s/*.yaml

# Create namespace and deploy
kubectl apply -f k8s/

# View deployment
kubectl get deployments -n admin-backend
kubectl get pods -n admin-backend

# View logs
kubectl logs -n admin-backend -f deployment/admin-backend

# Check service
kubectl get svc -n admin-backend
```

### Configure Ingress

```bash
# Install Ingress Controller (if not present)
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.1/deploy/static/provider/cloud/deploy.yaml

# Create Ingress
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: admin-backend-ingress
  namespace: admin-backend
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - admin-api.yourdomain.com
    secretName: admin-backend-tls
  rules:
  - host: admin-api.yourdomain.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: admin-backend
            port:
              number: 80
EOF
```

### Setup Auto-scaling

Already configured in `deployment.yaml`:
- **Horizontal Pod Autoscaler**: 3-10 replicas based on CPU/memory
- **Pod Disruption Budget**: Ensures minimum availability during updates

```bash
# View HPA status
kubectl get hpa -n admin-backend -w

# Trigger scaling test
kubectl run -it --rm debug --image=busybox:1.28 --restart=Never -n admin-backend -- /bin/sh
# Inside pod: while true; do wget -q -O- http://admin-backend/admin/summary; done
```

---

## 5. Logging Configuration

### Local File Logging

Logs are written to `/app/logs/` inside the container:

```
logs/
├── combined.log      # All logs (JSON format in production)
├── error.log         # Errors only
└── exceptions.log    # Uncaught exceptions
```

Mount to host:
```bash
# In docker-compose.production.yml, volume is already set:
volumes:
  - ./logs:/app/logs

# View logs on host
tail -f logs/combined.log | jq '.'
```

### Centralized Logging - ELK Stack

```bash
# Install ELK (Elasticsearch, Logstash, Kibana)
docker run -d --name elasticsearch -e "discovery.type=single-node" -p 9200:9200 docker.elastic.co/elasticsearch/elasticsearch:8.0.0
docker run -d --name kibana -p 5601:5601 docker.elastic.co/kibana/kibana:8.0.0

# Update log driver in docker-compose.production.yml
logging:
  driver: json-file
  options:
    max-size: "10m"
    max-file: "3"
    labels: "app=admin-backend"
```

### Structured Logging - Sentry Integration

```bash
# 1. Create Sentry account at https://sentry.io

# 2. Update .env.production
SENTRY_DSN=https://key@sentry.io/project-id

# 3. Logs are automatically sent to Sentry dashboard
```

---

## 6. Monitoring & Alerts

### Health Checks

The application provides health endpoints:

```bash
# Health status
curl http://localhost:3000/health

# Readiness
curl http://localhost:3000/ready
```

### Prometheus Metrics

Default endpoints:
- `/admin/summary` - Business metrics
- `/health` - Application health
- `/ready` - Readiness probe

### Grafana Dashboards

```bash
# Access Grafana
http://localhost:3001

# Add Prometheus data source
# Name: Prometheus
# URL: http://prometheus:9090

# Import dashboards from https://grafana.com/dashboards
```

### Alert Rules

Create `prometheus/rules.yml`:

```yaml
groups:
  - name: admin-backend
    interval: 30s
    rules:
      - alert: HighErrorRate
        expr: rate(http_requests_total{status=~"5.."}[5m]) > 0.05
        for: 5m
        annotations:
          summary: "High error rate detected"
      
      - alert: HighMemoryUsage
        expr: container_memory_usage_bytes / 1024 / 1024 > 450
        for: 5m
        annotations:
          summary: "High memory usage"
```

---

## 7. Security Best Practices

### Environment Variables

```bash
# NEVER commit secrets to git
echo ".env.production" >> .gitignore

# Use secure vaults
# - AWS Secrets Manager
# - HashiCorp Vault
# - Azure Key Vault
# - GitHub Secrets
```

### Network Security

```bash
# Restrict CORS to your frontend
CORS_ORIGIN=https://admin.yourdomain.com

# Use HTTPS only
# - Enable SSL/TLS on ingress
# - Use cert-manager for Let's Encrypt
```

### Database Security

```bash
# Strong passwords (30+ chars, mixed case, numbers, symbols)
DB_PASSWORD=$(openssl rand -base64 32)

# Restrict database access
# - Only allow backend service connections
# - Use network policies in Kubernetes

# Regular backups
docker exec admin-postgres-prod pg_dump -U admin admin_db > backup.sql
```

### Image Security

```bash
# Regular security updates
docker pull postgres:16-alpine
docker pull node:22-alpine

# Scan images for vulnerabilities
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy image admin-backend:latest

# Sign images (optional)
# cosign sign-blob admin-backend:latest
```

---

## 8. Backup & Recovery

### Database Backups

```bash
# Full backup
docker exec admin-postgres-prod pg_dump -U admin admin_db > backup-$(date +%Y%m%d).sql

# Automated daily backup
# Add to crontab: 0 2 * * * docker exec admin-postgres-prod pg_dump -U admin admin_db > /backups/backup-$(date +\%Y\%m\%d).sql

# Restore
docker exec -i admin-postgres-prod psql -U admin admin_db < backup-20231201.sql
```

### Volume Backups (Kubernetes)

```bash
# Create PVC snapshot
kubectl apply -f - <<EOF
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshot
metadata:
  name: postgres-backup-$(date +%Y%m%d)
  namespace: admin-backend
spec:
  volumeSnapshotClassName: csi-hostpath-snapclass
  source:
    persistentVolumeClaimName: postgres-pvc
EOF

# List snapshots
kubectl get volumesnapshot -n admin-backend
```

---

## 9. Troubleshooting

### Backend not starting

```bash
# Check logs
docker compose -f docker-compose.production.yml logs backend

# Common issues:
# - Database connection: Check DB_PASSWORD, DATABASE_URL
# - Port conflict: Check if port 3000 is in use
# - Missing secrets: Check all environment variables are set
```

### Database connection failed

```bash
# Test connection
docker exec admin-postgres-prod psql -U admin -c "SELECT 1;"

# Check network connectivity
docker exec admin-backend-prod ping postgres

# View database logs
docker compose -f docker-compose.production.yml logs postgres
```

### High memory usage

```bash
# Check limits
docker stats admin-backend-prod

# Adjust in docker-compose.production.yml
deploy:
  resources:
    limits:
      memory: 1024M  # Increase if needed
```

---

## 10. Deployment Checklist

- [ ] Image pushed to registry
- [ ] GitHub secrets configured
- [ ] `.env.production` created with real values
- [ ] Database backed up
- [ ] SSL/TLS certificates ready
- [ ] Monitoring stack tested
- [ ] Logging configured
- [ ] Health checks passing
- [ ] Load testing completed
- [ ] Disaster recovery plan in place
- [ ] Team trained on deployment process
- [ ] Runbook created for common issues
