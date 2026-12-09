-- =====================================================================
-- Budora · Migração 3: permissões explícitas da API
--
-- O projeto no Supabase foi criado SEM "dar acesso automático da API a
-- tabelas novas". Assim nenhuma tabela aparece na API por acidente:
-- cada uma é liberada aqui, de propósito. Mesmo liberada, quem decide
-- QUAIS LINHAS cada usuário vê continua sendo a RLS das migrações 1 e 2.
--
-- Visitante não logado (anon): nenhum acesso a dados.
-- Usuário logado (authenticated): acesso, sempre filtrado pela RLS.
-- Tabela nova no futuro? Acrescente uma linha aqui numa migração nova.
-- =====================================================================

grant usage on schema public to authenticated;

grant select, insert, update, delete on
  public.academias,
  public.perfis,
  public.membros,
  public.modalidades,
  public.niveis_graduacao,
  public.alunos,
  public.responsaveis,
  public.turmas,
  public.presencas,
  public.graduacoes,
  public.planos,
  public.matriculas,
  public.cobrancas,
  public.avisos,
  public.contatos_emergencia,
  public.fichas_saude
to authenticated;

-- Auditoria: só leitura pela API (quem escreve são os gatilhos).
grant select on public.auditoria to authenticated;

-- Garantia extra: visitante não logado não toca em nada.
revoke all on all tables in schema public from anon;
