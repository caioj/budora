"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { criarClienteServidor } from "@/lib/supabase/server";

export type EstadoAcademia = { erro?: string } | undefined;

/** Transforma "Academia Leão de Ouro" em "academia-leao-de-ouro". */
function criarSlug(nome: string) {
  return nome
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 50);
}

const esquema = z.object({
  nome: z.string().trim().min(2, "Digite o nome da academia.").max(120),
  jiuJitsu: z.literal("on").optional(),
  muayThai: z.literal("on").optional(),
});

export async function criarAcademia(_: EstadoAcademia, form: FormData): Promise<EstadoAcademia> {
  const dados = esquema.safeParse(Object.fromEntries(form));
  if (!dados.success) return { erro: dados.error.issues[0].message };

  const supabase = await criarClienteServidor();
  // Sufixo aleatório evita colisão entre academias com o mesmo nome
  const slug = `${criarSlug(dados.data.nome)}-${crypto.randomUUID().slice(0, 6)}`;

  // Função do banco (migração 1): cria a academia e torna quem chamou o dono
  const { data: academiaId, error } = await supabase.rpc("criar_academia", {
    p_nome: dados.data.nome,
    p_slug: slug,
  });
  if (error || !academiaId) return { erro: "Não foi possível criar a academia. Tente novamente." };

  if (dados.data.jiuJitsu) {
    await supabase.rpc("criar_modelo_jiu_jitsu", { p_academia: academiaId });
  }
  if (dados.data.muayThai) {
    await supabase
      .from("modalidades")
      .insert({ academia_id: academiaId, nome: "Muay thai", tipo: "muay_thai", gradua: false });
  }

  revalidatePath("/painel");
}

/** Cria a modalidade muay thai sem graduação (a academia pode configurar os kruang depois). */
export async function adicionarMuayThai() {
  const supabase = await criarClienteServidor();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) return;
  const { data: vinculo } = await supabase
    .from("membros")
    .select("academia_id")
    .eq("perfil_id", auth.user.id)
    .eq("papel", "dono")
    .limit(1)
    .maybeSingle();
  if (!vinculo) return;
  // A RLS garante que só o dono consegue inserir
  await supabase
    .from("modalidades")
    .insert({ academia_id: vinculo.academia_id, nome: "Muay thai", tipo: "muay_thai", gradua: false });
  revalidatePath("/painel");
}
