"use client";

import Link from "next/link";
import { useActionState } from "react";
import { cadastrar } from "../acoes";
import { Botao, Campo, Erro, TelaAuth } from "@/components/ui";

export default function PaginaCadastro() {
  const [estado, acao, enviando] = useActionState(cadastrar, undefined);

  if (estado?.sucesso) {
    return (
      <TelaAuth titulo="Confira seu e-mail">
        <p className="text-texto leading-relaxed">
          {estado.sucesso} Clique nele para ativar a conta. Depois disso, você vai configurar a
          verificação em duas etapas.
        </p>
      </TelaAuth>
    );
  }

  return (
    <TelaAuth titulo="Cadastre sua academia">
      <form action={acao} className="flex flex-col gap-4">
        <Campo rotulo="Seu nome" id="nome" autoComplete="name" required />
        <Campo rotulo="E-mail" id="email" type="email" autoComplete="email" required />
        <Campo
          rotulo="Senha (mínimo 10 caracteres)"
          id="senha"
          type="password"
          autoComplete="new-password"
          minLength={10}
          required
        />
        <Erro mensagem={estado?.erro} />
        <Botao type="submit" disabled={enviando}>
          {enviando ? "Criando conta…" : "Criar conta"}
        </Botao>
      </form>
      <p className="text-sm text-texto">
        Já tem conta?{" "}
        <Link href="/entrar" className="font-semibold text-vermelho hover:text-vermelho-escuro">
          Entrar
        </Link>
      </p>
    </TelaAuth>
  );
}
