#!/bin/bash

# Production Quick Start Script
# Sets up and runs the entire stack with logging and monitoring

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${YELLOW}Admin Backend - Production Quick Start${NC}"
echo ""

# Check prerequisites
echo -e "${YELLOW}Checking prerequisites...${NC}"
command -v docker >/dev/null 2>&1 || { echo -e "${RED}Docker not found${NC}"; exit 1; }
command -v docker compose >/dev/null 2>&1 || { echo -e "${RED}Docker Compose not found${NC}"; exit 1; }
echo -e "${GREEN}✓ Docker and Docker Compose installed${NC}"

# Setup environment
if [ ! -f .env.production ]; then
  echo -e "${YELLOW}Creating .env.production...${NC}"
  cp .env.production.example .env.production
  
  # Generate secure values
  JWT_SECRET=$(openssl rand -base64 32)
  DB_PASSWORD=$(openssl rand -base64 32)
  
  # Update values
  sed -i "s|CHANGE_ME_TO_RANDOM_STRING.*|$JWT_SECRET|" .env.production
  sed -i "s|CHANGE_ME_TO_STRONG_PASSWORD|$DB_PASSWORD|" .env.production
  
  echo -e "${GREEN}✓ .env.production created with generated secrets${NC}"
  echo -e "${YELLOW}Review and update CORS_ORIGIN and other settings in .env.production${NC}"
fi

# Create logs directory
mkdir -p logs
echo -e "${GREEN}✓ Logs directory created${NC}"

# Build image
echo -e "${YELLOW}Building Docker image...${NC}"
docker build -t laundrypal-backend:latest ./backend
echo -e "${GREEN}✓ Image built${NC}"

# Start services
echo -e "${YELLOW}Starting services...${NC}"
docker compose -f docker-compose.production.yml --env-file .env.production up -d

# Wait for services
echo -e "${YELLOW}Waiting for services to be healthy...${NC}"
sleep 10

# Check health
echo -e "${YELLOW}Checking service health...${NC}"
if docker exec admin-backend-prod curl -s http://localhost:3000/health > /dev/null; then
  echo -e "${GREEN}✓ Backend is healthy${NC}"
else
  echo -e "${RED}✗ Backend health check failed${NC}"
  docker compose -f docker-compose.production.yml --env-file .env.production logs backend
  exit 1
fi

if docker exec admin-postgres-prod pg_isready -U admin > /dev/null 2>&1; then
  echo -e "${GREEN}✓ Database is healthy${NC}"
else
  echo -e "${RED}✗ Database health check failed${NC}"
  exit 1
fi

# Display status
echo ""
echo -e "${GREEN}✓ Production stack is running!${NC}"
echo ""
echo -e "${YELLOW}Services:${NC}"
docker compose -f docker-compose.production.yml --env-file .env.production ps

echo ""
echo -e "${YELLOW}Access:${NC}"
echo "Backend:   http://localhost:3000"
echo "Health:    http://localhost:3000/health"
echo "Logs:      tail -f logs/combined.log | jq '.'"

echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Push to registry: ./push-to-registry.sh dockerhub your-username/admin-backend latest"
echo "2. Configure GitHub secrets for CI/CD"
echo "3. Set up monitoring: docker compose -f docker-compose.production.yml --profile monitoring up -d"
echo "4. Deploy to Kubernetes: kubectl apply -f k8s/"
echo "5. Monitor logs: docker compose -f docker-compose.production.yml logs -f backend"

echo ""
echo -e "${YELLOW}Stop stack:${NC}"
echo "docker compose -f docker-compose.production.yml --env-file .env.production down"
