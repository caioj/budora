-- =====================================================================
-- Budora · Migração 1: fundação do banco
-- Tabelas principais, perfis de acesso e regras de segurança (RLS).
--
-- Ideia central: TODA tabela de dados tem academia_id. O Postgres só
-- devolve linhas da academia em que o usuário logado é membro, e só
-- com o papel certo (dono, professor, aluno, responsável).
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- Tipos
-- ---------------------------------------------------------------------
create type public.papel as enum ('dono', 'professor', 'aluno', 'responsavel');
create type public.tipo_modalidade as enum ('jiu_jitsu', 'muay_thai', 'outra');
create type public.origem_presenca as enum ('qr_code', 'professor');
create type public.status_cobranca as enum ('pendente', 'paga', 'atrasada', 'cancelada');
create type public.periodicidade as enum ('mensal', 'trimestral', 'semestral', 'anual');

-- ---------------------------------------------------------------------
-- Academias e pessoas
-- ---------------------------------------------------------------------
create table public.academias (
  id          uuid primary key default gen_random_uuid(),
  nome        text not null check (length(nome) between 2 and 120),
  slug        text not null unique check (slug ~ '^[a-z0-9-]{3,60}$'),
  criada_em   timestamptz not null default now()
);

-- Um perfil por usuário de login (auth.users é gerenciada pelo Supabase Auth).
create table public.perfis (
  id          uuid primary key references auth.users (id) on delete cascade,
  nome        text not null check (length(nome) between 2 and 120),
  telefone    text,
  criado_em   timestamptz not null default now()
);

-- Quem participa de qual academia, e com que papel.
create table public.membros (
  academia_id uuid not null references public.academias (id) on delete cascade,
  perfil_id   uuid not null references public.perfis (id) on delete cascade,
  papel       public.papel not null,
  criado_em   timestamptz not null default now(),
  primary key (academia_id, perfil_id, papel)
);
create index on public.membros (perfil_id);

-- ---------------------------------------------------------------------
-- Modalidades e regras de graduação
-- ---------------------------------------------------------------------
create table public.modalidades (
  id          uuid primary key default gen_random_uuid(),
  academia_id uuid not null references public.academias (id) on delete cascade,
  nome        text not null,
  tipo        public.tipo_modalidade not null default 'outra',
  gradua      boolean not null default true,   -- muay thai pode desligar
  unique (academia_id, nome)
);

-- Cada faixa ou kruang de uma modalidade, em ordem.
create table public.niveis_graduacao (
  id              uuid primary key default gen_random_uuid(),
  academia_id     uuid not null references public.academias (id) on delete cascade,
  modalidade_id   uuid not null references public.modalidades (id) on delete cascade,
  nome            text not null,
  cor_hex         text check (cor_hex ~ '^#[0-9A-Fa-f]{6}$'),
  ordem           int  not null,
  infantil        boolean not null default false,
  max_graus       int  not null default 4 check (max_graus between 0 and 10),
  aulas_por_grau  int  check (aulas_por_grau > 0),
  meses_minimos   int  check (meses_minimos >= 0),  -- tempo mínimo NESTA faixa antes de subir para a próxima
  idade_minima    int  check (idade_minima between 0 and 99), -- idade mínima para RECEBER esta faixa
  unique (modalidade_id, infantil, ordem)
);

-- ---------------------------------------------------------------------
-- Alunos
-- ---------------------------------------------------------------------
create table public.alunos (
  id               uuid primary key default gen_random_uuid(),
  academia_id      uuid not null references public.academias (id) on delete cascade,
  perfil_id        uuid references public.perfis (id) on delete set null, -- crianças podem não ter login
  nome             text not null check (length(nome) between 2 and 120),
  data_nascimento  date,
  telefone         text,
  email            text,
  ativo            boolean not null default true,
  criado_em        timestamptz not null default now()
);
create index on public.alunos (academia_id);
create index on public.alunos (perfil_id);

-- Responsáveis por alunos menores, com registro do consentimento (LGPD, art. 14).
create table public.responsaveis (
  aluno_id              uuid not null references public.alunos (id) on delete cascade,
  perfil_id             uuid not null references public.perfis (id) on delete cascade,
  academia_id           uuid not null references public.academias (id) on delete cascade,
  parentesco            text,
  consentimento_em      timestamptz,
  consentimento_versao  text,
  primary key (aluno_id, perfil_id)
);
create index on public.responsaveis (perfil_id);

-- ---------------------------------------------------------------------
-- Turmas e presença
-- ---------------------------------------------------------------------
create table public.turmas (
  id             uuid primary key default gen_random_uuid(),
  academia_id    uuid not null references public.academias (id) on delete cascade,
  modalidade_id  uuid not null references public.modalidades (id) on delete restrict,
  professor_id   uuid references public.perfis (id) on delete set null,
  nome           text not null,
  dias_semana    int[] not null check (dias_semana <@ array[0,1,2,3,4,5,6]),
  horario        time not null,
  duracao_min    int not null default 60 check (duracao_min between 15 and 300),
  ativa          boolean not null default true
);
create index on public.turmas (academia_id);

create table public.presencas (
  id              uuid primary key default gen_random_uuid(),
  academia_id     uuid not null references public.academias (id) on delete cascade,
  aluno_id        uuid not null references public.alunos (id) on delete cascade,
  turma_id        uuid not null references public.turmas (id) on delete cascade,
  data            date not null default current_date,
  origem          public.origem_presenca not null,
  registrado_por  uuid references public.perfis (id) on delete set null,
  criado_em       timestamptz not null default now(),
  unique (aluno_id, turma_id, data)
);
create index on public.presencas (academia_id, data);

-- ---------------------------------------------------------------------
-- Graduações (histórico)
-- ---------------------------------------------------------------------
create table public.graduacoes (
  id             uuid primary key default gen_random_uuid(),
  academia_id    uuid not null references public.academias (id) on delete cascade,
  aluno_id       uuid not null references public.alunos (id) on delete cascade,
  modalidade_id  uuid not null references public.modalidades (id) on delete cascade,
  nivel_id       uuid not null references public.niveis_graduacao (id) on delete restrict,
  grau           int not null default 0 check (grau between 0 and 10),
  data           date not null default current_date,
  concedido_por  uuid references public.perfis (id) on delete set null
);
create index on public.graduacoes (aluno_id, modalidade_id, data desc);

-- ---------------------------------------------------------------------
-- Financeiro
-- ---------------------------------------------------------------------
create table public.planos (
  id              uuid primary key default gen_random_uuid(),
  academia_id     uuid not null references public.academias (id) on delete cascade,
  nome            text not null,
  valor_centavos  int not null check (valor_centavos > 0),
  periodicidade   public.periodicidade not null default 'mensal',
  ativo           boolean not null default true
);

create table public.matriculas (
  id              uuid primary key default gen_random_uuid(),
  academia_id     uuid not null references public.academias (id) on delete cascade,
  aluno_id        uuid not null references public.alunos (id) on delete cascade,
  plano_id        uuid not null references public.planos (id) on delete restrict,
  dia_vencimento  int not null check (dia_vencimento between 1 and 28),
  inicio          date not null default current_date,
  fim             date,
  bloquear_checkin_apos_dias int check (bloquear_checkin_apos_dias >= 1)
);
create index on public.matriculas (aluno_id);

create table public.cobrancas (
  id              uuid primary key default gen_random_uuid(),
  academia_id     uuid not null references public.academias (id) on delete cascade,
  matricula_id    uuid not null references public.matriculas (id) on delete cascade,
  aluno_id        uuid not null references public.alunos (id) on delete cascade,
  valor_centavos  int not null check (valor_centavos > 0),
  vencimento      date not null,
  status          public.status_cobranca not null default 'pendente',
  gateway_id      text unique,      -- id da cobrança no Asaas; nunca dados de cartão
  pago_em         timestamptz,
  criado_em       timestamptz not null default now()
);
create index on public.cobrancas (academia_id, status, vencimento);

-- ---------------------------------------------------------------------
-- Avisos
-- ---------------------------------------------------------------------
create table public.avisos (
  id             uuid primary key default gen_random_uuid(),
  academia_id    uuid not null references public.academias (id) on delete cascade,
  turma_id       uuid references public.turmas (id) on delete cascade,  -- nulo = academia toda
  autor_id       uuid references public.perfis (id) on delete set null,
  titulo         text not null check (length(titulo) between 1 and 120),
  corpo          text not null check (length(corpo) between 1 and 2000),
  criado_em      timestamptz not null default now()
);
create index on public.avisos (academia_id, criado_em desc);

-- ---------------------------------------------------------------------
-- Auditoria: quem mexeu em dados sensíveis, e quando
-- ---------------------------------------------------------------------
create table public.auditoria (
  id           bigint generated always as identity primary key,
  academia_id  uuid,
  ator_id      uuid,
  acao         text not null,
  tabela       text not null,
  registro_id  uuid,
  criado_em    timestamptz not null default now()
);
create index on public.auditoria (academia_id, criado_em desc);

-- =====================================================================
-- Funções de permissão (usadas pelas regras de RLS)
-- security definer: rodam com permissão do dono do banco, para poderem
-- consultar "membros" sem esbarrar na própria RLS (evita recursão).
-- =====================================================================
create or replace function public.tem_papel(p_academia uuid, p_papeis public.papel[])
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.membros m
    where m.academia_id = p_academia
      and m.perfil_id = auth.uid()
      and m.papel = any (p_papeis)
  );
$$;

create or replace function public.eh_membro(p_academia uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.membros m
    where m.academia_id = p_academia and m.perfil_id = auth.uid()
  );
$$;

-- O aluno é o próprio usuário, ou o usuário é responsável por ele?
create or replace function public.eh_meu_aluno(p_aluno uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.alunos a where a.id = p_aluno and a.perfil_id = auth.uid())
      or exists (select 1 from public.responsaveis r where r.aluno_id = p_aluno and r.perfil_id = auth.uid());
$$;

revoke all on function public.tem_papel(uuid, public.papel[]) from public;
revoke all on function public.eh_membro(uuid) from public;
revoke all on function public.eh_meu_aluno(uuid) from public;
grant execute on function public.tem_papel(uuid, public.papel[]) to authenticated;
grant execute on function public.eh_membro(uuid) to authenticated;
grant execute on function public.eh_meu_aluno(uuid) to authenticated;

-- =====================================================================
-- Row Level Security
-- Sem política = acesso negado. Cada política abaixo libera só o necessário.
-- =====================================================================
alter table public.academias        enable row level security;
alter table public.perfis           enable row level security;
alter table public.membros          enable row level security;
alter table public.modalidades      enable row level security;
alter table public.niveis_graduacao enable row level security;
alter table public.alunos           enable row level security;
alter table public.responsaveis     enable row level security;
alter table public.turmas           enable row level security;
alter table public.presencas        enable row level security;
alter table public.graduacoes       enable row level security;
alter table public.planos           enable row level security;
alter table public.matriculas       enable row level security;
alter table public.cobrancas        enable row level security;
alter table public.avisos           enable row level security;
alter table public.auditoria        enable row level security;

-- Academias: membros veem; só o dono altera. Criação passa pela função criar_academia().
create policy academias_ver on public.academias for select to authenticated
  using (public.eh_membro(id));
create policy academias_editar on public.academias for update to authenticated
  using (public.tem_papel(id, '{dono}')) with check (public.tem_papel(id, '{dono}'));

-- Perfis: cada um vê e edita o seu; dono e professor veem os perfis da academia.
create policy perfis_ver on public.perfis for select to authenticated
  using (
    id = auth.uid()
    or exists (
      select 1 from public.membros m
      where m.perfil_id = perfis.id
        and public.tem_papel(m.academia_id, '{dono,professor}')
    )
  );
create policy perfis_criar on public.perfis for insert to authenticated
  with check (id = auth.uid());
create policy perfis_editar on public.perfis for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- Membros: cada um vê os próprios vínculos; o dono vê e gerencia todos da academia.
create policy membros_ver on public.membros for select to authenticated
  using (perfil_id = auth.uid() or public.tem_papel(academia_id, '{dono}'));
create policy membros_gerenciar on public.membros for all to authenticated
  using (public.tem_papel(academia_id, '{dono}'))
  with check (public.tem_papel(academia_id, '{dono}'));

-- Configuração da academia (modalidades, faixas, turmas, planos):
-- qualquer membro lê; só o dono altera.
create policy modalidades_ver on public.modalidades for select to authenticated using (public.eh_membro(academia_id));
create policy modalidades_gerenciar on public.modalidades for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

create policy niveis_ver on public.niveis_graduacao for select to authenticated using (public.eh_membro(academia_id));
create policy niveis_gerenciar on public.niveis_graduacao for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

create policy turmas_ver on public.turmas for select to authenticated using (public.eh_membro(academia_id));
create policy turmas_gerenciar on public.turmas for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

create policy planos_ver on public.planos for select to authenticated using (public.eh_membro(academia_id));
create policy planos_gerenciar on public.planos for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

-- Alunos: dono e professor veem todos da academia; aluno e responsável veem só o seu.
create policy alunos_ver on public.alunos for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(id));
create policy alunos_gerenciar on public.alunos for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

create policy responsaveis_ver on public.responsaveis for select to authenticated
  using (perfil_id = auth.uid() or public.tem_papel(academia_id, '{dono,professor}'));
create policy responsaveis_gerenciar on public.responsaveis for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

-- Presença: equipe vê e registra; aluno vê a sua e faz o próprio check-in só no dia.
create policy presencas_ver on public.presencas for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(aluno_id));
create policy presencas_equipe on public.presencas for insert to authenticated
  with check (public.tem_papel(academia_id, '{dono,professor}') and registrado_por = auth.uid());
create policy presencas_checkin on public.presencas for insert to authenticated
  with check (
    origem = 'qr_code'
    and data = current_date
    and registrado_por = auth.uid()
    and exists (select 1 from public.alunos a
                where a.id = aluno_id and a.perfil_id = auth.uid()
                  and a.academia_id = presencas.academia_id and a.ativo)
    and exists (select 1 from public.turmas t
                where t.id = turma_id and t.academia_id = presencas.academia_id)
  );
create policy presencas_remover on public.presencas for delete to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}'));

-- Graduações: equipe vê e concede; aluno e responsável veem o próprio histórico.
create policy graduacoes_ver on public.graduacoes for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(aluno_id));
create policy graduacoes_conceder on public.graduacoes for insert to authenticated
  with check (public.tem_papel(academia_id, '{dono,professor}') and concedido_por = auth.uid());
create policy graduacoes_corrigir on public.graduacoes for update to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

-- Financeiro: só o dono e o próprio aluno/responsável. Professor NÃO vê.
-- Mudanças de status vêm do webhook do Asaas, que usa a chave de serviço (ignora RLS).
create policy matriculas_ver on public.matriculas for select to authenticated
  using (public.tem_papel(academia_id, '{dono}') or public.eh_meu_aluno(aluno_id));
create policy matriculas_gerenciar on public.matriculas for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

create policy cobrancas_ver on public.cobrancas for select to authenticated
  using (public.tem_papel(academia_id, '{dono}') or public.eh_meu_aluno(aluno_id));
create policy cobrancas_gerenciar on public.cobrancas for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));

-- Avisos: membros leem; dono e professor publicam os próprios.
create policy avisos_ver on public.avisos for select to authenticated using (public.eh_membro(academia_id));
create policy avisos_publicar on public.avisos for insert to authenticated
  with check (public.tem_papel(academia_id, '{dono,professor}') and autor_id = auth.uid());
create policy avisos_apagar on public.avisos for delete to authenticated
  using (autor_id = auth.uid() or public.tem_papel(academia_id, '{dono}'));

-- Auditoria: só o dono lê; ninguém escreve direto (só os gatilhos abaixo).
create policy auditoria_ver on public.auditoria for select to authenticated
  using (public.tem_papel(academia_id, '{dono}'));

-- =====================================================================
-- Gatilho de auditoria para tabelas sensíveis
-- =====================================================================
create or replace function public.registrar_auditoria()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_linha jsonb := to_jsonb(coalesce(new, old));
begin
  insert into public.auditoria (academia_id, ator_id, acao, tabela, registro_id)
  values ((v_linha->>'academia_id')::uuid, auth.uid(), tg_op, tg_table_name, (v_linha->>'id')::uuid);
  return coalesce(new, old);
end;
$$;

create trigger auditar_alunos     after insert or update or delete on public.alunos     for each row execute function public.registrar_auditoria();
create trigger auditar_cobrancas  after insert or update or delete on public.cobrancas  for each row execute function public.registrar_auditoria();
create trigger auditar_graduacoes after insert or update or delete on public.graduacoes for each row execute function public.registrar_auditoria();

-- =====================================================================
-- Criar academia: cria a academia e já torna quem criou o dono.
-- =====================================================================
create or replace function public.criar_academia(p_nome text, p_slug text)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'É preciso estar logado';
  end if;
  insert into public.academias (nome, slug) values (p_nome, p_slug) returning id into v_id;
  insert into public.membros (academia_id, perfil_id, papel) values (v_id, auth.uid(), 'dono');
  return v_id;
end;
$$;
revoke all on function public.criar_academia(text, text) from public;
grant execute on function public.criar_academia(text, text) to authenticated;

-- =====================================================================
-- Modelo pronto de faixas do jiu-jitsu (adulto).
-- Valores de referência das regras da IBJJF: conferir a versão vigente
-- antes do lançamento. A academia pode ajustar tudo depois.
-- =====================================================================
create or replace function public.criar_modelo_jiu_jitsu(p_academia uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_mod uuid;
begin
  if not public.tem_papel(p_academia, '{dono}') then
    raise exception 'Apenas o dono pode configurar modalidades';
  end if;
  insert into public.modalidades (academia_id, nome, tipo)
  values (p_academia, 'Jiu-jitsu', 'jiu_jitsu') returning id into v_mod;

  insert into public.niveis_graduacao
    (academia_id, modalidade_id, nome, cor_hex, ordem, infantil, max_graus, meses_minimos, idade_minima) values
    (p_academia, v_mod, 'Branca', '#F3F4F6', 1, false, 4, null, null),
    (p_academia, v_mod, 'Azul',   '#2F5BD3', 2, false, 4, 24,   16),
    (p_academia, v_mod, 'Roxa',   '#6B3FA0', 3, false, 4, 18,   16),
    (p_academia, v_mod, 'Marrom', '#6B4226', 4, false, 4, 12,   18),
    (p_academia, v_mod, 'Preta',  '#0B0B0B', 5, false, 6, null, 19),
    (p_academia, v_mod, 'Cinza',   '#8A8D96', 1, true, 4, null, 4),
    (p_academia, v_mod, 'Amarela', '#E8C547', 2, true, 4, null, 7),
    (p_academia, v_mod, 'Laranja', '#E8833A', 3, true, 4, null, 10),
    (p_academia, v_mod, 'Verde',   '#2E8B57', 4, true, 4, null, 13);
  return v_mod;
end;
$$;
revoke all on function public.criar_modelo_jiu_jitsu(uuid) from public;
grant execute on function public.criar_modelo_jiu_jitsu(uuid) to authenticated;
