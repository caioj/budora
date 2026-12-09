"use client";

import Link from "next/link";
import { useActionState } from "react";
import { entrar } from "../acoes";
import { Botao, Campo, Erro, TelaAuth } from "@/components/ui";

export default function PaginaEntrar() {
  const [estado, acao, enviando] = useActionState(entrar, undefined);

  return (
    <TelaAuth titulo="Entrar">
      <form action={acao} className="flex flex-col gap-4">
        <Campo rotulo="E-mail" id="email" type="email" autoComplete="email" required />
        <Campo rotulo="Senha" id="senha" type="password" autoComplete="current-password" required />
        <Erro mensagem={estado?.erro} />
        <Botao type="submit" disabled={enviando}>
          {enviando ? "Entrando…" : "Entrar"}
        </Botao>
      </form>
      <p className="text-sm text-texto">
        Ainda não tem conta?{" "}
        <Link href="/cadastro" className="font-semibold text-vermelho hover:text-vermelho-escuro">
          Cadastre sua academia
        </Link>
      </p>
    </TelaAuth>
  );
}
