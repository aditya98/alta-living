#!/bin/sh
set -eu
psql -v ON_ERROR_STOP=1 --username postgres --dbname n8n -v app_password="$N8N_DB_PASSWORD" <<'SQL'
CREATE ROLE n8n LOGIN PASSWORD :'app_password' NOSUPERUSER NOCREATEDB NOCREATEROLE;
ALTER DATABASE n8n OWNER TO n8n;
GRANT ALL ON SCHEMA public TO n8n;
SQL
