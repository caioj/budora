-- =====================================================================
-- Budora · Migração 4: perfil criado automaticamente no cadastro
--
-- Quando alguém se cadastra (auth.users), já cria a linha em perfis com
-- o nome informado no formulário. Assim o app nunca fica com um usuário
-- logado sem perfil.
-- =====================================================================

create or replace function public.criar_perfil_no_cadastro()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.perfis (id, nome)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'nome'), ''), split_part(new.email, '@', 1), 'Sem nome')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger ao_cadastrar_usuario
  after insert on auth.users
  for each row execute function public.criar_perfil_no_cadastro();
