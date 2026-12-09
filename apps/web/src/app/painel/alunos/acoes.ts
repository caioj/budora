"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { exigirAcademia } from "@/lib/academia";

const telefone = z
  .string()
  .trim()
  .transform((t) => t.replace(/[^\d+]/g, ""))
  .refine((t) => t.length >= 10 && t.length <= 14, "Telefone inválido: use DDD + número.");

const esquemaAluno = z.object({
  nome: z.string().trim().min(2, "Digite o nome do aluno.").max(120),
  data_nascimento: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).or(z.literal("")),
  telefone: z.string().trim().max(20),
  email: z.email("E-mail do aluno inválido.").or(z.literal("")),
  modalidades: z
    .array(
      z.object({
        modalidade_id: z.uuid(),
        nivel_id: z.uuid().or(z.literal("")),
        grau: z.coerce.number().int().min(0).max(10),
        desde: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).or(z.literal("")),
      }),
    )
    .min(1, "Escolha ao menos uma modalidade."),
  contatos: z.array(
    z.object({
      nome: z.string().trim().max(120),
      telefone: z.string(),
      parentesco: z.string().trim().max(40),
      email: z.email("E-mail do contato inválido.").or(z.literal("")),
      responsavel_legal: z.boolean(),
    }),
  ),
});

export type DadosAluno = z.input<typeof esquemaAluno>;

export async function cadastrarAluno(dados: DadosAluno): Promise<{ erro: string } | undefined> {
  const validado = esquemaAluno.safeParse(dados);
  if (!validado.success) return { erro: validado.error.issues[0].message };

  // Valida o telefone só dos contatos preenchidos
  const contatos = [];
  for (const c of validado.data.contatos) {
    if (!c.nome && !c.telefone.trim()) continue;
    if (!c.nome) return { erro: "Digite o nome do contato de emergência." };
    const tel = telefone.safeParse(c.telefone);
    if (!tel.success) return { erro: tel.error.issues[0].message };
    contatos.push({ ...c, telefone: tel.data });
  }

  const { supabase, academia } = await exigirAcademia();

  // Uma chamada só: o banco grava tudo ou nada (migração 5)
  const { data: alunoId, error } = await supabase.rpc("cadastrar_aluno", {
    p_dados: { ...validado.data, contatos, academia_id: academia.id },
  });

  if (error) {
    // Erros de regra de negócio vêm do banco com mensagem amigável (código 22023)
    if (error.code === "22023") return { erro: error.message };
    return { erro: "Não foi possível cadastrar o aluno. Tente novamente." };
  }

  revalidatePath("/painel/alunos");
  redirect(`/painel/alunos/${alunoId}`);
}

export async function alterarStatusAluno(alunoId: string, ativo: boolean) {
  const { supabase, academia } = await exigirAcademia();
  await supabase.from("alunos").update({ ativo }).eq("id", alunoId).eq("academia_id", academia.id);
  revalidatePath(`/painel/alunos/${alunoId}`);
  revalidatePath("/painel/alunos");
}
