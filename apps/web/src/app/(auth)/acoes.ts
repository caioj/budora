"use server";

import { redirect } from "next/navigation";
import { headers } from "next/headers";
import { z } from "zod";
import { criarClienteServidor } from "@/lib/supabase/server";

export type EstadoForm = { erro?: string; sucesso?: string } | undefined;

const esquemaEntrar = z.object({
  email: z.email("Digite um e-mail válido."),
  senha: z.string().min(1, "Digite sua senha."),
});

export async function entrar(_: EstadoForm, form: FormData): Promise<EstadoForm> {
  const dados = esquemaEntrar.safeParse(Object.fromEntries(form));
  if (!dados.success) return { erro: dados.error.issues[0].message };

  const supabase = await criarClienteServidor();
  const { error } = await supabase.auth.signInWithPassword({
    email: dados.data.email,
    password: dados.data.senha,
  });
  // Mensagem genérica: não revela se o e-mail existe ou não.
  if (error) return { erro: "E-mail ou senha incorretos." };

  // O proxy decide o próximo passo: configurar ou verificar o 2FA.
  redirect("/painel");
}

const esquemaCadastro = z.object({
  nome: z.string().trim().min(2, "Digite seu nome.").max(120),
  email: z.email("Digite um e-mail válido."),
  senha: z
    .string()
    .min(10, "A senha precisa ter pelo menos 10 caracteres.")
    .max(72, "A senha pode ter no máximo 72 caracteres."),
});

export async function cadastrar(_: EstadoForm, form: FormData): Promise<EstadoForm> {
  const dados = esquemaCadastro.safeParse(Object.fromEntries(form));
  if (!dados.success) return { erro: dados.error.issues[0].message };

  const origem = (await headers()).get("origin");
  const supabase = await criarClienteServidor();
  const { error } = await supabase.auth.signUp({
    email: dados.data.email,
    password: dados.data.senha,
    options: {
      data: { nome: dados.data.nome }, // vira o nome do perfil (migração 4)
      emailRedirectTo: `${origem}/auth/confirmar`,
    },
  });
  if (error) {
    if (error.code === "weak_password") return { erro: "Essa senha é fraca ou já vazou em outro site. Escolha outra." };
    return { erro: "Não foi possível criar a conta. Tente novamente." };
  }

  return { sucesso: "Enviamos um link de confirmação para o seu e-mail." };
}
