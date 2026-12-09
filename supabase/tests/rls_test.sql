-- Teste das regras de segurança (RLS).
-- Simula 5 usuários em 2 academias e confere quem enxerga o quê.
-- Rodar num banco de teste com a migração aplicada. Termina com ROLLBACK.
begin;

-- Usuários de teste
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000d1'), -- dono A
  ('00000000-0000-0000-0000-0000000000a2'), -- professor A
  ('00000000-0000-0000-0000-0000000000a3'), -- aluno A
  ('00000000-0000-0000-0000-0000000000a4'), -- responsável por criança A
  ('00000000-0000-0000-0000-0000000000b1'); -- dono B

create temp table ids (chave text primary key, valor uuid);
grant all on ids to authenticated;

create or replace function pg_temp.como(p_user text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', p_user, true);
  set local role authenticated;
end $$;

create or replace function pg_temp.esperar(p_desc text, p_obtido bigint, p_esperado bigint) returns void language plpgsql as $$
begin
  if p_obtido is distinct from p_esperado then
    raise exception 'FALHOU: % (obtido %, esperado %)', p_desc, p_obtido, p_esperado;
  end if;
  raise notice 'ok: %', p_desc;
end $$;

-- Dono A cria a academia e o modelo de jiu-jitsu
select pg_temp.como('00000000-0000-0000-0000-0000000000d1');
insert into public.perfis (id, nome) values ('00000000-0000-0000-0000-0000000000d1', 'Dono A') on conflict (id) do update set nome = excluded.nome;
insert into ids select 'acadA', public.criar_academia('Academia A', 'academia-a');
insert into ids select 'jjA', public.criar_modelo_jiu_jitsu((select valor from ids where chave='acadA'));
reset role;

-- Dono B cria a dele
select pg_temp.como('00000000-0000-0000-0000-0000000000b1');
insert into public.perfis (id, nome) values ('00000000-0000-0000-0000-0000000000b1', 'Dono B') on conflict (id) do update set nome = excluded.nome;
insert into ids select 'acadB', public.criar_academia('Academia B', 'academia-b');
reset role;

-- Perfis dos demais (cada um cria o próprio)
select pg_temp.como('00000000-0000-0000-0000-0000000000a2'); insert into public.perfis (id, nome) values (auth.uid(), 'Professor A') on conflict (id) do update set nome = excluded.nome; reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000a3'); insert into public.perfis (id, nome) values (auth.uid(), 'Aluno A') on conflict (id) do update set nome = excluded.nome;     reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000a4'); insert into public.perfis (id, nome) values (auth.uid(), 'Mãe A') on conflict (id) do update set nome = excluded.nome;       reset role;

-- Dono A monta a academia
select pg_temp.como('00000000-0000-0000-0000-0000000000d1');
insert into public.membros (academia_id, perfil_id, papel)
select valor, p, papel::public.papel from ids,
  (values ('00000000-0000-0000-0000-0000000000a2'::uuid, 'professor'),
          ('00000000-0000-0000-0000-0000000000a3'::uuid, 'aluno'),
          ('00000000-0000-0000-0000-0000000000a4'::uuid, 'responsavel')) v(p, papel)
where chave = 'acadA';
with x as (insert into public.alunos (academia_id, perfil_id, nome)
  select valor, '00000000-0000-0000-0000-0000000000a3', 'Aluno A' from ids where chave='acadA' returning id) insert into ids select 'alunoA', id from x;
with x as (insert into public.alunos (academia_id, nome, data_nascimento)
  select valor, 'Criança A', '2017-05-10' from ids where chave='acadA' returning id) insert into ids select 'crianca', id from x;
insert into public.responsaveis (aluno_id, perfil_id, academia_id, parentesco, consentimento_em, consentimento_versao)
  select (select valor from ids where chave='crianca'), '00000000-0000-0000-0000-0000000000a4',
         (select valor from ids where chave='acadA'), 'mãe', now(), 'v1';
with x as (insert into public.turmas (academia_id, modalidade_id, professor_id, nome, dias_semana, horario)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='jjA'),
         '00000000-0000-0000-0000-0000000000a2', 'Adulto 19h', '{2,4}', '19:00' returning id) insert into ids select 'turma', id from x;
with x as (insert into public.planos (academia_id, nome, valor_centavos)
  select valor, 'Mensal JJ', 18000 from ids where chave='acadA' returning id) insert into ids select 'plano', id from x;
with x as (insert into public.matriculas (academia_id, aluno_id, plano_id, dia_vencimento)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='alunoA'),
         (select valor from ids where chave='plano'), 10 returning id) insert into ids select 'matricula', id from x;
insert into public.cobrancas (academia_id, matricula_id, aluno_id, valor_centavos, vencimento)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='matricula'),
         (select valor from ids where chave='alunoA'), 18000, current_date;
select pg_temp.esperar('dono A vê 2 alunos', (select count(*) from public.alunos), 2);
select pg_temp.esperar('dono A vê 9 faixas do modelo', (select count(*) from public.niveis_graduacao), 9);
reset role;

-- Dono B não vê nada da academia A
select pg_temp.como('00000000-0000-0000-0000-0000000000b1');
select pg_temp.esperar('dono B não vê alunos de A', (select count(*) from public.alunos), 0);
select pg_temp.esperar('dono B não vê cobranças de A', (select count(*) from public.cobrancas), 0);
select pg_temp.esperar('dono B vê só a própria academia', (select count(*) from public.academias), 1);
reset role;

-- Professor A: vê alunos, NÃO vê financeiro, registra presença
select pg_temp.como('00000000-0000-0000-0000-0000000000a2');
select pg_temp.esperar('professor vê 2 alunos', (select count(*) from public.alunos), 2);
select pg_temp.esperar('professor não vê cobranças', (select count(*) from public.cobrancas), 0);
insert into public.presencas (academia_id, aluno_id, turma_id, origem, registrado_por)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='crianca'),
         (select valor from ids where chave='turma'), 'professor', auth.uid();
select pg_temp.esperar('professor registrou presença', (select count(*) from public.presencas), 1);
reset role;

-- Aluno A: vê só a si mesmo e a própria cobrança; faz check-in
select pg_temp.como('00000000-0000-0000-0000-0000000000a3');
select pg_temp.esperar('aluno vê só a si', (select count(*) from public.alunos), 1);
select pg_temp.esperar('aluno vê a própria cobrança', (select count(*) from public.cobrancas), 1);
insert into public.presencas (academia_id, aluno_id, turma_id, origem, registrado_por)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='alunoA'),
         (select valor from ids where chave='turma'), 'qr_code', auth.uid();
select pg_temp.esperar('aluno vê só a própria presença', (select count(*) from public.presencas), 1);
reset role;

-- Aluno não consegue fazer check-in por outra pessoa
select pg_temp.como('00000000-0000-0000-0000-0000000000a3');
do $$ begin
  insert into public.presencas (academia_id, aluno_id, turma_id, origem, registrado_por)
    select (select valor from ids where chave='acadA'), (select valor from ids where chave='crianca'),
           (select valor from ids where chave='turma'), 'qr_code', auth.uid();
  raise exception 'FALHOU: aluno fez check-in pela criança';
exception when insufficient_privilege then raise notice 'ok: aluno bloqueado ao fazer check-in por outro';
end $$;
-- Aluno não consegue se dar faixa
do $$ begin
  insert into public.graduacoes (academia_id, aluno_id, modalidade_id, nivel_id, concedido_por)
    select (select valor from ids where chave='acadA'), (select valor from ids where chave='alunoA'),
           (select valor from ids where chave='jjA'),
           (select id from public.niveis_graduacao where nome='Preta'), auth.uid();
  raise exception 'FALHOU: aluno se graduou sozinho';
exception when insufficient_privilege then raise notice 'ok: aluno bloqueado ao se dar faixa';
end $$;
reset role;

-- Responsável: vê só a criança e a presença dela
select pg_temp.como('00000000-0000-0000-0000-0000000000a4');
select pg_temp.esperar('responsável vê só a criança', (select count(*) from public.alunos), 1);
select pg_temp.esperar('responsável vê a presença da criança', (select count(*) from public.presencas), 1);
reset role;

-- Auditoria registrou as mudanças sensíveis
select pg_temp.esperar('auditoria registrou alunos e cobrança', (select count(*) from public.auditoria), 3);

rollback;
