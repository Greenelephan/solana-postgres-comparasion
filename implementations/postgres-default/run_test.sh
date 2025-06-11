#!/bin/bash

# Start PostgreSQL container
echo "Starting PostgreSQL container..."
docker-compose up -d

# Wait for PostgreSQL to be ready
echo "Waiting for PostgreSQL to be ready..."
for i in {1..30}; do
  if docker-compose exec postgres pg_isready -h localhost -U certadmin -d certificates_default; then
    echo "PostgreSQL is ready!"
    break
  fi
  echo "Waiting for PostgreSQL to start... ($i/30)"
  sleep 2
done

# Run the Python test
echo "Running certificate system test..."
python3 test_postgres_default.py

echo "Test completed. Do you want to stop the PostgreSQL container? (y/n)"
read -r answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
  echo "Stopping PostgreSQL container..."
  docker-compose down
  echo "Container stopped."
else
  echo "PostgreSQL container is still running. You can stop it later with 'docker-compose down'."
fi
