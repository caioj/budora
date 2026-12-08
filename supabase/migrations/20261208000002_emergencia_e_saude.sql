-- =====================================================================
-- Budora · Migração 2: contatos de emergência e ficha de saúde
--
-- Por que tabelas separadas de "alunos"?
--  * Dado de saúde é "dado pessoal sensível" na LGPD (art. 11): exige
--    consentimento específico e acesso mais restrito. Isolado numa tabela,
--    fica fácil controlar quem lê, auditar e, se preciso, apagar.
--  * Contatos de emergência podem ser vários por aluno (1 para N).
--
-- Quem acessa: dono e professor (o professor está no tatame quando algo
-- acontece), o próprio aluno e o responsável. Outras academias: nunca.
-- =====================================================================

create table public.contatos_emergencia (
  id           uuid primary key default gen_random_uuid(),
  academia_id  uuid not null references public.academias (id) on delete cascade,
  aluno_id     uuid not null references public.alunos (id) on delete cascade,
  nome         text not null check (length(nome) between 2 and 120),
  telefone     text not null check (length(telefone) between 8 and 20),
  parentesco   text,
  prioridade   int  not null default 1 check (prioridade between 1 and 5), -- 1 = ligar primeiro
  criado_em    timestamptz not null default now(),
  unique (aluno_id, prioridade)
);
create index on public.contatos_emergencia (aluno_id);

create table public.fichas_saude (
  aluno_id                 uuid primary key references public.alunos (id) on delete cascade,
  academia_id              uuid not null references public.academias (id) on delete cascade,
  plano_saude              text,           -- ex.: "Unimed", "SUS"
  numero_carteirinha       text,
  hospital_referencia      text,           -- para onde levar
  tipo_sanguineo           text check (tipo_sanguineo in ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
  alergias                 text,
  condicoes_medicas        text,           -- asma, epilepsia, diabetes...
  medicamentos             text,
  observacoes              text,
  -- Consentimento específico para dado de saúde (LGPD art. 11).
  -- Sem ele, a ficha não pode existir.
  consentimento_em         timestamptz not null,
  consentimento_versao     text not null,
  consentido_por           uuid not null references public.perfis (id),
  atualizado_em            timestamptz not null default now()
);

-- Mantém atualizado_em sempre correto
create or replace function public.tocar_atualizado_em()
returns trigger language plpgsql as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;
create trigger fichas_saude_atualizado before update on public.fichas_saude
  for each row execute function public.tocar_atualizado_em();

-- Garante que a ficha e o contato pertencem à mesma academia do aluno
create or replace function public.conferir_academia_do_aluno()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.alunos a where a.id = new.aluno_id and a.academia_id = new.academia_id) then
    raise exception 'Aluno não pertence a esta academia';
  end if;
  return new;
end;
$$;
create trigger contatos_mesma_academia before insert or update on public.contatos_emergencia
  for each row execute function public.conferir_academia_do_aluno();
create trigger fichas_mesma_academia before insert or update on public.fichas_saude
  for each row execute function public.conferir_academia_do_aluno();

-- ---------------------------------------------------------------------
-- Segurança
-- ---------------------------------------------------------------------
alter table public.contatos_emergencia enable row level security;
alter table public.fichas_saude        enable row level security;

create policy contatos_ver on public.contatos_emergencia for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(aluno_id));
create policy contatos_gerenciar on public.contatos_emergencia for all to authenticated
  using (public.tem_papel(academia_id, '{dono}') or public.eh_meu_aluno(aluno_id))
  with check (public.tem_papel(academia_id, '{dono}') or public.eh_meu_aluno(aluno_id));

create policy fichas_ver on public.fichas_saude for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(aluno_id));
-- Só o aluno (ou responsável) preenche e consente: é ele quem autoriza o uso do próprio dado de saúde.
create policy fichas_preencher on public.fichas_saude for insert to authenticated
  with check (public.eh_meu_aluno(aluno_id) and consentido_por = auth.uid());
create policy fichas_editar on public.fichas_saude for update to authenticated
  using (public.eh_meu_aluno(aluno_id)) with check (public.eh_meu_aluno(aluno_id));
-- Revogar o consentimento = apagar a ficha. Aluno, responsável ou dono podem.
create policy fichas_apagar on public.fichas_saude for delete to authenticated
  using (public.eh_meu_aluno(aluno_id) or public.tem_papel(academia_id, '{dono}'));

-- Auditoria: toda mudança em ficha de saúde e contatos fica registrada.
-- (a ficha usa aluno_id como chave, então o gatilho guarda esse id)
create or replace function public.registrar_auditoria()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_linha jsonb := to_jsonb(coalesce(new, old));
begin
  insert into public.auditoria (academia_id, ator_id, acao, tabela, registro_id)
  values ((v_linha->>'academia_id')::uuid, auth.uid(), tg_op, tg_table_name,
          coalesce(v_linha->>'id', v_linha->>'aluno_id')::uuid);
  return coalesce(new, old);
end;
$$;
create trigger auditar_contatos after insert or update or delete on public.contatos_emergencia
  for each row execute function public.registrar_auditoria();
create trigger auditar_fichas after insert or update or delete on public.fichas_saude
  for each row execute function public.registrar_auditoria();
