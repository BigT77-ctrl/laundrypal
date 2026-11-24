# Admin Backend - Running Status ✓

## Services Running

Both services are deployed and healthy:

```
admin-backend    laundrypal-backend   UP (healthy)   0.0.0.0:3300->3000/tcp
admin-postgres   postgres:16-alpine   UP (healthy)   0.0.0.0:5432->5432/tcp
```

## Backend Status

- ✓ Container: Running
- ✓ Port: 3300 (external), 3000 (internal)
- ✓ Health: Healthy
- ✓ All routes mapped and registered

## Registered API Routes

### Authentication Endpoints

- `POST /auth/otp` - Request OTP for phone verification
- `POST /auth/otp/verify` - Verify OTP code
- `POST /auth/register/otp` - Request OTP for customer registration
- `POST /auth/register/verify` - Register new customer with verified OTP
- `POST /auth/login/otp` - Request OTP for customer login
- `POST /auth/login/verify` - Login customer with OTP
- `POST /auth/admin/login` - Admin login (email/password)
- `POST /auth/driver/login` - Driver login (email/password)
- `POST /auth/driver/register` - Register new driver

### Admin Dashboard Endpoints (Protected with JWT)

All admin endpoints require `Authorization: Bearer <token>` header

- `GET /admin/health` - System health status
- `GET /admin/summary` - Dashboard summary with KPIs
- `GET /admin/metrics` - Daily, weekly, monthly metrics
- `GET /admin/activity` - Recent admin activities
- `GET /admin/orders` - List all orders
- `PATCH /admin/orders/:id/status` - Update order status
- `POST /admin/actions/:action` - Log custom admin actions

### Orders Endpoints

- `GET /orders` - List orders
- `PATCH /orders/:id/status` - Update order status
- `GET /tracking/:orderId` - Track order
- `PATCH /tracking/:orderId` - Update tracking

## Quick Start Guide

### Get Admin Token

**Credentials:** 
- Email: `admin@example.com`
- Password: `admin`

```bash
curl -X POST http://localhost:3300/auth/admin/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"admin"}'
```

**Response:**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expires_in": "24h"
}
```

### Access Protected Admin Endpoints

```bash
curl -H "Authorization: Bearer <token>" \
  http://localhost:3300/admin/summary
```

### Test Health Endpoint

```bash
curl http://localhost:3300/health
```

## Database

**PostgreSQL 16 Alpine**
- Host: localhost:5432
- Username: admin
- Password: admin (default, change in production)
- Database: admin_db
- Status: Healthy and accepting connections

## Logs

View all service logs:
```bash
docker compose logs -f
```

View backend logs only:
```bash
docker compose logs -f backend
```

View postgres logs only:
```bash
docker compose logs -f postgres
```

## Stop & Cleanup

```bash
# Stop services
docker compose down

# Stop and remove data
docker compose down -v

# View running containers
docker compose ps
```

## Image Details

- **Registry**: Docker Hub
- **Image Name**: `laundrypal-backend:latest`
- **Size**: 69.8MB
- **Base**: Node.js 22-Alpine
- **Multi-stage Build**: Yes
- **Non-root User**: Yes (nodejs)
- **Process Manager**: dumb-init
- **Healthcheck**: Included
- **Security**: Minimal base, no vulnerabilities in core

## Configuration

Environment variables are set in `docker-compose.yml`:
- `NODE_ENV=development`
- `PORT=3000`
- `JWT_SECRET=your-secret-key-change-in-production`
- `DATABASE_URL=postgresql://...`

Change for production in `.env` file or update docker-compose.yml.

## Next Steps

1. **Push to Registry**: `docker build -t your-registry/admin-backend:latest ./backend && docker push your-registry/admin-backend:latest`
2. **Set Up CI/CD**: GitHub Actions or GitLab CI
3. **Production Configuration**: Update JWT secrets, DB credentials, enable HTTPS
4. **Monitoring**: Add logging, APM, and alerting
5. **Database Migrations**: Add migration system
6. **API Documentation**: Generate Swagger/OpenAPI docs
