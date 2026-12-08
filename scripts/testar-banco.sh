#!/usr/bin/env bash
# Roda a migração e os testes de segurança num Postgres local descartável.
# Uso: DATABASE_URL=postgres://... pnpm db:test   (um banco VAZIO, só para teste)
set -euo pipefail
: "${DATABASE_URL:?Defina DATABASE_URL apontando para um banco vazio de teste}"
P="psql $DATABASE_URL -v ON_ERROR_STOP=1 -q -t"
$P -f scripts/stub-auth-supabase.sql
for f in supabase/migrations/*.sql; do $P -f "$f"; done
$P -c "grant usage on schema public to authenticated; grant select, insert, update, delete on all tables in schema public to authenticated;"
for t in supabase/tests/*.sql; do echo "== $t"; $P -f "$t"; done
echo "Todos os testes de segurança passaram."
