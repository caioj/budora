-- Testes da migração 4: perfil criado no cadastro.
begin;
create or replace function pg_temp.esperar(p_desc text, p_obtido text, p_esperado text) returns void language plpgsql as $$
begin
  if p_obtido is distinct from p_esperado then
    raise exception 'FALHOU: % (obtido %, esperado %)', p_desc, p_obtido, p_esperado;
  end if;
  raise notice 'ok: %', p_desc;
end $$;
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000c1', 'joana@exemplo.com', '{"nome": "Joana Lima"}'),
  ('00000000-0000-0000-0000-0000000000c2', 'pedro@exemplo.com', '{}');
select pg_temp.esperar('perfil criado com o nome do formulário',
  (select nome from public.perfis where id = '00000000-0000-0000-0000-0000000000c1'), 'Joana Lima');
select pg_temp.esperar('sem nome, usa o início do e-mail',
  (select nome from public.perfis where id = '00000000-0000-0000-0000-0000000000c2'), 'pedro');
rollback;
