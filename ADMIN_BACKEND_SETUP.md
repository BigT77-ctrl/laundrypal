# Admin Backend - Quick Start

Your admin backend is now containerized and ready to run. Here's what was set up:

## Files Created

- **./backend/Dockerfile** - Multi-stage build optimized for production (69.8MB final image)
- **./backend/.dockerignore** - Excludes unnecessary files from build context
- **./docker-compose.yml** - Full stack with backend, PostgreSQL, networking, and healthchecks
- **./backend/.env.local** - Local development environment variables
- **./backend/src/admin/admin.service.ts** - Admin business logic service
- **./backend/src/auth/auth.service.ts** - Authentication service with OTP and JWT

## Admin API Endpoints (Protected with JWT)

All `/admin/*` endpoints require a Bearer token in the Authorization header.

### Core Endpoints

- `GET /admin/health` - System health status
- `GET /admin/summary` - Dashboard summary with totals and metrics
- `GET /admin/metrics` - Daily, weekly, monthly metrics breakdown
- `GET /admin/activity` - Recent admin activities
- `GET /admin/orders` - List all orders
- `PATCH /admin/orders/:id/status` - Update order status
- `POST /admin/actions/:action` - Log custom admin actions

## Authentication

### Get Admin Token

```bash
curl -X POST http://localhost:3000/auth/admin/login \
  -H "Content-Type: application/json" \
  -d '{"email": "admin@example.com", "password": "admin"}'
```

Response:
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expires_in": "24h"
}
```

### Use Token for Admin Endpoints

```bash
curl -H "Authorization: Bearer <token>" \
  http://localhost:3000/admin/summary
```

## Running with Docker Compose

```bash
# Start all services (backend + PostgreSQL)
docker compose up --pull always

# View logs
docker compose logs -f backend

# Stop services
docker compose down
```

## Running Standalone

```bash
# Build the image
docker build -t admin-backend:latest ./backend

# Run the container
docker run -p 3000:3000 \
  -e JWT_SECRET=your-secret-key \
  -e DATABASE_URL=postgresql://user:pass@db:5432/admin_db \
  admin-backend:latest
```

## Development Mode

The docker-compose.yml includes hot-reload with file watching. Changes to `./backend/src` automatically sync and rebuild.

## Image Details

- **Base**: Node.js 22-Alpine (lightweight, secure)
- **Final Size**: 69.8MB
- **Optimizations**:
  - Multi-stage build (separates build deps from runtime)
  - Non-root user (security)
  - dumb-init process manager (proper signal handling)
  - Layer caching for dependencies
  - Healthcheck included

## Next Steps

- Push to Docker registry (Docker Hub, ECR, etc.)
- Set up CI/CD pipeline with GitHub Actions
- Configure environment variables for production
- Add database migrations
- Set up comprehensive logging and monitoring
