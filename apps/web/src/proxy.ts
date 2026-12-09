import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

/**
 * Roda antes de cada página. Faz duas coisas:
 * 1. Renova a sessão do Supabase (cookies).
 * 2. Protege as áreas logadas, exigindo verificação em duas etapas (2FA).
 */

// Páginas que exigem login
const AREA_LOGADA = ["/painel"];
// Páginas da etapa de 2FA: exigem login, mas não exigem o 2FA já feito
const ETAPA_2FA = ["/entrar/verificar", "/entrar/configurar-2fa"];

export async function proxy(request: NextRequest) {
  let resposta = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesParaGravar) {
          cookiesParaGravar.forEach(({ name, value }) => request.cookies.set(name, value));
          resposta = NextResponse.next({ request });
          cookiesParaGravar.forEach(({ name, value, options }) =>
            resposta.cookies.set(name, value, options),
          );
        },
      },
    },
  );

  // getClaims() valida a assinatura do token: não confia só no cookie.
  const { data } = await supabase.auth.getClaims();
  const logado = Boolean(data?.claims);
  const caminho = request.nextUrl.pathname;

  const ehAreaLogada = AREA_LOGADA.some((p) => caminho.startsWith(p));
  const ehEtapa2fa = ETAPA_2FA.some((p) => caminho.startsWith(p));

  const redirecionar = (destino: string) => {
    const url = request.nextUrl.clone();
    url.pathname = destino;
    url.search = "";
    const redirect = NextResponse.redirect(url);
    // Leva junto os cookies de sessão renovados
    resposta.cookies.getAll().forEach((c) => redirect.cookies.set(c));
    return redirect;
  };

  if ((ehAreaLogada || ehEtapa2fa) && !logado) {
    return redirecionar("/entrar");
  }

  if (ehAreaLogada && logado) {
    const { data: nivel } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
    // Ainda não cadastrou o app autenticador: obrigatório para usar o painel
    if (nivel?.nextLevel === "aal1") return redirecionar("/entrar/configurar-2fa");
    // Tem autenticador, mas ainda não digitou o código nesta sessão
    if (nivel?.currentLevel !== "aal2") return redirecionar("/entrar/verificar");
  }

  return resposta;
}

export const config = {
  // Não roda para arquivos estáticos e imagens
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp|ico)$).*)"],
};
