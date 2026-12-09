-- Testes da migração 5: cadastro de alunos.
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000d1'), -- dono A
  ('00000000-0000-0000-0000-0000000000a2'), -- professor A
  ('00000000-0000-0000-0000-0000000000b1'); -- dono B

create temp table ids (chave text primary key, valor uuid);
grant all on ids to authenticated;

create or replace function pg_temp.como(p_user text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', p_user, true);
  set local role authenticated;
end $$;
create or replace function pg_temp.esperar(p_desc text, p_obtido text, p_esperado text) returns void language plpgsql as $$
begin
  if p_obtido is distinct from p_esperado then
    raise exception 'FALHOU: % (obtido %, esperado %)', p_desc, p_obtido, p_esperado;
  end if;
  raise notice 'ok: %', p_desc;
end $$;

select pg_temp.como('00000000-0000-0000-0000-0000000000d1');
insert into ids select 'acadA', public.criar_academia('Academia A', 'academia-a');
insert into ids select 'jj', public.criar_modelo_jiu_jitsu((select valor from ids where chave='acadA'));
with x as (insert into public.modalidades (academia_id, nome, tipo, gradua)
  select valor, 'Muay thai', 'muay_thai', false from ids where chave='acadA' returning id)
insert into ids select 'mt', id from x;
insert into public.membros (academia_id, perfil_id, papel)
  select valor, '00000000-0000-0000-0000-0000000000a2', 'professor' from ids where chave='acadA';

-- Adulto, jiu-jitsu faixa azul 2º grau + muay thai
insert into ids select 'adulto', public.cadastrar_aluno(jsonb_build_object(
  'academia_id', (select valor from ids where chave='acadA'),
  'nome', '  Rafael Souza ', 'data_nascimento', '1995-03-10', 'email', 'Rafael@Email.com',
  'modalidades', jsonb_build_array(
    jsonb_build_object('modalidade_id', (select valor from ids where chave='jj'),
                       'nivel_id', (select id from public.niveis_graduacao where nome='Azul'), 'grau', 2),
    jsonb_build_object('modalidade_id', (select valor from ids where chave='mt'))),
  'contatos', jsonb_build_array(jsonb_build_object('nome','Ana','telefone','11988887777','parentesco','esposa'))
));
select pg_temp.esperar('nome sem espaços extras', (select nome from public.alunos where id=(select valor from ids where chave='adulto')), 'Rafael Souza');
select pg_temp.esperar('e-mail em minúsculas', (select email from public.alunos where id=(select valor from ids where chave='adulto')), 'rafael@email.com');
select pg_temp.esperar('treina 2 modalidades', (select count(*)::text from public.aluno_modalidades where aluno_id=(select valor from ids where chave='adulto')), '2');
select pg_temp.esperar('faixa atual azul', (select faixa || ' ' || grau from public.alunos_faixa_atual where aluno_id=(select valor from ids where chave='adulto')), 'Azul 2');
select pg_temp.esperar('contato salvo', (select count(*)::text from public.contatos_emergencia where aluno_id=(select valor from ids where chave='adulto')), '1');

-- Criança sem responsável legal: recusado, e nada fica gravado pela metade
do $$ begin
  perform public.cadastrar_aluno(jsonb_build_object(
    'academia_id', (select valor from ids where chave='acadA'), 'nome', 'Criança', 'data_nascimento', '2017-01-01',
    'modalidades', jsonb_build_array(jsonb_build_object('modalidade_id', (select valor from ids where chave='jj'))),
    'contatos', jsonb_build_array(jsonb_build_object('nome','Tio','telefone','11900000000'))));
  raise exception 'FALHOU: criança sem responsável foi aceita';
exception when invalid_parameter_value then raise notice 'ok: criança sem responsável legal recusada';
end $$;
select pg_temp.esperar('nada gravado pela metade', (select count(*)::text from public.alunos where nome='Criança'), '0');

-- Criança com responsável legal: aceita
insert into ids select 'crianca', public.cadastrar_aluno(jsonb_build_object(
  'academia_id', (select valor from ids where chave='acadA'), 'nome', 'Criança', 'data_nascimento', '2017-01-01',
  'modalidades', jsonb_build_array(jsonb_build_object('modalidade_id', (select valor from ids where chave='jj'),
                                   'nivel_id', (select id from public.niveis_graduacao where nome='Cinza'))),
  'contatos', jsonb_build_array(jsonb_build_object('nome','Mãe','telefone','11911112222','responsavel_legal',true))));
select pg_temp.esperar('responsável legal salvo',
  (select responsavel_legal::text from public.contatos_emergencia where aluno_id=(select valor from ids where chave='crianca')), 'true');

-- Faixa de outra modalidade: recusada
do $$ begin
  perform public.cadastrar_aluno(jsonb_build_object(
    'academia_id', (select valor from ids where chave='acadA'), 'nome', 'Errado',
    'modalidades', jsonb_build_array(jsonb_build_object('modalidade_id', (select valor from ids where chave='mt'),
                                     'nivel_id', (select id from public.niveis_graduacao where nome='Azul')))));
  raise exception 'FALHOU: faixa de outra modalidade aceita';
exception when invalid_parameter_value then raise notice 'ok: faixa de outra modalidade recusada';
end $$;
reset role;

-- Professor não cadastra aluno, mas vê a faixa atual
select pg_temp.como('00000000-0000-0000-0000-0000000000a2');
do $$ begin
  perform public.cadastrar_aluno(jsonb_build_object('academia_id', (select valor from ids where chave='acadA'), 'nome', 'X',
    'modalidades', jsonb_build_array(jsonb_build_object('modalidade_id', (select valor from ids where chave='jj')))));
  raise exception 'FALHOU: professor cadastrou aluno';
exception when insufficient_privilege then raise notice 'ok: professor não cadastra aluno';
end $$;
select pg_temp.esperar('professor vê faixas atuais', (select count(*)::text from public.alunos_faixa_atual), '2');
reset role;

-- Dono de outra academia não vê nada
select pg_temp.como('00000000-0000-0000-0000-0000000000b1');
select pg_temp.esperar('dono B não vê faixas de A', (select count(*)::text from public.alunos_faixa_atual), '0');
select pg_temp.esperar('dono B não vê modalidades dos alunos de A', (select count(*)::text from public.aluno_modalidades), '0');
do $$ begin
  perform public.cadastrar_aluno(jsonb_build_object('academia_id', (select valor from ids where chave='acadA'), 'nome', 'Invasor',
    'modalidades', jsonb_build_array(jsonb_build_object('modalidade_id', (select valor from ids where chave='jj')))));
  raise exception 'FALHOU: dono B cadastrou aluno em A';
exception when insufficient_privilege then raise notice 'ok: dono B não cadastra aluno em A';
end $$;
reset role;

rollback;
