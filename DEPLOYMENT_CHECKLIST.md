# Production Deployment Checklist

Use this checklist to ensure your production deployment is complete and secure.

## Pre-Deployment (Week Before)

### Infrastructure
- [ ] Choose hosting platform (AWS, GCP, Azure, or on-premises)
- [ ] Provision resources (compute, storage, networking)
- [ ] Set up backup systems and policies
- [ ] Configure CDN (optional)
- [ ] Arrange SSL/TLS certificates

### Security
- [ ] Generate strong secrets (JWT, database passwords)
- [ ] Review and update CORS origins
- [ ] Set up firewall rules
- [ ] Enable logging and monitoring
- [ ] Run security audit of codebase
- [ ] Review Dockerfile for vulnerabilities

### Registry Setup
- [ ] Create account (Docker Hub, ECR, GCR, or ACR)
- [ ] Set up authentication credentials
- [ ] Configure registry security/access control
- [ ] Test push/pull functionality

## Deployment Day (Before 9am)

### Registry & CI/CD
- [ ] Build and push image to registry: `./push-to-registry.sh ...`
- [ ] Add GitHub secrets:
  - [ ] `DOCKER_USERNAME`
  - [ ] `DOCKER_PASSWORD`
  - [ ] `DEPLOY_WEBHOOK_URL`
- [ ] Test CI/CD pipeline by pushing to develop branch
- [ ] Verify image vulnerability scan passes

### Environment Configuration
- [ ] Copy `.env.production.example` to `.env.production`
- [ ] Generate secure secrets:
  ```bash
  JWT_SECRET=$(openssl rand -base64 32)
  DB_PASSWORD=$(openssl rand -base64 32)
  ```
- [ ] Update all required variables:
  - [ ] `DOCKER_REGISTRY`
  - [ ] `IMAGE_NAME`
  - [ ] `IMAGE_TAG`
  - [ ] `DB_USER`
  - [ ] `DB_PASSWORD`
  - [ ] `DB_NAME`
  - [ ] `JWT_SECRET`
  - [ ] `CORS_ORIGIN`
- [ ] Verify all values are correct
- [ ] Store `.env.production` in secure vault (NOT in git)
- [ ] Add `.env.production` to `.gitignore`

### Docker Compose Deployment (if not using Kubernetes)
- [ ] Run quick start: `./start-production.sh`
- [ ] Verify all services are running: `docker compose ps`
- [ ] Check health endpoint: `curl http://localhost:3000/health`
- [ ] Check database: `docker exec admin-postgres-prod psql -U admin -c "SELECT 1;"`
- [ ] Review logs: `docker compose logs backend -n 50`
- [ ] Verify log files created: `ls -lah logs/`

### Kubernetes Deployment (if using Kubernetes)
- [ ] Update image references in `k8s/*.yaml`
- [ ] Create namespace: `kubectl create namespace admin-backend`
- [ ] Deploy: `kubectl apply -f k8s/`
- [ ] Wait for rollout: `kubectl rollout status deployment/admin-backend -n admin-backend`
- [ ] Check pods: `kubectl get pods -n admin-backend`
- [ ] Check logs: `kubectl logs -n admin-backend -f deployment/admin-backend`
- [ ] Verify service: `kubectl get svc -n admin-backend`
- [ ] Test health: `kubectl port-forward svc/admin-backend 3000:80 -n admin-backend`

## Health Verification

### Endpoints
- [ ] Health: `curl http://localhost:3000/health`
- [ ] Readiness: `curl http://localhost:3000/ready`
- [ ] Auth login: `curl -X POST http://localhost:3000/auth/admin/login`

### Database
- [ ] Connect to database
- [ ] Verify tables created
- [ ] Run sanity queries
- [ ] Backup database

### Logging
- [ ] Check log files exist
- [ ] Verify JSON formatting
- [ ] Review for errors
- [ ] Test log rotation

### Monitoring (if enabled)
- [ ] Prometheus accessible: `http://localhost:9090`
- [ ] Grafana accessible: `http://localhost:3001`
- [ ] Add Prometheus data source
- [ ] Import dashboards
- [ ] Verify metrics flowing

## Load Testing

- [ ] Install load testing tool (ab, wrk, k6, or LoadImpact)
- [ ] Run baseline test: 100 requests
- [ ] Run sustained test: 1000 requests over 1 minute
- [ ] Run spike test: 10x normal load
- [ ] Monitor CPU/memory during tests
- [ ] Review error rates
- [ ] Document results

## Security Verification

- [ ] Verify non-root user in container: `docker exec admin-backend id`
- [ ] Check image with Trivy: `trivy image your-registry/admin-backend:latest`
- [ ] Verify HTTPS/SSL configured (if applicable)
- [ ] Check firewall rules
- [ ] Verify no secrets in image: `docker inspect --format='{{json .Config.Env}}' admin-backend`
- [ ] Test CORS restrictions
- [ ] Verify rate limiting works (if enabled)

## Monitoring & Alerts

- [ ] Configure alerting rules
- [ ] Test alert delivery (email/Slack)
- [ ] Set up incident response procedure
- [ ] Create runbooks for common issues
- [ ] Configure uptime monitoring
- [ ] Set up error tracking (Sentry)

## Backup & Disaster Recovery

- [ ] Take initial database backup
  ```bash
  docker exec admin-postgres-prod pg_dump -U admin admin_db > backup-prod.sql
  ```
- [ ] Verify backup file
- [ ] Test restore procedure on staging
- [ ] Configure automated backups (daily)
- [ ] Store backups in secure location
- [ ] Document recovery procedure

## Documentation

- [ ] Update deployment runbook
- [ ] Document all credentials location
- [ ] Create incident response guide
- [ ] Document rollback procedure
- [ ] Add team to access list
- [ ] Share access credentials securely
- [ ] Conduct team briefing

## Post-Deployment (First 24 Hours)

### Monitoring
- [ ] Watch logs closely for errors
- [ ] Monitor CPU/memory usage
- [ ] Check database connections
- [ ] Verify authentication working
- [ ] Monitor response times

### Testing
- [ ] Manual smoke tests through UI/API
- [ ] Test all authentication flows
- [ ] Test all admin endpoints
- [ ] Verify order processing
- [ ] Check email notifications

### Communication
- [ ] Notify stakeholders of deployment
- [ ] Update status page
- [ ] Send deployment summary email
- [ ] Be available for questions

## Rollback Plan (If Issues Found)

If critical issues found within 24 hours:

```bash
# Docker Compose rollback
docker compose -f docker-compose.production.yml down
# Restore previous version image
docker build -t laundrypal-backend:previous ./backend
docker compose -f docker-compose.production.yml up -d

# Kubernetes rollback
kubectl rollout undo deployment/admin-backend -n admin-backend
kubectl rollout status deployment/admin-backend -n admin-backend

# Database rollback (if needed)
docker exec -i admin-postgres-prod psql -U admin admin_db < backup-prod.sql
```

- [ ] Alert team to issue
- [ ] Execute rollback
- [ ] Verify system stable
- [ ] Post-mortem scheduled
- [ ] Root cause analysis begins

## Weekly Maintenance (After Deployment)

- [ ] Review logs for errors
- [ ] Check resource usage trends
- [ ] Verify backups completed successfully
- [ ] Update documentation
- [ ] Review security alerts
- [ ] Check for new vulnerability advisories

## Monthly Maintenance

- [ ] Update base images (Node, PostgreSQL)
- [ ] Run dependency updates
- [ ] Review and optimize slow queries
- [ ] Analyze performance metrics
- [ ] Update security patches
- [ ] Review access logs
- [ ] Archive old logs

## Quarterly Tasks

- [ ] Full disaster recovery drill
- [ ] Security audit
- [ ] Capacity planning review
- [ ] Cost optimization
- [ ] Team training refresh

---

## Critical Contacts

| Role | Name | Email | Phone |
|------|------|-------|-------|
| On-call Engineer | | | |
| DevOps Lead | | | |
| Database Admin | | | |
| Security Officer | | | |

## Escalation Path

1. First response: On-call engineer
2. 15 min no resolution: DevOps lead
3. 30 min no resolution: Engineering manager
4. 60 min no resolution: Director of Engineering

---

## Sign-Off

| Role | Name | Date | Time | Signature |
|------|------|------|------|-----------|
| Deployment Lead | | | | |
| QA Lead | | | | |
| Product Manager | | | | |
| Engineering Manager | | | | |

---

**Deployment Date:** _______________

**Version Deployed:** _______________

**Notes:** 
```




```

---

**Keep this checklist for reference and update annually or when processes change.**
