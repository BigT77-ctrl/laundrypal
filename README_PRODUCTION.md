# Admin Backend - Complete Production Setup

A production-ready NestJS admin backend with Docker, CI/CD, monitoring, and logging.

## 📦 What's Included

- ✅ **Multi-stage Docker Build** - Optimized 69.8MB image (Node.js 22-Alpine)
- ✅ **CI/CD Pipeline** - GitHub Actions with testing, security scanning, auto-deployment
- ✅ **Environment Management** - Separate configs for dev, staging, production
- ✅ **Logging** - Winston-based structured JSON logging to files
- ✅ **Monitoring** - Prometheus + Grafana stack ready
- ✅ **Registry Support** - Docker Hub, AWS ECR, Google GCR, Azure ACR
- ✅ **Kubernetes Ready** - Full manifests with HPA, PDB, security policies
- ✅ **Security** - Non-root users, secrets management, vulnerability scanning
- ✅ **High Availability** - 3 replicas, auto-scaling, pod disruption budgets
- ✅ **Database** - PostgreSQL 16 Alpine with backups and recovery

## 🚀 Quick Start (5 minutes)

### Option 1: Docker Compose (Local/Single Server)

```bash
# 1. Make script executable
chmod +x start-production.sh

# 2. Run (auto-generates secrets, creates .env.production)
./start-production.sh

# 3. Done! Backend is running at http://localhost:3000
```

### Option 2: Manual Docker Compose

```bash
# Copy environment template
cp .env.production.example .env.production

# Generate secure values
sed -i "s|CHANGE_ME_TO_RANDOM_STRING.*|$(openssl rand -base64 32)|" .env.production
sed -i "s|CHANGE_ME_TO_STRONG_PASSWORD|$(openssl rand -base64 32)|" .env.production

# Start services
docker compose -f docker-compose.production.yml --env-file .env.production up -d

# Check status
docker compose -f docker-compose.production.yml ps
```

### Option 3: Kubernetes

```bash
# Update image references
sed -i 's|your-registry|your-username|g' k8s/*.yaml

# Deploy
kubectl apply -f k8s/

# Check status
kubectl get pods -n admin-backend
kubectl logs -n admin-backend -f deployment/admin-backend
```

## 📋 Configuration

### Environment Variables

Required:
```bash
JWT_SECRET              # 32+ character random string
DB_PASSWORD             # Strong password for PostgreSQL
CORS_ORIGIN             # Your frontend URL
```

Optional:
```bash
LOG_LEVEL               # info, debug, warn, error
SENTRY_DSN              # Error tracking
NEW_RELIC_LICENSE_KEY   # APM monitoring
```

See `.env.production.example` for all options.

## 🔄 CI/CD Pipeline

GitHub Actions automatically:
1. **Tests** - Linting, unit tests, e2e tests
2. **Builds** - Multi-platform Docker image
3. **Scans** - Trivy security scanning
4. **Pushes** - To your registry
5. **Deploys** - Triggers production deployment

### Setup

```bash
# 1. Add GitHub Secrets
gh secret set DOCKER_USERNAME -b "your-username"
gh secret set DOCKER_PASSWORD -b "your-token"
gh secret set DEPLOY_WEBHOOK_URL -b "https://your-webhook"

# 2. Push to trigger pipeline
git push origin main
```

## 📊 Monitoring & Logging

### Logs

Structured JSON logs to files:
```bash
tail -f logs/combined.log | jq '.'
```

### Prometheus + Grafana

```bash
# Start monitoring stack
docker compose -f docker-compose.production.yml --profile monitoring up -d

# Access dashboards
http://localhost:9090   # Prometheus
http://localhost:3001   # Grafana (admin/admin)
```

### Health Checks

```bash
curl http://localhost:3000/health  # Overall health
curl http://localhost:3000/ready   # Readiness
```

## 🗂️ File Structure

```
.
├── backend/                          # NestJS application
│   ├── src/
│   │   ├── admin/                   # Admin module with dashboard
│   │   ├── auth/                    # Authentication
│   │   └── orders/                  # Orders management
│   ├── Dockerfile                   # Multi-stage build
│   ├── .dockerignore
│   ├── package.json
│   ├── .env.local                   # Local development
│   ├── .env.production              # Production (not in git)
│   └── tsconfig.json
├── .github/
│   └── workflows/
│       └── ci-cd.yml                # GitHub Actions pipeline
├── k8s/
│   ├── deployment.yaml              # Kubernetes deployment
│   └── database.yaml                # PostgreSQL StatefulSet
├── docker-compose.yml               # Local development
├── docker-compose.production.yml    # Production stack
├── prometheus.yml                   # Monitoring config
├── push-to-registry.sh              # Registry push script
├── start-production.sh              # Quick start script
├── PRODUCTION_DEPLOYMENT.md         # Detailed deployment guide
└── README.md                        # This file
```

## 📈 API Endpoints

### Health & Status

- `GET /health` - Application health
- `GET /ready` - Readiness probe

### Authentication

- `POST /auth/admin/login` - Admin login
- `POST /auth/driver/login` - Driver login
- `POST /auth/driver/register` - Driver registration
- `POST /auth/otp` - Request OTP
- `POST /auth/otp/verify` - Verify OTP

### Admin Dashboard (Protected)

- `GET /admin/summary` - Dashboard summary
- `GET /admin/metrics` - Business metrics
- `GET /admin/activity` - Activity log
- `GET /admin/orders` - Order list
- `PATCH /admin/orders/:id/status` - Update order status

## 🔐 Security Features

- ✅ Non-root container user
- ✅ Read-only root filesystem
- ✅ No privilege escalation
- ✅ Dropped capabilities
- ✅ Secrets not in image
- ✅ JWT authentication
- ✅ CORS configured
- ✅ Trivy security scanning
- ✅ Kubernetes security policies
- ✅ Network policies support

## 📦 Registry Support

### Docker Hub

```bash
./push-to-registry.sh dockerhub your-username/admin-backend 1.0.0
```

### AWS ECR

```bash
./push-to-registry.sh ecr 123456789.dkr.ecr.us-east-1.amazonaws.com 1.0.0
```

### Google GCR

```bash
./push-to-registry.sh gcr gcr.io/my-project 1.0.0
```

### Azure ACR

```bash
./push-to-registry.sh acr myregistry.azurecr.io 1.0.0
```

## 🚨 Troubleshooting

### Backend not starting

```bash
# Check logs
docker compose -f docker-compose.production.yml logs backend

# Common causes:
# - Database password incorrect
# - Port 3000 already in use
# - Missing environment variables
```

### Database connection failed

```bash
# Test connection
docker exec admin-postgres-prod psql -U admin -c "SELECT 1;"

# Check network
docker exec admin-backend-prod ping postgres
```

### High memory usage

```bash
# Monitor
docker stats admin-backend-prod

# Adjust limits in docker-compose.production.yml
```

See `PRODUCTION_DEPLOYMENT.md` for comprehensive troubleshooting.

## 📚 Documentation

- **[PRODUCTION_DEPLOYMENT.md](./PRODUCTION_DEPLOYMENT.md)** - Complete deployment guide
- **[ADMIN_BACKEND_SETUP.md](./ADMIN_BACKEND_SETUP.md)** - Backend setup details
- **[RUNNING_SERVICES.md](./RUNNING_SERVICES.md)** - Current services status

## 🔄 Updates & Maintenance

### Update Image

```bash
# Build new version
docker build -t laundrypal-backend:v1.1.0 ./backend

# Push to registry
./push-to-registry.sh dockerhub your-username/admin-backend v1.1.0

# Update docker-compose.production.yml
IMAGE_TAG=v1.1.0

# Restart
docker compose -f docker-compose.production.yml --env-file .env.production up -d
```

### Database Backup

```bash
# Full backup
docker exec admin-postgres-prod pg_dump -U admin admin_db > backup.sql

# Restore
docker exec -i admin-postgres-prod psql -U admin admin_db < backup.sql
```

## 🤝 Contributing

1. Create feature branch: `git checkout -b feature/my-feature`
2. Commit changes: `git commit -am 'Add feature'`
3. Push: `git push origin feature/my-feature`
4. Pipeline runs automatically on PR
5. Merge after approval

## 📝 License

UNLICENSED

## 💬 Support

For issues, refer to:
- GitHub Issues
- Deployment guide: PRODUCTION_DEPLOYMENT.md
- Logs: `docker compose logs -f`

---

**Production Ready** ✅ - Deploy with confidence!
