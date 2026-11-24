#!/bin/bash

# Docker Registry Push Script
# Supports: Docker Hub, AWS ECR, Google GCR, Azure ACR

set -e

# Configuration
REGISTRY_TYPE=${1:-dockerhub}  # dockerhub, ecr, gcr, acr
REGISTRY_URL=${2:-}
IMAGE_NAME=${3:-admin-backend}
TAG=${4:-latest}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Docker Registry Push Script${NC}"
echo "Registry Type: $REGISTRY_TYPE"
echo "Image Name: $IMAGE_NAME"
echo "Tag: $TAG"
echo ""

# Build the image
echo -e "${YELLOW}Building Docker image...${NC}"
docker build -t $IMAGE_NAME:$TAG ./backend

case $REGISTRY_TYPE in
  dockerhub)
    echo -e "${YELLOW}Pushing to Docker Hub...${NC}"
    
    if [ -z "$REGISTRY_URL" ]; then
      echo -e "${RED}Error: Docker Hub username required (e.g., your-dockerhub-username/admin-backend)${NC}"
      exit 1
    fi
    
    FULL_IMAGE="$REGISTRY_URL:$TAG"
    docker tag $IMAGE_NAME:$TAG $FULL_IMAGE
    docker push $FULL_IMAGE
    echo -e "${GREEN}✓ Pushed to Docker Hub: $FULL_IMAGE${NC}"
    ;;
    
  ecr)
    echo -e "${YELLOW}Pushing to AWS ECR...${NC}"
    
    if [ -z "$REGISTRY_URL" ]; then
      echo -e "${RED}Error: AWS ECR registry URL required (e.g., 123456789.dkr.ecr.us-east-1.amazonaws.com)${NC}"
      exit 1
    fi
    
    # Authenticate with ECR
    aws ecr get-login-password --region ${AWS_REGION:-us-east-1} | docker login --username AWS --password-stdin $REGISTRY_URL
    
    FULL_IMAGE="$REGISTRY_URL/$IMAGE_NAME:$TAG"
    docker tag $IMAGE_NAME:$TAG $FULL_IMAGE
    docker push $FULL_IMAGE
    echo -e "${GREEN}✓ Pushed to AWS ECR: $FULL_IMAGE${NC}"
    ;;
    
  gcr)
    echo -e "${YELLOW}Pushing to Google Container Registry...${NC}"
    
    if [ -z "$REGISTRY_URL" ]; then
      echo -e "${RED}Error: GCR registry URL required (e.g., gcr.io/my-project)${NC}"
      exit 1
    fi
    
    # Authenticate with GCR
    gcloud auth configure-docker
    
    FULL_IMAGE="$REGISTRY_URL/$IMAGE_NAME:$TAG"
    docker tag $IMAGE_NAME:$TAG $FULL_IMAGE
    docker push $FULL_IMAGE
    echo -e "${GREEN}✓ Pushed to GCR: $FULL_IMAGE${NC}"
    ;;
    
  acr)
    echo -e "${YELLOW}Pushing to Azure Container Registry...${NC}"
    
    if [ -z "$REGISTRY_URL" ]; then
      echo -e "${RED}Error: ACR registry URL required (e.g., myregistry.azurecr.io)${NC}"
      exit 1
    fi
    
    # Authenticate with ACR
    az acr login --name ${REGISTRY_URL%%.*}
    
    FULL_IMAGE="$REGISTRY_URL/$IMAGE_NAME:$TAG"
    docker tag $IMAGE_NAME:$TAG $FULL_IMAGE
    docker push $FULL_IMAGE
    echo -e "${GREEN}✓ Pushed to ACR: $FULL_IMAGE${NC}"
    ;;
    
  *)
    echo -e "${RED}Unknown registry type: $REGISTRY_TYPE${NC}"
    echo "Supported types: dockerhub, ecr, gcr, acr"
    exit 1
    ;;
esac

echo ""
echo -e "${GREEN}Push complete!${NC}"

# Examples
echo ""
echo -e "${YELLOW}Examples:${NC}"
echo "Docker Hub:"
echo "  ./push-to-registry.sh dockerhub your-username/admin-backend latest"
echo ""
echo "AWS ECR:"
echo "  ./push-to-registry.sh ecr 123456789.dkr.ecr.us-east-1.amazonaws.com latest"
echo ""
echo "Google GCR:"
echo "  ./push-to-registry.sh gcr gcr.io/my-project latest"
echo ""
echo "Azure ACR:"
echo "  ./push-to-registry.sh acr myregistry.azurecr.io latest"
