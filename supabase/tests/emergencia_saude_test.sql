-- Testes da migração 2: contatos de emergência e ficha de saúde.
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000d1'), -- dono A
  ('00000000-0000-0000-0000-0000000000a2'), -- professor A
  ('00000000-0000-0000-0000-0000000000a3'), -- aluno A
  ('00000000-0000-0000-0000-0000000000a5'), -- outro aluno A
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

-- Preparação
select pg_temp.como('00000000-0000-0000-0000-0000000000d1');
insert into public.perfis (id, nome) values (auth.uid(), 'Dono A') on conflict (id) do update set nome = excluded.nome;
insert into ids select 'acadA', public.criar_academia('Academia A', 'academia-a');
reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000b1');
insert into public.perfis (id, nome) values (auth.uid(), 'Dono B') on conflict (id) do update set nome = excluded.nome;
select public.criar_academia('Academia B', 'academia-b');
reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000a2'); insert into public.perfis (id, nome) values (auth.uid(), 'Professor A') on conflict (id) do update set nome = excluded.nome; reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000a3'); insert into public.perfis (id, nome) values (auth.uid(), 'Aluno A') on conflict (id) do update set nome = excluded.nome;     reset role;
select pg_temp.como('00000000-0000-0000-0000-0000000000a5'); insert into public.perfis (id, nome) values (auth.uid(), 'Outro aluno') on conflict (id) do update set nome = excluded.nome;  reset role;

select pg_temp.como('00000000-0000-0000-0000-0000000000d1');
insert into public.membros (academia_id, perfil_id, papel)
select valor, p, papel::public.papel from ids,
  (values ('00000000-0000-0000-0000-0000000000a2'::uuid, 'professor'),
          ('00000000-0000-0000-0000-0000000000a3'::uuid, 'aluno'),
          ('00000000-0000-0000-0000-0000000000a5'::uuid, 'aluno')) v(p, papel)
where chave = 'acadA';
with x as (insert into public.alunos (academia_id, perfil_id, nome)
  select valor, '00000000-0000-0000-0000-0000000000a3', 'Aluno A' from ids where chave='acadA' returning id)
insert into ids select 'alunoA', id from x;
with x as (insert into public.alunos (academia_id, perfil_id, nome)
  select valor, '00000000-0000-0000-0000-0000000000a5', 'Outro aluno' from ids where chave='acadA' returning id)
insert into ids select 'outro', id from x;
-- Dono cadastra o contato de emergência
insert into public.contatos_emergencia (academia_id, aluno_id, nome, telefone, parentesco)
  select (select valor from ids where chave='acadA'), (select valor from ids where chave='alunoA'), 'Maria Souza', '11999990000', 'mãe';
select pg_temp.esperar('dono cadastrou contato de emergência', (select count(*) from public.contatos_emergencia), 1);
-- Dono NÃO pode preencher a ficha de saúde no lugar do aluno
do $$ begin
  insert into public.fichas_saude (aluno_id, academia_id, plano_saude, consentimento_em, consentimento_versao, consentido_por)
    select (select valor from ids where chave='alunoA'), (select valor from ids where chave='acadA'), 'Unimed', now(), 'v1', auth.uid();
  raise exception 'FALHOU: dono preencheu ficha de saúde sem o aluno';
exception when insufficient_privilege then raise notice 'ok: dono não preenche ficha de saúde pelo aluno';
end $$;
reset role;

-- Aluno preenche a própria ficha, com consentimento
select pg_temp.como('00000000-0000-0000-0000-0000000000a3');
insert into public.fichas_saude (aluno_id, academia_id, plano_saude, hospital_referencia, tipo_sanguineo, alergias, consentimento_em, consentimento_versao, consentido_por)
  select (select valor from ids where chave='alunoA'), (select valor from ids where chave='acadA'),
         'Unimed', 'Hospital São Lucas', 'O+', 'Dipirona', now(), 'saude-v1', auth.uid();
select pg_temp.esperar('aluno vê a própria ficha', (select count(*) from public.fichas_saude), 1);
select pg_temp.esperar('aluno vê o próprio contato de emergência', (select count(*) from public.contatos_emergencia), 1);
reset role;

-- Professor vê ficha e contato (precisa numa emergência), mas não edita a ficha
select pg_temp.como('00000000-0000-0000-0000-0000000000a2');
select pg_temp.esperar('professor vê a ficha de saúde', (select count(*) from public.fichas_saude), 1);
select pg_temp.esperar('professor vê o contato de emergência', (select count(*) from public.contatos_emergencia), 1);
update public.fichas_saude set alergias = 'nenhuma';
select pg_temp.esperar('professor não altera a ficha', (select count(*) from public.fichas_saude where alergias = 'Dipirona'), 1);
reset role;

-- Outro aluno da mesma academia não vê nada
select pg_temp.como('00000000-0000-0000-0000-0000000000a5');
select pg_temp.esperar('outro aluno não vê a ficha', (select count(*) from public.fichas_saude), 0);
select pg_temp.esperar('outro aluno não vê o contato', (select count(*) from public.contatos_emergencia), 0);
reset role;

-- Dono de outra academia não vê nada
select pg_temp.como('00000000-0000-0000-0000-0000000000b1');
select pg_temp.esperar('dono B não vê a ficha', (select count(*) from public.fichas_saude), 0);
select pg_temp.esperar('dono B não vê o contato', (select count(*) from public.contatos_emergencia), 0);
reset role;

-- Aluno revoga o consentimento apagando a ficha
select pg_temp.como('00000000-0000-0000-0000-0000000000a3');
delete from public.fichas_saude;
select pg_temp.esperar('aluno apagou a própria ficha', (select count(*) from public.fichas_saude), 0);
reset role;

select pg_temp.esperar('auditoria registrou contato, ficha criada e apagada',
  (select count(*) from public.auditoria where tabela in ('contatos_emergencia','fichas_saude')), 3);

rollback;
