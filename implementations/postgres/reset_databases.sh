#!/bin/bash

echo "=== Resetting Certificate Databases ==="

# Reset default implementation
echo "1. Resetting default implementation database..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
BEGIN;
DELETE FROM certificate_default.certificate_log;
DELETE FROM certificate_default.certificates;
COMMIT;
" >/dev/null 2>&1

if [ $? -eq 0 ]; then
    echo "   ✅ Default database reset successfully"
else
    echo "   ❌ Failed to reset default database"
fi

# Reset security-enhanced implementation
echo "2. Resetting security-enhanced implementation database..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
BEGIN;
DELETE FROM certificate_system.certificate_history;
DELETE FROM certificate_system.hash_chain;
DELETE FROM certificate_system.certificates;
COMMIT;
" >/dev/null 2>&1

if [ $? -eq 0 ]; then
    echo "   ✅ Security-enhanced database reset successfully"
else
    echo "   ❌ Failed to reset security-enhanced database"
fi

echo ""
echo "Database reset complete. You can now run tests without conflicts." 