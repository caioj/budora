-- =====================================================================
-- Budora · Migração 5: cadastro de alunos
--
-- * aluno_modalidades: quais modalidades cada aluno treina (muay thai
--   pode não ter graduação, então isso não pode depender de "graduacoes").
-- * Contato de emergência pode ser o responsável legal (para menores).
-- * alunos_faixa_atual: a faixa mais recente de cada aluno por modalidade.
-- * cadastrar_aluno(): grava tudo de uma vez (ou nada), com as regras.
-- =====================================================================

create table public.aluno_modalidades (
  academia_id    uuid not null references public.academias (id) on delete cascade,
  aluno_id       uuid not null references public.alunos (id) on delete cascade,
  modalidade_id  uuid not null references public.modalidades (id) on delete cascade,
  desde          date not null default current_date,
  primary key (aluno_id, modalidade_id)
);
create index on public.aluno_modalidades (academia_id, modalidade_id);

alter table public.aluno_modalidades enable row level security;
create policy aluno_modalidades_ver on public.aluno_modalidades for select to authenticated
  using (public.tem_papel(academia_id, '{dono,professor}') or public.eh_meu_aluno(aluno_id));
create policy aluno_modalidades_gerenciar on public.aluno_modalidades for all to authenticated
  using (public.tem_papel(academia_id, '{dono}')) with check (public.tem_papel(academia_id, '{dono}'));
grant select, insert, update, delete on public.aluno_modalidades to authenticated;

-- Responsável legal e e-mail no contato de emergência
alter table public.contatos_emergencia
  add column responsavel_legal boolean not null default false,
  add column email text check (email is null or email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$');

-- Faixa atual: a graduação mais recente por aluno e modalidade.
-- security_invoker: a RLS de quem consulta continua valendo.
create view public.alunos_faixa_atual with (security_invoker = true) as
select distinct on (g.aluno_id, g.modalidade_id)
  g.academia_id, g.aluno_id, g.modalidade_id, g.nivel_id, g.grau, g.data,
  n.nome as faixa, n.cor_hex, n.infantil
from public.graduacoes g
join public.niveis_graduacao n on n.id = g.nivel_id
order by g.aluno_id, g.modalidade_id, g.data desc, g.id;
grant select on public.alunos_faixa_atual to authenticated;

-- ---------------------------------------------------------------------
-- cadastrar_aluno: tudo numa transação.
-- security invoker (padrão): roda com as permissões de quem chama,
-- então a RLS impede qualquer um que não seja dono.
--
-- p_dados (jsonb):
-- {
--   "academia_id": uuid, "nome": text, "data_nascimento": "AAAA-MM-DD"?,
--   "telefone": text?, "email": text?,
--   "modalidades": [{ "modalidade_id": uuid, "nivel_id": uuid?, "grau": int?, "desde": date? }],
--   "contatos": [{ "nome", "telefone", "parentesco"?, "email"?, "responsavel_legal": bool }]
-- }
-- ---------------------------------------------------------------------
create or replace function public.cadastrar_aluno(p_dados jsonb)
returns uuid language plpgsql set search_path = public as $$
declare
  v_academia uuid := (p_dados->>'academia_id')::uuid;
  v_nascimento date := nullif(p_dados->>'data_nascimento', '')::date;
  v_aluno uuid;
  v_mod jsonb;
  v_contato jsonb;
  v_prioridade int := 0;
begin
  if not public.tem_papel(v_academia, '{dono}') then
    raise exception 'Apenas o dono pode cadastrar alunos' using errcode = '42501';
  end if;

  if jsonb_array_length(coalesce(p_dados->'modalidades', '[]')) = 0 then
    raise exception 'Escolha ao menos uma modalidade' using errcode = '22023';
  end if;

  -- Menor de idade precisa de um responsável legal com telefone
  if v_nascimento is not null and v_nascimento > current_date - interval '18 years'
     and not exists (
       select 1 from jsonb_array_elements(coalesce(p_dados->'contatos', '[]')) c
       where (c->>'responsavel_legal')::boolean and coalesce(c->>'telefone', '') <> ''
     ) then
    raise exception 'Aluno menor de idade precisa de um responsável legal' using errcode = '22023';
  end if;

  insert into public.alunos (academia_id, nome, data_nascimento, telefone, email)
  values (v_academia, trim(p_dados->>'nome'), v_nascimento,
          nullif(trim(p_dados->>'telefone'), ''), nullif(lower(trim(p_dados->>'email')), ''))
  returning id into v_aluno;

  for v_mod in select * from jsonb_array_elements(p_dados->'modalidades') loop
    insert into public.aluno_modalidades (academia_id, aluno_id, modalidade_id, desde)
    values (v_academia, v_aluno, (v_mod->>'modalidade_id')::uuid,
            coalesce(nullif(v_mod->>'desde', '')::date, current_date));

    if nullif(v_mod->>'nivel_id', '') is not null then
      -- A faixa precisa ser da mesma modalidade e academia
      if not exists (select 1 from public.niveis_graduacao n
                     where n.id = (v_mod->>'nivel_id')::uuid
                       and n.modalidade_id = (v_mod->>'modalidade_id')::uuid
                       and n.academia_id = v_academia) then
        raise exception 'Faixa inválida para a modalidade' using errcode = '22023';
      end if;
      insert into public.graduacoes (academia_id, aluno_id, modalidade_id, nivel_id, grau, data, concedido_por)
      values (v_academia, v_aluno, (v_mod->>'modalidade_id')::uuid, (v_mod->>'nivel_id')::uuid,
              coalesce((v_mod->>'grau')::int, 0),
              coalesce(nullif(v_mod->>'desde', '')::date, current_date), auth.uid());
    end if;
  end loop;

  for v_contato in select * from jsonb_array_elements(coalesce(p_dados->'contatos', '[]')) loop
    continue when coalesce(trim(v_contato->>'nome'), '') = '' or coalesce(trim(v_contato->>'telefone'), '') = '';
    v_prioridade := v_prioridade + 1;
    insert into public.contatos_emergencia
      (academia_id, aluno_id, nome, telefone, parentesco, email, responsavel_legal, prioridade)
    values (v_academia, v_aluno, trim(v_contato->>'nome'), trim(v_contato->>'telefone'),
            nullif(trim(v_contato->>'parentesco'), ''), nullif(lower(trim(v_contato->>'email')), ''),
            coalesce((v_contato->>'responsavel_legal')::boolean, false), v_prioridade);
  end loop;

  return v_aluno;
end;
$$;
revoke all on function public.cadastrar_aluno(jsonb) from public;
grant execute on function public.cadastrar_aluno(jsonb) to authenticated;
