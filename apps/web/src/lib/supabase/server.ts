import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";

/**
 * Cliente do Supabase para código que roda no servidor
 * (páginas, server actions e rotas). Lê e grava a sessão nos cookies.
 *
 * Usa a chave pública: quem decide o que cada usuário pode ver
 * é a RLS do banco, não este código.
 */
export async function criarClienteServidor() {
  const cookieStore = await cookies();

  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return cookieStore.getAll();
        },
        setAll(cookiesParaGravar) {
          try {
            cookiesParaGravar.forEach(({ name, value, options }) =>
              cookieStore.set(name, value, options),
            );
          } catch {
            // Páginas (Server Components) não podem gravar cookies.
            // Tudo bem: o proxy.ts renova a sessão a cada requisição.
          }
        },
      },
    },
  );
}
