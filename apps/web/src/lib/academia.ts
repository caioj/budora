import { cache } from "react";
import { redirect } from "next/navigation";
import { criarClienteServidor } from "@/lib/supabase/server";

export type Academia = { id: string; nome: string };

/**
 * Usuário logado e a academia em que ele é dono.
 * `cache` evita repetir a consulta quando layout e página pedem o mesmo dado.
 * Retorna academia = null se ele ainda não criou uma.
 */
export const obterSessaoDono = cache(async () => {
  const supabase = await criarClienteServidor();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect("/entrar");

  const [{ data: perfil }, { data: vinculo }] = await Promise.all([
    supabase.from("perfis").select("nome").eq("id", auth.user.id).single(),
    supabase
      .from("membros")
      .select("academias(id, nome)")
      .eq("perfil_id", auth.user.id)
      .eq("papel", "dono")
      .limit(1)
      .maybeSingle(),
  ]);

  const academia = (vinculo?.academias as unknown as Academia | null) ?? null;
  return { supabase, usuarioId: auth.user.id, nome: perfil?.nome ?? "", academia };
});

/** Igual a obterSessaoDono, mas manda para o painel inicial se ainda não houver academia. */
export async function exigirAcademia() {
  const sessao = await obterSessaoDono();
  if (!sessao.academia) redirect("/painel");
  return { ...sessao, academia: sessao.academia };
}

/** Idade em anos a partir de "AAAA-MM-DD". */
export function calcularIdade(dataNascimento: string | null) {
  if (!dataNascimento) return null;
  const hoje = new Date();
  const nasc = new Date(`${dataNascimento}T12:00:00`);
  let idade = hoje.getFullYear() - nasc.getFullYear();
  const aindaNaoFezAniversario =
    hoje.getMonth() < nasc.getMonth() ||
    (hoje.getMonth() === nasc.getMonth() && hoje.getDate() < nasc.getDate());
  if (aindaNaoFezAniversario) idade--;
  return idade;
}

export function formatarData(data: string | null) {
  if (!data) return "—";
  const [a, m, d] = data.split("-");
  return `${d}/${m}/${a}`;
}
